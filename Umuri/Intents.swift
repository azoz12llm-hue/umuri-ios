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
        // Never write over a corrupted data file from a shortcut.
        if case .corrupted = DataFile.loadOutcome() {
            return .result(dialog: "ملف بيانات أموري تالف والحفظ موقوف لحمايته. افتح التطبيق واسترجع نسخة احتياطية أولاً.")
        }
        var data = DataFile.load()
        let snapString = (try? JSONEncoder().encode(data.makeSnapshot()))?.base64EncodedString() ?? ""
        data.balance -= amount
        if data.weekendConfigured {
            data.weekendAllowanceRemaining =
                max(data.weekendAllowanceRemaining - amount, 0)
        }
        let afterString = (try? JSONEncoder().encode(data.makeSnapshot()))?.base64EncodedString() ?? ""
        let category = CategoryClassifier.guess(from: note)
        data.transactions.append(Txn(amount: -amount, title: note,
                                     category: category,
                                     source: "حر", balanceAfter: data.balance,
                                     snapshot: snapString,
                                     afterSnapshot: afterString))
        if data.transactions.count > 25 {
            for i in 0..<(data.transactions.count - 25) {
                data.transactions[i].snapshot = ""
                data.transactions[i].afterSnapshot = ""
            }
        }
        for budget in data.categoryBudgets
        where budget.category == category && budget.monthlyLimit > 0 {
            let afterSpend = data.monthSpend(category: category)
            if afterSpend >= budget.monthlyLimit * 0.8 {
                Notifier.categoryBudgetAlert(category: category,
                                             spent: afterSpend,
                                             limit: budget.monthlyLimit)
            }
        }
        DataFile.saveAndWait(data)
        return .result(dialog: "سجلت مصروف \(Money.fmt(amount))، المتاح للصرف بأمان الحين \(Money.fmt(data.safeAvailable)).")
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
    }
}
