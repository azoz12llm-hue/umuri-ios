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
}

struct FinanceSnapshot: Codable {
    var balance: Double
    var cashBalance: Double
    var buffer: Double
    var reservations: [Reservation]
    var debts: [Debt]
    var goals: [SavingsGoal]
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
}

struct Reservation: Codable, Identifiable {
    var id: UUID = UUID()
    var title: String
    var amount: Double
    var spent: Bool = false
    var date: Date? = nil
    var category: String = "محجوزات"
}

struct DebtPayment: Codable, Identifiable {
    var id: UUID = UUID()
    var date: Date = Date()
    var amount: Double
}

struct Debt: Codable, Identifiable {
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

    var paid: Double { payments.reduce(0) { $0 + $1.amount } }
    var remaining: Double { max(total - paid, 0) }
    var progress: Double { total > 0 ? min(paid / total, 1) : 0 }
    var isCompleted: Bool { completedAt != nil || remaining <= 0.005 }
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

struct SavingsGoal: Codable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var target: Double
    var saved: Double = 0
    var progress: Double { target > 0 ? min(saved / target, 1) : 0 }
}

struct WishItem: Codable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var price: Double
    var note: String = ""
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
        case .danger: return "بدأت تسحب من درع الطوارئ، أمسك يدك فوراً."
        case .emergency: return "الباقي بالحساب فلوس التزاماتك الأساسية فقط، وقّف الصرف."
        }
    }
}

extension AppData {
    var reservationsTotal: Double {
        reservations.filter { !$0.spent }.reduce(0) { $0 + $1.amount }
    }
    var freeBalance: Double { balance - reservationsTotal - buffer }

    func nextSalaryDate(from now: Date = Date()) -> Date {
        let cal = Calendar.current
        let day = min(max(salaryDay, 1), 28)
        var comps = cal.dateComponents([.year, .month], from: now)
        comps.day = day
        let thisMonth = cal.date(from: comps) ?? now
        if cal.startOfDay(for: now) < cal.startOfDay(for: thisMonth) {
            return thisMonth
        }
        return cal.date(byAdding: .month, value: 1, to: thisMonth) ?? thisMonth
    }

    func daysToSalary(from now: Date = Date()) -> Int {
        let cal = Calendar.current
        let days = cal.dateComponents([.day],
                                      from: cal.startOfDay(for: now),
                                      to: cal.startOfDay(for: nextSalaryDate(from: now))).day ?? 1
        return max(days, 1)
    }

    var dailyCap: Double { freeBalance / Double(daysToSalary()) }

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
    var monthIncome: Double {
        let cal = Calendar.current
        return transactions
            .filter { $0.amount > 0 && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .reduce(0) { $0 + $1.amount }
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

enum Money {
    static func fmt(_ v: Double, hide: Bool = false) -> String {
        if hide { return "••• ر.س" }
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = v.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 2
        f.minimumFractionDigits = 0
        let s = f.string(from: NSNumber(value: v)) ?? "\(v)"
        return "\(s) ر.س"
    }
}
