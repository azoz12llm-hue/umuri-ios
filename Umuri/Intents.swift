import AppIntents
import Foundation

struct DailyCapIntent: AppIntent {
    static var title: LocalizedStringResource = "كم سقفي اليوم"
    static var description = IntentDescription("يعرض سقفك اليومي والرصيد الحر لين الراتب")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let data = DataFile.load()
        let cap = Money.fmt(data.dailyCap)
        let safe = Money.fmt(data.safeAvailable)
        let reserved = Money.fmt(data.totalReserved)
        let days = data.daysToSalary()
        return .result(dialog: "المتاح للصرف بأمان \(safe)، والمحجوز تلقائياً \(reserved)، وسقفك اليومي \(cap)، وباقي على الراتب \(days) يوم.")
    }
}

struct DepartureIntent: AppIntent {
    static var title: LocalizedStringResource = "متى أنطلق"
    static var description = IntentDescription("يعرض وقت انطلاقك للتحضير الجاي")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let data = DataFile.load()
        let s = data.muster
        let departureMinutes = s.startMinutes - s.travelMinutes - s.bufferMinutes
        let musterDate = TimeFmt.nextSaturday(minutes: s.startMinutes)
        let departure = musterDate.addingTimeInterval(
            -Double(s.travelMinutes + s.bufferMinutes) * 60)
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
        if DataFile.load().transactions.contains(where: {
            $0.fingerprint == parsed.fingerprint
        }) {
            return .result(dialog: "هذي الرسالة مسجلة من قبل.")
        }
        guard IntentLedger.record(
            signed: parsed.isIncome ? parsed.amount : -parsed.amount,
            title: parsed.merchant,
            category: parsed.isIncome ? "دخل"
                : CategoryClassifier.guess(from: parsed.merchant),
            fingerprint: parsed.fingerprint) != nil else {
            return .result(dialog: "\(IntentLedger.corruptedMessage)")
        }
        return .result(dialog: "سجلت \(parsed.isIncome ? "إيداع" : "خصم") \(Money.fmt(parsed.amount)).")
    }
}

/// Shared write path for intents (the app may not be running).
enum IntentLedger {
    static let corruptedMessage = "ملف بيانات أموري تالف والحفظ موقوف لحمايته. افتح التطبيق واسترجع نسخة احتياطية أولاً."

    static func record(signed amount: Double, title: String, category: String,
                       fingerprint: String = "") -> AppData? {
        // Never write over a corrupted data file from a shortcut.
        if case .corrupted = DataFile.loadOutcome() { return nil }
        var data = DataFile.load()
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
        DataFile.saveAndWait(data)
        return data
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
