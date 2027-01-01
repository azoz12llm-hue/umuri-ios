import SwiftUI

private let quickCategories = ["مقصف ومطاعم", "بنزين ومواصلات", "تسوق",
                               "خدمات", "ديون وأقساط", "عام"]

// MARK: - One-step expense

/// Type the amount, tap a category: saved. No other fields are required.
struct QuickSpendView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var amount: Double = 0
    @State private var fromCash = false
    @State private var message = ""

    var body: some View {
        financeSheet(title: "كم انخصم؟") {
            AmountField(label: "المبلغ", value: $amount)
            Toggle("دفعتها كاش", isOn: $fromCash)
                .tint(DS.gold).foregroundStyle(DS.beige)
            Text("اضغط الفئة وتنحفظ على طول")
                .font(.caption).foregroundStyle(DS.muted)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                      spacing: 10) {
                ForEach(quickCategories, id: \.self) { category in
                    Chip(title: category) { save(category) }
                }
            }
            Button("أو الصق رسالة البنك") { pasteBankMessage() }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.gold)
            if !message.isEmpty {
                Text(message).font(.subheadline).foregroundStyle(DS.amber)
            }
        }
    }

    private func save(_ category: String) {
        guard amount > 0 else {
            message = "اكتب المبلغ أول"
            return
        }
        if let id = store.addExpense(amount: amount, title: category,
                                     category: category, fromCash: fromCash) {
            store.showToast("سجلنا \(Money.fmt(amount)) · \(category)",
                            undoTxnId: id)
            Haptics.success()
        }
        dismiss()
    }

    private func pasteBankMessage() {
        guard let parsed = SMSParser.parse(UIPasteboard.general.string ?? "") else {
            message = "ما لقينا مبلغ في اللي نسخته"
            return
        }
        if store.hasFingerprint(parsed.fingerprint) {
            message = "هذي الرسالة مسجلة من قبل"
            return
        }
        if parsed.isIncome {
            store.addIncome(amount: parsed.amount, title: parsed.merchant,
                            fingerprint: parsed.fingerprint)
            store.showToast("سجلنا إيداع \(Money.fmt(parsed.amount))")
        } else {
            store.addExpense(amount: parsed.amount, title: parsed.merchant,
                             category: CategoryClassifier.guess(from: parsed.merchant),
                             fingerprint: parsed.fingerprint)
            store.showToast("سجلنا \(Money.fmt(parsed.amount)) · \(parsed.merchant)")
        }
        Haptics.success()
        dismiss()
    }
}

// MARK: - Weekly catch-up

private struct CatchRow: Identifiable {
    let id = UUID()
    var amount: Double = 0
    var category = "عام"
}

/// Everything spent while away from the phone, then match the bank.
struct CatchUpView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var rows = [CatchRow()]
    @State private var matchBank = false
    @State private var bankBalance: Double = 0

    private var total: Double { rows.reduce(0) { $0 + $1.amount } }
    private var unexplained: Double {
        bankBalance - (store.data.balance - total)
    }

    var body: some View {
        financeSheet(title: "لحّق أسبوعك") {
            Text("سجّل اللي صرفته من الحساب وأنت بدون جوال.")
                .font(.subheadline).foregroundStyle(DS.muted)
            ForEach($rows) { $row in
                HStack(alignment: .bottom, spacing: 10) {
                    AmountField(label: "المبلغ", value: $row.amount)
                    Picker("الفئة", selection: $row.category) {
                        ForEach(quickCategories, id: \.self) { Text($0).tag($0) }
                    }
                    .tint(DS.gold)
                }
            }
            Button("+ سطر ثاني") { rows.append(CatchRow()) }
                .font(.subheadline.weight(.semibold)).foregroundStyle(DS.gold)
            Toggle("طابق مع رصيد البنك", isOn: $matchBank)
                .tint(DS.gold).foregroundStyle(DS.beige)
            if matchBank {
                AmountField(label: "رصيد البنك الحين", value: $bankBalance)
                Text("فرق ما سجلته: \(Money.fmt(unexplained))، بينسجل تسوية.")
                    .font(.caption).foregroundStyle(DS.muted)
            }
            GoldButton(title: "حفظ الكل", icon: "checkmark") { save() }
        }
        .onAppear { bankBalance = store.data.balance }
    }

    private func save() {
        let target = bankBalance
        for row in rows where row.amount > 0 {
            store.addExpense(amount: row.amount, title: row.category,
                             category: row.category)
        }
        // A zero balance is never taken as real: it means "not typed".
        if matchBank && target > 0 {
            let difference = target - store.data.balance
            if abs(difference) > 0.005 {
                store.record(amount: difference, title: "تسوية رصيد",
                             category: "تسوية", source: "تعديل") { d in
                    d.balance = target
                }
            }
        }
        Haptics.success()
        dismiss()
    }
}

// MARK: - Mine vs. what I owe

struct MineAndOwedCard: View {
    let data: AppData
    let onDetail: (FinanceDetail) -> Void

    private var owedToMe: Double {
        data.owedToMeDebts.reduce(0) { $0 + $1.remaining }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("لك").font(.headline).foregroundStyle(DS.emerald)
            line("في الحساب", data.balance, .balance)
            line("كاش", data.cashBalance, .cash)
            if owedToMe > 0 { line("سلف لك عند الناس", owedToMe, nil) }
            Divider().overlay(DS.line)
            Text("عليك").font(.headline).foregroundStyle(DS.amber)
            line("محجوز قبل الراتب", data.totalReserved, .reserved)
            line("ديونك كلها", data.totalActiveDebtRemaining, nil)
            Divider().overlay(DS.line)
            line("يبقى لك من الحساب بعد المحجوز", data.netAfterReserved, nil)
            Text("الديون ما تنخصم من هالرقم إلا لما تسددها.")
                .font(.caption).foregroundStyle(DS.muted)
        }
        .card(padding: 14)
    }

    private func line(_ title: String, _ amount: Double,
                      _ target: FinanceDetail?) -> some View {
        Button {
            if let target { onDetail(target) }
        } label: {
            HStack(spacing: 6) {
                Text(title).foregroundStyle(DS.muted)
                if target != nil {
                    Image(systemName: "chevron.left")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(DS.gold)
                }
                Spacer()
                Text(Money.fmt(amount, hide: data.hideAmounts))
                    .font(.headline).monospacedDigit()
                    .foregroundStyle(DS.beige)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - This week's prep status

struct PrepStatusCard: View {
    @EnvironmentObject var store: Store
    let onPay: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if store.data.prepDoneThisWeek {
                Label("تحضير هالأسبوع خالص، ومو محسوب في المحجوز",
                      systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.emerald)
            } else {
                Text("تحضير هالأسبوع: محجوز له \(Money.fmt(store.data.prepTemplateTotal, hide: store.data.hideAmounts))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.beige)
                HStack(spacing: 10) {
                    Chip(title: "دفعته الحين", selected: true) { onPay() }
                    Chip(title: "شيله بدون خصم") { store.skipPrep() }
                }
                Text("«بدون خصم» إذا ما عليك تحضير، أو سجلت مصاريفه من قبل.")
                    .font(.caption).foregroundStyle(DS.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14)
    }
}
