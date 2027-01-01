import UIKit
import SwiftUI

// MARK: - One-step expense (with quick chips, merchant note, SMS balance sync)

struct QuickSpendView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var amount: Double = 0
    @State private var note = ""
    @State private var fromCash = false
    @State private var message = ""
    @State private var smsBalancePrompt: Double? = nil

    private var guessedCategory: String? {
        let clean = note.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty else { return nil }
        let g = CategoryClassifier.guess(from: clean)
        return g == "عام" ? nil : g
    }

    var body: some View {
        financeSheet(title: "كم انخصم؟") {
            AmountField(label: "المبلغ", value: $amount)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach([10.0, 15.0, 20.0, 50.0, 100.0], id: \.self) { q in
                        Chip(title: "+\(Int(q))") {
                            amount = (amount.isFinite ? amount : 0) + q
                        }
                    }
                    if amount > 0 {
                        Chip(title: "تصفير") { amount = 0 }
                    }
                }
            }

            TextField("المحل أو الملاحظة (اختياري)", text: $note)
                .foregroundStyle(DS.beige)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 0.85))

            Toggle("دفعتها كاش", isOn: $fromCash)
                .tint(DS.gold).foregroundStyle(DS.beige)

            Text("اضغط الفئة وتنحفظ على طول")
                .font(.caption).foregroundStyle(DS.muted)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                      spacing: 10) {
                ForEach(AppCategories.quick, id: \.self) { category in
                    let isSuggested = guessedCategory == category
                    Button {
                        Haptics.tap()
                        save(category)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: AppCategories.icon(for: category))
                                .font(.caption)
                            Text(category)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .padding(.horizontal, 10)
                        .background(Capsule().fill(isSuggested ? DS.gold : DS.surface))
                        .foregroundStyle(isSuggested ? DS.onGold : DS.beige)
                        .overlay(Capsule().stroke(isSuggested ? Color.clear : DS.line, lineWidth: 0.85))
                    }
                    .buttonStyle(.plain)
                }
            }

            Button("أو الصق رسالة البنك") { pasteBankMessage() }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.gold)

            if let bankBal = smsBalancePrompt {
                VStack(alignment: .leading, spacing: 8) {
                    Text("رصيد البنك بالرسالة \(Money.fmt(bankBal)) ورصيدك بالتطبيق \(Money.fmt(store.data.balance)).")
                        .font(.caption).foregroundStyle(DS.beige)
                    HStack(spacing: 10) {
                        Chip(title: "طابق رصيد التطبيق الآن", selected: true) {
                            let diff = bankBal - store.data.balance
                            if abs(diff) > 0.005 {
                                store.record(amount: diff, title: "مطابقة رصيد رسالة البنك",
                                             category: "تسوية", source: "تعديل") { d in
                                    d.balance = bankBal
                                }
                            }
                            Haptics.success()
                            store.showToast("طابقنا الرصيد على \(Money.fmt(bankBal))")
                            dismiss()
                        }
                        Chip(title: "تجاهل") { dismiss() }
                    }
                }
                .noticeCard(padding: 12)
            }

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
        let cleanNote = note.trimmingCharacters(in: .whitespaces)
        let title = cleanNote.isEmpty ? category : cleanNote
        if let id = store.addExpense(amount: amount, title: title,
                                     category: category, fromCash: fromCash) {
            store.showToast("سجلنا \(Money.fmt(amount)) · \(title)",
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
        let txnId: UUID?
        if parsed.isIncome {
            txnId = store.record(amount: parsed.amount, title: parsed.merchant,
                                 category: "دخل", source: "حر",
                                 fingerprint: parsed.fingerprint) { d in
                d.balance += parsed.amount
            }
            store.showToast("سجلنا إيداع \(Money.fmt(parsed.amount))",
                            undoTxnId: txnId)
        } else {
            txnId = store.addExpense(
                amount: parsed.amount, title: parsed.merchant,
                category: CategoryClassifier.guess(from: parsed.merchant),
                fingerprint: parsed.fingerprint)
            store.showToast("سجلنا \(Money.fmt(parsed.amount)) · \(parsed.merchant)",
                            undoTxnId: txnId)
        }
        Haptics.success()
        if let bankBal = parsed.remainingBalance,
           abs(bankBal - store.data.balance) > 1.0 {
            smsBalancePrompt = bankBal
        } else {
            dismiss()
        }
    }
}

// MARK: - Weekly catch-up

private struct CatchRow: Identifiable {
    let id = UUID()
    var amount: Double = 0
    var note: String = ""
    var category = "عام"
}

/// Everything spent while away from the phone, then match the bank.
struct CatchUpView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var rows = [CatchRow()]
    @State private var lastWeekOnly = true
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

            Toggle("مصاريف الأسبوع الماضي (لا تخصم من ويكند هالأسبوع)", isOn: $lastWeekOnly)
                .tint(DS.gold).foregroundStyle(DS.beige)

            ForEach($rows) { $row in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .bottom, spacing: 8) {
                        AmountField(label: "المبلغ", value: $row.amount)
                        Picker("الفئة", selection: $row.category) {
                            ForEach(AppCategories.all, id: \.self) { Text($0).tag($0) }
                        }
                        .tint(DS.gold)
                        if rows.count > 1 {
                            Button(role: .destructive) {
                                rows.removeAll { $0.id == row.id }
                            } label: {
                                Image(systemName: "trash")
                                    .padding(10)
                            }
                        }
                    }
                    TextField("ملاحظة قصيرة (اختياري)", text: $row.note)
                        .font(.caption)
                        .foregroundStyle(DS.beige)
                        .padding(9)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                            .fill(DS.surface2))
                }
                .card(padding: 12)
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
        let txDate = lastWeekOnly
            ? (Calendar.current.date(byAdding: .day, value: -3, to: Date()) ?? Date())
            : Date()
        for row in rows where row.amount > 0 {
            let cleanNote = row.note.trimmingCharacters(in: .whitespaces)
            store.addExpense(
                amount: row.amount,
                title: cleanNote.isEmpty ? row.category : cleanNote,
                category: row.category,
                date: txDate,
                deductWeekend: !lastWeekOnly)
        }
        if matchBank && target >= 0 {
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
