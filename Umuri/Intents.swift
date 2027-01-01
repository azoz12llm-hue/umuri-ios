import AppIntents
import Foundation

struct DailyCapIntent: AppIntent {
    static var title: LocalizedStringResource = "كم سقفي اليوم"
    static var description = IntentDescription("يعرض سقفك اليومي والرصيد الحر لين الراتب")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let data = DataFile.load()
        let headline = data.spendTodayHeadline
        let cap = Money.fmt(headline)
        let safe = Money.fmt(data.safeAvailable)
        let reserved = Money.fmt(data.totalReserved)
        let days = data.daysToSalary()
        if headline <= 0 {
            return .result(dialog: "وصلت لرصيد الأمان، تقدر تصرف اليوم 0 ر.س. المحجوز تلقائياً \(reserved)، وباقي على الراتب \(days) يوم.")
        }
        return .result(dialog: "تقدر تصرف اليوم \(cap)، المتاح للصرف بأمان \(safe)، والمحجوز تلقائياً \(reserved)، وباقي على الراتب \(days) يوم.")
    }
}

struct DepartureIntent: AppIntent {
    static var title: LocalizedStringResource = "متى أنطلق"
    static var description = IntentDescription("يعرض وقت انطلاقك للتحضير الجاي")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let data = DataFile.load()
        let s = data.muster
        let travel = s.effectiveTravelMinutes
        let departureMinutes = s.startMinutes - travel - s.bufferMinutes
        let musterDate = TimeFmt.nextSaturday(minutes: s.startMinutes)
        let departure = musterDate.addingTimeInterval(
            -Double(travel + s.bufferMinutes) * 60)
        let left = TimeFmt.countdown(to: departure)
        return .result(dialog: "انطلاقك السبت \(TimeFmt.twelve(departureMinutes))، باقي عليه \(left).")
    }
}

struct AddExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "سجل مصروف"
    static var description = IntentDescription("يسجل مصروفاً سريعاً من رصيدك")

    @Parameter(title: "المبلغ")
    var amount: Double

    @Parameter(title: "الوصف", default: "مصروف سريع")
    var note: String

    init() {}
    init(amount: Double, note: String) {
        self.amount = amount
        self.note = note
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard amount.isFinite, amount > 0 else {
            return .result(dialog: "اكتب مبلغاً أكبر من صفر لتسجيل المصروف.")
        }
        guard let saved = IntentLedger.record(
            signed: -amount, title: note,
            category: CategoryClassifier.guess(from: note)) else {
            return .result(dialog: "\(IntentLedger.corruptedMessage)")
        }
        return .result(dialog: "سجلت مصروف \(Money.fmt(amount))، المتاح للصرف بأمان الحين \(Money.fmt(saved.safeAvailable)).")
    }
}

/// For a Shortcuts automation that passes the bank SMS text.
struct RecordBankMessageIntent: AppIntent {
    static var title: LocalizedStringResource = "سجل رسالة البنك"
    static var description = IntentDescription("يقرأ رسالة البنك ويسجل العملية")

    @Parameter(title: "نص الرسالة")
    var message: String

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let parsed = SMSParser.parse(message) else {
            return .result(dialog: "ما لقيت مبلغ في الرسالة، ما سجلت شي.")
        }
        let outcome = IntentLedger.recordIfNew(
            signed: parsed.isIncome ? parsed.amount : -parsed.amount,
            title: parsed.merchant,
            category: parsed.isIncome ? "دخل"
                : CategoryClassifier.guess(from: parsed.merchant),
            fingerprint: parsed.fingerprint)
        switch outcome {
        case .duplicate:
            return .result(dialog: "هذي الرسالة مسجلة من قبل.")
        case .corrupted:
            return .result(dialog: "\(IntentLedger.corruptedMessage)")
        case .recorded:
            return .result(dialog: "سجلت \(parsed.isIncome ? "إيداع" : "خصم") \(Money.fmt(parsed.amount)).")
        }
    }
}

/// Shared write path for intents (the app may not be running).
enum IntentLedger {
    static let corruptedMessage = "ملف بيانات أموري تالف والحفظ موقوف لحمايته. افتح التطبيق واسترجع نسخة احتياطية أولاً."

    enum RecordOutcome {
        case recorded(AppData)
        case duplicate
        case corrupted
    }

    static func recordIfNew(signed amount: Double, title: String, category: String,
                            fingerprint: String = "") -> RecordOutcome {
        let loaded: AppData
        switch DataFile.loadOutcome() {
        case .corrupted:
            return .corrupted
        case .fresh(let d), .loaded(let d):
            loaded = d
        }
        if !fingerprint.isEmpty,
           loaded.transactions.contains(where: { $0.fingerprint == fingerprint }) {
            return .duplicate
        }
        var data = loaded
        apply(signed: amount, title: title, category: category,
              fingerprint: fingerprint, to: &data)
        DataFile.saveAndWait(data)
        return .recorded(data)
    }

    static func record(signed amount: Double, title: String, category: String,
                       fingerprint: String = "") -> AppData? {
        switch recordIfNew(signed: amount, title: title, category: category,
                           fingerprint: fingerprint) {
        case .recorded(let data): return data
        case .duplicate, .corrupted: return nil
        }
    }

    private static func apply(signed amount: Double, title: String,
                              category: String, fingerprint: String,
                              to data: inout AppData) {
        let before = (try? JSONEncoder().encode(data.makeSnapshot()))?.base64EncodedString() ?? ""
        data.balance += amount
        if amount < 0 && data.weekendConfigured {
            data.weekendAllowanceRemaining =
                max(data.weekendAllowanceRemaining + amount, 0)
        }
        let after = (try? JSONEncoder().encode(data.makeSnapshot()))?.base64EncodedString() ?? ""
        data.transactions.append(Txn(amount: amount, title: title,
                                     category: category,
                                     source: "حر", balanceAfter: data.balance,
                                     fingerprint: fingerprint,
                                     snapshot: before, afterSnapshot: after))
        if data.transactions.count > 25 {
            for i in 0..<(data.transactions.count - 25) {
                data.transactions[i].snapshot = ""
                data.transactions[i].afterSnapshot = ""
            }
        }
        if amount < 0 {
            for budget in data.categoryBudgets
            where budget.category == category && budget.monthlyLimit > 0 {
                let spent = data.monthSpend(category: category)
                if spent >= budget.monthlyLimit * 0.8 {
                    Notifier.categoryBudgetAlert(category: category,
                                                 spent: spent,
                                                 limit: budget.monthlyLimit)
                }
            }
        }
    }
}

struct UmuriShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: DailyCapIntent(),
                    phrases: ["كم سقفي اليوم في \(.applicationName)"],
                    shortTitle: "سقفي اليومي",
                    systemImageName: "chart.line.uptrend.xyaxis")
        AppShortcut(intent: DepartureIntent(),
                    phrases: ["متى أنطلق في \(.applicationName)"],
                    shortTitle: "وقت الانطلاق",
                    systemImageName: "car.fill")
        AppShortcut(intent: AddExpenseIntent(),
                    phrases: ["سجل مصروف في \(.applicationName)"],
                    shortTitle: "سجل مصروف",
                    systemImageName: "plus.circle.fill")
        AppShortcut(intent: RecordBankMessageIntent(),
                    phrases: ["سجل رسالة البنك في \(.applicationName)"],
                    shortTitle: "رسالة البنك",
                    systemImageName: "message.fill")
    }
}
