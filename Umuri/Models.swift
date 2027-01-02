import Foundation

// MARK: - Core data model (single Codable JSON document)

struct AppData: Codable {
    var balance: Double = 0
    var cashBalance: Double = 0
    var buffer: Double = 0
    var salaryAmount: Double = 0
    var salaryDay: Int = 26
    var hideAmounts: Bool = false
    var botAddress: String = ""
    var transactions: [Txn] = []
    var reservations: [Reservation] = []
    var debts: [Debt] = []
    var tasks: [TaskItem] = []
    var presets: [Preset] = Preset.defaults
    var goals: [SavingsGoal] = []
    var wishlist: [WishItem] = []
    var subscriptions: [Subscription] = []
    var events: [CalEvent] = []
    var recurring: [Recurring] = []
    var muster: MusterSettings = MusterSettings()
    var setupDone: Bool = false
    // Finance engine (v1.1) — all optional in old saved data, decoded with defaults.
    var vacationMode: Bool = false
    var weekendAllowanceRemaining: Double = 0
    var defaultMonthlyWeekendBudget: Double = 0
    var currentWeekPrepCompleted: Bool = false
    var prepExcludedSunday: Date? = nil
    var bills: [RecurringBill] = []
    var prepTemplates: [PrepTemplate] = []
    var lastPaydayAt: Date? = nil
    var lastDeepLink: String? = nil
    var lastDeepLinkAt: Date? = nil
    // v1.3 — optional keys with defaults so older saved data still opens.
    var displayName: String = ""
    var spendLinkKeyEnabled: Bool = false
    var categoryBudgets: [CategoryBudget] = []
    var thursdaySummaryEnabled: Bool = true
    // v2.0 — optional keys with defaults so v1.x saved data opens cleanly.
    var car: CarProfile = CarProfile()
    var lastReEntryDismissedDate: Date? = nil
    var usdToSarRate: Double = 3.75
    // v2.1 — partial weekly prep + Gemini AI model selection.
    var currentWeekPrepPaidItemIds: [String] = []
    var currentWeekPrepCycleSaturday: Date? = nil
    var selectedGeminiModel: String = ""

    enum CodingKeys: String, CodingKey {
        case balance, cashBalance, buffer, salaryAmount, salaryDay, hideAmounts
        case botAddress, transactions, reservations, debts, tasks, presets
        case goals, wishlist, subscriptions, events, recurring, muster, setupDone
        case vacationMode, weekendAllowanceRemaining, defaultMonthlyWeekendBudget
        case currentWeekPrepCompleted, prepExcludedSunday, bills, prepTemplates
        case lastPaydayAt, lastDeepLink, lastDeepLinkAt
        case displayName, spendLinkKeyEnabled, categoryBudgets
        case thursdaySummaryEnabled
        case car, lastReEntryDismissedDate, usdToSarRate
        case currentWeekPrepPaidItemIds, currentWeekPrepCycleSaturday, selectedGeminiModel
    }
}

extension AppData {
    /// Tolerant decoder: data saved by older versions (missing new keys) still opens.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        balance = (try? c.decodeIfPresent(Double.self, forKey: .balance) ) ?? 0
        cashBalance = (try? c.decodeIfPresent(Double.self, forKey: .cashBalance) ) ?? 0
        buffer = (try? c.decodeIfPresent(Double.self, forKey: .buffer) ) ?? 0
        salaryAmount = (try? c.decodeIfPresent(Double.self, forKey: .salaryAmount) ) ?? 0
        salaryDay = (try? c.decodeIfPresent(Int.self, forKey: .salaryDay) ) ?? 26
        hideAmounts = (try? c.decodeIfPresent(Bool.self, forKey: .hideAmounts) ) ?? false
        botAddress = (try? c.decodeIfPresent(String.self, forKey: .botAddress) ) ?? ""
        transactions = lossyArray(c, .transactions)
        reservations = lossyArray(c, .reservations)
        debts = lossyArray(c, .debts)
        tasks = lossyArray(c, .tasks)
        presets = lossyArray(c, .presets)
        if presets.isEmpty { presets = Preset.defaults }
        goals = lossyArray(c, .goals)
        wishlist = lossyArray(c, .wishlist)
        subscriptions = lossyArray(c, .subscriptions)
        events = lossyArray(c, .events)
        recurring = lossyArray(c, .recurring)
        muster = (try? c.decodeIfPresent(MusterSettings.self, forKey: .muster) ) ?? MusterSettings()
        setupDone = (try? c.decodeIfPresent(Bool.self, forKey: .setupDone) ) ?? false
        vacationMode = (try? c.decodeIfPresent(Bool.self, forKey: .vacationMode) ) ?? false
        weekendAllowanceRemaining = (try? c.decodeIfPresent(Double.self, forKey: .weekendAllowanceRemaining) ) ?? 0
        defaultMonthlyWeekendBudget = (try? c.decodeIfPresent(Double.self, forKey: .defaultMonthlyWeekendBudget) ) ?? 0
        currentWeekPrepCompleted = (try? c.decodeIfPresent(Bool.self, forKey: .currentWeekPrepCompleted) ) ?? false
        prepExcludedSunday = (try? c.decodeIfPresent(Date.self, forKey: .prepExcludedSunday)) ?? nil
        bills = lossyArray(c, .bills)
        prepTemplates = lossyArray(c, .prepTemplates)
        lastPaydayAt = (try? c.decodeIfPresent(Date.self, forKey: .lastPaydayAt)) ?? nil
        lastDeepLink = (try? c.decodeIfPresent(String.self, forKey: .lastDeepLink)) ?? nil
        lastDeepLinkAt = (try? c.decodeIfPresent(Date.self, forKey: .lastDeepLinkAt)) ?? nil
        displayName = (try? c.decodeIfPresent(String.self, forKey: .displayName)) ?? ""
        spendLinkKeyEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .spendLinkKeyEnabled)) ?? false
        categoryBudgets = lossyArray(c, .categoryBudgets)
        thursdaySummaryEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .thursdaySummaryEnabled)) ?? true
        car = (try? c.decodeIfPresent(CarProfile.self, forKey: .car)) ?? CarProfile()
        lastReEntryDismissedDate = (try? c.decodeIfPresent(Date.self, forKey: .lastReEntryDismissedDate)) ?? nil
        usdToSarRate = (try? c.decodeIfPresent(Double.self, forKey: .usdToSarRate)) ?? 3.75
        currentWeekPrepPaidItemIds = (try? c.decodeIfPresent([String].self, forKey: .currentWeekPrepPaidItemIds)) ?? []
        currentWeekPrepCycleSaturday = (try? c.decodeIfPresent(Date.self, forKey: .currentWeekPrepCycleSaturday)) ?? nil
        selectedGeminiModel = (try? c.decodeIfPresent(String.self, forKey: .selectedGeminiModel)) ?? ""
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(balance, forKey: .balance)
        try c.encode(cashBalance, forKey: .cashBalance)
        try c.encode(buffer, forKey: .buffer)
        try c.encode(salaryAmount, forKey: .salaryAmount)
        try c.encode(salaryDay, forKey: .salaryDay)
        try c.encode(hideAmounts, forKey: .hideAmounts)
        try c.encode(botAddress, forKey: .botAddress)
        try c.encode(transactions, forKey: .transactions)
        try c.encode(reservations, forKey: .reservations)
        try c.encode(debts, forKey: .debts)
        try c.encode(tasks, forKey: .tasks)
        try c.encode(presets, forKey: .presets)
        try c.encode(goals, forKey: .goals)
        try c.encode(wishlist, forKey: .wishlist)
        try c.encode(subscriptions, forKey: .subscriptions)
        try c.encode(events, forKey: .events)
        try c.encode(recurring, forKey: .recurring)
        try c.encode(muster, forKey: .muster)
        try c.encode(setupDone, forKey: .setupDone)
        try c.encode(vacationMode, forKey: .vacationMode)
        try c.encode(weekendAllowanceRemaining, forKey: .weekendAllowanceRemaining)
        try c.encode(defaultMonthlyWeekendBudget, forKey: .defaultMonthlyWeekendBudget)
        try c.encode(currentWeekPrepCompleted, forKey: .currentWeekPrepCompleted)
        try c.encodeIfPresent(prepExcludedSunday, forKey: .prepExcludedSunday)
        try c.encode(bills, forKey: .bills)
        try c.encode(prepTemplates, forKey: .prepTemplates)
        try c.encodeIfPresent(lastPaydayAt, forKey: .lastPaydayAt)
        try c.encodeIfPresent(lastDeepLink, forKey: .lastDeepLink)
        try c.encodeIfPresent(lastDeepLinkAt, forKey: .lastDeepLinkAt)
        try c.encode(displayName, forKey: .displayName)
        try c.encode(spendLinkKeyEnabled, forKey: .spendLinkKeyEnabled)
        try c.encode(categoryBudgets, forKey: .categoryBudgets)
        try c.encode(thursdaySummaryEnabled, forKey: .thursdaySummaryEnabled)
        try c.encode(car, forKey: .car)
        try c.encodeIfPresent(lastReEntryDismissedDate, forKey: .lastReEntryDismissedDate)
        try c.encode(usdToSarRate, forKey: .usdToSarRate)
        try c.encode(currentWeekPrepPaidItemIds, forKey: .currentWeekPrepPaidItemIds)
        try c.encodeIfPresent(currentWeekPrepCycleSaturday, forKey: .currentWeekPrepCycleSaturday)
        try c.encode(selectedGeminiModel, forKey: .selectedGeminiModel)
    }
}

struct FinanceSnapshot: Codable {
    var balance: Double
    var cashBalance: Double
    var buffer: Double
    var reservations: [Reservation]
    var debts: [Debt]
    var goals: [SavingsGoal]
    // Optional so snapshots written by older versions still decode.
    var bills: [RecurringBill]? = nil
    var weekendAllowanceRemaining: Double? = nil
    var vacationMode: Bool? = nil
    var currentWeekPrepCompleted: Bool? = nil
    var prepExcludedSunday: Date? = nil
    var lastPaydayAt: Date? = nil
    var currentWeekPrepPaidItemIds: [String]? = nil
    var currentWeekPrepCycleSaturday: Date? = nil
}

extension AppData {
    func makeSnapshot() -> FinanceSnapshot {
        FinanceSnapshot(balance: balance, cashBalance: cashBalance, buffer: buffer,
                        reservations: reservations, debts: debts, goals: goals,
                        bills: bills,
                        weekendAllowanceRemaining: weekendAllowanceRemaining,
                        vacationMode: vacationMode,
                        currentWeekPrepCompleted: currentWeekPrepCompleted,
                        prepExcludedSunday: prepExcludedSunday,
                        lastPaydayAt: lastPaydayAt,
                        currentWeekPrepPaidItemIds: currentWeekPrepPaidItemIds,
                        currentWeekPrepCycleSaturday: currentWeekPrepCycleSaturday)
    }
}

struct Txn: Codable, Identifiable {
    var id: UUID = UUID()
    var date: Date = Date()
    var amount: Double          // signed: + income, - expense
    var title: String
    var category: String = "عام"
    var source: String = "حر"    // حر / محجوز / كاش / تعديل / راتب / دين
    var balanceAfter: Double = 0
    var fingerprint: String = ""
    var snapshot: String = ""    // base64 FinanceSnapshot taken BEFORE this txn
    var afterSnapshot: String = "" // base64 FinanceSnapshot taken AFTER this txn (v1.2+)
}

struct Reservation: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var title: String
    var amount: Double
    var spent: Bool = false
    var date: Date? = nil
    var category: String = "محجوزات"
}

struct DebtPayment: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var date: Date = Date()
    var amount: Double
}

struct Debt: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var total: Double
    var installment: Double = 0
    var dueDay: Int = 26
    var owedToMe: Bool = false
    var note: String = ""
    var createdAt: Date = Date()
    var completedAt: Date? = nil
    var payments: [DebtPayment] = []
    // Engine fields (optional for old saved data).
    var priority: Int? = nil
    var status: String? = nil          // active / deferred / completed
    var dueDate: Date? = nil
    var paidDeposit: Double? = nil
    var basePaid: Double? = nil        // paid before tracking started (seed import)

    var paymentsTotal: Double { payments.reduce(0) { $0 + $1.amount } }
    var paid: Double { (basePaid ?? 0) + paymentsTotal }
    var remaining: Double { max(total - paid, 0) }
    var progress: Double { total > 0 ? min(paid / total, 1) : 0 }
    var isCompleted: Bool {
        completedAt != nil || status == "completed" || remaining <= 0.005
    }
    var isDeferred: Bool { !isCompleted && status == "deferred" }
    var effectivePriority: Int { priority ?? 99 }
    var monthsLeft: Int {
        if remaining <= 0.005 { return 0 }
        if installment <= 0 { return 0 }
        return Int(ceil(remaining / installment))
    }
}

struct TaskItem: Codable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var done: Bool = false
    var date: Date = Date()
    var isNote: Bool = false
}

struct Preset: Codable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var amount: Double
    var category: String
    var icon: String

    static var defaults: [Preset] {
        [
            Preset(title: "حلاقة", amount: 12, category: "خدمات", icon: "scissors"),
            Preset(title: "مغسلة", amount: 30, category: "خدمات", icon: "washer"),
            Preset(title: "مقصف", amount: 15, category: "مقصف ومطاعم", icon: "cup.and.saucer"),
            Preset(title: "بنزين", amount: 120, category: "بنزين ومواصلات", icon: "fuelpump"),
            Preset(title: "قهوة وطلعة", amount: 20, category: "مقصف ومطاعم", icon: "takeoutbag.and.cup.and.straw")
        ]
    }
}

struct SavingsGoal: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var target: Double
    var saved: Double = 0
    /// True = money stays in the main bank account as an earmarked pocket;
    /// False = transferred to an external savings account.
    var isReservedInBank: Bool = true
    var progress: Double { target > 0 ? min(saved / target, 1) : 0 }
}

enum AppCategories {
    static let all: [String] = [
        "مقصف ومطاعم", "بنزين ومواصلات", "تسوق", "خدمات",
        "فواتير", "صحة", "ديون وأقساط", "تحضير الكلية",
        "محجوزات", "ادخار", "عام"
    ]
    static let quick: [String] = [
        "مقصف ومطاعم", "بنزين ومواصلات", "تسوق", "خدمات", "صحة", "عام"
    ]
    static let editable: [String] = all + ["دخل", "راتب", "تسوية"]

    static func icon(for category: String) -> String {
        switch category {
        case "مقصف ومطاعم": return "fork.knife"
        case "بنزين ومواصلات": return "fuelpump.fill"
        case "تسوق": return "bag.fill"
        case "خدمات": return "wrench.and.screwdriver.fill"
        case "فواتير": return "doc.text.fill"
        case "صحة": return "cross.case.fill"
        case "ديون وأقساط": return "creditcard.fill"
        case "تحضير الكلية": return "shield.lefthalf.filled"
        case "محجوزات": return "lock.fill"
        case "ادخار": return "target"
        case "دخل", "راتب": return "banknote.fill"
        case "تسوية": return "arrow.left.arrow.right"
        default: return "tag.fill"
        }
    }
}

struct CarProfile: Codable, Equatable {
    var enabled: Bool = false
    var name: String = "سيارتي"
    var currentOdometer: Int = 0
    var lastOilChangeKm: Int = 0
    var oilIntervalKm: Int = 5000
    var lastOilChangeDate: Date? = nil
    var insuranceExpiry: Date? = nil
    var inspectionExpiry: Date? = nil
    var registrationExpiry: Date? = nil

    var nextOilChangeKm: Int {
        lastOilChangeKm > 0 ? lastOilChangeKm + max(oilIntervalKm, 1000) : 0
    }
    var kmUntilOilChange: Int? {
        guard lastOilChangeKm > 0, currentOdometer > 0 else { return nil }
        return nextOilChangeKm - currentOdometer
    }
    var oilProgress: Double {
        guard lastOilChangeKm > 0, currentOdometer >= lastOilChangeKm else { return 0 }
        let driven = Double(currentOdometer - lastOilChangeKm)
        return min(max(driven / Double(max(oilIntervalKm, 1)), 0), 1)
    }
    static func daysUntil(_ date: Date?) -> Int? {
        guard let date else { return nil }
        let cal = Calendar.current
        return cal.dateComponents([.day],
                                  from: cal.startOfDay(for: Date()),
                                  to: cal.startOfDay(for: date)).day
    }
}

struct WishItem: Codable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var price: Double
    var note: String = ""
}

struct CategoryBudget: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var category: String
    var monthlyLimit: Double
}

struct Subscription: Codable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var amount: Double
    var renewalDay: Int = 1
}

struct CalEvent: Codable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var date: Date = Date()
}

struct Recurring: Codable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var amount: Double
    var day: Int = 26
}

// MARK: - Finance engine models (v1.1)

/// Recurring bill / sinking fund. cycleType: every_n_days | weekly | monthly_fixed_day
/// deductionMode: auto | prompt
struct RecurringBill: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var name: String
    var amount: Double
    var cycleType: String = "monthly_fixed_day"
    var cycleValue: Int = 1
    var nextDueDate: Date? = nil
    var dayOfMonth: Int? = nil
    var autoPromptBeforeDays: Int = 3
    var deductionMode: String = "prompt"
    var pauseInVacation: Bool = false
    var isSinkingFund: Bool = false
    var savedSoFar: Double = 0
    var targetAmount: Double = 0
    var active: Bool = true

    var effectiveNextDue: Date {
        if let nextDueDate { return Calendar.current.startOfDay(for: nextDueDate) }
        let day = min(max(dayOfMonth ?? 1, 1), 31)
        return DateHelpers.nextDate(dayOfMonth: day)
    }
    var daysUntilDue: Int {
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: Date()),
                                  to: effectiveNextDue).day ?? 0
    }
    var cycleTitle: String {
        switch cycleType {
        case "every_n_days": return "كل \(max(cycleValue, 1)) يوم"
        case "weekly": return "أسبوعي"
        default: return "شهري يوم \(dayOfMonth ?? 1)"
        }
    }
    /// Next due date after paying the current one.
    func rolledDueDate() -> Date {
        let cal = Calendar.current
        let due = effectiveNextDue
        switch cycleType {
        case "every_n_days":
            return cal.date(byAdding: .day, value: max(cycleValue, 1), to: due) ?? due
        case "weekly":
            return cal.date(byAdding: .day, value: 7, to: due) ?? due
        default:
            let day = min(max(dayOfMonth ?? cal.component(.day, from: due), 1), 31)
            let nextMonth = cal.date(byAdding: .month, value: 1, to: due) ?? due
            return DateHelpers.date(dayOfMonth: day, inMonthOf: nextMonth)
        }
    }
}

struct PrepTemplateItem: Codable, Identifiable {
    var id: String = UUID().uuidString
    var label: String
    var amount: Double
    var checked: Bool = true
}

struct PrepTemplate: Codable, Identifiable {
    var id: String = UUID().uuidString
    var name: String
    var prepDayOfWeek: Int = 0   // 0 = Sunday (seed convention)
    var pauseInVacation: Bool = true
    var items: [PrepTemplateItem] = []

    var total: Double { items.reduce(0) { $0 + $1.amount } }
    var checkedTotal: Double {
        items.filter { $0.checked }.reduce(0) { $0 + $1.amount }
    }
}

enum DateHelpers {
    static func date(dayOfMonth day: Int, inMonthOf ref: Date) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month], from: ref)
        let range = cal.range(of: .day, in: .month, for: ref)
        comps.day = min(max(day, 1), range?.count ?? 28)
        return cal.startOfDay(for: cal.date(from: comps) ?? ref)
    }
    static func nextDate(dayOfMonth day: Int, from now: Date = Date()) -> Date {
        let cal = Calendar.current
        let thisMonth = date(dayOfMonth: day, inMonthOf: now)
        if thisMonth >= cal.startOfDay(for: now) { return thisMonth }
        let next = cal.date(byAdding: .month, value: 1, to: now) ?? now
        return date(dayOfMonth: day, inMonthOf: next)
    }
    /// First Sunday on/after the given day (weekday 1 = Sunday).
    static func nextSunday(from now: Date = Date()) -> Date {
        let cal = Calendar.current
        var day = cal.startOfDay(for: now)
        while cal.component(.weekday, from: day) != 1 {
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day
        }
        return day
    }
    /// First Saturday on/after the given day (weekday 7 = Saturday).
    static func nextSaturdayDate(from now: Date = Date()) -> Date {
        let cal = Calendar.current
        var day = cal.startOfDay(for: now)
        while cal.component(.weekday, from: day) != 7 {
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day
        }
        return day
    }
    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    private static let isoFormatter = ISO8601DateFormatter()
    static func parseDay(_ s: String?) -> Date? {
        guard let s, !s.isEmpty else { return nil }
        if let d = dayFormatter.date(from: s) {
            return Calendar.current.startOfDay(for: d)
        }
        return isoFormatter.date(from: s)
    }
    static func dayString(_ d: Date?) -> String? {
        guard let d else { return nil }
        return dayFormatter.string(from: d)
    }
}

struct PrepTask: Codable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var minutes: Int
    var enabled: Bool = false
    var custom: Bool = false
}

struct CheckItem: Codable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var done: Bool = false
    var custom: Bool = false
}

struct MusterLog: Codable, Identifiable {
    var id: UUID = UUID()
    var date: Date = Date()
    var startMinutes: Int
    var endMinutes: Int? = nil
}

struct MusterSettings: Codable {
    var startMinutes: Int = 20 * 60       // 2000 default
    var endMinutes: Int = 20 * 60 + 30
    var travelMinutes: Int = 140
    var bufferMinutes: Int = 30
    var wakeManual: Bool = false
    var manualWakeMinutes: Int = 13 * 60
    var prepTasks: [PrepTask] = [
        PrepTask(title: "أساسي: قومة وغداء وصلاة", minutes: 60, enabled: true),
        PrepTask(title: "حلاقة", minutes: 45),
        PrepTask(title: "مغسلة وبنزين", minutes: 30),
        PrepTask(title: "ترويش وتجهيز شنطة", minutes: 45),
        PrepTask(title: "راحة قبل الخط", minutes: 30)
    ]
    var checklist: [CheckItem] = [
        CheckItem(title: "البطاقة العسكرية والبنك"),
        CheckItem(title: "الفرهول"),
        CheckItem(title: "ونقات الفرهول والتعليم")
    ]
    // v1.2 — decoded with defaults so older saved data still opens.
    var destinationQuery: String = ""
    var history: [MusterLog] = []
    var lastChecklistResetSaturday: Date? = nil
    // v2.0 — preferred maps app + live Saturday traffic adjustment.
    var preferredMapsApp: String = "apple"
    var extraTrafficMinutes: Int = 0

    var effectiveTravelMinutes: Int { max(travelMinutes + extraTrafficMinutes, 0) }

    enum CodingKeys: String, CodingKey {
        case startMinutes, endMinutes, travelMinutes, bufferMinutes
        case wakeManual, manualWakeMinutes, prepTasks, checklist
        case destinationQuery, history, lastChecklistResetSaturday
        case preferredMapsApp, extraTrafficMinutes
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let fallback = MusterSettings()
        startMinutes = ((try? c.decodeIfPresent(Int.self, forKey: .startMinutes)) ?? nil)
            ?? fallback.startMinutes
        endMinutes = ((try? c.decodeIfPresent(Int.self, forKey: .endMinutes)) ?? nil)
            ?? fallback.endMinutes
        travelMinutes = ((try? c.decodeIfPresent(Int.self, forKey: .travelMinutes)) ?? nil)
            ?? fallback.travelMinutes
        bufferMinutes = ((try? c.decodeIfPresent(Int.self, forKey: .bufferMinutes)) ?? nil)
            ?? fallback.bufferMinutes
        wakeManual = ((try? c.decodeIfPresent(Bool.self, forKey: .wakeManual)) ?? nil) ?? false
        manualWakeMinutes = ((try? c.decodeIfPresent(Int.self, forKey: .manualWakeMinutes)) ?? nil)
            ?? fallback.manualWakeMinutes
        prepTasks = ((try? c.decodeIfPresent([LossyElement<PrepTask>].self,
                                             forKey: .prepTasks)) ?? nil)?
            .compactMap { $0.value } ?? fallback.prepTasks
        checklist = ((try? c.decodeIfPresent([LossyElement<CheckItem>].self,
                                             forKey: .checklist)) ?? nil)?
            .compactMap { $0.value } ?? fallback.checklist
        destinationQuery = ((try? c.decodeIfPresent(String.self, forKey: .destinationQuery)) ?? nil)
            ?? fallback.destinationQuery
        history = ((try? c.decodeIfPresent([LossyElement<MusterLog>].self,
                                           forKey: .history)) ?? nil)?
            .compactMap { $0.value } ?? []
        lastChecklistResetSaturday =
            ((try? c.decodeIfPresent(Date.self,
                                     forKey: .lastChecklistResetSaturday)) ?? nil)
        preferredMapsApp = ((try? c.decodeIfPresent(String.self, forKey: .preferredMapsApp)) ?? nil)
            ?? fallback.preferredMapsApp
        extraTrafficMinutes = ((try? c.decodeIfPresent(Int.self, forKey: .extraTrafficMinutes)) ?? nil)
            ?? 0
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(startMinutes, forKey: .startMinutes)
        try c.encode(endMinutes, forKey: .endMinutes)
        try c.encode(travelMinutes, forKey: .travelMinutes)
        try c.encode(bufferMinutes, forKey: .bufferMinutes)
        try c.encode(wakeManual, forKey: .wakeManual)
        try c.encode(manualWakeMinutes, forKey: .manualWakeMinutes)
        try c.encode(prepTasks, forKey: .prepTasks)
        try c.encode(checklist, forKey: .checklist)
        try c.encode(destinationQuery, forKey: .destinationQuery)
        try c.encode(history, forKey: .history)
        try c.encodeIfPresent(lastChecklistResetSaturday,
                              forKey: .lastChecklistResetSaturday)
        try c.encode(preferredMapsApp, forKey: .preferredMapsApp)
        try c.encode(extraTrafficMinutes, forKey: .extraTrafficMinutes)
    }
}

// MARK: - Derived finance values

enum RiskLevel: Int, CaseIterable {
    case excellent = 1, caution, danger, emergency

    var title: String {
        switch self {
        case .excellent: return "بالسليم"
        case .caution: return "انتبه، خفف صرف"
        case .danger: return "منطقة خطر"
        case .emergency: return "طوارئ قصوى"
        }
    }
    var message: String {
        switch self {
        case .excellent: return "وضعك المالي ممتاز، خلك ماشي على الخطة."
        case .caution: return "سقفك اليومي نزل، خفف مطاعم وكافيهات اليومين الجاية."
        case .danger: return "بدأت تسحب من رصيد الأمان، أمسك يدك فوراً."
        case .emergency: return "الباقي بالحساب فلوس التزاماتك الأساسية فقط، وقّف الصرف."
        }
    }
}

extension AppData {
    // MARK: Virtual pockets engine

    var prepTemplate: PrepTemplate? { prepTemplates.first }
    var prepTemplateTotal: Double { prepTemplate?.total ?? 0 }

    /// Sundays from today up to and including the next salary day.
    func sundaysUntilSalary(from now: Date = Date()) -> Int {
        let cal = Calendar.current
        var day = cal.startOfDay(for: now)
        let end = cal.startOfDay(for: nextSalaryDate(from: now))
        var count = 0
        var guardSteps = 0
        while day <= end && guardSteps < 70 {
            if cal.component(.weekday, from: day) == 1 { count += 1 }
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day
            guardSteps += 1
        }
        return count
    }

    /// Saturdays from today up to and including the next salary day.
    /// Fixes the Saturday-salary edge case where a Saturday prep was missed.
    func saturdaysUntilSalary(from now: Date = Date()) -> Int {
        let cal = Calendar.current
        var day = cal.startOfDay(for: now)
        let end = cal.startOfDay(for: nextSalaryDate(from: now))
        var count = 0
        var guardSteps = 0
        while day <= end && guardSteps < 70 {
            if cal.component(.weekday, from: day) == 7 { count += 1 }
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day
            guardSteps += 1
        }
        return count
    }

    /// Saturdays strictly AFTER the current cycle Saturday up to and including salary day.
    func futureSaturdaysAfterCurrentCycle(from now: Date = Date()) -> Int {
        let cal = Calendar.current
        let cycleSat = DateHelpers.nextSaturdayDate(from: now)
        var day = cal.date(byAdding: .day, value: 1, to: cycleSat) ?? cycleSat
        let end = cal.startOfDay(for: nextSalaryDate(from: now))
        var count = 0
        var guardSteps = 0
        while day <= end && guardSteps < 70 {
            if cal.component(.weekday, from: day) == 7 { count += 1 }
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day
            guardSteps += 1
        }
        return count
    }

    /// Remaining unpaid amount for the current week's college prep cycle.
    func currentWeekPrepRemaining(from now: Date = Date()) -> Double {
        if vacationMode { return 0 }
        guard let template = prepTemplate, !template.items.isEmpty else { return 0 }
        let cal = Calendar.current
        let cycleSat = DateHelpers.nextSaturdayDate(from: now)
        let salaryEnd = cal.startOfDay(for: nextSalaryDate(from: now))
        if cycleSat > salaryEnd || currentWeekPrepCompleted { return 0 }
        // Backward-compat guard for legacy prepExcludedSunday without item-level tracking.
        if currentWeekPrepPaidItemIds.isEmpty,
           let excluded = prepExcludedSunday,
           let sundayAfterCycle = cal.date(byAdding: .day, value: 1, to: cycleSat),
           cal.isDate(excluded, inSameDayAs: sundayAfterCycle) {
            return 0
        }
        let paid = Set(currentWeekPrepPaidItemIds)
        return template.items
            .filter { !paid.contains($0.id) }
            .reduce(0) { $0 + $1.amount }
    }

    var currentWeekPrepRemaining: Double { currentWeekPrepRemaining(from: Date()) }

    func upcomingPrepCount(from now: Date = Date()) -> Int {
        let currentCount = currentWeekPrepRemaining(from: now) > 0.005 ? 1 : 0
        return currentCount + futureSaturdaysAfterCurrentCycle(from: now)
    }

    /// Remaining college preps before salary, excluding completed current week.
    var upcomingPrepCount: Int { upcomingPrepCount(from: Date()) }

    var prepDoneThisWeek: Bool {
        if currentWeekPrepCompleted { return true }
        if let template = prepTemplate {
            if template.items.isEmpty { return true }
            let paid = Set(currentWeekPrepPaidItemIds)
            if template.items.allSatisfy({ paid.contains($0.id) }) { return true }
        }
        if let excluded = prepExcludedSunday {
            let cal = Calendar.current
            let cycleSat = DateHelpers.nextSaturdayDate()
            if let sundayAfter = cal.date(byAdding: .day, value: 1, to: cycleSat),
               cal.isDate(excluded, inSameDayAs: sundayAfter) {
                return true
            }
        }
        return false
    }

    var prepReserved: Double {
        if vacationMode || prepTemplate == nil { return 0 }
        return currentWeekPrepRemaining
            + Double(futureSaturdaysAfterCurrentCycle()) * prepTemplateTotal
    }

    /// Active non-sinking bills due on/before salary day.
    var billsDueBeforeSalary: [RecurringBill] {
        let salary = Calendar.current.startOfDay(for: nextSalaryDate())
        return bills.filter { bill in
            bill.active && !bill.isSinkingFund
                && !(vacationMode && bill.pauseInVacation)
                && bill.effectiveNextDue <= salary
        }
    }
    /// Every occurrence of a bill from its next due date up to `end`
    /// (weekly / every-N-days bills can fall due several times before
    /// salary; each one must be reserved, not just the first).
    func billOccurrences(_ bill: RecurringBill, until end: Date) -> [Date] {
        let cal = Calendar.current
        let limit = cal.startOfDay(for: end)
        var dates: [Date] = []
        var current = bill
        var guardSteps = 0
        while current.effectiveNextDue <= limit && guardSteps < 60 {
            dates.append(current.effectiveNextDue)
            current.nextDueDate = current.rolledDueDate()
            guardSteps += 1
        }
        return dates
    }
    func billReservedAmount(_ bill: RecurringBill) -> Double {
        Double(billOccurrences(bill, until: nextSalaryDate()).count)
            * bill.amount
    }
    var billsReserved: Double {
        billsDueBeforeSalary.reduce(0) { $0 + billReservedAmount($1) }
    }
    var sinkingReserved: Double {
        bills.filter {
            $0.active && $0.isSinkingFund && !(vacationMode && $0.pauseInVacation)
        }.reduce(0) { $0 + $1.savedSoFar }
    }
    var goalsReserved: Double {
        goals.filter { $0.isReservedInBank }.reduce(0) { $0 + $1.saved }
    }
    var manualReservationsTotal: Double {
        reservations.filter { !$0.spent }.reduce(0) { $0 + $1.amount }
    }
    /// Total locked money. Manual reservations stay counted so old data is honoured.
    var totalReserved: Double {
        prepReserved + billsReserved + sinkingReserved + goalsReserved + manualReservationsTotal
    }
    /// Back-compat name used across the app; now the engine total.
    var reservationsTotal: Double { totalReserved }

    var netAfterReserved: Double { balance - totalReserved }
    var weekendConfigured: Bool {
        weekendAllowanceRemaining > 0 || defaultMonthlyWeekendBudget > 0
    }
    /// Safe to spend (weekend/daily allowance pocket).
    var safeAvailable: Double {
        if weekendConfigured {
            return min(max(weekendAllowanceRemaining, 0), max(netAfterReserved, 0))
        }
        return max(netAfterReserved - buffer, 0)
    }
    /// Surplus carried to debts / safety. Pockets sum back to the balance:
    /// reserved + safeAvailable + surplus == balance (when net is positive).
    var surplusCarried: Double { netAfterReserved - safeAvailable }
    var freeBalance: Double { netAfterReserved - buffer }

    // MARK: Debts engine

    var activeDebts: [Debt] {
        debts.filter { !$0.isCompleted && !$0.isDeferred && !$0.owedToMe }
            .sorted { $0.effectivePriority < $1.effectivePriority }
    }
    var deferredDebts: [Debt] {
        debts.filter { $0.isDeferred && !$0.owedToMe }
            .sorted { $0.effectivePriority < $1.effectivePriority }
    }
    var completedDebts: [Debt] {
        debts.filter { $0.isCompleted && !$0.owedToMe }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }
    var owedToMeDebts: [Debt] { debts.filter { $0.owedToMe && !$0.isCompleted } }
    var firstPriorityDebt: Debt? { activeDebts.first }
    var totalActiveDebtRemaining: Double {
        (activeDebts + deferredDebts).reduce(0) { $0 + $1.remaining }
    }
    var totalDebtPaid: Double {
        debts.filter { !$0.owedToMe }.reduce(0) { $0 + $1.paid }
    }
    var debtFreedomProgress: Double {
        let total = totalDebtPaid + totalActiveDebtRemaining
        return total > 0 ? min(totalDebtPaid / total, 1) : 0
    }
    /// Estimated debt-free date from actual payments in the last 90 days.
    /// Nil when there is no payment history to base it on.
    var estimatedDebtFreeDate: Date? {
        let remaining = totalActiveDebtRemaining
        if remaining <= 0.005 { return nil }
        let monthly = monthlyDebtPaymentPace
        if monthly <= 0 { return nil }
        let months = Int(ceil(remaining / monthly))
        return Calendar.current.date(byAdding: .month, value: months, to: Date())
    }

    func nextSalaryDate(from now: Date = Date()) -> Date {
        let cal = Calendar.current
        let day = min(max(salaryDay, 1), 31)
        let thisMonth = DateHelpers.date(dayOfMonth: day, inMonthOf: now)
        // Salary already approved for this cycle: count to the NEXT salary,
        // never "0 days left" for the rest of salary day.
        if let last = lastPaydayAt {
            let lastDay = cal.startOfDay(for: last)
            if lastDay >= cal.date(byAdding: .day, value: -3,
                                   to: thisMonth) ?? thisMonth,
               cal.startOfDay(for: now) <= thisMonth {
                let next = cal.date(byAdding: .month, value: 1, to: now) ?? now
                return DateHelpers.date(dayOfMonth: day, inMonthOf: next)
            }
        }
        if cal.startOfDay(for: now) <= thisMonth {
            return thisMonth
        }
        let next = cal.date(byAdding: .month, value: 1, to: now) ?? now
        return DateHelpers.date(dayOfMonth: day, inMonthOf: next)
    }

    func daysToSalary(from now: Date = Date()) -> Int {
        let cal = Calendar.current
        let days = cal.dateComponents([.day],
                                      from: cal.startOfDay(for: now),
                                      to: cal.startOfDay(for: nextSalaryDate(from: now))).day ?? 1
        return max(days, 0)
    }

    /// Thu(5)/Fri(6)/Sat(7) days from today up to the next salary day.
    var remainingWeekendDaysUntilSalary: Int {
        let cal = Calendar.current
        var day = cal.startOfDay(for: Date())
        let end = cal.startOfDay(for: nextSalaryDate())
        var count = 0
        var guardSteps = 0
        while day <= end && guardSteps < 70 {
            if cal.component(.weekday, from: day) >= 5 { count += 1 }
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day
            guardSteps += 1
        }
        return max(count, 1)
    }
    /// Safe-to-spend spread over the remaining weekend days.
    var weekendDailyCap: Double {
        safeAvailable / Double(remainingWeekendDaysUntilSalary)
    }
    /// Average monthly debt payments from the last 90 days (0 = no history).
    var monthlyDebtPaymentPace: Double {
        let since = Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date()
        let recent = debts.filter { !$0.owedToMe }
            .flatMap { $0.payments }
            .filter { $0.date >= since }
        guard let first = recent.map({ $0.date }).min() else { return 0 }
        let earliestDebt = debts.filter { !$0.owedToMe }.map { $0.createdAt }.min()
        let anchor = min(first, max(since, earliestDebt ?? first))
        // Divide by the history actually covered (1 to 3 months), so a
        // short history is not shown three times too slow, while a long
        // gap before one recent payment does not exaggerate the pace.
        let months = min(max(Date().timeIntervalSince(anchor) / (86400 * 30), 1), 3)
        return recent.reduce(0) { $0 + $1.amount } / months
    }

    /// How far below the safety buffer the last 14 days' spending pace
    /// would leave you by salary day. Nil when on track.
    var paceShortfall: Double? {
        let since = Calendar.current.date(byAdding: .day, value: -14, to: Date()) ?? Date()
        let spent = transactions
            .filter { $0.amount < 0 && $0.date >= since
                && ($0.source == "حر" || $0.source == "رابط")
                && $0.category != "ادخار"
                && $0.category != "ديون وأقساط"
                && $0.category != "تسوية" }
            .reduce(0) { $0 - $1.amount }
        let days = daysToSalary()
        guard setupDone, spent > 0, days > 0 else { return nil }
        let projected = netAfterReserved - spent / 14 * Double(days)
        return projected < buffer ? buffer - projected : nil
    }

    var isSalaryDay: Bool { daysToSalary() == 0 }
    var dailyCap: Double { freeBalance / Double(max(daysToSalary(), 1)) }

    func risk(free: Double, cap: Double, bal: Double) -> RiskLevel {
        if bal <= reservationsTotal { return .emergency }
        if free <= 0 { return .danger }
        if cap < 20 { return .danger }
        if cap < 40 { return .caution }
        return .excellent
    }
    var riskLevel: RiskLevel { risk(free: freeBalance, cap: dailyCap, bal: balance) }

    var monthExpenses: Double {
        let cal = Calendar.current
        return transactions
            .filter { $0.amount < 0 && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 - $1.amount }
    }
    /// Spent today (expenses only).
    var todayExpenses: Double {
        transactions
            .filter { $0.amount < 0
                && Calendar.current.isDateInToday($0.date) }
            .reduce(0) { $0 - $1.amount }
    }
    /// This month's spend in one category.
    func monthSpend(category: String) -> Double {
        let cal = Calendar.current
        return transactions
            .filter { $0.amount < 0 && $0.category == category
                && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 - $1.amount }
    }
    var weekendBudgetExhausted: Bool {
        defaultMonthlyWeekendBudget > 0
            && weekendAllowanceRemaining <= 0.005
            && netAfterReserved > buffer
    }

    var heroStatusSummary: String {
        if weekendBudgetExhausted {
            if riskLevel == .excellent {
                return "ميزانية الويكند خالصة · الفائض بالسليم"
            }
            return "ميزانية الويكند خالصة · \(riskLevel.title)"
        }
        return riskLevel.title
    }

    /// One headline number: what you can spend today, respecting the
    /// weekend allowance when configured without trapping at zero when surplus exists.
    func spendTodayHeadline(on now: Date = Date()) -> Double {
        if balance <= totalReserved || freeBalance <= 0 { return 0 }
        if weekendBudgetExhausted {
            return max(dailyCap, 0)
        }
        if weekendConfigured {
            let weekday = Calendar.current.component(.weekday, from: now)
            if weekday >= 5 {
                return min(max(weekendDailyCap, 0), max(freeBalance, 0))
            }
            return min(max(dailyCap, 0), max(weekendDailyCap, 0))
        }
        return max(dailyCap, 0)
    }

    var spendTodayHeadline: Double { spendTodayHeadline(on: Date()) }

    // MARK: Executive Split (Spending Card vs Sub-account)

    var remainingWeekendsCount: Int {
        max(Int(ceil(Double(remainingWeekendDaysUntilSalary) / 3.0)), 1)
    }

    var billsDueWithinFourDays: Double {
        bills.filter { bill in
            bill.active && !bill.isSinkingFund
                && !(vacationMode && bill.pauseInVacation)
                && bill.daysUntilDue <= 4
        }.reduce(0) { $0 + $1.amount }
    }

    var thisWeekendSpendingShare: Double {
        guard safeAvailable > 0 else { return 0 }
        return min(safeAvailable,
                   max(weekendAllowanceRemaining / Double(remainingWeekendsCount), 150))
    }

    var spendingCardAmount: Double {
        min(max(balance, 0),
            currentWeekPrepRemaining + billsDueWithinFourDays + thisWeekendSpendingShare)
    }

    var subAccountAmount: Double {
        max(balance - spendingCardAmount, 0)
    }

    var restOfMonthInSubAccount: Double {
        max(subAccountAmount - max(surplusCarried, 0), 0)
    }
    var monthIncome: Double {
        let cal = Calendar.current
        return transactions
            .filter { $0.amount > 0 && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
    }

    /// True for real spending (excludes debts, savings transfers, and balance reconciliations).
    func isActualSpending(_ txn: Txn) -> Bool {
        txn.amount < 0
            && txn.category != "ديون وأقساط"
            && txn.category != "تسوية"
            && txn.category != "ادخار"
            && txn.source != "دين"
            && txn.source != "تعديل"
            && txn.source != "ادخار"
    }

    var monthActualSpending: Double {
        let cal = Calendar.current
        return transactions
            .filter { isActualSpending($0)
                && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 - $1.amount }
    }

    var monthDebtAndSavingsOutflow: Double {
        let cal = Calendar.current
        return transactions
            .filter { $0.amount < 0 && !isActualSpending($0)
                && $0.category != "تسوية" && $0.source != "تعديل"
                && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 - $1.amount }
    }

    var monthFuelSpend: Double { monthSpend(category: "بنزين ومواصلات") }

    func recentAutoPaidBills(days: Int = 6) -> [Txn] {
        let since = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        return transactions
            .filter { $0.source == "فاتورة" && $0.date >= since }
            .sorted { $0.date > $1.date }
    }

    var showThursdayReEntry: Bool {
        let cal = Calendar.current
        guard setupDone, cal.component(.weekday, from: Date()) == 5 else { return false }
        if let dismissed = lastReEntryDismissedDate {
            return Date().timeIntervalSince(dismissed) > 3 * 86400
        }
        return true
    }

    struct MonthStats {
        var income: Double
        var actualSpending: Double
        var debtPaid: Double
        var savedAmount: Double
        var topCategories: [(String, Double)]
    }

    func monthStats(for referenceDate: Date = Date()) -> MonthStats {
        let cal = Calendar.current
        let monthTxns = transactions.filter {
            cal.isDate($0.date, equalTo: referenceDate, toGranularity: .month)
        }
        let income = monthTxns.filter { $0.amount > 0 && $0.source != "تعديل" }
            .reduce(0) { $0 + $1.amount }
        let actual = monthTxns.filter { isActualSpending($0) }
            .reduce(0) { $0 - $1.amount }
        let debtPaid = monthTxns
            .filter { $0.amount < 0 && ($0.category == "ديون وأقساط" || $0.source == "دين") }
            .reduce(0) { $0 - $1.amount }
        let saved = monthTxns
            .filter { $0.category == "ادخار" || $0.source == "ادخار" }
            .reduce(0) { $0 + abs($1.amount) }
        var dict: [String: Double] = [:]
        for t in monthTxns where isActualSpending(t) {
            dict[t.category, default: 0] += -t.amount
        }
        let top = dict.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
        return MonthStats(income: income, actualSpending: actual,
                          debtPaid: debtPaid, savedAmount: saved,
                          topCategories: top)
    }
    /// Projected balance on salary day at the recent spending pace.
    var forecastAtSalary: Double {
        let cal = Calendar.current
        let since = cal.date(byAdding: .day, value: -14, to: Date()) ?? Date()
        let spent = transactions.filter { $0.amount < 0 && $0.date >= since }
            .reduce(0) { $0 - $1.amount }
        let avg = spent / 14
        return balance - reservationsTotal - avg * Double(daysToSalary())
    }
}

// MARK: - Time helpers

enum TimeFmt {
    static func hm(_ minutes: Int) -> String {
        let m = ((minutes % 1440) + 1440) % 1440
        return String(format: "%02d%02d", m / 60, m % 60)
    }
    static func twelve(_ minutes: Int) -> String {
        let m = ((minutes % 1440) + 1440) % 1440
        var h = m / 60
        let suffix = h < 12 ? "صباحاً" : "مساءً"
        if h == 0 { h = 12 } else if h > 12 { h -= 12 }
        return "\(h):\(String(format: "%02d", m % 60)) \(suffix)"
    }
    static func duration(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) دقيقة" }
        if m == 0 { return h == 1 ? "ساعة" : "\(h) ساعات" }
        return "\(h) ساعة و\(m) دقيقة"
    }
    /// Next Saturday at the given minutes-from-midnight (rolls to next week if passed).
    static func nextSaturday(minutes: Int, from now: Date = Date()) -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: now)
        comps.hour = minutes / 60
        comps.minute = minutes % 60
        var date = cal.date(from: comps) ?? now
        // weekday: 1 = Sunday ... 7 = Saturday
        while cal.component(.weekday, from: date) != 7 || date <= now {
            date = cal.date(byAdding: .day, value: 1, to: date) ?? date
            if cal.component(.weekday, from: date) == 7 && date > now { break }
        }
        return date
    }
    static func countdown(to date: Date, from now: Date = Date()) -> String {
        let secs = Int(date.timeIntervalSince(now))
        if secs <= 0 { return "الآن" }
        let d = secs / 86400, h = (secs % 86400) / 3600, m = (secs % 3600) / 60
        if d > 0 { return "\(d) يوم و\(h) ساعة" }
        if h > 0 { return "\(h) ساعة و\(m) دقيقة" }
        return "\(m) دقيقة"
    }
}

/// Slider safety: SwiftUI crashes when a Slider's value lies outside
/// its range, so values are clamped to their bound and the upper bound
/// never sits below the current value.
enum SliderRange {
    static func clamp(_ value: Double, max maxValue: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), max(maxValue, 0))
    }
    static func upperBound(value: Double, max maxValue: Double) -> Double {
        max(maxValue.isFinite ? maxValue : 0, value.isFinite ? value : 0, 1)
    }
    /// A step wider than the whole range crashes SwiftUI's Slider, so
    /// the step never exceeds the range (and is never zero/negative).
    static func safeStep(rangeUpper: Double, preferred: Double) -> Double {
        let upper = rangeUpper.isFinite ? max(rangeUpper, 0) : 0
        guard upper > 0, preferred.isFinite, preferred > 0 else { return 1 }
        return min(preferred, upper)
    }
}

enum Money {
    private static let wholeFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 0
        f.minimumFractionDigits = 0
        return f
    }()
    private static let fractionFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 0
        return f
    }()
    static func fmt(_ v: Double, hide: Bool = false) -> String {
        if hide { return "••• ر.س" }
        guard v.isFinite else { return "0 ر.س" }
        let f = v.truncatingRemainder(dividingBy: 1) == 0
            ? wholeFormatter : fractionFormatter
        let s = f.string(from: NSNumber(value: v)) ?? "\(v)"
        return "\(s) ر.س"
    }
}

// MARK: - Seed / backup JSON (user-supplied structure; no values baked in)

struct SeedFile: Codable {
    var schemaVersion: Int? = nil
    var appSettings: SeedSettings? = nil
    var incomeRules: [SeedIncome]? = nil
    var recurringBills: [SeedBill]? = nil
    var templates: [SeedTemplate]? = nil
    var debts: [SeedDebt]? = nil
    var transactions: [SeedTxn]? = nil
}

struct SeedSettings: Codable {
    var currency: String? = nil
    var currentBalance: Double? = nil
    var lastUpdated: String? = nil
    var vacationMode: Bool? = nil
    var safeBufferTarget: Double? = nil
    var weekendAllowanceRemaining: Double? = nil
    var defaultMonthlyWeekendBudget: Double? = nil
    var currentWeekPrepCompleted: Bool? = nil
}

struct SeedIncome: Codable {
    var id: String? = nil
    var name: String? = nil
    var amount: Double? = nil
    var cycleType: String? = nil
    var dayOfMonth: Int? = nil
    var triggerPaydayWizard: Bool? = nil
}

struct SeedBill: Codable {
    var id: String? = nil
    var name: String? = nil
    var amount: Double? = nil
    var cycleType: String? = nil
    var cycleValue: Int? = nil
    var nextDueDate: String? = nil
    var dayOfMonth: Int? = nil
    var autoPromptBeforeDays: Int? = nil
    var deductionMode: String? = nil
    var pauseInVacation: Bool? = nil
    var isSinkingFund: Bool? = nil
    var savedSoFar: Double? = nil
    var targetAmount: Double? = nil
    var active: Bool? = nil
}

struct SeedTemplate: Codable {
    var id: String? = nil
    var name: String? = nil
    var prepDayOfWeek: Int? = nil
    var pauseInVacation: Bool? = nil
    var items: [SeedTemplateItem]? = nil
}

struct SeedTemplateItem: Codable {
    var id: String? = nil
    var label: String? = nil
    var amount: Double? = nil
    var checked: Bool? = nil
}

struct SeedDebt: Codable {
    var id: String? = nil
    var name: String? = nil
    var totalAmount: Double? = nil
    var remainingAmount: Double? = nil
    var priority: Int? = nil
    var status: String? = nil
    var dueDate: String? = nil
    var note: String? = nil
    var paidDeposit: Double? = nil
}

struct SeedTxn: Codable {
    var id: String? = nil
    var date: String? = nil
    var amount: Double? = nil
    var title: String? = nil
    var note: String? = nil
    var category: String? = nil
}

extension AppData {
    /// Apply a user-imported seed once; afterwards everything is dynamic data.
    mutating func applySeed(_ seed: SeedFile) {
        if let s = seed.appSettings {
            if let v = s.currentBalance { balance = v }
            if let v = s.vacationMode { vacationMode = v }
            if let v = s.safeBufferTarget { buffer = v }
            if let v = s.weekendAllowanceRemaining { weekendAllowanceRemaining = v }
            if let v = s.defaultMonthlyWeekendBudget { defaultMonthlyWeekendBudget = v }
            if let v = s.currentWeekPrepCompleted {
                currentWeekPrepCompleted = v
                prepExcludedSunday = v ? DateHelpers.nextSunday() : nil
            }
        }
        if let income = seed.incomeRules?.first {
            if let v = income.amount { salaryAmount = v }
            if let v = income.dayOfMonth { salaryDay = min(max(v, 1), 31) }
        }
        if let seedBills = seed.recurringBills {
            bills = seedBills.map { b in
                RecurringBill(
                    id: b.id ?? UUID().uuidString,
                    name: b.name ?? "فاتورة",
                    amount: b.amount ?? 0,
                    cycleType: b.cycleType ?? "monthly_fixed_day",
                    cycleValue: b.cycleValue ?? 1,
                    nextDueDate: DateHelpers.parseDay(b.nextDueDate),
                    dayOfMonth: b.dayOfMonth,
                    autoPromptBeforeDays: b.autoPromptBeforeDays ?? 3,
                    deductionMode: b.deductionMode ?? "prompt",
                    pauseInVacation: b.pauseInVacation ?? false,
                    isSinkingFund: b.isSinkingFund ?? false,
                    savedSoFar: b.savedSoFar ?? 0,
                    targetAmount: b.targetAmount ?? 0,
                    active: b.active ?? true)
            }
        }
        if let seedTemplates = seed.templates {
            prepTemplates = seedTemplates.map { t in
                PrepTemplate(
                    id: t.id ?? UUID().uuidString,
                    name: t.name ?? "تحضير الأسبوع",
                    prepDayOfWeek: t.prepDayOfWeek ?? 0,
                    pauseInVacation: t.pauseInVacation ?? true,
                    items: (t.items ?? []).map { item in
                        PrepTemplateItem(id: item.id ?? UUID().uuidString,
                                         label: item.label ?? "بند",
                                         amount: item.amount ?? 0,
                                         checked: item.checked ?? true)
                    })
            }
        }
        if let seedDebts = seed.debts {
            debts = seedDebts.map { d in
                let total = d.totalAmount ?? 0
                let remaining = d.remainingAmount ?? total
                var debt = Debt(name: d.name ?? "دين", total: total,
                                note: d.note ?? "")
                debt.priority = d.priority
                debt.status = d.status ?? "active"
                debt.dueDate = DateHelpers.parseDay(d.dueDate)
                debt.paidDeposit = d.paidDeposit
                debt.basePaid = max(total - remaining, 0)
                if remaining <= 0.005 {
                    debt.status = "completed"
                    debt.completedAt = Date()
                }
                return debt
            }
        }
        if let seedTxns = seed.transactions, !seedTxns.isEmpty {
            transactions = seedTxns.compactMap { t in
                guard let amount = t.amount else { return nil }
                return Txn(date: DateHelpers.parseDay(t.date) ?? Date(),
                           amount: amount,
                           title: t.title ?? t.note ?? "عملية",
                           category: t.category ?? "عام",
                           balanceAfter: balance)
            }
        }
        setupDone = true
    }
}


// MARK: - Tolerant decoding for inner structs (v1.2 phase 1)
//
// Synthesized Codable throws when a non-optional key is missing, so one new
// field would make an old saved file unreadable. These decoders read every
// field with decodeIfPresent + a default, keeping the exact same JSON keys.
// A field with a wrong type falls back to its default instead of failing
// the whole file. Memberwise initializers are preserved (extension inits).

struct AnyCodingKey: CodingKey {
    var stringValue: String
    var intValue: Int? = nil
    init(_ string: String) { stringValue = string }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { return nil }
}

extension KeyedDecodingContainer where Key == AnyCodingKey {
    func value<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
        (try? decodeIfPresent(type, forKey: AnyCodingKey(key))) ?? nil
    }
    /// Array where one malformed element is skipped, not fatal.
    func lossy<T: Decodable>(_ type: T.Type, _ key: String) -> [T] {
        guard let wrapped = value([LossyElement<T>].self, key) else { return [] }
        return wrapped.compactMap { $0.value }
    }
}

struct LossyElement<T: Decodable>: Decodable {
    var value: T?
    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}

private func lossyArray<T: Decodable>(
    _ c: KeyedDecodingContainer<AppData.CodingKeys>,
    _ key: AppData.CodingKeys
) -> [T] {
    guard let wrapped = (try? c.decodeIfPresent([LossyElement<T>].self,
                                                forKey: key)) ?? nil
    else { return [] }
    return wrapped.compactMap { $0.value }
}

extension Txn {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        date = c.value(Date.self, "date") ?? Date()
        amount = c.value(Double.self, "amount") ?? 0
        title = c.value(String.self, "title") ?? "عملية"
        category = c.value(String.self, "category") ?? "عام"
        source = c.value(String.self, "source") ?? "حر"
        balanceAfter = c.value(Double.self, "balanceAfter") ?? 0
        fingerprint = c.value(String.self, "fingerprint") ?? ""
        snapshot = c.value(String.self, "snapshot") ?? ""
        afterSnapshot = c.value(String.self, "afterSnapshot") ?? ""
    }
}

extension Reservation {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        title = c.value(String.self, "title") ?? "محجوز"
        amount = c.value(Double.self, "amount") ?? 0
        spent = c.value(Bool.self, "spent") ?? false
        date = c.value(Date.self, "date")
        category = c.value(String.self, "category") ?? "محجوزات"
    }
}

extension DebtPayment {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        date = c.value(Date.self, "date") ?? Date()
        amount = c.value(Double.self, "amount") ?? 0
    }
}

extension Debt {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        name = c.value(String.self, "name") ?? "دين"
        total = c.value(Double.self, "total") ?? 0
        installment = c.value(Double.self, "installment") ?? 0
        dueDay = c.value(Int.self, "dueDay") ?? 26
        owedToMe = c.value(Bool.self, "owedToMe") ?? false
        note = c.value(String.self, "note") ?? ""
        createdAt = c.value(Date.self, "createdAt") ?? Date()
        completedAt = c.value(Date.self, "completedAt")
        payments = c.lossy(DebtPayment.self, "payments")
        priority = c.value(Int.self, "priority")
        status = c.value(String.self, "status")
        dueDate = c.value(Date.self, "dueDate")
        paidDeposit = c.value(Double.self, "paidDeposit")
        basePaid = c.value(Double.self, "basePaid")
    }
}

extension TaskItem {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        title = c.value(String.self, "title") ?? ""
        done = c.value(Bool.self, "done") ?? false
        date = c.value(Date.self, "date") ?? Date()
        isNote = c.value(Bool.self, "isNote") ?? false
    }
}

extension Preset {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        title = c.value(String.self, "title") ?? "خصم سريع"
        amount = c.value(Double.self, "amount") ?? 0
        category = c.value(String.self, "category") ?? "عام"
        icon = c.value(String.self, "icon") ?? "bolt.fill"
    }
}

extension SavingsGoal {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        name = c.value(String.self, "name") ?? "هدف"
        target = c.value(Double.self, "target") ?? 0
        saved = c.value(Double.self, "saved") ?? 0
        // Legacy goals already deducted from balance, so default to false when absent.
        isReservedInBank = c.value(Bool.self, "isReservedInBank") ?? false
    }
}

extension CarProfile {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        enabled = c.value(Bool.self, "enabled") ?? false
        name = c.value(String.self, "name") ?? "سيارتي"
        currentOdometer = c.value(Int.self, "currentOdometer") ?? 0
        lastOilChangeKm = c.value(Int.self, "lastOilChangeKm") ?? 0
        oilIntervalKm = c.value(Int.self, "oilIntervalKm") ?? 5000
        lastOilChangeDate = c.value(Date.self, "lastOilChangeDate")
        insuranceExpiry = c.value(Date.self, "insuranceExpiry")
        inspectionExpiry = c.value(Date.self, "inspectionExpiry")
        registrationExpiry = c.value(Date.self, "registrationExpiry")
    }
}

extension WishItem {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        name = c.value(String.self, "name") ?? "مشترى"
        price = c.value(Double.self, "price") ?? 0
        note = c.value(String.self, "note") ?? ""
    }
}

extension Subscription {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        name = c.value(String.self, "name") ?? "اشتراك"
        amount = c.value(Double.self, "amount") ?? 0
        renewalDay = c.value(Int.self, "renewalDay") ?? 1
    }
}

extension CalEvent {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        title = c.value(String.self, "title") ?? "موعد"
        date = c.value(Date.self, "date") ?? Date()
    }
}

extension Recurring {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        title = c.value(String.self, "title") ?? "التزام"
        amount = c.value(Double.self, "amount") ?? 0
        day = c.value(Int.self, "day") ?? 26
    }
}

extension RecurringBill {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(String.self, "id") ?? UUID().uuidString
        name = c.value(String.self, "name") ?? "فاتورة"
        amount = c.value(Double.self, "amount") ?? 0
        cycleType = c.value(String.self, "cycleType") ?? "monthly_fixed_day"
        cycleValue = c.value(Int.self, "cycleValue") ?? 1
        nextDueDate = c.value(Date.self, "nextDueDate")
        dayOfMonth = c.value(Int.self, "dayOfMonth")
        autoPromptBeforeDays = c.value(Int.self, "autoPromptBeforeDays") ?? 3
        deductionMode = c.value(String.self, "deductionMode") ?? "prompt"
        pauseInVacation = c.value(Bool.self, "pauseInVacation") ?? false
        isSinkingFund = c.value(Bool.self, "isSinkingFund") ?? false
        savedSoFar = c.value(Double.self, "savedSoFar") ?? 0
        targetAmount = c.value(Double.self, "targetAmount") ?? 0
        active = c.value(Bool.self, "active") ?? true
    }
}

extension PrepTemplateItem {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(String.self, "id") ?? UUID().uuidString
        label = c.value(String.self, "label") ?? "بند"
        amount = c.value(Double.self, "amount") ?? 0
        checked = c.value(Bool.self, "checked") ?? true
    }
}

extension PrepTemplate {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(String.self, "id") ?? UUID().uuidString
        name = c.value(String.self, "name") ?? "تحضير الأسبوع"
        prepDayOfWeek = c.value(Int.self, "prepDayOfWeek") ?? 0
        pauseInVacation = c.value(Bool.self, "pauseInVacation") ?? true
        items = c.lossy(PrepTemplateItem.self, "items")
    }
}

extension PrepTask {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        title = c.value(String.self, "title") ?? "مهمة"
        minutes = c.value(Int.self, "minutes") ?? 0
        enabled = c.value(Bool.self, "enabled") ?? false
        custom = c.value(Bool.self, "custom") ?? false
    }
}

extension CheckItem {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        title = c.value(String.self, "title") ?? "بند"
        done = c.value(Bool.self, "done") ?? false
        custom = c.value(Bool.self, "custom") ?? false
    }
}

extension MusterLog {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        date = c.value(Date.self, "date") ?? Date()
        startMinutes = c.value(Int.self, "startMinutes") ?? 20 * 60
        endMinutes = c.value(Int.self, "endMinutes")
    }
}

extension FinanceSnapshot {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        balance = c.value(Double.self, "balance") ?? 0
        cashBalance = c.value(Double.self, "cashBalance") ?? 0
        buffer = c.value(Double.self, "buffer") ?? 0
        reservations = c.lossy(Reservation.self, "reservations")
        debts = c.lossy(Debt.self, "debts")
        goals = c.lossy(SavingsGoal.self, "goals")
        bills = c.value([LossyElement<RecurringBill>].self, "bills")?
            .compactMap { $0.value }
        weekendAllowanceRemaining = c.value(Double.self,
                                            "weekendAllowanceRemaining")
        vacationMode = c.value(Bool.self, "vacationMode")
        currentWeekPrepCompleted = c.value(Bool.self, "currentWeekPrepCompleted")
        prepExcludedSunday = c.value(Date.self, "prepExcludedSunday")
        lastPaydayAt = c.value(Date.self, "lastPaydayAt")
        currentWeekPrepPaidItemIds = c.value([String].self, "currentWeekPrepPaidItemIds")
        currentWeekPrepCycleSaturday = c.value(Date.self, "currentWeekPrepCycleSaturday")
    }
}

extension CategoryBudget {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: AnyCodingKey.self)
        id = c.value(UUID.self, "id") ?? UUID()
        category = c.value(String.self, "category") ?? "عام"
        monthlyLimit = c.value(Double.self, "monthlyLimit") ?? 0
    }
}
