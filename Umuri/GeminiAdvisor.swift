import Foundation
import SwiftUI

// MARK: - Advisor Data Models & Local Chat Persistence

struct GeminiModelInfo: Codable, Identifiable, Equatable {
    var id: String
    var displayName: String
    var description: String
}

struct ExecutedAction: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var summary: String
    var txnId: UUID? = nil
    var undone: Bool = false
}

struct AdvisorMessage: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var role: String      // "user" | "model"
    var text: String
    var date: Date = Date()
    var actions: [ExecutedAction] = []
}

enum AdvisorChatFile {
    static var url: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("umuri-advisor-chat.json")
    }

    static func load() -> [AdvisorMessage] {
        guard let raw = try? Data(contentsOf: url),
              let msgs = try? JSONDecoder().decode([AdvisorMessage].self, from: raw)
        else { return [] }
        return Array(msgs.suffix(40))
    }

    static func save(_ messages: [AdvisorMessage]) {
        let trimmed = Array(messages.suffix(40))
        guard let raw = try? JSONEncoder().encode(trimmed) else { return }
        try? raw.write(to: url, options: [.atomic])
    }

    static func clear() {
        try? FileManager.default.removeItem(at: url)
    }
}

// MARK: - Gemini API Client, Model Discovery & Function Calling

enum GeminiAdvisorError: LocalizedError {
    case missingApiKey
    case missingModel
    case invalidURL
    case httpError(Int, String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .missingApiKey: return "أدخل مفتاح Gemini API أولاً من الإعدادات أو شاشة الترحيب."
        case .missingModel: return "اختر موديلاً أولاً أو اضغط جلب الموديلات."
        case .invalidURL: return "رابط الطلب غير صالح."
        case .httpError(_, let msg): return msg
        case .invalidResponse: return "تعذر قراءة رد المستشار."
        }
    }
}

struct GeminiFunctionCall {
    var name: String
    var args: [String: Any]
}

struct GeminiParsedTurn {
    var text: String
    var functionCalls: [GeminiFunctionCall]
    var rawModelParts: [[String: Any]]
}

enum GeminiAdvisor {
    static func modelPriority(_ id: String) -> Int {
        let lower = id.lowercased()
        if lower.contains("neon") { return 0 }
        if lower.contains("helium") { return 1 }
        if lower.contains("pro") { return 2 }
        if lower.contains("flash") { return 4 }
        return 3
    }

    static func sortModels(_ models: [GeminiModelInfo]) -> [GeminiModelInfo] {
        models.sorted { a, b in
            let pa = modelPriority(a.id)
            let pb = modelPriority(b.id)
            if pa != pb { return pa < pb }
            return a.id < b.id
        }
    }

    static func fetchAvailableModels(apiKey: String) async throws -> [GeminiModelInfo] {
        let cleanKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else { throw GeminiAdvisorError.missingApiKey }
        let encodedKey = cleanKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? cleanKey
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models?key=\(encodedKey)") else {
            throw GeminiAdvisorError.invalidURL
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else {
            let msg = extractErrorMessage(from: data) ?? "فشل الاتصال (HTTP \(status))"
            throw GeminiAdvisorError.httpError(status, msg)
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = json["models"] as? [[String: Any]] else {
            throw GeminiAdvisorError.invalidResponse
        }
        let parsed: [GeminiModelInfo] = list.compactMap { item in
            guard let methods = item["supportedGenerationMethods"] as? [String],
                  methods.contains("generateContent"),
                  let rawName = item["name"] as? String else { return nil }
            let id = rawName.hasPrefix("models/") ? String(rawName.dropFirst(7)) : rawName
            let display = (item["displayName"] as? String) ?? id
            let desc = (item["description"] as? String) ?? ""
            return GeminiModelInfo(id: id, displayName: display, description: desc)
        }
        return sortModels(parsed)
    }

    private static func extractErrorMessage(from data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let err = obj["error"] as? [String: Any],
              let msg = err["message"] as? String else { return nil }
        return msg
    }

    // MARK: Live Context Snapshot

    static func buildLiveContext(from data: AppData, now: Date = Date()) -> String {
        let dayName = now.formatted(.dateTime.weekday(.wide))
        let dateStr = now.formatted(date: .abbreviated, time: .omitted)
        var lines: [String] = []

        lines.append("""
        أنت المستشار المالي الشخصي في تطبيق «أموري». أسلوبك سعودي مهذب ومباشر، مختصر بدون حشو، وتعتمد على الأرقام الحقيقية الموجودة أدناه فقط.
        قواعد صارمة:
        1. لا تخمّن أو تخترع أي رقم غير موجود في اللقطة الحية.
        2. عندما يخبرك المستخدم أنه صرف مبلغاً، أو أودع دخلاً، أو سدد ديناً أو فاتورة، أو أنهى بنود تحضير، أو يطلب تسوية رصيده على رقم البنك: نفّذ الأداة المناسبة فوراً، ثم اشرح له وضعه المحدث بالأرقام الجديدة بعد التنفيذ.
        3. اعطِ خطوات عملية واضحة (مثل تقسيمة بطاقة الصرف مقابل الحساب الفرعي).
        """)

        lines.append("=== اللقطة المالية الحية ===")
        lines.append("التاريخ: \(dateStr) (\(dayName)) | يوم الراتب: \(data.salaryDay) | باقي على الراتب: \(data.daysToSalary(from: now)) يوم")
        lines.append("الرصيد البنكي الفعلي: \(Money.fmt(data.balance)) | الكاش: \(Money.fmt(data.cashBalance)) | هدف الأمان: \(Money.fmt(data.buffer)) | وضع الإجازة: \(data.vacationMode ? "مفعّل" : "موقوف")")

        // Partial Weekly Prep
        if let template = data.prepTemplate {
            let paidIds = Set(data.currentWeekPrepPaidItemIds)
            let paidItems = template.items.filter { paidIds.contains($0.id) }
            let unpaidItems = template.items.filter { !paidIds.contains($0.id) }
            let paidText = paidItems.isEmpty ? "لا يوجد" : paidItems.map { "\($0.label) (\(Money.fmt($0.amount)))" }.joined(separator: "، ")
            let unpaidText = unpaidItems.isEmpty ? "لا يوجد" : unpaidItems.map { "\($0.label) (\(Money.fmt($0.amount)))" }.joined(separator: "، ")
            lines.append("تحضير هذا الأسبوع: المدفوع [\(paidText)] | المتبقي [\(unpaidText)] = \(Money.fmt(data.currentWeekPrepRemaining(from: now)))")
            lines.append("تحضيرات قادمة بعد هذا الأسبوع: \(data.futureSaturdaysAfterCurrentCycle(from: now)) تحضير | إجمالي محجوز التحضير: \(Money.fmt(data.prepReserved))")
        }

        // Bills & Sinking Funds
        let dueBills = data.billsDueBeforeSalary
        if dueBills.isEmpty {
            lines.append("فواتير قبل الراتب: لا توجد (\(Money.fmt(0)))")
        } else {
            let bText = dueBills.map { "\($0.name): \(Money.fmt($0.amount)) (يستحق بعد \($0.daysUntilDue) يوم)" }.joined(separator: " | ")
            lines.append("فواتير قبل الراتب (\(Money.fmt(data.billsReserved))): \(bText)")
        }
        let funds = data.bills.filter { $0.active && $0.isSinkingFund }
        if !funds.isEmpty {
            let fText = funds.map { "\($0.name): \(Money.fmt($0.savedSoFar)) / \(Money.fmt($0.targetAmount))" }.joined(separator: " | ")
            lines.append("مخصصات الادخار (\(Money.fmt(data.sinkingReserved))): \(fText)")
        }
        lines.append("أهداف محجوزة: \(Money.fmt(data.goalsReserved)) | محجوزات يدوية: \(Money.fmt(data.manualReservationsTotal)) | إجمالي المحجوز: \(Money.fmt(data.totalReserved))")

        // Available & Executive Split
        lines.append("المتاح للصرف بأمان: \(Money.fmt(data.safeAvailable)) | متبقي ميزانية الويكند: \(Money.fmt(data.weekendAllowanceRemaining)) (منتهية؟ \(data.weekendBudgetExhausted ? "نعم" : "لا")) | الفائض الحر للديون والأمان: \(Money.fmt(data.surplusCarried))")
        lines.append("التقسيمة التنفيذية المقترحة: بطاقة الصرف لهالويكند = \(Money.fmt(data.spendingCardAmount)) | اعزل في الحساب الفرعي = \(Money.fmt(data.subAccountAmount))")

        // Debts
        let allDebts = data.activeDebts + data.deferredDebts
        if allDebts.isEmpty {
            lines.append("الديون: صفر ديون نشطة أو مؤجلة.")
        } else {
            let dText = allDebts.map { d in
                let dueStr = d.dueDate.map { "، استحقاق \($0.formatted(date: .abbreviated, time: .omitted))" } ?? ""
                return "\(d.name): متبقي \(Money.fmt(d.remaining)) (أولوية \(d.effectivePriority)\(d.isDeferred ? "، مؤجل" : "")\(dueStr))"
            }.joined(separator: " | ")
            lines.append("الديون (\(Money.fmt(data.totalActiveDebtRemaining))): \(dText)")
        }

        // Last 15 Transactions
        let recent = Array(data.transactions.suffix(15).reversed())
        if !recent.isEmpty {
            lines.append("آخر \(recent.count) عملية:")
            for t in recent {
                let dStr = t.date.formatted(date: .abbreviated, time: .omitted)
                let sign = t.amount >= 0 ? "+" : ""
                lines.append("- \(dStr) | \(t.title) | \(t.category) | \(sign)\(Money.fmt(t.amount)) | \(t.source)")
            }
        }

        return lines.joined(separator: "\n")
    }

    // MARK: Function Declarations (9 Tools)

    static func toolDeclarations() -> [[String: Any]] {
        [
            [
                "name": "add_expense",
                "description": "تسجيل مصروف مالي جديد من الحساب البنكي أو الكاش.",
                "parameters": [
                    "type": "OBJECT",
                    "properties": [
                        "amount": ["type": "NUMBER", "description": "المبلغ بالريال (موجب)"],
                        "title": ["type": "STRING", "description": "وصف المصروف أو اسم التاجر"],
                        "category": ["type": "STRING", "description": "الفئة اختيارياً"],
                        "fromCash": ["type": "BOOLEAN", "description": "true إذا دُفع كاش"],
                        "deductWeekend": ["type": "BOOLEAN", "description": "true إذا يخصم من ميزانية الويكند"]
                    ],
                    "required": ["amount", "title"]
                ]
            ],
            [
                "name": "add_income",
                "description": "تسجيل إيداع أو دخل جديد في الحساب البنكي.",
                "parameters": [
                    "type": "OBJECT",
                    "properties": [
                        "amount": ["type": "NUMBER", "description": "مبلغ الإيداع بالريال"],
                        "title": ["type": "STRING", "description": "مصدر الإيداع أو وصفه"]
                    ],
                    "required": ["amount", "title"]
                ]
            ],
            [
                "name": "reconcile_balance",
                "description": "تسوية رصيد التطبيق ليطابق الرصيد الفعلي في تطبيق البنك.",
                "parameters": [
                    "type": "OBJECT",
                    "properties": [
                        "actualBankBalance": ["type": "NUMBER", "description": "الرصيد الفعلي الموجود في البنك الآن"]
                    ],
                    "required": ["actualBankBalance"]
                ]
            ],
            [
                "name": "mark_prep_items",
                "description": "تعليم بند أو أكثر من بنود تحضير الكلية لهذا الأسبوع كمدفوع (مثل بنزين، مغسلة، مقصف).",
                "parameters": [
                    "type": "OBJECT",
                    "properties": [
                        "itemLabels": [
                            "type": "ARRAY",
                            "items": ["type": "STRING"],
                            "description": "أسماء البنود التي تم دفعها أو إنهاؤها"
                        ],
                        "deductFromBalance": ["type": "BOOLEAN", "description": "true لخصم المبلغ من الرصيد البنكي، false للتعليم بدون خصم إذا تم صرفها قبل التسوية"]
                    ],
                    "required": ["itemLabels", "deductFromBalance"]
                ]
            ],
            [
                "name": "pay_debt",
                "description": "تسجيل دفعة سداد لدين موجود وأرشفته تلقائياً عند التصفير.",
                "parameters": [
                    "type": "OBJECT",
                    "properties": [
                        "debtName": ["type": "STRING", "description": "اسم الدين أو الجهة"],
                        "amount": ["type": "NUMBER", "description": "مبلغ السداد بالريال"]
                    ],
                    "required": ["debtName", "amount"]
                ]
            ],
            [
                "name": "add_debt",
                "description": "إضافة دين أو قسط أو مخالفة جديدة.",
                "parameters": [
                    "type": "OBJECT",
                    "properties": [
                        "name": ["type": "STRING", "description": "اسم الدين أو الجهة"],
                        "totalAmount": ["type": "NUMBER", "description": "المبلغ الإجمالي"],
                        "priority": ["type": "INTEGER", "description": "الأولوية (1 الأعلى)"],
                        "status": ["type": "STRING", "description": "active أو deferred"],
                        "note": ["type": "STRING", "description": "ملاحظة اختيارية"]
                    ],
                    "required": ["name", "totalAmount"]
                ]
            ],
            [
                "name": "pay_bill",
                "description": "سداد فاتورة دورية وترحيل موعدها القادم تلقائياً.",
                "parameters": [
                    "type": "OBJECT",
                    "properties": [
                        "billName": ["type": "STRING", "description": "اسم الفاتورة"],
                        "customAmount": ["type": "NUMBER", "description": "مبلغ جديد اختياري إذا تغيرت قيمة الفاتورة"]
                    ],
                    "required": ["billName"]
                ]
            ],
            [
                "name": "toggle_vacation_mode",
                "description": "تفعيل أو إيقاف وضع الإجازة (يوقف حجز التحضير وفواتير الإجازة).",
                "parameters": [
                    "type": "OBJECT",
                    "properties": [
                        "enabled": ["type": "BOOLEAN", "description": "true للتفعيل، false للإيقاف"]
                    ],
                    "required": ["enabled"]
                ]
            ],
            [
                "name": "adjust_weekend_budget",
                "description": "تعديل المبلغ المتبقي من ميزانية الويكند.",
                "parameters": [
                    "type": "OBJECT",
                    "properties": [
                        "newRemaining": ["type": "NUMBER", "description": "المبلغ المتبقي الجديد لميزانية الويكند"]
                    ],
                    "required": ["newRemaining"]
                ]
            ]
        ]
    }

    static func parseResponseData(_ data: Data) throws -> GeminiParsedTurn {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw GeminiAdvisorError.invalidResponse
        }
        if let err = obj["error"] as? [String: Any],
           let msg = err["message"] as? String {
            throw GeminiAdvisorError.httpError(0, msg)
        }
        guard let candidates = obj["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            throw GeminiAdvisorError.invalidResponse
        }
        var texts: [String] = []
        var calls: [GeminiFunctionCall] = []
        for part in parts {
            if let t = part["text"] as? String, !t.isEmpty {
                texts.append(t)
            }
            if let fc = part["functionCall"] as? [String: Any],
               let name = fc["name"] as? String {
                let args = (fc["args"] as? [String: Any]) ?? [:]
                calls.append(GeminiFunctionCall(name: name, args: args))
            }
        }
        return GeminiParsedTurn(
            text: texts.joined(separator: "\n"),
            functionCalls: calls,
            rawModelParts: parts)
    }

    static func generateTurn(apiKey: String,
                             modelId: String,
                             systemPrompt: String,
                             contents: [[String: Any]]) async throws -> GeminiParsedTurn {
        let cleanKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else { throw GeminiAdvisorError.missingApiKey }
        let cleanModel = modelId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanModel.isEmpty else { throw GeminiAdvisorError.missingModel }
        let encodedKey = cleanKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? cleanKey
        let encodedModel = cleanModel.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? cleanModel
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):generateContent?key=\(encodedKey)") else {
            throw GeminiAdvisorError.invalidURL
        }
        let body: [String: Any] = [
            "systemInstruction": ["parts": [["text": systemPrompt]]],
            "contents": contents,
            "tools": [["functionDeclarations": toolDeclarations()]]
        ]
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 45
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else {
            let msg = extractErrorMessage(from: data) ?? "خطأ من الخادم (HTTP \(status))"
            throw GeminiAdvisorError.httpError(status, msg)
        }
        return try parseResponseData(data)
    }

    // MARK: Tool Execution on Store

    private static func numArg(_ args: [String: Any], _ key: String) -> Double? {
        if let d = args[key] as? Double { return d }
        if let i = args[key] as? Int { return Double(i) }
        if let n = args[key] as? NSNumber { return n.doubleValue }
        if let s = args[key] as? String { return AmountParser.parse(s) }
        return nil
    }

    private static func boolArg(_ args: [String: Any], _ key: String) -> Bool? {
        if let b = args[key] as? Bool { return b }
        if let n = args[key] as? NSNumber { return n.boolValue }
        return nil
    }

    private static func flexMatch(_ a: String, _ b: String) -> Bool {
        let ca = a.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cb = b.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !ca.isEmpty, !cb.isEmpty else { return false }
        return ca == cb || ca.contains(cb) || cb.contains(ca)
    }

    @MainActor
    static func executeTool(name: String, args: [String: Any], store: Store) -> (result: [String: Any], action: ExecutedAction?) {
        switch name {
        case "add_expense":
            guard let amt = numArg(args, "amount"), amt > 0 else {
                return (["ok": false, "error": "مبلغ غير صالح"], nil)
            }
            let title = (args["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "مصروف"
            let rawCat = (args["category"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let cat = (rawCat?.isEmpty == false) ? rawCat! : CategoryClassifier.guess(from: title)
            let fromCash = boolArg(args, "fromCash") ?? false
            let deductWknd = boolArg(args, "deductWeekend") ?? true
            let id = store.addExpense(amount: amt, title: title.isEmpty ? cat : title,
                                      category: cat, fromCash: fromCash, deductWeekend: deductWknd)
            let summary = "خصم \(Money.fmt(amt)) · \(title) (\(cat))"
            return (["ok": true, "balance": store.data.balance, "safeAvailable": store.data.safeAvailable, "surplus": store.data.surplusCarried],
                    ExecutedAction(summary: summary, txnId: id))

        case "add_income":
            guard let amt = numArg(args, "amount"), amt > 0 else {
                return (["ok": false, "error": "مبلغ غير صالح"], nil)
            }
            let title = (args["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "إيداع"
            let id = store.record(amount: amt, title: title.isEmpty ? "إيداع" : title,
                                  category: "دخل", source: "حر") { d in
                d.balance += amt
            }
            let summary = "إيداع \(Money.fmt(amt)) · \(title)"
            return (["ok": true, "balance": store.data.balance, "safeAvailable": store.data.safeAvailable],
                    ExecutedAction(summary: summary, txnId: id))

        case "reconcile_balance":
            guard let actual = numArg(args, "actualBankBalance"), actual >= 0 else {
                return (["ok": false, "error": "رصيد غير صالح"], nil)
            }
            let diff = actual - store.data.balance
            let id = store.record(amount: diff, title: "تسوية رصيد (المستشار)",
                                  category: "تسوية", source: "تعديل") { d in
                d.balance = actual
            }
            let summary = "تسوية الرصيد إلى \(Money.fmt(actual))"
            return (["ok": true, "balance": store.data.balance, "safeAvailable": store.data.safeAvailable, "surplus": store.data.surplusCarried],
                    ExecutedAction(summary: summary, txnId: id))

        case "mark_prep_items":
            let labels = (args["itemLabels"] as? [String]) ?? []
            let deduct = boolArg(args, "deductFromBalance") ?? true
            let items = store.data.prepTemplate?.items ?? []
            let already = Set(store.data.currentWeekPrepPaidItemIds)
            var matchedIds: [String] = []
            var matchedLabels: [String] = []
            for label in labels {
                if let item = items.first(where: { !already.contains($0.id) && !matchedIds.contains($0.id) && flexMatch($0.label, label) }) {
                    matchedIds.append(item.id)
                    matchedLabels.append(item.label)
                }
            }
            guard !matchedIds.isEmpty else {
                return (["ok": false, "error": "ما لقيت بنود تحضير متبقية مطابقة للأسماء المذكورة"], nil)
            }
            let id = store.payPrepItems(itemIds: matchedIds, deductFromBalance: deduct)
            let summary = "تحضير هالأسبوع: \(matchedLabels.joined(separator: "، "))" + (deduct ? " (مخصوم)" : " (بدون خصم)")
            return (["ok": true, "prepReserved": store.data.prepReserved, "currentWeekPrepRemaining": store.data.currentWeekPrepRemaining, "balance": store.data.balance],
                    ExecutedAction(summary: summary, txnId: id))

        case "pay_debt":
            let debtName = (args["debtName"] as? String) ?? ""
            guard let amt = numArg(args, "amount"), amt > 0 else {
                return (["ok": false, "error": "مبلغ غير صالح"], nil)
            }
            let candidates = store.data.activeDebts + store.data.deferredDebts
            guard let debt = candidates.first(where: { flexMatch($0.name, debtName) }) else {
                return (["ok": false, "error": "ما لقيت ديناً بهذا الاسم: \(debtName)"], nil)
            }
            let pay = min(amt, debt.remaining)
            let id = store.record(amount: -pay, title: "سداد \(debt.name)",
                                  category: "ديون وأقساط", source: "دين") { d in
                d.balance -= pay
                if let i = d.debts.firstIndex(where: { $0.id == debt.id }) {
                    d.debts[i].payments.append(DebtPayment(amount: pay))
                    if d.debts[i].remaining <= 0.005 {
                        d.debts[i].completedAt = Date()
                        d.debts[i].status = "completed"
                    }
                }
            }
            let summary = "سداد \(Money.fmt(pay)) لدين \(debt.name)"
            return (["ok": true, "balance": store.data.balance, "totalDebtRemaining": store.data.totalActiveDebtRemaining],
                    ExecutedAction(summary: summary, txnId: id))

        case "add_debt":
            let dName = ((args["name"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !dName.isEmpty, let total = numArg(args, "totalAmount"), total > 0 else {
                return (["ok": false, "error": "بيانات الدين ناقصة"], nil)
            }
            let prio = args["priority"] as? Int
            let status = (args["status"] as? String) ?? "active"
            let note = (args["note"] as? String) ?? ""
            let id = store.record(amount: 0, title: "إضافة دين: \(dName)",
                                  category: "ديون وأقساط", source: "تعديل") { d in
                var debt = Debt(name: dName, total: total, note: note)
                debt.priority = prio
                debt.status = status
                d.debts.append(debt)
            }
            let summary = "إضافة دين \(dName) (\(Money.fmt(total)))"
            return (["ok": true, "totalDebtRemaining": store.data.totalActiveDebtRemaining],
                    ExecutedAction(summary: summary, txnId: id))

        case "pay_bill":
            let billName = (args["billName"] as? String) ?? ""
            guard let bill = store.data.bills.first(where: { $0.active && flexMatch($0.name, billName) }) else {
                return (["ok": false, "error": "ما لقيت فاتورة نشطة بهذا الاسم: \(billName)"], nil)
            }
            let custom = numArg(args, "customAmount")
            let id = store.payBill(id: bill.id, customAmount: custom)
            let usedAmt = (custom ?? 0) > 0 ? (custom ?? bill.amount) : bill.amount
            let summary = "سداد فاتورة \(bill.name) (\(Money.fmt(usedAmt)))"
            return (["ok": true, "balance": store.data.balance, "billsReserved": store.data.billsReserved],
                    ExecutedAction(summary: summary, txnId: id))

        case "toggle_vacation_mode":
            let enabled = boolArg(args, "enabled") ?? !store.data.vacationMode
            let id = store.record(amount: 0, title: enabled ? "تفعيل وضع الإجازة" : "إيقاف وضع الإجازة",
                                  category: "تعديل", source: "تعديل") { d in
                d.vacationMode = enabled
            }
            let summary = enabled ? "تفعيل وضع الإجازة" : "إيقاف وضع الإجازة"
            return (["ok": true, "vacationMode": store.data.vacationMode, "totalReserved": store.data.totalReserved, "safeAvailable": store.data.safeAvailable],
                    ExecutedAction(summary: summary, txnId: id))

        case "adjust_weekend_budget":
            guard let newRem = numArg(args, "newRemaining"), newRem >= 0 else {
                return (["ok": false, "error": "مبلغ غير صالح"], nil)
            }
            let id = store.record(amount: 0, title: "تعديل متبقي ميزانية الويكند",
                                  category: "تعديل", source: "تعديل") { d in
                d.weekendAllowanceRemaining = newRem
            }
            let summary = "تعديل ميزانية الويكند إلى \(Money.fmt(newRem))"
            return (["ok": true, "weekendAllowanceRemaining": store.data.weekendAllowanceRemaining, "safeAvailable": store.data.safeAvailable],
                    ExecutedAction(summary: summary, txnId: id))

        default:
            return (["ok": false, "error": "أداة غير معروفة: \(name)"], nil)
        }
    }
}

// MARK: - Advisor ViewModel

@MainActor
final class FinanceAdvisorVM: ObservableObject {
    @Published var messages: [AdvisorMessage] = AdvisorChatFile.load()
    @Published var isLoading = false
    @Published var statusText = "جاري التفكير..."
    @Published var availableModels: [GeminiModelInfo] = []
    @Published var errorMessage: String? = nil

    func reloadMessages() {
        messages = AdvisorChatFile.load()
    }

    func clearChat() {
        messages = []
        AdvisorChatFile.clear()
    }

    func undoAction(messageId: UUID, actionId: UUID, store: Store) {
        guard let mIdx = messages.firstIndex(where: { $0.id == messageId }),
              let aIdx = messages[mIdx].actions.firstIndex(where: { $0.id == actionId })
        else { return }
        let action = messages[mIdx].actions[aIdx]
        guard !action.undone, let txnId = action.txnId else { return }
        store.undo(txnId: txnId)
        messages[mIdx].actions[aIdx].undone = true
        AdvisorChatFile.save(messages)
    }

    func send(userText: String, store: Store) async {
        let trimmed = userText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isLoading else { return }
        let apiKey = Keychain.get("geminiApiKey").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.isEmpty else {
            errorMessage = GeminiAdvisorError.missingApiKey.localizedDescription
            return
        }

        errorMessage = nil
        let userMsg = AdvisorMessage(role: "user", text: trimmed)
        messages.append(userMsg)
        AdvisorChatFile.save(messages)

        isLoading = true
        statusText = "جاري التفكير..."
        defer { isLoading = false }

        do {
            var modelId = store.data.selectedGeminiModel.trimmingCharacters(in: .whitespacesAndNewlines)
            if modelId.isEmpty {
                statusText = "جاري اختيار أفضل موديل متاح..."
                let fetched = try await GeminiAdvisor.fetchAvailableModels(apiKey: apiKey)
                availableModels = fetched
                if let best = fetched.first?.id {
                    modelId = best
                    store.data.selectedGeminiModel = best
                }
            }
            guard !modelId.isEmpty else {
                throw GeminiAdvisorError.missingModel
            }

            var contents: [[String: Any]] = messages.suffix(12).map { msg in
                [
                    "role": msg.role == "user" ? "user" : "model",
                    "parts": [["text": msg.text]]
                ]
            }

            var collectedActions: [ExecutedAction] = []
            var finalReply = ""

            for _ in 0..<5 {
                let sysPrompt = GeminiAdvisor.buildLiveContext(from: store.data)
                let turn = try await GeminiAdvisor.generateTurn(
                    apiKey: apiKey,
                    modelId: modelId,
                    systemPrompt: sysPrompt,
                    contents: contents)

                if turn.functionCalls.isEmpty {
                    finalReply = turn.text
                    break
                }

                // Append model's functionCall turn
                contents.append([
                    "role": "model",
                    "parts": turn.rawModelParts
                ])

                statusText = "جاري تحديث بياناتك..."
                var responseParts: [[String: Any]] = []
                for call in turn.functionCalls {
                    let outcome = GeminiAdvisor.executeTool(name: call.name, args: call.args, store: store)
                    if let act = outcome.action {
                        collectedActions.append(act)
                    }
                    responseParts.append([
                        "functionResponse": [
                            "name": call.name,
                            "response": outcome.result
                        ]
                    ])
                }
                contents.append([
                    "role": "user",
                    "parts": responseParts
                ])
                statusText = "جاري صياغة الرد بالأرقام المحدثة..."
            }

            if finalReply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                finalReply = collectedActions.isEmpty
                    ? "تم، تقدر تسألني عن أي تفصيل."
                    : "تم التنفيذ وتحديث بياناتك."
            }
            let modelMsg = AdvisorMessage(role: "model", text: finalReply, actions: collectedActions)
            messages.append(modelMsg)
            AdvisorChatFile.save(messages)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
