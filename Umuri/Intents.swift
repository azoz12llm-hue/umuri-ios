import AppIntents
import Foundation

struct DailyCapIntent: AppIntent {
    static var title: LocalizedStringResource = "كم سقفي اليوم"
    static var description = IntentDescription("يعرض سقفك اليومي والرصيد الحر لين الراتب")

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let data = DataFile.load()
        let cap = Money.fmt(data.dailyCap)
        let free = Money.fmt(data.freeBalance)
        let days = data.daysToSalary()
        return .result(dialog: "سقفك اليومي \(cap)، ورصيدك الحر \(free)، وباقي على الراتب \(days) يوم.")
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
        var data = DataFile.load()
        let snap = FinanceSnapshot(balance: data.balance, cashBalance: data.cashBalance,
                                   buffer: data.buffer, reservations: data.reservations,
                                   debts: data.debts, goals: data.goals)
        let snapString = (try? JSONEncoder().encode(snap))?.base64EncodedString() ?? ""
        data.balance -= amount
        data.transactions.append(Txn(amount: -amount, title: note, category: "عام",
                                     source: "حر", balanceAfter: data.balance,
                                     snapshot: snapString))
        DataFile.save(data)
        return .result(dialog: "سجلت مصروف \(Money.fmt(amount))، سقفك اليومي الحين \(Money.fmt(data.dailyCap)).")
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
