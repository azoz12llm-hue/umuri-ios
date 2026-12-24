import SwiftUI

struct FinanceView: View {
    @EnvironmentObject var store: Store
    @State private var showCustom = false
    @State private var showWhatIf = false
    @State private var showSMS = false
    @State private var showRollover = false
    @State private var editingPresets = false

    private var data: AppData { store.data }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if !data.setupDone { SetupCard() }
                    riskBanner
                    summaryCard
                    presetsSection
                    HStack(spacing: 12) {
                        actionButton("مصروف / إيداع", "plus.circle.fill") { showCustom = true }
                        actionButton("لو شريت؟", "questionmark.circle.fill") { showWhatIf = true }
                    }
                    actionButton("لصق رسالة البنك", "message.fill") { showSMS = true }
                    ReservationsSection()
                    DebtsSection()
                    FinanceCharts()
                    TransactionsSection()
                    GoldButton(title: "نزل الراتب الجديد", icon: "banknote.fill") {
                        showRollover = true
                    }
                }
                .padding(16)
            }
            .screenBG()
            .navigationTitle("المالية")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showCustom) { sheetWrap { CustomTxnView() } }
            .sheet(isPresented: $showWhatIf) { sheetWrap { WhatIfView() } }
            .sheet(isPresented: $showSMS) { sheetWrap { SMSPasteView() } }
            .sheet(isPresented: $editingPresets) { sheetWrap { PresetsEditView() } }
            .confirmationDialog("تأكيد نزول الراتب", isPresented: $showRollover,
                                titleVisibility: .visible) {
                Button("تأكيد: أضف \(Money.fmt(data.salaryAmount)) وجهّز التزامات الشهر") {
                    salaryRollover()
                }
                Button("إلغاء", role: .cancel) {}
            } message: {
                Text("بيضاف الراتب لرصيدك، وتتجهز محجوزات من التزاماتك المتكررة وأقساط ديونك.")
            }
        }
    }

    private func sheetWrap<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .environmentObject(store)
            .environment(\.layoutDirection, .rightToLeft)
            .preferredColorScheme(.dark)
    }

    private func actionButton(_ title: String, _ icon: String,
                              _ action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(RoundedRectangle(cornerRadius: 16).fill(DS.surface2))
                .foregroundStyle(DS.beige)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(DS.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var riskBanner: some View {
        let risk = data.riskLevel
        let color = DS.riskColor(risk)
        return HStack(spacing: 12) {
            Image(systemName: risk == .excellent ? "checkmark.shield.fill"
                  : risk == .caution ? "exclamationmark.triangle.fill"
                  : "exclamationmark.octagon.fill")
                .font(.title2)
                .foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(risk.title).font(.headline).foregroundStyle(color)
                Text(risk.message).font(.subheadline).foregroundStyle(DS.beige)
            }
            Spacer()
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20).fill(color.opacity(0.13)))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(color.opacity(0.45), lineWidth: 1))
    }

    private var summaryCard: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("الرصيد الفعلي").font(.caption).foregroundStyle(DS.muted)
                    Text(Money.fmt(data.balance, hide: data.hideAmounts))
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(DS.beige)
                }
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Text("سقفك اليومي").font(.caption).foregroundStyle(DS.muted)
                    Text(Money.fmt(data.dailyCap, hide: data.hideAmounts))
                        .font(.system(.title2, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(DS.riskColor(data.riskLevel))
                    Text("لين راتب يوم \(data.salaryDay) · باقي \(data.daysToSalary()) يوم")
                        .font(.caption2).foregroundStyle(DS.muted)
                }
            }
            splitBar
            HStack(spacing: 12) {
                StatBlock(label: "حر", value: Money.fmt(data.freeBalance, hide: data.hideAmounts),
                          color: DS.emerald)
                StatBlock(label: "درع الطوارئ", value: Money.fmt(data.buffer, hide: data.hideAmounts),
                          color: DS.gold)
                StatBlock(label: "محجوزات", value: Money.fmt(data.reservationsTotal, hide: data.hideAmounts),
                          color: DS.amber)
                StatBlock(label: "كاش", value: Money.fmt(data.cashBalance, hide: data.hideAmounts))
            }
            HStack {
                Text("توقعك يوم الراتب بنفس وتيرتك:")
                    .font(.caption).foregroundStyle(DS.muted)
                Spacer()
                Text(Money.fmt(data.forecastAtSalary, hide: data.hideAmounts))
                    .font(.subheadline.weight(.bold)).monospacedDigit()
                    .foregroundStyle(data.forecastAtSalary >= 0 ? DS.emerald : DS.red)
            }
        }
        .card()
    }

    private var splitBar: some View {
        let total = max(data.balance, 1)
        let freeFrac = min(max(data.freeBalance / total, 0), 1)
        let bufferFrac = min(max(data.buffer / total, 0), 1 - freeFrac)
        let reservedFrac = max(1 - freeFrac - bufferFrac, 0)
        return GeometryReader { geo in
            HStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 6).fill(DS.emerald)
                    .frame(width: geo.size.width * freeFrac)
                RoundedRectangle(cornerRadius: 6).fill(DS.gold)
                    .frame(width: geo.size.width * bufferFrac)
                RoundedRectangle(cornerRadius: 6).fill(DS.amber)
                    .frame(width: geo.size.width * reservedFrac)
            }
        }
        .frame(height: 12)
    }

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "خصم سريع", actionTitle: "تعديل المبالغ") {
                editingPresets = true
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()),
                                GridItem(.flexible())], spacing: 10) {
                ForEach(data.presets) { preset in
                    Button {
                        store.addExpense(amount: preset.amount, title: preset.title,
                                         category: preset.category)
                        Haptics.success()
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: preset.icon)
                                .font(.title3).foregroundStyle(DS.gold)
                            Text(preset.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(DS.beige)
                            Text(Money.fmt(preset.amount, hide: data.hideAmounts))
                                .font(.caption).monospacedDigit()
                                .foregroundStyle(DS.muted)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: 18).fill(DS.surface))
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(DS.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func salaryRollover() {
        let salary = data.salaryAmount
        let recurring = data.recurring
        let installments = data.debts.filter { !$0.isCompleted && $0.installment > 0 && !$0.owedToMe }
        store.record(amount: salary, title: "نزول الراتب", category: "راتب",
                     source: "راتب") { d in
            d.balance += salary
            for item in recurring {
                d.reservations.append(Reservation(title: item.title, amount: item.amount,
                                                  category: "التزامات"))
            }
            for debt in installments {
                d.reservations.append(Reservation(
                    title: "قسط \(debt.name)",
                    amount: min(debt.installment, debt.remaining),
                    category: "ديون وأقساط"))
            }
        }
        Haptics.success()
    }
}

// MARK: - First-run setup

struct SetupCard: View {
    @EnvironmentObject var store: Store
    @State private var balance: Double = 0
    @State private var salary: Double = 0
    @State private var buffer: Double = 0
    @State private var cash: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("جهّز ماليتك", systemImage: "sparkles")
                .font(.headline).foregroundStyle(DS.gold)
            Text("حط أرقامك الحالية مرة وحدة، وكلها تنحفظ على جهازك بس.")
                .font(.subheadline).foregroundStyle(DS.muted)
            AmountField(label: "رصيدك الفعلي بالحساب", value: $balance)
            AmountField(label: "راتبك الشهري (ينزل يوم \(store.data.salaryDay))", value: $salary)
            AmountField(label: "درع الطوارئ اللي ما تبي تلمسه", value: $buffer)
            AmountField(label: "كاش معك (اختياري)", value: $cash)
            GoldButton(title: "ابدأ", icon: "checkmark") {
                store.record(amount: 0, title: "تهيئة المالية", category: "تعديل",
                             source: "تعديل") { d in
                    d.balance = balance
                    d.salaryAmount = salary
                    d.buffer = buffer
                    d.cashBalance = cash
                    d.setupDone = true
                }
                Haptics.success()
            }
        }
        .card()
    }
}

// MARK: - Reservations

struct ReservationsSection: View {
    @EnvironmentObject var store: Store
    @State private var showAdd = false
    @State private var editing: Reservation? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "المحجوزات القادمة", actionTitle: "إضافة") { showAdd = true }
            if store.data.reservations.isEmpty {
                EmptyState(icon: "lock",
                           title: "ما عندك محجوزات",
                           message: "احجز مبالغ التزاماتك الجاية عشان رصيدك الحر يكون صادق.")
            } else {
                VStack(spacing: 0) {
                    ForEach(store.data.reservations) { r in
                        HStack(spacing: 12) {
                            Button {
                                toggleSpent(r)
                            } label: {
                                Image(systemName: r.spent ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(r.spent ? DS.emerald : DS.muted)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(r.title)
                                    .foregroundStyle(r.spent ? DS.muted : DS.beige)
                                    .strikethrough(r.spent)
                                Text(r.spent ? "انصرف" : "محجوز")
                                    .font(.caption).foregroundStyle(DS.muted)
                            }
                            Spacer()
                            Text(Money.fmt(r.amount, hide: store.data.hideAmounts))
                                .monospacedDigit().foregroundStyle(DS.beige)
                            Button { editing = r } label: {
                                Image(systemName: "pencil").foregroundStyle(DS.gold)
                            }
                        }
                        .padding(.vertical, 10)
                        if r.id != store.data.reservations.last?.id {
                            Divider().overlay(DS.line)
                        }
                    }
                }
                .card(padding: 14)
            }
        }
        .sheet(isPresented: $showAdd) {
            ReservationEditView(reservation: nil)
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.dark)
        }
        .sheet(item: $editing) { r in
            ReservationEditView(reservation: r)
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.dark)
        }
    }

    private func toggleSpent(_ r: Reservation) {
        if r.spent {
            store.record(amount: r.amount, title: "إرجاع محجوز: \(r.title)",
                         category: r.category, source: "محجوز") { d in
                d.balance += r.amount
                if let i = d.reservations.firstIndex(where: { $0.id == r.id }) {
                    d.reservations[i].spent = false
                }
            }
        } else {
            store.record(amount: -r.amount, title: "صرف محجوز: \(r.title)",
                         category: r.category, source: "محجوز") { d in
                d.balance -= r.amount
                if let i = d.reservations.firstIndex(where: { $0.id == r.id }) {
                    d.reservations[i].spent = true
                }
            }
        }
        Haptics.tap()
    }
}

struct ReservationEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let reservation: Reservation?
    @State private var title: String = ""
    @State private var amount: Double = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("العنوان").font(.caption).foregroundStyle(DS.muted)
                    TextField("مثال: تحضير الكلية أسبوع", text: $title)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
                }
                AmountField(label: "المبلغ المحجوز", value: $amount)
                GoldButton(title: "حفظ", icon: "checkmark") {
                    let clean = title.trimmingCharacters(in: .whitespaces)
                    guard !clean.isEmpty, amount > 0 else { return }
                    if let r = reservation,
                       let i = store.data.reservations.firstIndex(where: { $0.id == r.id }) {
                        store.data.reservations[i].title = clean
                        store.data.reservations[i].amount = amount
                    } else {
                        store.data.reservations.append(
                            Reservation(title: clean, amount: amount))
                    }
                    dismiss()
                }
                if let r = reservation {
                    Button(role: .destructive) {
                        store.data.reservations.removeAll { $0.id == r.id }
                        dismiss()
                    } label: {
                        Text("حذف البند").font(.headline)
                    }
                }
                Spacer()
            }
            .padding(16)
            .screenBG()
            .navigationTitle(reservation == nil ? "محجوز جديد" : "تعديل محجوز")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if let r = reservation { title = r.title; amount = r.amount }
            }
        }
    }
}

// MARK: - Transactions log

struct TransactionsSection: View {
    @EnvironmentObject var store: Store
    @State private var undoCandidate: Txn? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "سجل العمليات")
            if store.data.transactions.isEmpty {
                EmptyState(icon: "list.bullet.rectangle",
                           title: "ما فيه عمليات بعد",
                           message: "كل مصروف أو إيداع تسجله بيظهر هنا مع زر تراجع.")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.data.transactions.suffix(30).reversed())) { txn in
                        HStack(spacing: 12) {
                            Image(systemName: txn.amount >= 0
                                  ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                                .foregroundStyle(txn.amount >= 0 ? DS.emerald : DS.orange)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(txn.title).foregroundStyle(DS.beige).lineLimit(1)
                                Text("\(txn.category) · \(txn.date.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption).foregroundStyle(DS.muted)
                            }
                            Spacer()
                            Text((txn.amount >= 0 ? "+" : "") +
                                 Money.fmt(txn.amount, hide: store.data.hideAmounts))
                                .monospacedDigit()
                                .foregroundStyle(txn.amount >= 0 ? DS.emerald : DS.beige)
                            Button { undoCandidate = txn } label: {
                                Image(systemName: "arrow.uturn.backward.circle")
                                    .foregroundStyle(DS.gold)
                            }
                        }
                        .padding(.vertical, 9)
                        Divider().overlay(DS.line)
                    }
                }
                .card(padding: 14)
            }
        }
        .confirmationDialog("تراجع عن العملية؟", isPresented: Binding(
            get: { undoCandidate != nil },
            set: { if !$0 { undoCandidate = nil } }),
            titleVisibility: .visible) {
            Button("تراجع وارجع للحالة قبلها", role: .destructive) {
                if let txn = undoCandidate { store.undo(txnId: txn.id) }
                undoCandidate = nil
            }
            Button("إلغاء", role: .cancel) { undoCandidate = nil }
        } message: {
            Text("بيرجع الرصيد والمحجوزات والديون مثل ما كانت قبل هذي العملية بالضبط، وتنحذف هي وأي عملية بعدها.")
        }
    }
}
