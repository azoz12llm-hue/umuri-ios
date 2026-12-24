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
    static func save(_ data: AppData) {
        if let raw = try? JSONEncoder().encode(data) {
            try? raw.write(to: url, options: [.atomic])
        }
    }
}

@MainActor
final class Store: ObservableObject {
    @Published var data: AppData {
        didSet { DataFile.save(data) }
    }

    init() {
        data = DataFile.load()
    }

    func reload() { data = DataFile.load() }

    // MARK: snapshots / transactions

    private func snapshotString() -> String {
        let snap = FinanceSnapshot(balance: data.balance, cashBalance: data.cashBalance,
                                   buffer: data.buffer, reservations: data.reservations,
                                   debts: data.debts, goals: data.goals)
        guard let raw = try? JSONEncoder().encode(snap) else { return "" }
        return raw.base64EncodedString()
    }

    /// Record a transaction. Caller mutates balances/reservations/debts AFTER
    /// calling `beginTxn`, then calls `commitTxn` — or use `record` for simple flows.
    func record(amount: Double, title: String, category: String = "عام",
                source: String = "حر", fingerprint: String = "",
                mutate: (inout AppData) -> Void) {
        let snap = snapshotString()
        var d = data
        mutate(&d)
        let txn = Txn(amount: amount, title: title, category: category, source: source,
                      balanceAfter: d.balance, fingerprint: fingerprint, snapshot: snap)
        d.transactions.append(txn)
        data = d
    }

    func addExpense(amount: Double, title: String, category: String,
                    fromCash: Bool = false, fingerprint: String = "") {
        record(amount: -amount, title: title, category: category,
               source: fromCash ? "كاش" : "حر", fingerprint: fingerprint) { d in
            if fromCash { d.cashBalance -= amount } else { d.balance -= amount }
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
        }
        d.transactions.removeSubrange(idx...)
        data = d
    }

    func hasFingerprint(_ fp: String) -> Bool {
        !fp.isEmpty && data.transactions.contains { $0.fingerprint == fp }
    }
}
