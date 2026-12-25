import Foundation

enum ArabicText {
    static func normalizeDigits(_ s: String) -> String {
        var out = ""
        for ch in s {
            if let v = ch.wholeNumberValue, !ch.isASCII {
                out += String(v)
            } else {
                out.append(ch)
            }
        }
        return out.replacingOccurrences(of: "٫", with: ".")
    }
}

// MARK: - Bank SMS parser

struct SMSResult {
    var amount: Double
    var merchant: String
    var fingerprint: String
}

enum SMSParser {
    static func parse(_ raw: String) -> SMSResult? {
        let text = ArabicText.normalizeDigits(raw)
        let amountPatterns = [
            #"(?:مبلغ|مدين|خصم|شراء|سحب)\D{0,12}?([0-9]+(?:\.[0-9]{1,2})?)"#,
            #"([0-9]+(?:\.[0-9]{1,2})?)\s*(?:SAR|ر\.س|ريال)"#,
            #"(?:SAR|ر\.س|ريال)\s*([0-9]+(?:\.[0-9]{1,2})?)"#
        ]
        var amount: Double? = nil
        for pattern in amountPatterns {
            if let v = firstCapture(pattern, in: text), let d = Double(v), d > 0 {
                amount = d
                break
            }
        }
        guard let amt = amount else { return nil }

        var merchant = "عملية بنكية"
        let merchantPatterns = [
            #"(?:لدى|من|عند)\s*:?\s*([^\n\r،,]{2,40})"#,
            #"(?:At|at)\s*:?\s*([^\n\r,]{2,40})"#
        ]
        for pattern in merchantPatterns {
            if let v = firstCapture(pattern, in: text) {
                let cleaned = v.trimmingCharacters(in: .whitespaces)
                if cleaned.count >= 2 { merchant = cleaned; break }
            }
        }
        let day = Calendar.current.startOfDay(for: Date()).timeIntervalSince1970
        let fp = "sms-\(amt)-\(merchant)-\(Int(day))"
        return SMSResult(amount: amt, merchant: merchant, fingerprint: fp)
    }

    private static func firstCapture(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              match.numberOfRanges > 1,
              let r = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }
}

// MARK: - Muster message parser (timing ONLY)

struct MusterCandidate: Identifiable {
    var id = UUID()
    var startMinutes: Int
    var endMinutes: Int?
    var sentence: String
    var isMain: Bool
}

enum MusterParser {
    private static let subgroupKeywords = ["مقصرين", "المقصرين", "عودة تدريجية", "العودة التدريجية"]
    private static let mainKeywords = ["وقت التحضير", "موعد التحضير", "التحضير من", "تحضير الطلبة", "التحضير:"]
    private static let writtenHours: [(String, Int)] = [
        ("الثانية عشرة", 12), ("الحادية عشرة", 11), ("العاشرة", 10),
        ("التاسعة", 9), ("الثامنة", 8), ("السابعة", 7), ("السادسة", 6),
        ("الخامسة", 5), ("الرابعة", 4), ("الثالثة", 3), ("الثانية", 2),
        ("الواحدة", 1)
    ]

    /// Extract candidate muster windows. The subgroup window
    /// (المقصرين / العودة التدريجية) is returned flagged non-main so the UI
    /// never picks it silently.
    static func parse(_ raw: String) -> [MusterCandidate] {
        let text = ArabicText.normalizeDigits(raw)
        var candidates: [MusterCandidate] = []
        var seen = Set<Int>()

        let lines = text.components(separatedBy: .newlines)
        for (index, line) in lines.enumerated() {
            let context = (index > 0 ? lines[index - 1] + " " : "") + line
            let isSubgroup = subgroupKeywords.contains { context.contains($0) }
            let isMain = !isSubgroup && mainKeywords.contains { context.contains($0) }

            // Numeric windows: من الساعة (2000) إلى الساعة (2030) / 2000 - 2030 / 20:00
            let times = numericTimes(in: line)
            if times.count >= 1, isMain || isSubgroup || line.contains("الساعة") {
                let start = times[0]
                if !seen.contains(start) {
                    seen.insert(start)
                    candidates.append(MusterCandidate(
                        startMinutes: start,
                        endMinutes: times.count > 1 ? times[1] : nil,
                        sentence: line.trimmingCharacters(in: .whitespaces),
                        isMain: isMain))
                }
                continue
            }

            // Written: الثامنة مساءً / الثامنة والنصف مساءً
            if isMain || line.contains("التحضير") {
                for (word, hour) in writtenHours where line.contains(word) {
                    var h = hour
                    if line.contains("مساء") || line.contains("ليل") { if h < 12 { h += 12 } }
                    var minutes = h * 60
                    if line.contains("والنصف") { minutes += 30 }
                    if line.contains("والربع") { minutes += 15 }
                    if !seen.contains(minutes) {
                        seen.insert(minutes)
                        candidates.append(MusterCandidate(
                            startMinutes: minutes, endMinutes: nil,
                            sentence: line.trimmingCharacters(in: .whitespaces),
                            isMain: isMain))
                    }
                    break
                }
            }
        }
        // Main candidates first.
        return candidates.sorted { $0.isMain && !$1.isMain }
    }

    private static func numericTimes(in line: String) -> [Int] {
        var result: [Int] = []
        let patterns = [
            #"([0-9]{1,2}):([0-9]{2})"#,
            #"\(([0-9]{3,4})\)"#,
            #"(?:الساعة|ساعة)\s*\(?([0-9]{3,4})\)?"#
        ]
        // Colon form first (with optional صباحاً/مساءً adjustment).
        if let regex = try? NSRegularExpression(pattern: patterns[0]) {
            let range = NSRange(line.startIndex..., in: line)
            for match in regex.matches(in: line, range: range) {
                if let hr = Range(match.range(at: 1), in: line),
                   let mr = Range(match.range(at: 2), in: line),
                   var h = Int(line[hr]), let m = Int(line[mr]), h < 24, m < 60 {
                    if (line.contains("مساء") || line.contains("م)")) && h < 12 { h += 12 }
                    result.append(h * 60 + m)
                }
            }
            if !result.isEmpty { return result }
        }
        for pattern in patterns.dropFirst() {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(line.startIndex..., in: line)
            for match in regex.matches(in: line, range: range) {
                if let r = Range(match.range(at: 1), in: line),
                   let v = Int(line[r]) {
                    let h = v / 100, m = v % 100
                    if h < 24, m < 60 { result.append(h * 60 + m) }
                }
            }
            if !result.isEmpty { return result }
        }
        return result
    }
}

// MARK: - Automatic expense category classifier

enum CategoryClassifier {
    private static let rules: [(keywords: [String], category: String)] = [
        (["بيك", "قهوة", "كوفي", "مطعم", "مقصف", "برجر", "شاورما",
          "كافيه", "بيتزا", "ساندويتش", "فطور", "غداء", "عشاء"],
         "مقصف ومطاعم"),
        (["محطة", "الدريس", "ساسكو", "بنزين", "نفط", "وقود"],
         "بنزين ومواصلات"),
        (["حلاق", "مغسلة", "غسيل"], "خدمات"),
        (["stc", "موبايلي", "زين", "فاتورة", "كهرباء", "مياه"], "فواتير"),
        (["تمارا", "تابي", "قسط", "مخالفة"], "ديون وأقساط"),
        (["صيدلية", "مستشفى", "عيادة"], "صحة"),
        (["سوق", "مول", "متجر", "شراء"], "تسوق")
    ]

    /// Best-guess category from a merchant/note text; "عام" when unsure.
    static func guess(from text: String) -> String {
        let lowered = text.lowercased()
        for rule in rules {
            for keyword in rule.keywords where lowered.contains(keyword) {
                return rule.category
            }
        }
        return "عام"
    }
}
