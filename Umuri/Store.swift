import Foundation
import SwiftUI

/// One automatic/manual backup file on disk.
struct BackupFile: Identifiable {
    var id: String { name }
    var name: String
    var url: URL
    var date: Date
    var isDaily: Bool
    var title: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar")
        f.dateStyle = .medium
        f.timeStyle = .short
        let kind = isDaily ? "يومية" : "قبل استبدال"
        return "نسخة \(kind) · \(f.string(from: date))"
    }
}

/// Standalone file access shared by the app and App Intents.
///
/// Data-protection rules (phase 1):
/// - A file that exists but cannot be decoded is NEVER overwritten with an
///   empty AppData. It is copied aside, saving is blocked, and the user is
///   warned and offered restore / explicit fresh start.
/// - Every save also keeps one automatic backup per day (last 7 days).
enum DataFile {
    static var url: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("umuri-data.json")
    }

    static var backupsDirectory: URL {
        let dir = url.deletingLastPathComponent()
            .appendingPathComponent("backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir,
                                                 withIntermediateDirectories: true)
        return dir
    }

    /// True after a corrupted main file was detected; all saves are refused
    /// until the user restores a backup, imports valid data, or explicitly
    /// chooses a fresh start.
    private(set) static var savingBlocked = false
    private(set) static var corruptedCopyName: String? = nil

    enum LoadOutcome {
        case fresh(AppData)              // no file yet (first run)
        case loaded(AppData)             // decoded fine
        case corrupted(placeholder: AppData) // file exists, unreadable
    }

    /// File modification stamp + byte size to skip redundant JSON decodes.
    static func diskStamp() -> String? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        else { return nil }
        let mod = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let size = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        return "\(mod)-\(size)"
    }

    static func loadOutcome() -> LoadOutcome {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else {
            return .fresh(AppData())
        }
        if let raw = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(AppData.self, from: raw),
           isPlausibleAppData(raw) {
            return .loaded(decoded)
        }
        // Corrupted or foreign content: preserve a copy, block saving.
        preserveCorruptedCopy()
        savingBlocked = true
        return .corrupted(placeholder: AppData())
    }

    /// A decodable file is not necessarily ours: tolerant decoding accepts
    /// `{}`. Require several known top-level keys before trusting it.
    static func isPlausibleAppData(_ raw: Data) -> Bool {
        guard let obj = try? JSONSerialization.jsonObject(with: raw),
              let dict = obj as? [String: Any] else { return false }
        let known: Set<String> = ["balance", "cashBalance", "buffer",
            "salaryAmount", "salaryDay", "transactions", "reservations",
            "debts", "tasks", "presets", "goals", "wishlist", "muster",
            "setupDone", "bills", "prepTemplates", "vacationMode"]
        return dict.keys.filter { known.contains($0) }.count >= 6
    }

    private static func preserveCorruptedCopy() {
        let fm = FileManager.default
        guard let raw = try? Data(contentsOf: url) else { return }
        // Skip if an identical preserved copy already exists.
        let existing = (try? fm.contentsOfDirectory(
            at: backupsDirectory, includingPropertiesForKeys: nil)) ?? []
        for file in existing where file.lastPathComponent.hasPrefix("umuri-corrupted-") {
            if let other = try? Data(contentsOf: file), other == raw {
                corruptedCopyName = file.lastPathComponent
                return
            }
        }
        let name = "umuri-corrupted-\(timestamp()).json"
        try? raw.write(to: backupsDirectory.appendingPathComponent(name),
                       options: [.atomic])
        corruptedCopyName = name
    }

    static func load() -> AppData {
        switch loadOutcome() {
        case .fresh(let d), .loaded(let d): return d
        case .corrupted(let placeholder): return placeholder
        }
    }

    /// Explicit user decision after corruption / reset: allow saving again.
    static func unblockSaving() {
        savingBlocked = false
    }

    private static let saveQueue = DispatchQueue(label: "umuri.data.save",
                                                 qos: .utility)

    static func save(_ data: AppData) {
        guard !savingBlocked else { return }
        // Encode + write off the main thread; serial queue keeps order.
        saveQueue.async {
            writeNow(data)
        }
    }

    /// Synchronous variant for App Intents, whose process may exit as soon
    /// as perform() returns — the write must land before that.
    static func saveAndWait(_ data: AppData) {
        guard !savingBlocked else { return }
        saveQueue.sync {
            writeNow(data)
        }
    }

    /// Block until every queued save has landed (used by reload() so a
    /// Siri expense written to disk is never overwritten by a stale save).
    static func waitForPendingSaves() {
        saveQueue.sync {}
    }

    private static func writeNow(_ data: AppData) {
        guard let raw = try? JSONEncoder().encode(data) else { return }
        try? raw.write(to: url, options: [.atomic])
        writeDailyBackupIfNeeded(raw)
    }

    // MARK: - Automatic daily backups (last 7 days) + manual pre-replace

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static func timestamp() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd-HHmmss"
        return f.string(from: Date())
    }

    private static func writeDailyBackupIfNeeded(_ raw: Data) {
        let name = "umuri-backup-\(dayFormatter.string(from: Date())).json"
        let dest = backupsDirectory.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: dest.path) {
            try? raw.write(to: dest, options: [.atomic])
        }
        pruneBackups()
    }

    /// Snapshot the current on-disk data before an import/restore/reset
    /// replaces it. Returns the backup file name, if one was made.
    @discardableResult
    static func makePreReplaceBackup() -> String? {
        guard let raw = try? Data(contentsOf: url),
              isPlausibleAppData(raw) else { return nil }
        let name = "umuri-before-replace-\(timestamp()).json"
        do {
            try raw.write(to: backupsDirectory.appendingPathComponent(name),
                          options: [.atomic])
            pruneBackups()
            return name
        } catch {
            return nil
        }
    }

    private static func pruneBackups() {
        let fm = FileManager.default
        let files = (try? fm.contentsOfDirectory(
            at: backupsDirectory, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        func prune(prefix: String, keep: Int) {
            let matching = files
                .filter { $0.lastPathComponent.hasPrefix(prefix) }
                .sorted { $0.lastPathComponent > $1.lastPathComponent }
            for extra in matching.dropFirst(keep) {
                try? fm.removeItem(at: extra)
            }
        }
        prune(prefix: "umuri-backup-", keep: 7)        // daily, last 7 days
        prune(prefix: "umuri-before-replace-", keep: 7)
        // Corrupted copies are never auto-deleted.
    }

    static func listBackups() -> [BackupFile] {
        let fm = FileManager.default
        let files = (try? fm.contentsOfDirectory(
            at: backupsDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files
            .filter {
                $0.lastPathComponent.hasPrefix("umuri-backup-")
                    || $0.lastPathComponent.hasPrefix("umuri-before-replace-")
            }
            .map { file in
                let values = try? file.resourceValues(
                    forKeys: [.contentModificationDateKey])
                return BackupFile(
                    name: file.lastPathComponent,
                    url: file,
                    date: values?.contentModificationDate ?? Date.distantPast,
                    isDaily: file.lastPathComponent.hasPrefix("umuri-backup-"))
            }
            .sorted { $0.date > $1.date }
    }
}

/// What a validated import would do, shown to the user before applying.
enum ImportValidation {
    case success(ImportPreview)
    case failure(String)
}

struct ImportPreview {
    var isSeed: Bool
    var summary: String
}

@MainActor
final class Store: ObservableObject {
    @Published var data: AppData {
        didSet {
            DataFile.save(data)
            scheduleNotificationRefresh()
        }
    }
    private var notificationWork: DispatchWorkItem? = nil

    /// Any data change (muster settings, prep tasks, bills, budgets)
    /// re-schedules notifications, debounced so typing does not spam.
    private func scheduleNotificationRefresh() {
        notificationWork?.cancel()
        let snapshot = data
        let work = DispatchWorkItem {
            Notifier.rescheduleAllIfAuthorized(data: snapshot)
        }
        notificationWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }
    @Published var toastMessage: String? = nil
    @Published var toastUndoTxnId: UUID? = nil
    /// Non-nil when the saved file was corrupted and saving is blocked.
    @Published var dataWarning: String? = nil
    private var processingBills = false
    private var lastDiskStamp: String? = nil

    init() {
        switch DataFile.loadOutcome() {
        case .fresh(let d), .loaded(let d):
            data = d
        case .corrupted(let placeholder):
            data = placeholder
            dataWarning = Self.corruptionWarning()
        }
        lastDiskStamp = DataFile.diskStamp()
        if dataWarning == nil {
            migrateLegacyRecurring()
            syncWeeklyPrepCycle()
            processAutoBills()
            resetChecklistAfterSaturday()
            Notifier.rescheduleAllIfAuthorized(data: data)
        }
    }

    /// Resets weekly partial prep tracking automatically once a new Saturday cycle starts.
    func syncWeeklyPrepCycle(now: Date = Date()) {
        let cal = Calendar.current
        let expected = DateHelpers.nextSaturdayDate(from: now)
        if let current = data.currentWeekPrepCycleSaturday {
            guard !cal.isDate(current, inSameDayAs: expected) else { return }
            var d = data
            d.currentWeekPrepPaidItemIds = []
            d.currentWeekPrepCompleted = false
            d.currentWeekPrepCycleSaturday = expected
            data = d
        } else {
            var d = data
            d.currentWeekPrepCycleSaturday = expected
            if d.currentWeekPrepCompleted, d.currentWeekPrepPaidItemIds.isEmpty {
                let matchesLegacy: Bool
                if let ex = d.prepExcludedSunday,
                   let sundayAfter = cal.date(byAdding: .day, value: 1, to: expected) {
                    matchesLegacy = cal.isDate(ex, inSameDayAs: sundayAfter)
                } else {
                    matchesLegacy = false
                }
                if !matchesLegacy {
                    d.currentWeekPrepCompleted = false
                }
            }
            data = d
        }
    }

    /// The muster checklist resets once after Saturday has passed, so
    /// last week's ticks never carry into the new week.
    func resetChecklistAfterSaturday() {
        let cal = Calendar.current
        let weekday = cal.component(.weekday, from: Date())
        guard weekday != 7 else { return } // Saturday itself: keep ticks
        let daysSinceSaturday = weekday // Sun=1 ... Fri=6
        guard let lastSaturday = cal.date(
            byAdding: .day, value: -daysSinceSaturday,
            to: cal.startOfDay(for: Date())) else { return }
        if let marker = data.muster.lastChecklistResetSaturday,
           cal.isDate(marker, inSameDayAs: lastSaturday) { return }
        var d = data
        for i in d.muster.checklist.indices { d.muster.checklist[i].done = false }
        d.muster.extraTrafficMinutes = 0
        d.muster.lastChecklistResetSaturday = lastSaturday
        data = d
    }

    private static func corruptionWarning() -> String {
        var text = "ملف بياناتك ما قدرنا نقراه، فوقفنا الحفظ عشان ما ينكتب فوقه شي وتضيع بياناتك."
        if let name = DataFile.corruptedCopyName {
            text += " حفظنا نسخة من الملف التالف باسم \(name)."
        }
        text += " استرجع آخر نسخة احتياطية، أو استورد نسخة صالحة، أو ابدأ من جديد باختيارك."
        return text
    }

    func reload() {
        // Let queued saves land first, then read what is actually on disk
        // (e.g. an expense Siri recorded while the app was in background).
        DataFile.waitForPendingSaves()
        let stamp = DataFile.diskStamp()
        if let stamp, stamp == lastDiskStamp, dataWarning == nil {
            syncWeeklyPrepCycle()
            processAutoBills()
            resetChecklistAfterSaturday()
            return
        }
        lastDiskStamp = stamp
        switch DataFile.loadOutcome() {
        case .fresh:
            return
        case .loaded(let loaded):
            dataWarning = nil
            // Adopt only if the file really differs from memory; assigning
            // identical data would re-save and could clobber a just-written
            // intent expense.
            if !Self.sameData(loaded, data) {
                data = loaded
            }
            migrateLegacyRecurring()
            syncWeeklyPrepCycle()
            processAutoBills()
            resetChecklistAfterSaturday()
            Notifier.rescheduleAllIfAuthorized(data: data)
        case .corrupted:
            dataWarning = Self.corruptionWarning()
        }
    }

    private static func sameData(_ a: AppData, _ b: AppData) -> Bool {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let ra = try? encoder.encode(a),
              let rb = try? encoder.encode(b) else { return false }
        return ra == rb
    }

    // MARK: - Backup restore / recovery

    func restoreBackup(_ backup: BackupFile) -> String {
        guard let raw = try? Data(contentsOf: backup.url),
              DataFile.isPlausibleAppData(raw),
              let decoded = try? JSONDecoder().decode(AppData.self, from: raw)
        else {
            return "النسخة الاحتياطية هذي غير صالحة، ما غيّرنا شي."
        }
        DataFile.makePreReplaceBackup()
        DataFile.unblockSaving()
        dataWarning = nil
        data = decoded
        DataFile.saveAndWait(decoded)
        return "استرجعنا النسخة الاحتياطية. راجع أرقامك وتأكد إنها مثل ما تبي."
    }

    /// Explicit fresh start after corruption (user-confirmed in the UI).
    func startFreshAfterCorruption() {
        DataFile.unblockSaving()
        dataWarning = nil
        data = AppData()
        DataFile.saveAndWait(data)
    }

    /// Reset from settings: back up first, then clear.
    func resetAllData() {
        DataFile.makePreReplaceBackup()
        DataFile.unblockSaving()
        dataWarning = nil
        data = AppData()
        DataFile.saveAndWait(data)
    }

    /// One-time migration: old recurring commitments / subscriptions become
    /// engine bills so nothing is reserved twice or lost.
    private func migrateLegacyRecurring() {
        guard dataWarning == nil, data.bills.isEmpty,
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

    func showToast(_ message: String, undoTxnId: UUID? = nil) {
        toastMessage = message
        toastUndoTxnId = undoTxnId
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            if toastMessage == message {
                toastMessage = nil
                toastUndoTxnId = nil
            }
        }
    }

    // MARK: snapshots / transactions

    private func snapshotString(_ value: AppData) -> String {
        guard let raw = try? JSONEncoder().encode(value.makeSnapshot())
        else { return "" }
        return raw.base64EncodedString()
    }

    /// Record a transaction; the mutation runs before the txn is appended.
    /// Stores before/after snapshots so undo can reverse this txn alone.
    @discardableResult
    func record(amount: Double, title: String, category: String = "عام",
                source: String = "حر", fingerprint: String = "",
                date: Date = Date(),
                mutate: (inout AppData) -> Void) -> UUID? {
        if dataWarning != nil {
            showToast("الحفظ موقوف: ملف البيانات تالف. استرجع نسخة احتياطية أولاً.")
            return nil
        }
        let before = snapshotString(data)
        var d = data
        mutate(&d)
        let txn = Txn(date: date, amount: amount, title: title, category: category,
                      source: source, balanceAfter: d.balance,
                      fingerprint: fingerprint, snapshot: before,
                      afterSnapshot: snapshotString(d))
        d.transactions.append(txn)
        // Keep undo snapshots for the last 25 transactions only, so the
        // JSON file does not bloat over time.
        if d.transactions.count > 25 {
            for i in 0..<(d.transactions.count - 25) {
                d.transactions[i].snapshot = ""
                d.transactions[i].afterSnapshot = ""
            }
        }
        // Category-budget alert the moment spending crosses 80% / 100%.
        if amount < 0 {
            for budget in d.categoryBudgets
            where budget.category == category && budget.monthlyLimit > 0 {
                let beforeSpend = data.monthSpend(category: category)
                let afterSpend = d.monthSpend(category: category)
                let limit = budget.monthlyLimit
                if (beforeSpend < limit * 0.8 && afterSpend >= limit * 0.8)
                    || (beforeSpend < limit && afterSpend >= limit) {
                    Notifier.categoryBudgetAlert(category: category,
                                                 spent: afterSpend,
                                                 limit: limit)
                }
            }
        }
        data = d
        return txn.id
    }

    @discardableResult
    func addExpense(amount: Double, title: String, category: String,
                    fromCash: Bool = false, fingerprint: String = "",
                    date: Date = Date(), deductWeekend: Bool = true) -> UUID? {
        record(amount: -amount, title: title, category: category,
               source: fromCash ? "كاش" : "حر", fingerprint: fingerprint,
               date: date) { d in
            if fromCash {
                d.cashBalance -= amount
            } else {
                d.balance -= amount
                if deductWeekend && d.weekendConfigured {
                    d.weekendAllowanceRemaining =
                        max(d.weekendAllowanceRemaining - amount, 0)
                }
            }
        }
    }

    /// Add money to a savings goal: bank-reserved goals isolate funds inside
    /// `totalReserved` without altering the bank balance or spending pace.
    @discardableResult
    func addGoalContribution(goalId: UUID, amount: Double) -> UUID? {
        guard amount > 0,
              let goal = data.goals.first(where: { $0.id == goalId })
        else { return nil }
        if goal.isReservedInBank {
            return record(amount: 0, title: "ادخار محجوز: \(goal.name)",
                          category: "ادخار", source: "محجوز") { d in
                if let i = d.goals.firstIndex(where: { $0.id == goalId }) {
                    d.goals[i].saved += amount
                }
            }
        } else {
            return record(amount: -amount, title: "تحويل ادخار: \(goal.name)",
                          category: "ادخار", source: "ادخار") { d in
                d.balance -= amount
                if let i = d.goals.firstIndex(where: { $0.id == goalId }) {
                    d.goals[i].saved += amount
                }
            }
        }
    }

    func addIncome(amount: Double, title: String, category: String = "دخل",
                   fingerprint: String = "") {
        record(amount: amount, title: title, category: category,
               source: "حر", fingerprint: fingerprint) { d in
            d.balance += amount
        }
    }

    /// Reverse this transaction's own effect only. Later transactions and
    /// later additions (debts, bills, goals, reservations) are preserved:
    /// scalar effects are applied as deltas, array items are diffed by id,
    /// and an item changed again after this txn is only partially reverted
    /// (fields still equal to their post-txn value). Transactions recorded
    /// before v1.2 have no after-snapshot: if one is the latest, an exact
    /// restore is safe; otherwise only its balance/cash effect is reversed.
    func undo(txnId: UUID) {
        guard let idx = data.transactions.firstIndex(where: { $0.id == txnId })
        else { return }
        let txn = data.transactions[idx]
        var d = data
        let prevBalance = d.balance
        var partial = false

        let before = Self.decodeSnapshot(txn.snapshot)
        let after = Self.decodeSnapshot(txn.afterSnapshot)

        if let before, let after {
            // Scalar deltas (preserve anything recorded afterwards).
            d.balance += before.balance - after.balance
            d.cashBalance += before.cashBalance - after.cashBalance
            d.buffer += before.buffer - after.buffer
            if let b = before.weekendAllowanceRemaining,
               let a = after.weekendAllowanceRemaining {
                d.weekendAllowanceRemaining =
                    max(d.weekendAllowanceRemaining + (b - a), 0)
            }
            // Flags: revert only if untouched since this txn.
            if let b = before.vacationMode, let a = after.vacationMode,
               d.vacationMode == a { d.vacationMode = b }
            if let b = before.currentWeekPrepCompleted,
               let a = after.currentWeekPrepCompleted,
               d.currentWeekPrepCompleted == a {
                d.currentWeekPrepCompleted = b
                d.prepExcludedSunday = before.prepExcludedSunday
            }
            if let bIds = before.currentWeekPrepPaidItemIds,
               let aIds = after.currentWeekPrepPaidItemIds,
               d.currentWeekPrepPaidItemIds == aIds {
                d.currentWeekPrepPaidItemIds = bIds
                d.currentWeekPrepCycleSaturday = before.currentWeekPrepCycleSaturday
            }
            if d.lastPaydayAt == after.lastPaydayAt {
                d.lastPaydayAt = before.lastPaydayAt
            }
            // Array diffs by id.
            partial = Self.revertReservations(&d.reservations,
                                             before: before.reservations,
                                             after: after.reservations) || partial
            partial = Self.revertDebts(&d.debts, before: before.debts,
                                       after: after.debts) || partial
            partial = Self.revertGoals(&d.goals, before: before.goals,
                                       after: after.goals) || partial
            if let beforeBills = before.bills, let afterBills = after.bills {
                partial = Self.revertBills(&d.bills, before: beforeBills,
                                           after: afterBills) || partial
            }
        } else if let before, idx == d.transactions.count - 1 {
            // Legacy txn and it is the latest: exact restore deletes nothing
            // recorded after it, because there is nothing after it.
            d.balance = before.balance
            d.cashBalance = before.cashBalance
            d.buffer = before.buffer
            d.reservations = before.reservations
            d.debts = before.debts
            d.goals = before.goals
            if let bills = before.bills { d.bills = bills }
            if let v = before.weekendAllowanceRemaining {
                d.weekendAllowanceRemaining = v
            }
            if let v = before.vacationMode { d.vacationMode = v }
            if let v = before.currentWeekPrepCompleted {
                d.currentWeekPrepCompleted = v
            }
            if let ids = before.currentWeekPrepPaidItemIds {
                d.currentWeekPrepPaidItemIds = ids
            }
            d.currentWeekPrepCycleSaturday = before.currentWeekPrepCycleSaturday
            d.prepExcludedSunday = before.prepExcludedSunday
            d.lastPaydayAt = before.lastPaydayAt
        } else {
            // Legacy txn with later activity: reverse money only.
            partial = true
            if txn.source == "كاش" {
                d.cashBalance -= txn.amount
            } else if txn.amount != 0 {
                d.balance -= txn.amount
                if txn.amount < 0, d.weekendConfigured,
                   txn.source == "حر" || txn.source == "رابط" {
                    d.weekendAllowanceRemaining += -txn.amount
                }
            }
        }

        // Keep subsequent transactions' balanceAfter consistent with the undone balance delta.
        let balDelta = d.balance - prevBalance
        if abs(balDelta) > 0.0001 && idx + 1 < d.transactions.count {
            for j in (idx + 1)..<d.transactions.count {
                d.transactions[j].balanceAfter += balDelta
            }
        }
        d.transactions.remove(at: idx)
        data = d
        if toastUndoTxnId == txnId { toastUndoTxnId = nil }
        showToast(partial
            ? "تراجعنا عن العملية، وبعض آثارها الجانبية تغيّرت بعدها فما انعكست كلها."
            : "تراجعنا عن العملية وحدها، وباقي عملياتك وإضافاتك مثل ما هي.")
    }

    private static func decodeSnapshot(_ text: String) -> FinanceSnapshot? {
        guard !text.isEmpty, let raw = Data(base64Encoded: text) else {
            return nil
        }
        return try? JSONDecoder().decode(FinanceSnapshot.self, from: raw)
    }

    /// Returns true if some item could not be fully reverted.
    private static func revertReservations(
        _ current: inout [Reservation],
        before: [Reservation], after: [Reservation]
    ) -> Bool {
        var partial = false
        for item in after where !before.contains(where: { $0.id == item.id }) {
            // Added by this txn: remove only if unchanged since.
            if let i = current.firstIndex(where: { $0.id == item.id }) {
                if current[i] == item { current.remove(at: i) }
                else { partial = true }
            }
        }
        for old in before {
            if let new = after.first(where: { $0.id == old.id }) {
                guard new != old,
                      let i = current.firstIndex(where: { $0.id == old.id })
                else { continue }
                if current[i] == new {
                    current[i] = old
                } else {
                    // Field-level: revert fields untouched since this txn.
                    if current[i].spent == new.spent {
                        current[i].spent = old.spent
                    } else { partial = true }
                    if current[i].amount == new.amount {
                        current[i].amount = old.amount
                    }
                    if current[i].title == new.title {
                        current[i].title = old.title
                    }
                }
            } else if !current.contains(where: { $0.id == old.id }) {
                current.append(old) // deleted by this txn: bring it back
            }
        }
        return partial
    }

    private static func revertDebts(
        _ current: inout [Debt], before: [Debt], after: [Debt]
    ) -> Bool {
        var partial = false
        for item in after where !before.contains(where: { $0.id == item.id }) {
            if let i = current.firstIndex(where: { $0.id == item.id }) {
                if current[i] == item { current.remove(at: i) }
                else { partial = true }
            }
        }
        for old in before {
            guard let new = after.first(where: { $0.id == old.id }) else {
                if !current.contains(where: { $0.id == old.id }) {
                    current.append(old)
                }
                continue
            }
            guard new != old,
                  let i = current.firstIndex(where: { $0.id == old.id })
            else { continue }
            if current[i] == new {
                current[i] = old
                continue
            }
            // Remove only the payments this txn added; keep later payments.
            let addedIds = Set(new.payments.map { $0.id })
                .subtracting(old.payments.map { $0.id })
            current[i].payments.removeAll { addedIds.contains($0.id) }
            if current[i].completedAt == new.completedAt,
               old.completedAt == nil, current[i].remaining > 0.005 {
                current[i].completedAt = nil
                if current[i].status == new.status {
                    current[i].status = old.status
                }
            }
            if current[i].total == new.total { current[i].total = old.total }
            if current[i].name == new.name { current[i].name = old.name }
            if current[i].basePaid == new.basePaid {
                current[i].basePaid = old.basePaid
            }
            partial = true
        }
        return partial
    }

    private static func revertGoals(
        _ current: inout [SavingsGoal],
        before: [SavingsGoal], after: [SavingsGoal]
    ) -> Bool {
        var partial = false
        for item in after where !before.contains(where: { $0.id == item.id }) {
            if let i = current.firstIndex(where: { $0.id == item.id }) {
                if current[i] == item { current.remove(at: i) }
                else { partial = true }
            }
        }
        for old in before {
            guard let new = after.first(where: { $0.id == old.id }) else {
                if !current.contains(where: { $0.id == old.id }) {
                    current.append(old)
                }
                continue
            }
            guard new != old,
                  let i = current.firstIndex(where: { $0.id == old.id })
            else { continue }
            // Saved amount as a delta, so later additions survive.
            current[i].saved = max(current[i].saved + (old.saved - new.saved), 0)
            if current[i].name == new.name { current[i].name = old.name }
            if current[i].target == new.target { current[i].target = old.target }
        }
        return partial
    }

    private static func revertBills(
        _ current: inout [RecurringBill],
        before: [RecurringBill], after: [RecurringBill]
    ) -> Bool {
        var partial = false
        for item in after where !before.contains(where: { $0.id == item.id }) {
            if let i = current.firstIndex(where: { $0.id == item.id }) {
                if current[i] == item { current.remove(at: i) }
                else { partial = true }
            }
        }
        for old in before {
            guard let new = after.first(where: { $0.id == old.id }) else {
                if !current.contains(where: { $0.id == old.id }) {
                    current.append(old)
                }
                continue
            }
            guard new != old,
                  let i = current.firstIndex(where: { $0.id == old.id })
            else { continue }
            if current[i] == new {
                current[i] = old
            } else {
                if current[i].nextDueDate == new.nextDueDate {
                    current[i].nextDueDate = old.nextDueDate
                } else { partial = true }
                if current[i].savedSoFar == new.savedSoFar {
                    current[i].savedSoFar = old.savedSoFar
                }
                if current[i].amount == new.amount {
                    current[i].amount = old.amount
                }
                if current[i].name == new.name { current[i].name = old.name }
            }
        }
        return partial
    }

    func hasFingerprint(_ fp: String) -> Bool {
        !fp.isEmpty && data.transactions.contains { $0.fingerprint == fp }
    }

    // MARK: - Recurring bills engine

    /// Pay one bill occurrence now (prompt button or auto engine).
    /// Sinking funds move money into the earmarked pocket instead of
    /// deducting the bank balance twice.
    @discardableResult
    func payBill(id: String, customAmount: Double? = nil) -> UUID? {
        guard let bill = data.bills.first(where: { $0.id == id }) else { return nil }
        let payAmount = (customAmount ?? 0) > 0 ? (customAmount ?? bill.amount) : bill.amount
        if bill.isSinkingFund {
            return record(amount: 0, title: "مخصص: \(bill.name)",
                          category: "مخصصات", source: "محجوز") { d in
                if let i = d.bills.firstIndex(where: { $0.id == id }) {
                    if let customAmount, customAmount > 0 {
                        d.bills[i].amount = customAmount
                    }
                    var saved = d.bills[i].savedSoFar + payAmount
                    if d.bills[i].targetAmount > 0 {
                        saved = min(saved, d.bills[i].targetAmount)
                    }
                    d.bills[i].savedSoFar = saved
                    d.bills[i].nextDueDate = d.bills[i].rolledDueDate()
                }
            }
        } else {
            return record(amount: -payAmount, title: bill.name,
                          category: "فواتير", source: "فاتورة") { d in
                d.balance -= payAmount
                if let i = d.bills.firstIndex(where: { $0.id == id }) {
                    if let customAmount, customAmount > 0 {
                        d.bills[i].amount = customAmount
                    }
                    d.bills[i].nextDueDate = d.bills[i].rolledDueDate()
                }
            }
        }
    }

    /// Pay or mark selected weekly prep items without closing remaining items.
    @discardableResult
    func payPrepItems(itemIds: [String],
                      editedItems: [PrepTemplateItem]? = nil,
                      deductFromBalance: Bool = true,
                      customAmount: Double? = nil,
                      titleOverride: String? = nil) -> UUID? {
        guard !itemIds.isEmpty || editedItems != nil else { return nil }
        let templateItems = editedItems ?? (data.prepTemplate?.items ?? [])
        let alreadyPaid = Set(data.currentWeekPrepPaidItemIds)
        let targetSet = Set(itemIds).subtracting(alreadyPaid)
        let targets = templateItems.filter { targetSet.contains($0.id) }
        let computed = targets.reduce(0) { $0 + $1.amount }
        let amount = customAmount ?? computed
        let signed = deductFromBalance ? -amount : 0
        let labelSummary = targets.map { $0.label }.joined(separator: "، ")
        let txnTitle = titleOverride ?? (labelSummary.isEmpty ? "تحضير الأسبوع" : "تحضير: \(labelSummary)")

        return record(amount: signed, title: txnTitle,
                      category: "تحضير الكلية", source: "محجوز") { d in
            if let editedItems, !d.prepTemplates.isEmpty {
                d.prepTemplates[0].items = editedItems
            }
            if deductFromBalance && amount > 0 {
                d.balance -= amount
            }
            for id in targetSet where !d.currentWeekPrepPaidItemIds.contains(id) {
                d.currentWeekPrepPaidItemIds.append(id)
            }
            d.currentWeekPrepCycleSaturday = DateHelpers.nextSaturdayDate()
            if let items = d.prepTemplates.first?.items, !items.isEmpty {
                let paidAll = Set(d.currentWeekPrepPaidItemIds)
                if items.allSatisfy({ paidAll.contains($0.id) }) {
                    d.currentWeekPrepCompleted = true
                }
            }
        }
    }

    /// Extend remaining weekend allowance from available surplus without changing bank balance.
    @discardableResult
    func extendWeekendBudget(by amount: Double = 150) -> UUID? {
        let add = min(amount, max(data.surplusCarried, 0))
        guard add > 0.005 else { return nil }
        return record(amount: 0, title: "تمديد ميزانية الويكند من الفائض",
                      category: "تعديل", source: "تعديل") { d in
            d.weekendAllowanceRemaining += add
        }
    }

    /// Smart preset routing: matches unpaid weekly prep items or due bills before falling back to normal expense.
    func applySmartPreset(_ preset: Preset) -> (txnId: UUID?, message: String) {
        func matches(_ a: String, _ b: String) -> Bool {
            let ca = a.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let cb = b.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            guard !ca.isEmpty, !cb.isEmpty else { return false }
            return ca == cb || ca.contains(cb) || cb.contains(ca)
        }
        if !data.vacationMode, let items = data.prepTemplate?.items {
            let paid = Set(data.currentWeekPrepPaidItemIds)
            if let item = items.first(where: { !paid.contains($0.id) && matches($0.label, preset.title) }) {
                let id = payPrepItems(itemIds: [item.id],
                                      deductFromBalance: true,
                                      customAmount: preset.amount,
                                      titleOverride: "تحضير: \(preset.title)")
                return (id, "سجلنا \(preset.title) من محجوز التحضير (\(Money.fmt(preset.amount)))")
            }
        }
        if let bill = data.bills.first(where: {
            $0.active && !$0.isSinkingFund
                && !($0.pauseInVacation && data.vacationMode)
                && $0.daysUntilDue <= max($0.autoPromptBeforeDays, 7)
                && matches($0.name, preset.title)
        }) {
            let id = payBill(id: bill.id, customAmount: preset.amount)
            return (id, "سددنا فاتورة \(bill.name) (\(Money.fmt(preset.amount))) ورحّلنا موعدها")
        }
        let id = addExpense(amount: preset.amount, title: preset.title, category: preset.category)
        return (id, "خصمنا \(Money.fmt(preset.amount)) · \(preset.title)")
    }

    /// Release this week's prep reservation without deducting anything
    /// (no prep this week, or its costs were already logged). Undoable.
    func skipPrep() {
        guard !data.prepDoneThisWeek else { return }
        if let id = record(amount: 0, title: "تحضير الأسبوع بدون خصم",
                           category: "تحضير الكلية", source: "محجوز", mutate: { d in
            d.currentWeekPrepCompleted = true
            d.currentWeekPrepCycleSaturday = DateHelpers.nextSaturdayDate()
            if let items = d.prepTemplates.first?.items {
                d.currentWeekPrepPaidItemIds = items.map { $0.id }
            }
            d.prepExcludedSunday = DateHelpers.nextSunday()
        }) {
            showToast("شلنا تحضير الأسبوع من المحجوز", undoTxnId: id)
        }
    }

    /// Spend money out of a sinking fund: lowers the bank balance and the
    /// earmarked amount together. Undo reverses both.
    func spendFromFund(id: String, amount: Double) {
        guard amount > 0,
              let bill = data.bills.first(where: { $0.id == id }),
              bill.isSinkingFund else { return }
        record(amount: -amount, title: "صرف من \(bill.name)",
               category: "مخصصات", source: "محجوز") { d in
            d.balance -= amount
            if let i = d.bills.firstIndex(where: { $0.id == id }) {
                d.bills[i].savedSoFar = max(d.bills[i].savedSoFar - amount, 0)
            }
        }
    }

    /// Auto-mode bills whose due date has arrived: deduct, log, roll.
    /// Runs on launch/foreground; each occurrence is rolled forward so it
    /// can never be charged twice. Missed periods are caught up (capped).
    func processAutoBills() {
        if processingBills || dataWarning != nil { return }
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
        if data.spendLinkKeyEnabled {
            let savedKey = Keychain.get("spendLinkKey")
            guard !savedKey.isEmpty, value("key") == savedKey else {
                showToast("رابط خصم مرفوض: المفتاح السري ناقص أو غلط")
                return
            }
        }
        guard let amountText = value("amount"),
              let amount = AmountParser.parsePositive(amountText) else { return }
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
        let recorded = record(amount: -amount, title: note, category: category,
               source: "رابط", fingerprint: "deeplink-\(fingerprint)") { d in
            d.balance -= amount
            if d.weekendConfigured {
                d.weekendAllowanceRemaining =
                    max(d.weekendAllowanceRemaining - amount, 0)
            }
            d.lastDeepLink = fingerprint
            d.lastDeepLinkAt = Date()
        }
        // record() already explained why when saving is blocked.
        guard recorded != nil else { return }
        Haptics.success()
        showToast("سجلنا مصروف \(Money.fmt(amount)) · \(note)")
    }

    // MARK: - Import (validated + confirmed) / unified export

    /// Validate structure without touching data. Rejects unrelated JSON
    /// such as `{}` — tolerant decoding alone would accept it and wipe
    /// everything. Returns a preview for the confirmation dialog.
    func validateImport(_ raw: Data) -> ImportValidation {
        guard let obj = try? JSONSerialization.jsonObject(with: raw),
              let dict = obj as? [String: Any], !dict.isEmpty else {
            return .failure("الملف غير صالح، تأكد إنه JSON بالبنية الصحيحة. ما غيّرنا شي.")
        }
        if dict["appSettings"] != nil {
            guard let seed = try? JSONDecoder().decode(SeedFile.self, from: raw),
                  let settings = seed.appSettings,
                  settings.currentBalance != nil
                    || !(seed.incomeRules ?? []).isEmpty
                    || !(seed.recurringBills ?? []).isEmpty
                    || !(seed.templates ?? []).isEmpty
                    || !(seed.debts ?? []).isEmpty
            else {
                return .failure("ملف البذرة ناقص أو غير متعلق بالتطبيق، ما غيّرنا شي.")
            }
            let bills = seed.recurringBills?.count ?? 0
            let debts = seed.debts?.count ?? 0
            return .success(ImportPreview(
                isSeed: true,
                summary: "بيانات أولية (بذرة): \(bills) فاتورة و\(debts) دين. بتستبدل إعدادات المالية والفواتير والديون الحالية. بناخذ نسخة احتياطية من بياناتك الحالية قبل الاستبدال."))
        }
        guard DataFile.isPlausibleAppData(raw),
              let decoded = try? JSONDecoder().decode(AppData.self, from: raw)
        else {
            return .failure("هذا مو ملف نسخة احتياطية من أموري، ما غيّرنا شي.")
        }
        return .success(ImportPreview(
            isSeed: false,
            summary: "نسخة احتياطية كاملة: \(decoded.transactions.count) عملية و\(decoded.debts.count) دين و\(decoded.bills.count) فاتورة. بتستبدل كل بياناتك الحالية. بناخذ نسخة احتياطية منها قبل الاستبدال."))
    }

    /// Apply a previously validated import after user confirmation.
    /// Always snapshots current data first.
    func applyImport(_ raw: Data) -> String {
        switch validateImport(raw) {
        case .failure(let message):
            return message
        case .success(let preview):
            DataFile.makePreReplaceBackup()
            DataFile.unblockSaving()
            dataWarning = nil
            if preview.isSeed {
                guard let seed = try? JSONDecoder().decode(SeedFile.self,
                                                           from: raw)
                else { return "الملف غير صالح، ما غيّرنا شي." }
                var d = data
                d.applySeed(seed)
                data = d
                DataFile.saveAndWait(d)
                processAutoBills()
                return "تم استيراد بياناتك وتفعيل المحرك. كل الأرقام قابلة للتعديل من إعدادات المالية."
            }
            guard let decoded = try? JSONDecoder().decode(AppData.self,
                                                          from: raw)
            else { return "الملف غير صالح، ما غيّرنا شي." }
            data = decoded
            DataFile.saveAndWait(decoded)
            processAutoBills()
            return "تم استرجاع النسخة الاحتياطية بنجاح."
        }
    }

    /// The one and only export format: a complete app backup.
    /// (Seed format is import-only, for first-time setup.)
    func backupExportData() -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return (try? encoder.encode(data)) ?? Data()
    }
}
