import UIKit
import SwiftUI

private func sheetScreen<Content: View>(title: String,
                                        @ViewBuilder content: () -> Content) -> some View {
    NavigationStack {
        ScrollView {
            VStack(spacing: 16) { content() }
                .padding(16)
        }
        .keyboardDone()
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
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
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
                                    .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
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
    private var newNet: Double { data.netAfterReserved - amount }
    private var newSafe: Double {
        if data.weekendConfigured {
            return min(max(data.weekendAllowanceRemaining - amount, 0),
                       max(newNet, 0))
        }
        return max(newNet - data.buffer, 0)
    }
    private var newSurplus: Double { newNet - newSafe }
    private var newFree: Double { data.freeBalance - amount }
    private var newCap: Double { newFree / Double(max(data.daysToSalary(), 1)) }
    private var newRisk: RiskLevel {
        data.risk(free: newFree, cap: newCap, bal: data.balance - amount)
    }

    var body: some View {
        sheetScreen(title: "يمدي ولا لا؟") {
            VStack(alignment: .leading, spacing: 14) {
                Text("جرّب المبلغ وشوف أثره قبل ما تصرف، بدون ما يمس بياناتك.")
                    .font(.subheadline).foregroundStyle(DS.muted)
                AmountField(label: "المبلغ اللي تفكر فيه", value: $amount, allowNegative: false)
                let upper = SliderRange.upperBound(value: amount, max: max(data.balance, 500))
                Slider(value: Binding(
                    get: { SliderRange.clamp(amount, max: upper) },
                    set: { amount = SliderRange.clamp($0, max: upper) }),
                       in: 0...upper,
                       step: SliderRange.safeStep(rangeUpper: upper, preferred: 5))
                    .tint(DS.gold)

                compareRow(title: "المتاح للويكند واليوميات",
                           before: data.safeAvailable, after: newSafe)
                compareRow(title: "الفائض للديون والأمان",
                           before: data.surplusCarried, after: newSurplus)
                if let first = data.firstPriorityDebt {
                    compareRow(title: "تغطية أول دين: " + first.name,
                               before: min(data.surplusCarried, first.remaining),
                               after: min(newSurplus, first.remaining))
                    Text("المتبقي من الدين " + Money.fmt(first.remaining, hide: data.hideAmounts)
                         + (newSurplus >= first.remaining
                            ? "، والفائض بعد الصرف يكفيه."
                            : "، والفائض بعد الصرف ما يكفيه كامل."))
                        .font(.caption).foregroundStyle(DS.muted)
                }
                compareRow(title: "رصيد الأمان المستهدف",
                           before: min(max(data.netAfterReserved, 0), data.buffer),
                           after: min(max(newNet, 0), data.buffer))

                HStack(spacing: 8) {
                    Image(systemName: "shield.fill")
                        .foregroundStyle(DS.riskColor(newRisk))
                    Text("سقفك اليومي بيصير " + Money.fmt(newCap, hide: data.hideAmounts)
                         + " · " + newRisk.title)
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

            GoldButton(title: "نفّذ الصرف فعلياً", icon: "cart.fill") {
                guard amount > 0 else { return }
                store.addExpense(amount: amount, title: "شراء", category: "تسوق")
                Haptics.success()
                dismiss()
            }
            Text("أو أجلّها لبعد الراتب لو المتاح بيطيح.")
                .font(.caption).foregroundStyle(DS.muted)
                .multilineTextAlignment(.center)
        }
    }

    private func compareRow(title: String, before: Double, after: Double) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundStyle(DS.muted)
                Text(Money.fmt(before, hide: data.hideAmounts))
                    .font(.headline).monospacedDigit().foregroundStyle(DS.beige)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "arrow.left").foregroundStyle(DS.muted)
            VStack(alignment: .leading, spacing: 2) {
                Text("بعد").font(.caption).foregroundStyle(DS.muted)
                Text(Money.fmt(after, hide: data.hideAmounts))
                    .font(.headline).monospacedDigit()
                    .foregroundStyle(after >= 0 ? DS.emerald : DS.red)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
    @State private var syncBankBalance = true

    var body: some View {
        sheetScreen(title: "لصق رسالة البنك") {
            VStack(alignment: .leading, spacing: 12) {
                Text("الصق رسالة الشراء أو السحب أو الإيداع، ونستخرج المبلغ والجهة ونوع العملية.")
                    .font(.subheadline).foregroundStyle(DS.muted)
                TextEditor(text: $text)
                    .frame(minHeight: 130)
                    .foregroundStyle(DS.beige)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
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
                        StatBlock(label: r.isIncome ? "مبلغ الإيداع" : "المبلغ",
                                  value: Money.fmt(r.amount), color: DS.gold)
                        StatBlock(label: r.isIncome ? "الجهة" : "التاجر",
                                  value: r.merchant)
                        StatBlock(label: "الفئة المقترحة",
                                  value: r.isIncome ? "دخل"
                                      : CategoryClassifier.guess(from: r.merchant))
                    }
                    Label(r.isIncome ? "هذي عملية إيداع، بتنسجل دخلاً مو مصروفاً"
                                     : "هذي عملية خصم، بتنسجل مصروفاً",
                          systemImage: r.isIncome ? "arrow.down.circle.fill"
                                                  : "arrow.up.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(r.isIncome ? DS.emerald : DS.orange)
                    if store.hasFingerprint(r.fingerprint) {
                        Label("هذي العملية مسجلة من قبل، ما بنكررها",
                              systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline).foregroundStyle(DS.amber)
                    } else {
                        if let bankBal = r.remainingBalance {
                            let projected = store.data.balance + (r.isIncome ? r.amount : -r.amount)
                            if abs(bankBal - projected) > 1.0 {
                                Toggle("طابق رصيد الحساب مع رصيد البنك (\(Money.fmt(bankBal)))",
                                       isOn: $syncBankBalance)
                                    .tint(DS.gold)
                                    .font(.subheadline)
                                    .foregroundStyle(DS.beige)
                            } else {
                                Label("رصيد البنك بالرسالة \(Money.fmt(bankBal)) مطابق",
                                      systemImage: "checkmark.circle.fill")
                                    .font(.caption).foregroundStyle(DS.emerald)
                            }
                        }
                        GoldButton(title: r.isIncome ? "تسجيل الإيداع"
                                                     : "خصم وتسجيل",
                                   icon: "checkmark") {
                            let txnId: UUID?
                            if r.isIncome {
                                txnId = store.record(amount: r.amount,
                                                     title: r.merchant,
                                                     category: "دخل",
                                                     source: "حر",
                                                     fingerprint: r.fingerprint) { d in
                                    d.balance += r.amount
                                }
                            } else {
                                txnId = store.addExpense(
                                    amount: r.amount, title: r.merchant,
                                    category: CategoryClassifier
                                        .guess(from: r.merchant),
                                    fingerprint: r.fingerprint)
                            }
                            if let bankBal = r.remainingBalance,
                               syncBankBalance,
                               abs(bankBal - store.data.balance) > 1.0 {
                                let diff = bankBal - store.data.balance
                                store.record(amount: diff,
                                             title: "مطابقة رصيد رسالة البنك",
                                             category: "تسوية", source: "تعديل") { d in
                                    d.balance = bankBal
                                }
                            }
                            if let txnId {
                                store.showToast("سجلنا \(Money.fmt(r.amount)) · \(r.merchant)",
                                                undoTxnId: txnId)
                            }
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
    @State private var extraMonthly: Double = 0

    private var data: AppData { store.data }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            freedomCard
            SectionTitle(title: "الديون النشطة", actionTitle: "دين جديد") {
                showAdd = true
            }
            if data.activeDebts.isEmpty && data.deferredDebts.isEmpty
                && data.completedDebts.isEmpty && data.owedToMeDebts.isEmpty {
                EmptyState(icon: "creditcard",
                           title: "ما عندك ديون مسجلة",
                           message: "أضف أي دين، وتابعه بالأولوية لين يتصفر وينتقل للأرشيف.")
            }
            ForEach(data.activeDebts) { debt in
                debtLink(debt)
            }
            if !data.owedToMeDebts.isEmpty {
                Text("لي عند غيري").font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.muted)
                ForEach(data.owedToMeDebts) { debt in
                    debtLink(debt)
                }
            }
            if !data.deferredDebts.isEmpty {
                DisclosureGroup {
                    VStack(spacing: 10) {
                        ForEach(data.deferredDebts) { debt in
                            debtLink(debt)
                        }
                    }
                    .padding(.top, 10)
                } label: {
                    Label("ديون مؤجلة (\(data.deferredDebts.count))",
                          systemImage: "clock.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DS.beige)
                }
                .tint(DS.gold)
                .card(padding: 14)
            }
            if !data.completedDebts.isEmpty {
                DisclosureGroup {
                    VStack(spacing: 10) {
                        ForEach(data.completedDebts) { debt in
                            debtLink(debt)
                        }
                    }
                    .padding(.top, 10)
                } label: {
                    Label("الأرشيف / الديون المسددة (\(data.completedDebts.count))",
                          systemImage: "checkmark.seal.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DS.emerald)
                }
                .tint(DS.gold)
                .card(padding: 14)
            }
        }
        .sheet(isPresented: $showAdd) {
            financeSheetWrap(store: store) { DebtEditView(debt: nil) }
        }
    }

    private func debtLink(_ debt: Debt) -> some View {
        NavigationLink {
            DebtDetailView(debtId: debt.id)
                .environmentObject(store)
        } label: {
            DebtRow(debt: debt, hide: data.hideAmounts)
        }
        .buttonStyle(.plain)
    }

    private var freedomCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("التحرر من الديون", systemImage: "flag.fill")
                    .font(.headline).foregroundStyle(DS.beige)
                Spacer()
                Text("\(Int(data.debtFreedomProgress * 100))٪")
                    .font(.headline).monospacedDigit().foregroundStyle(DS.gold)
            }
            TacticalProgressBar(value: data.debtFreedomProgress, tint: DS.emerald, height: 9)
            HStack(spacing: 12) {
                StatBlock(label: "المتبقي عليك",
                          value: Money.fmt(data.totalActiveDebtRemaining,
                                           hide: data.hideAmounts),
                          color: DS.amber)
                StatBlock(label: "سددت لين الحين",
                          value: Money.fmt(data.totalDebtPaid,
                                           hide: data.hideAmounts),
                          color: DS.emerald)
            }
            if data.totalActiveDebtRemaining <= 0.005 {
                Text("صفر ديون، ما عليك شي.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.emerald)
            } else if let date = data.estimatedDebtFreeDate {
                Text("بمتوسط سدادك الحالي توصل صفر ديون حول "
                     + date.formatted(.dateTime.month(.wide).year()) + ".")
                    .font(.subheadline).foregroundStyle(DS.muted)
            } else {
                Text("تاريخ التحرر غير محدد بعد، يظهر بعد ما تسجل دفعات.")
                    .font(.subheadline).foregroundStyle(DS.muted)
            }
            if data.totalActiveDebtRemaining > 0.005 {
                Divider().overlay(DS.line)
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("زيادة شهرية").foregroundStyle(DS.beige)
                            Spacer()
                            Text(Money.fmt(extraMonthly, hide: data.hideAmounts))
                                .font(.headline).monospacedDigit()
                                .foregroundStyle(DS.gold)
                        }
                        Slider(value: $extraMonthly, in: 0...2000, step: 50)
                            .tint(DS.gold)
                        Text(freedomSimulationText)
                            .font(.subheadline).foregroundStyle(DS.muted)
                    }
                    .padding(.top, 10)
                } label: {
                    Label("لو زدت السداد الشهري؟", systemImage: "gauge.with.needle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DS.beige)
                }
                .tint(DS.gold)
            }
        }
        .card()
    }

    private var freedomSimulationText: String {
        let remaining = data.totalActiveDebtRemaining
        let pace = data.monthlyDebtPaymentPace
        let boosted = pace + extraMonthly
        if boosted <= 0 {
            return "حرّك المنزلق وشوف أثر الزيادة على تاريخ تحررك."
        }
        let boostedMonths = Int(ceil(remaining / boosted))
        let boostedDate = Calendar.current
            .date(byAdding: .month, value: boostedMonths, to: Date()) ?? Date()
        let dateText = boostedDate.formatted(.dateTime.month(.wide).year())
        if pace <= 0 {
            return "بزيادة \(Money.fmt(extraMonthly, hide: data.hideAmounts)) شهرياً تخلص بعد \(boostedMonths) شهر، حول \(dateText)."
        }
        let currentMonths = Int(ceil(remaining / pace))
        let saved = max(currentMonths - boostedMonths, 0)
        if saved == 0 {
            return "هذي الزيادة ما تقدم تاريخك، تخلص حول \(dateText) مثل وتيرتك الحالية."
        }
        return "توفر \(saved) شهر، وتتحرر حول \(dateText) بدل وتيرتك الحالية."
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
            TacticalProgressBar(
                value: debt.progress,
                tint: debt.isCompleted ? DS.emerald : DS.gold,
                height: 7)
            HStack {
                Text("سددت \(Money.fmt(debt.paid, hide: hide)) من \(Money.fmt(debt.total, hide: hide))")
                if let priority = debt.priority, !debt.isCompleted {
                    Text("أولوية \(priority)")
                }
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
    @State private var confirmDelete = false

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
                                if let i = index() {
                                    store.data.debts[i].completedAt = nil
                                    store.data.debts[i].status = "active"
                                }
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
                            confirmDelete = true
                        }
                        .confirmationDialog("حذف دين \(debt.name)؟",
                                            isPresented: $confirmDelete,
                                            titleVisibility: .visible) {
                            Button("احذفه", role: .destructive) {
                                store.data.debts.removeAll { $0.id == debtId }
                                dismiss()
                            }
                            Button("إلغاء", role: .cancel) {}
                        } message: {
                            Text("بينحذف الدين وسجل دفعاته نهائياً من التطبيق.")
                        }
                    }
                } else {
                    EmptyState(icon: "creditcard", title: "الدين غير موجود",
                               message: "يمكن انحذف.")
                }
            }
            .padding(16)
        }
        .keyboardDone()
        .screenBG()
        .navigationTitle(debt?.name ?? "دين")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showEdit) {
            DebtEditView(debt: debt)
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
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
            d.debts[i].status = "completed"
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
    @State private var priority: Int = 1
    @State private var status = "active"
    @State private var hasDueDate = false
    @State private var dueDate = Date()

    var body: some View {
        sheetScreen(title: debt == nil ? "دين جديد" : "تعديل الدين") {
            VStack(alignment: .leading, spacing: 6) {
                Text("لمين؟ (شخص أو شركة)").font(.caption).foregroundStyle(DS.muted)
                TextField("الاسم", text: $name)
                    .foregroundStyle(DS.beige).padding(12)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
            }
            AmountField(label: "إجمالي الدين", value: $total)
            AmountField(label: "القسط الشهري (اختياري)", value: $installment)
            Stepper("يوم الاستحقاق: \(dueDay)", value: $dueDay, in: 1...28)
                .foregroundStyle(DS.beige)
            Stepper("الأولوية: \(priority)", value: $priority, in: 1...20)
                .foregroundStyle(DS.beige)
            Picker("الحالة", selection: $status) {
                Text("نشط").tag("active")
                Text("مؤجل").tag("deferred")
            }
            .pickerStyle(.segmented)
            Toggle("له تاريخ استحقاق", isOn: $hasDueDate)
                .tint(DS.gold).foregroundStyle(DS.beige)
            if hasDueDate {
                DatePicker("تاريخ الاستحقاق", selection: $dueDate,
                           displayedComponents: [.date])
                    .foregroundStyle(DS.beige)
            }
            Toggle("هذا المبلغ لي عند غيري", isOn: $owedToMe)
                .tint(DS.gold)
                .foregroundStyle(DS.beige)
            VStack(alignment: .leading, spacing: 6) {
                Text("ملاحظة").font(.caption).foregroundStyle(DS.muted)
                TextField("اختياري", text: $note)
                    .foregroundStyle(DS.beige).padding(12)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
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
                    store.data.debts[i].priority = priority
                    if !store.data.debts[i].isCompleted {
                        store.data.debts[i].status = status
                    }
                    store.data.debts[i].dueDate = hasDueDate ? dueDate : nil
                } else {
                    var newDebt = Debt(name: clean, total: total,
                                       installment: installment, dueDay: dueDay,
                                       owedToMe: owedToMe, note: note)
                    newDebt.priority = priority
                    newDebt.status = status
                    newDebt.dueDate = hasDueDate ? dueDate : nil
                    store.data.debts.append(newDebt)
                }
                dismiss()
            }
        }
        .onAppear {
            if let debt {
                name = debt.name; total = debt.total
                installment = debt.installment; dueDay = debt.dueDay
                owedToMe = debt.owedToMe; note = debt.note
                priority = debt.priority ?? 1
                status = debt.isDeferred ? "deferred" : "active"
                hasDueDate = debt.dueDate != nil
                dueDate = debt.dueDate ?? Date()
            }
        }
    }
}
