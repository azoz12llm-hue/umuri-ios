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

// MARK: - Amount parsing (Arabic digits + thousands separators)

enum AmountParser {
    /// Parses "٥٠", "1,250", "1,250.00", "1.250,50", "12,5".
    /// Returns nil for unparseable text instead of silently yielding 0.
    static func parse(_ raw: String) -> Double? {
        var text = ArabicText.normalizeDigits(raw)
            .replacingOccurrences(of: "٬", with: ",")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.replacingOccurrences(of: " ", with: "")
        guard !text.isEmpty else { return nil }
        var sign = 1.0
        if text.hasPrefix("-") { sign = -1; text.removeFirst() }
        else if text.hasPrefix("+") { text.removeFirst() }
        guard !text.isEmpty,
              text.allSatisfy({ $0.isNumber || $0 == "." || $0 == "," }),
              text.contains(where: { $0.isNumber }) else { return nil }

        let hasDot = text.contains(".")
        let hasComma = text.contains(",")
        var normalized = text
        if hasDot && hasComma {
            // The last separator is the decimal one; the other groups thousands.
            if let lastDot = text.lastIndex(of: "."),
               let lastComma = text.lastIndex(of: ",") {
                if lastDot > lastComma {
                    normalized = text.replacingOccurrences(of: ",", with: "")
                } else {
                    normalized = text.replacingOccurrences(of: ".", with: "")
                        .replacingOccurrences(of: ",", with: ".")
                }
            }
        } else if hasComma {
            let parts = text.split(separator: ",", omittingEmptySubsequences: false)
            let grouped = parts.count > 1 && parts.dropFirst().allSatisfy { $0.count == 3 }
            if grouped {
                normalized = text.replacingOccurrences(of: ",", with: "")
            } else if parts.count == 2 {
                normalized = text.replacingOccurrences(of: ",", with: ".")
            } else {
                return nil
            }
        } else if hasDot {
            let parts = text.split(separator: ".", omittingEmptySubsequences: false)
            if parts.count > 2 {
                let grouped = parts.dropFirst().allSatisfy { $0.count == 3 }
                guard grouped else { return nil }
                normalized = text.replacingOccurrences(of: ".", with: "")
            }
        }
        guard let value = Double(normalized), value.isFinite,
              value <= 1e15 else { return nil }
        return sign * value
    }

    static func parsePositive(_ raw: String) -> Double? {
        guard let v = parse(raw), v > 0 else { return nil }
        return v
    }
}

// MARK: - Bank SMS parser

struct SMSResult {
    var amount: Double
    var merchant: String
    var fingerprint: String
    var isIncome: Bool = false
    var remainingBalance: Double? = nil
}

enum SMSParser {
    static func parse(_ raw: String) -> SMSResult? {
        let text = ArabicText.normalizeDigits(raw)
        let number = #"[0-9]{1,3}(?:,[0-9]{3})+(?:\.[0-9]{1,2})?|[0-9]+(?:[.,][0-9]{1,2})?"#
        let amountPatterns = [
            "(?:مبلغ|مدين|خصم|شراء|سحب|إيداع|ايداع|حوالة|إضافة|اضافة|سداد|دفع|مدى|apple pay)\\D{0,15}?(" + number + ")",
            "(" + number + ")\\s*(?:SAR|ر\\.س|ريال)",
            "(?:SAR|ر\\.س|ريال)\\s*(" + number + ")"
        ]
        var amount: Double? = nil
        for pattern in amountPatterns {
            if let v = firstCapture(pattern, in: text),
               let d = AmountParser.parse(v), d > 0 {
                amount = d
                break
            }
        }
        guard let amt = amount else { return nil }

        // Extract optional remaining balance reported by Saudi banks.
        let balancePatterns = [
            "(?:الرصيد(?:\\s*(?:الحالي|المتاح|المتبقي))?|رصيدك|رصيد الحساب|Balance|Bal)\\s*:?\\s*(?:SAR|ر\\.س|ريال)?\\s*(" + number + ")",
            "(" + number + ")\\s*(?:SAR|ر\\.س|ريال)?\\s*(?:الرصيد|رصيدك)"
        ]
        var remainingBalance: Double? = nil
        for bp in balancePatterns {
            if let v = firstCapture(bp, in: text),
               let b = AmountParser.parse(v), b >= 0 {
                remainingBalance = b
                break
            }
        }

        // A deposit/credit is income, never an expense. An explicit debit
        // word wins if both somehow appear.
        let debitWords = ["خصم", "شراء", "سحب", "مدين", "دفع", "مدى", "mada",
                          "apple pay", "ابل باي", "حوالة صادرة", "تحويل صادر", "سداد"]
        let incomeWords = ["إيداع", "ايداع", "حوالة واردة", "تحويل وارد", "تم إضافة",
                           "تمت إضافة", "أضيف", "اضيف", "راتب", "استلام",
                           "إيداع نقدي", "مكافأة", "credited", "deposit"]
        let lowered = text.lowercased()
        let isIncome = incomeWords.contains { lowered.contains($0) }
            && !debitWords.contains { lowered.contains($0) }

        var merchant = isIncome ? "إيداع بنكي" : "عملية بنكية"
        // "لدى/عند" name the merchant; "من" only counts when it is not
        // "من حساب/بطاقة..." (that is the source account, not a merchant).
        let merchantPatterns = [
            #"(?:لدى|عند)\s*:?\s*([^\n\r،,]{2,40})"#,
            #"(?:At|at)\s*:?\s*([^\n\r,]{2,40})"#,
            #"(?:من)\s+(?!حساب|بطاقة|حسابك|بطاقتك)([^\n\r،,]{2,40})"#
        ]
        for pattern in merchantPatterns {
            if let v = firstCapture(pattern, in: text) {
                var cleaned = v.trimmingCharacters(in: .whitespaces)
                for cut in [" من حساب", " من بطاقة", " بتاريخ", " في تاريخ",
                            " الرصيد المتاح", " الرصيد", " رصيدك", " رصيد",
                            " متبقي", " مبلغ"] {
                    if let r = cleaned.range(of: cut) {
                        cleaned = String(cleaned[..<r.lowerBound])
                    }
                }
                cleaned = cleaned.trimmingCharacters(
                    in: CharacterSet(charactersIn: " .:-"))
                let bad = ["حساب", "بطاقة", "رصيد", "مبلغ"]
                if cleaned.count >= 2,
                   !bad.contains(where: { cleaned.hasPrefix($0) }) {
                    merchant = cleaned
                    break
                }
            }
        }
        // Fingerprint the whole message: two similar purchases on the same
        // day (different balance/time/reference) are distinct operations,
        // while pasting the exact same message twice is still caught.
        let fp = "sms-" + stableHash(text) + "-\(amt)"
        return SMSResult(amount: amt, merchant: merchant,
                         fingerprint: fp, isIncome: isIncome,
                         remainingBalance: remainingBalance)
    }

    private static func stableHash(_ text: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(hash, radix: 16)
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
            if times.count >= 1, isMain || isSubgroup || line.contains("الساعة")
                || line.contains("التحضير") {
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
        // Colon form first: 20:00, 8:00 مساءً, and bare "8:00 م" (evening)
        // or "8:00 ص" (morning) with the suffix right after the time.
        let colonPattern = #"([0-9]{1,2}):([0-9]{2})\s*(صباحاً|صباحا|مساءً|مساءا|ص|م)?(?![\u0621-\u064A])"#
        if let regex = try? NSRegularExpression(pattern: colonPattern) {
            let range = NSRange(line.startIndex..., in: line)
            for match in regex.matches(in: line, range: range) {
                if let hr = Range(match.range(at: 1), in: line),
                   let mr = Range(match.range(at: 2), in: line),
                   var h = Int(line[hr]), let m = Int(line[mr]), h < 24, m < 60 {
                    var suffix = ""
                    if match.numberOfRanges > 3,
                       let sr = Range(match.range(at: 3), in: line) {
                        suffix = String(line[sr])
                    }
                    let evening = suffix.hasPrefix("مساء") || suffix == "م"
                        || (suffix.isEmpty && line.contains("مساء"))
                    if evening && h < 12 { h += 12 }
                    result.append(h * 60 + m)
                }
            }
            if !result.isEmpty { return result }
        }
        // Bare hour with daypart: "8 مساءً" / "8 م" / "7 صباحاً".
        let barePattern = #"(?:الساعة\s*)?([0-9]{1,2})\s*(صباحاً|صباحا|مساءً|مساءا|ص|م)(?![\u0621-\u064A])"#
        if let regex = try? NSRegularExpression(pattern: barePattern) {
            let range = NSRange(line.startIndex..., in: line)
            for match in regex.matches(in: line, range: range) {
                if let hr = Range(match.range(at: 1), in: line),
                   let sr = Range(match.range(at: 2), in: line),
                   var h = Int(line[hr]), h >= 1, h <= 12 {
                    let suffix = String(line[sr])
                    if (suffix.hasPrefix("مساء") || suffix == "م") && h < 12 {
                        h += 12
                    }
                    result.append(h * 60)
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
        (["بيك", "البيك", "قهوة", "كوفي", "مطعم", "مقصف", "برجر", "شاورما",
          "كافيه", "بيتزا", "ساندويتش", "فطور", "غداء", "عشاء", "هرفي",
          "ماك", "دانكن", "بارنز", "ستاربكس", "هاف مليون", "بوفية"],
         "مقصف ومطاعم"),
        (["محطة", "الدريس", "ساسكو", "بنزين", "نفط", "وقود", "أوبر",
          "كريم", "بترومين", "توصيل"],
         "بنزين ومواصلات"),
        (["حلاق", "مغسلة", "غسيل"], "خدمات"),
        (["stc", "موبايلي", "زين", "فاتورة", "كهرباء", "مياه",
          "ياقوت", "سلام", "جوي"], "فواتير"),
        (["تمارا", "تابي", "قسط", "مخالفة"], "ديون وأقساط"),
        (["صيدلية", "النهدي", "الدواء", "مستشفى", "عيادة"], "صحة"),
        (["سوق", "مول", "متجر", "شراء", "بنده", "الدانوب", "التميمي",
          "العثيم", "أمازون", "نون", "جرير", "إكسترا"], "تسوق")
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
