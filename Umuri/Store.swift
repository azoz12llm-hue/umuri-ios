import Foundation
import SwiftUI

/// Standalone file access shared by the app and App Intents.
enum DataFile {
    static var url: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("umuri-data.json")
    }
    static func load() -> AppData {
        guard let raw = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(AppData.self, from: raw) else {
            return AppData()
        }
        return decoded
    }
    private static let saveQueue = DispatchQueue(label: "umuri.data.save",
                                                 qos: .utility)
    static func save(_ data: AppData) {
        // Encode + write off the main thread; serial queue keeps order.
        saveQueue.async {
            if let raw = try? JSONEncoder().encode(data) {
                try? raw.write(to: url, options: [.atomic])
            }
        }
    }
    /// Synchronous variant for App Intents, whose process may exit as soon
    /// as perform() returns — the write must land before that.
    static func saveAndWait(_ data: AppData) {
        saveQueue.sync {
            if let raw = try? JSONEncoder().encode(data) {
                try? raw.write(to: url, options: [.atomic])
            }
        }
    }
}

@MainActor
final class Store: ObservableObject {
    @Published var data: AppData {
        didSet { DataFile.save(data) }
    }
    @Published var toastMessage: String? = nil
    private var processingBills = false

    init() {
        data = DataFile.load()
        migrateLegacyRecurring()
        processAutoBills()
    }

    func reload() {
        data = DataFile.load()
        migrateLegacyRecurring()
        processAutoBills()
    }

    /// One-time migration: old recurring commitments / subscriptions become
    /// engine bills so nothing is reserved twice or lost.
    private func migrateLegacyRecurring() {
        guard data.bills.isEmpty,
              !data.recurring.isEmpty || !data.subscriptions.isEmpty else { return }
        var d = data
        for item in d.recurring {
            d.bills.append(RecurringBill(
                name: item.title, amount: item.amount,
                cycleType: "monthly_fixed_day",
                nextDueDate: DateHelpers.nextDate(dayOfMonth: item.day),
                dayOfMonth: item.day))
        }
        for sub in d.subscriptions {
            d.bills.append(RecurringBill(
                name: sub.name, amount: sub.amount,
                cycleType: "monthly_fixed_day",
                nextDueDate: DateHelpers.nextDate(dayOfMonth: sub.renewalDay),
                dayOfMonth: sub.renewalDay))
        }
        d.recurring = []
        d.subscriptions = []
        data = d
    }

    func showToast(_ message: String) {
        toastMessage = message
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            if toastMessage == message { toastMessage = nil }
        }
    }

    // MARK: snapshots / transactions

    private func snapshotString() -> String {
        guard let raw = try? JSONEncoder().encode(data.makeSnapshot()) else { return "" }
        return raw.base64EncodedString()
    }

    /// Record a transaction; the mutation runs before the txn is appended.
    func record(amount: Double, title: String, category: String = "عام",
                source: String = "حر", fingerprint: String = "",
                mutate: (inout AppData) -> Void) {
        let snap = snapshotString()
        var d = data
        mutate(&d)
        let txn = Txn(amount: amount, title: title, category: category, source: source,
                      balanceAfter: d.balance, fingerprint: fingerprint, snapshot: snap)
        d.transactions.append(txn)
        // Keep undo snapshots for the last 25 transactions only, so the
        // JSON file does not bloat over time.
        if d.transactions.count > 25 {
            for i in 0..<(d.transactions.count - 25) {
                d.transactions[i].snapshot = ""
            }
        }
        data = d
    }

    func addExpense(amount: Double, title: String, category: String,
                    fromCash: Bool = false, fingerprint: String = "") {
        record(amount: -amount, title: title, category: category,
               source: fromCash ? "كاش" : "حر", fingerprint: fingerprint) { d in
            if fromCash {
                d.cashBalance -= amount
            } else {
                d.balance -= amount
                if d.weekendConfigured {
                    d.weekendAllowanceRemaining =
                        max(d.weekendAllowanceRemaining - amount, 0)
                }
            }
        }
    }

    func addIncome(amount: Double, title: String, category: String = "دخل") {
        record(amount: amount, title: title, category: category, source: "حر") { d in
            d.balance += amount
        }
    }

    /// Exact revert: restore the snapshot taken before this transaction and
    /// drop it plus anything recorded after it.
    func undo(txnId: UUID) {
        guard let idx = data.transactions.firstIndex(where: { $0.id == txnId }) else { return }
        let txn = data.transactions[idx]
        var d = data
        if let raw = Data(base64Encoded: txn.snapshot),
           let snap = try? JSONDecoder().decode(FinanceSnapshot.self, from: raw) {
            d.balance = snap.balance
            d.cashBalance = snap.cashBalance
            d.buffer = snap.buffer
            d.reservations = snap.reservations
            d.debts = snap.debts
            d.goals = snap.goals
            if let bills = snap.bills { d.bills = bills }
            if let v = snap.weekendAllowanceRemaining { d.weekendAllowanceRemaining = v }
            if let v = snap.vacationMode { d.vacationMode = v }
            if let v = snap.currentWeekPrepCompleted { d.currentWeekPrepCompleted = v }
            d.prepExcludedSunday = snap.prepExcludedSunday
            d.lastPaydayAt = snap.lastPaydayAt
        }
        d.transactions.removeSubrange(idx...)
        data = d
    }

    func hasFingerprint(_ fp: String) -> Bool {
        !fp.isEmpty && data.transactions.contains { $0.fingerprint == fp }
    }

    // MARK: - Recurring bills engine

    /// Pay one bill occurrence now (prompt button or auto engine).
    /// Sinking funds move money into the earmarked pocket instead of
    /// deducting the bank balance twice.
    func payBill(id: String) {
        guard let bill = data.bills.first(where: { $0.id == id }) else { return }
        if bill.isSinkingFund {
            record(amount: 0, title: "مخصص: \(bill.name)",
                   category: "مخصصات", source: "محجوز") { d in
                if let i = d.bills.firstIndex(where: { $0.id == id }) {
                    var saved = d.bills[i].savedSoFar + d.bills[i].amount
                    if d.bills[i].targetAmount > 0 {
                        saved = min(saved, d.bills[i].targetAmount)
                    }
                    d.bills[i].savedSoFar = saved
                    d.bills[i].nextDueDate = d.bills[i].rolledDueDate()
                }
            }
        } else {
            record(amount: -bill.amount, title: bill.name,
                   category: "فواتير", source: "فاتورة") { d in
                d.balance -= bill.amount
                if let i = d.bills.firstIndex(where: { $0.id == id }) {
                    d.bills[i].nextDueDate = d.bills[i].rolledDueDate()
                }
            }
        }
    }

    /// Auto-mode bills whose due date has arrived: deduct, log, roll.
    /// Runs on launch/foreground; each occurrence is rolled forward so it
    /// can never be charged twice. Missed periods are caught up (capped).
    func processAutoBills() {
        if processingBills { return }
        processingBills = true
        defer { processingBills = false }
        let today = Calendar.current.startOfDay(for: Date())
        // Vacation-paused auto bills roll forward uncharged, no catch-up shock.
        if data.vacationMode {
            var d = data
            var changed = false
            for i in d.bills.indices
            where d.bills[i].active && d.bills[i].pauseInVacation
                && d.bills[i].effectiveNextDue <= today {
                var guardSteps = 0
                while d.bills[i].effectiveNextDue <= today && guardSteps < 24 {
                    d.bills[i].nextDueDate = d.bills[i].rolledDueDate()
                    guardSteps += 1
                }
                changed = true
            }
            if changed { data = d }
        }
        var safety = 0
        while safety < 24 {
            safety += 1
            guard let due = data.bills.first(where: {
                $0.active && $0.deductionMode == "auto"
                    && !($0.pauseInVacation && data.vacationMode)
                    && $0.effectiveNextDue <= today
            }) else { break }
            payBill(id: due.id)
        }
    }

    // MARK: - Deep link spending (umuri://spend?amount=..&note=..&category=..)

    func handleDeepLink(_ url: URL) {
        guard url.scheme == "umuri", url.host == "spend" else { return }
        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let items = comps?.queryItems ?? []
        func value(_ name: String) -> String? {
            items.first(where: { $0.name == name })?.value
        }
        guard let amountText = value("amount"),
              let amount = Double(amountText.replacingOccurrences(of: ",", with: ".")),
              amount > 0 else { return }
        // Ignore an identical link re-delivered within a few seconds.
        let fingerprint = url.absoluteString
        if data.lastDeepLink == fingerprint,
           let at = data.lastDeepLinkAt,
           Date().timeIntervalSince(at) < 10 {
            return
        }
        let note = value("note") ?? "مصروف"
        let passedCategory = value("category") ?? "عام"
        let category = (passedCategory == "عام" || passedCategory == "weekend")
            ? CategoryClassifier.guess(from: note) : passedCategory
        record(amount: -amount, title: note, category: category,
               source: "رابط", fingerprint: "deeplink-\(fingerprint)") { d in
            d.balance -= amount
            if d.weekendConfigured {
                d.weekendAllowanceRemaining =
                    max(d.weekendAllowanceRemaining - amount, 0)
            }
            d.lastDeepLink = fingerprint
            d.lastDeepLinkAt = Date()
        }
        Haptics.success()
        showToast("سجلنا مصروف \(Money.fmt(amount)) · \(note)")
    }

    // MARK: - Seed / backup import-export

    /// Accepts either the seed structure (appSettings/...) or a full app backup.
    /// Returns a user-facing result message.
    func importJSON(_ raw: Data) -> String {
        if let text = String(data: raw, encoding: .utf8),
           text.contains("\"appSettings\""),
           let seed = try? JSONDecoder().decode(SeedFile.self, from: raw) {
            var d = data
            d.applySeed(seed)
            data = d
            processAutoBills()
            return "تم استيراد بياناتك وتفعيل المحرك. كل الأرقام قابلة للتعديل من إعدادات المالية."
        }
        if let decoded = try? JSONDecoder().decode(AppData.self, from: raw) {
            data = decoded
            processAutoBills()
            return "تم استرجاع النسخة الاحتياطية بنجاح."
        }
        return "الملف غير صالح، تأكد إنه JSON بالبنية الصحيحة."
    }

    func seedExportData() -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? encoder.encode(data.seedExport())) ?? Data()
    }
}
