import UIKit
import SwiftUI

private func sheetScreen<Content: View>(title: String,
                                        @ViewBuilder content: () -> Content) -> some View {
    NavigationStack {
        ScrollView {
            VStack(spacing: 16) { content() }
                .padding(16)
        }
        .screenBG()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Custom expense / income

struct CustomTxnView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var isIncome = false
    @State private var title = ""
    @State private var amount: Double = 0
    @State private var category = "عام"
    @State private var source = 0   // 0 free, 1 cash, 2 reservation
    @State private var reservationId: UUID? = nil

    private let categories = ["عام", "بنزين ومواصلات", "مقصف ومطاعم", "خدمات",
                              "محجوزات", "ديون وأقساط", "تسوق"]

    var body: some View {
        sheetScreen(title: "عملية جديدة") {
            Picker("النوع", selection: $isIncome) {
                Text("مصروف").tag(false)
                Text("إيداع").tag(true)
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 6) {
                Text("الوصف").font(.caption).foregroundStyle(DS.muted)
                TextField("وش العملية؟", text: $title)
                    .foregroundStyle(DS.beige).padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
            }
            AmountField(label: "المبلغ بالريال", value: $amount)

            if !isIncome {
                VStack(alignment: .leading, spacing: 8) {
                    Text("الفئة").font(.caption).foregroundStyle(DS.muted)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(categories, id: \.self) { c in
                                Chip(title: c, selected: category == c) { category = c }
                            }
                        }
                    }
                }
                Picker("مصدر الخصم", selection: $source) {
                    Text("الرصيد الحر").tag(0)
                    Text("الكاش").tag(1)
                    Text("بند محجوز").tag(2)
                }
                .pickerStyle(.segmented)

                if source == 2 {
                    let open = store.data.reservations.filter { !$0.spent }
                    if open.isEmpty {
                        Text("ما عندك بنود محجوزة مفتوحة.")
                            .font(.subheadline).foregroundStyle(DS.muted)
                    } else {
                        VStack(spacing: 8) {
                            ForEach(open) { r in
                                Button {
                                    reservationId = r.id
                                    amount = r.amount
                                    if title.isEmpty { title = r.title }
                                } label: {
                                    HStack {
                                        Text(r.title).foregroundStyle(DS.beige)
                                        Spacer()
                                        Text(Money.fmt(r.amount)).monospacedDigit()
                                            .foregroundStyle(DS.muted)
                                        if reservationId == r.id {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(DS.gold)
                                        }
                                    }
                                    .padding(12)
                                    .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            GoldButton(title: "تسجيل", icon: "checkmark") { save() }
        }
    }

    private func save() {
        guard amount > 0 else { return }
        let clean = title.trimmingCharacters(in: .whitespaces)
        if isIncome {
            store.addIncome(amount: amount, title: clean.isEmpty ? "إيداع" : clean)
        } else if source == 1 {
            store.addExpense(amount: amount, title: clean.isEmpty ? "مصروف كاش" : clean,
                             category: category, fromCash: true)
        } else if source == 2, let rid = reservationId {
            store.record(amount: -amount,
                         title: clean.isEmpty ? "صرف محجوز" : clean,
                         category: category, source: "محجوز") { d in
                d.balance -= amount
                if let i = d.reservations.firstIndex(where: { $0.id == rid }) {
                    d.reservations[i].spent = true
                }
            }
        } else {
            store.addExpense(amount: amount, title: clean.isEmpty ? "مصروف" : clean,
                             category: category)
        }
        Haptics.success()
        dismiss()
    }
}

// MARK: - What-if simulator

struct WhatIfView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var amount: Double = 100

    private var data: AppData { store.data }
    private var newFree: Double { data.freeBalance - amount }
    private var newCap: Double { newFree / Double(data.daysToSalary()) }
    private var newRisk: RiskLevel {
        data.risk(free: newFree, cap: newCap, bal: data.balance - amount)
    }

    var body: some View {
        sheetScreen(title: "لو شريت؟") {
            VStack(alignment: .leading, spacing: 12) {
                Text("جرّب مبلغ الشراء وشوف أثره قبل ما تدفع")
                    .font(.subheadline).foregroundStyle(DS.muted)
                AmountField(label: "مبلغ الشراء", value: $amount)
                Slider(value: $amount, in: 0...max(data.balance, 500), step: 5)
                    .tint(DS.gold)
                HStack(spacing: 12) {
                    StatBlock(label: "سقفك الحين",
                              value: Money.fmt(data.dailyCap, hide: data.hideAmounts))
                    Image(systemName: "arrow.left").foregroundStyle(DS.muted)
                    StatBlock(label: "بيصير",
                              value: Money.fmt(newCap, hide: data.hideAmounts),
                              color: DS.riskColor(newRisk))
                }
                HStack(spacing: 8) {
                    Image(systemName: "shield.fill")
                        .foregroundStyle(DS.riskColor(newRisk))
                    Text("مؤشر الخطر بيصير: \(newRisk.title)")
                        .foregroundStyle(DS.beige)
                    Spacer()
                }
                if !data.goals.isEmpty {
                    Divider().overlay(DS.line)
                    ForEach(data.goals) { goal in
                        let delay = data.dailyCap > 0
                            ? Int(ceil(amount / max(data.dailyCap, 1))) : 0
                        HStack {
                            Text("هدف \(goal.name)").foregroundStyle(DS.beige)
                            Spacer()
                            Text(delay > 0 ? "يتأخر تقريباً \(delay) يوم" : "بدون تأخير")
                                .font(.subheadline).foregroundStyle(DS.muted)
                        }
                    }
                }
            }
            .card()

            GoldButton(title: "نفّذ الشراء فعلياً", icon: "cart.fill") {
                guard amount > 0 else { return }
                store.addExpense(amount: amount, title: "شراء", category: "تسوق")
                Haptics.success()
                dismiss()
            }
            Text("أو أجلّها لبعد الراتب لو سقفك بيطيح تحت 20.")
                .font(.caption).foregroundStyle(DS.muted)
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Bank SMS paste

struct SMSPasteView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var text = ""
    @State private var result: SMSResult? = nil
    @State private var failed = false

    var body: some View {
        sheetScreen(title: "لصق رسالة البنك") {
            VStack(alignment: .leading, spacing: 12) {
                Text("الصق رسالة عملية الشراء أو السحب، ونستخرج المبلغ والتاجر.")
                    .font(.subheadline).foregroundStyle(DS.muted)
                TextEditor(text: $text)
                    .frame(minHeight: 130)
                    .foregroundStyle(DS.beige)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
                HStack(spacing: 10) {
                    Button("لصق من الحافظة") {
                        text = UIPasteboard.general.string ?? ""
                        analyze()
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(DS.gold)
                    Spacer()
                    Button("تحليل") { analyze() }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(DS.gold)
                }
            }
            .card()

            if failed {
                EmptyState(icon: "questionmark.circle",
                           title: "ما قدرنا نقرأ المبلغ",
                           message: "تأكد إن الرسالة فيها مبلغ بصيغة SAR أو ريال أو ر.س.")
            }

            if let r = result {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        StatBlock(label: "المبلغ", value: Money.fmt(r.amount), color: DS.gold)
                        StatBlock(label: "التاجر", value: r.merchant)
                    }
                    if store.hasFingerprint(r.fingerprint) {
                        Label("هذي العملية مسجلة من قبل، ما بنكررها",
                              systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline).foregroundStyle(DS.amber)
                    } else {
                        GoldButton(title: "خصم وتسجيل", icon: "checkmark") {
                            store.addExpense(amount: r.amount, title: r.merchant,
                                             category: "عام", fingerprint: r.fingerprint)
                            Haptics.success()
                            dismiss()
                        }
                    }
                }
                .card()
            }
        }
    }

    private func analyze() {
        result = SMSParser.parse(text)
        failed = result == nil && !text.isEmpty
    }
}

// MARK: - Presets editor

struct PresetsEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss

    var body: some View {
        sheetScreen(title: "مبالغ الخصم السريع") {
            ForEach(Array(store.data.presets.enumerated()), id: \.element.id) { pair in
                HStack(spacing: 12) {
                    Image(systemName: pair.element.icon).foregroundStyle(DS.gold)
                        .frame(width: 30)
                    Text(pair.element.title).foregroundStyle(DS.beige)
                    Spacer()
                    AmountField(label: "ريال", value: Binding(
                        get: { store.data.presets[pair.offset].amount },
                        set: { store.data.presets[pair.offset].amount = $0 }))
                        .frame(width: 130)
                }
                .card(padding: 14)
            }
            GoldButton(title: "تم", icon: "checkmark") { dismiss() }
        }
    }
}

// MARK: - Debts

struct DebtsSection: View {
    @EnvironmentObject var store: Store
    @State private var showAdd = false

    var body: some View {
        let active = store.data.debts.filter { !$0.isCompleted }
        let done = store.data.debts.filter { $0.isCompleted }
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "الديون والأقساط", actionTitle: "دين جديد") { showAdd = true }
            if store.data.debts.isEmpty {
                EmptyState(icon: "creditcard",
                           title: "ما عندك ديون مسجلة",
                           message: "أضف أي دين أو قسط، وتابعه لين يتصفر وينحفظ بسجل المنتهية.")
            }
            ForEach(active) { debt in
                NavigationLink {
                    DebtDetailView(debtId: debt.id)
                        .environmentObject(store)
                } label: {
                    DebtRow(debt: debt, hide: store.data.hideAmounts)
                }
                .buttonStyle(.plain)
            }
            if !done.isEmpty {
                Text("ديون منتهية").font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.muted)
                ForEach(done) { debt in
                    NavigationLink {
                        DebtDetailView(debtId: debt.id)
                            .environmentObject(store)
                    } label: {
                        DebtRow(debt: debt, hide: store.data.hideAmounts)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(isPresented: $showAdd) {
            DebtEditView(debt: nil)
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.dark)
        }
    }
}

struct DebtRow: View {
    let debt: Debt
    let hide: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: debt.isCompleted ? "checkmark.seal.fill" : "creditcard.fill")
                    .foregroundStyle(debt.isCompleted ? DS.emerald : DS.gold)
                Text(debt.name).font(.headline).foregroundStyle(DS.beige)
                if debt.owedToMe {
                    Text("لي عنده").font(.caption.weight(.bold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(DS.emerald.opacity(0.2)))
                        .foregroundStyle(DS.emerald)
                }
                Spacer()
                Text(debt.isCompleted ? "منتهي"
                     : "المتبقي \(Money.fmt(debt.remaining, hide: hide))")
                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(debt.isCompleted ? DS.emerald : DS.beige)
            }
            ProgressView(value: debt.progress)
                .tint(debt.isCompleted ? DS.emerald : DS.gold)
            HStack {
                Text("سددت \(Money.fmt(debt.paid, hide: hide)) من \(Money.fmt(debt.total, hide: hide))")
                Spacer()
                if !debt.isCompleted && debt.monthsLeft > 0 {
                    Text("يخلص بعد \(debt.monthsLeft) قسط تقريباً")
                }
            }
            .font(.caption).foregroundStyle(DS.muted)
        }
        .card(padding: 14)
    }
}

struct DebtDetailView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let debtId: UUID
    @State private var payment: Double = 0
    @State private var showEdit = false

    private var debt: Debt? { store.data.debts.first { $0.id == debtId } }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let debt {
                    DebtRow(debt: debt, hide: store.data.hideAmounts)

                    if debt.isCompleted {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("هذا الدين منتهي ومحفوظ", systemImage: "checkmark.seal.fill")
                                .font(.headline).foregroundStyle(DS.emerald)
                            if let done = debt.completedAt {
                                Text("انتهى بتاريخ \(done.formatted(date: .long, time: .omitted))")
                                    .foregroundStyle(DS.beige)
                                Text("أخذ منك \(max(Calendar.current.dateComponents([.day], from: debt.createdAt, to: done).day ?? 0, 0)) يوم، ومجموع ما سددته \(Money.fmt(debt.paid, hide: store.data.hideAmounts)).")
                                    .font(.subheadline).foregroundStyle(DS.muted)
                            }
                            Button("إعادة فتح الدين") {
                                if let i = index() { store.data.debts[i].completedAt = nil }
                            }
                            .foregroundStyle(DS.gold)
                        }
                        .card()
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle(title: "تسجيل دفعة")
                            AmountField(label: "مبلغ الدفعة", value: $payment)
                            if debt.installment > 0 {
                                Chip(title: "القسط \(Money.fmt(debt.installment))") {
                                    payment = min(debt.installment, debt.remaining)
                                }
                            }
                            GoldButton(title: "سدد", icon: "checkmark") { pay(debt) }
                        }
                        .card()
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(title: "سجل الدفعات")
                        if debt.payments.isEmpty {
                            Text("ما فيه دفعات بعد.").foregroundStyle(DS.muted)
                        } else {
                            ForEach(debt.payments.reversed()) { p in
                                HStack {
                                    Text(p.date.formatted(date: .abbreviated, time: .omitted))
                                        .foregroundStyle(DS.muted)
                                    Spacer()
                                    Text(Money.fmt(p.amount, hide: store.data.hideAmounts))
                                        .monospacedDigit().foregroundStyle(DS.beige)
                                }
                                .padding(.vertical, 6)
                                Divider().overlay(DS.line)
                            }
                        }
                    }
                    .card(padding: 14)

                    HStack(spacing: 12) {
                        Button("تعديل الدين") { showEdit = true }
                            .foregroundStyle(DS.gold)
                        Spacer()
                        Button("حذف", role: .destructive) {
                            store.data.debts.removeAll { $0.id == debtId }
                            dismiss()
                        }
                    }
                } else {
                    EmptyState(icon: "creditcard", title: "الدين غير موجود",
                               message: "يمكن انحذف.")
                }
            }
            .padding(16)
        }
        .screenBG()
        .navigationTitle(debt?.name ?? "دين")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showEdit) {
            DebtEditView(debt: debt)
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.dark)
        }
    }

    private func index() -> Int? {
        store.data.debts.firstIndex { $0.id == debtId }
    }

    private func pay(_ debt: Debt) {
        guard payment > 0 else { return }
        let amount = min(payment, debt.remaining)
        if debt.owedToMe {
            store.record(amount: amount, title: "استلمت من \(debt.name)",
                         category: "ديون وأقساط", source: "دين") { d in
                d.balance += amount
                applyPayment(&d, amount: amount)
            }
        } else {
            store.record(amount: -amount, title: "سداد \(debt.name)",
                         category: "ديون وأقساط", source: "دين") { d in
                d.balance -= amount
                applyPayment(&d, amount: amount)
            }
        }
        payment = 0
        Haptics.success()
    }

    private func applyPayment(_ d: inout AppData, amount: Double) {
        guard let i = d.debts.firstIndex(where: { $0.id == debtId }) else { return }
        d.debts[i].payments.append(DebtPayment(amount: amount))
        if d.debts[i].remaining <= 0.005 {
            d.debts[i].completedAt = Date()
        }
    }
}

struct DebtEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let debt: Debt?
    @State private var name = ""
    @State private var total: Double = 0
    @State private var installment: Double = 0
    @State private var dueDay: Int = 26
    @State private var owedToMe = false
    @State private var note = ""

    var body: some View {
        sheetScreen(title: debt == nil ? "دين جديد" : "تعديل الدين") {
            VStack(alignment: .leading, spacing: 6) {
                Text("لمين؟ (شخص أو شركة)").font(.caption).foregroundStyle(DS.muted)
                TextField("الاسم", text: $name)
                    .foregroundStyle(DS.beige).padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
            }
            AmountField(label: "إجمالي الدين", value: $total)
            AmountField(label: "القسط الشهري (اختياري)", value: $installment)
            Stepper("يوم الاستحقاق: \(dueDay)", value: $dueDay, in: 1...28)
                .foregroundStyle(DS.beige)
            Toggle("هذا المبلغ لي عند غيري", isOn: $owedToMe)
                .tint(DS.gold)
                .foregroundStyle(DS.beige)
            VStack(alignment: .leading, spacing: 6) {
                Text("ملاحظة").font(.caption).foregroundStyle(DS.muted)
                TextField("اختياري", text: $note)
                    .foregroundStyle(DS.beige).padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
            }
            GoldButton(title: "حفظ", icon: "checkmark") {
                let clean = name.trimmingCharacters(in: .whitespaces)
                guard !clean.isEmpty, total > 0 else { return }
                if let debt, let i = store.data.debts.firstIndex(where: { $0.id == debt.id }) {
                    store.data.debts[i].name = clean
                    store.data.debts[i].total = total
                    store.data.debts[i].installment = installment
                    store.data.debts[i].dueDay = dueDay
                    store.data.debts[i].owedToMe = owedToMe
                    store.data.debts[i].note = note
                } else {
                    store.data.debts.append(Debt(name: clean, total: total,
                                                 installment: installment, dueDay: dueDay,
                                                 owedToMe: owedToMe, note: note))
                }
                dismiss()
            }
        }
        .onAppear {
            if let debt {
                name = debt.name; total = debt.total
                installment = debt.installment; dueDay = debt.dueDay
                owedToMe = debt.owedToMe; note = debt.note
            }
        }
    }
}
