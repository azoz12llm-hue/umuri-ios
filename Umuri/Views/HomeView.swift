import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store
    @Binding var showQuickAdd: Bool
    @State private var showPrep = false
    @State private var showWhatIf = false
    @State private var detail: FinanceDetail? = nil

    private var data: AppData { store.data }
    /// Thu(5)/Fri(6)/Sat(7): muster emphasis. Other days: finance emphasis.
    private var musterMode: Bool {
        Calendar.current.component(.weekday, from: Date()) >= 5
    }
    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        return h < 12 ? "صباح الخير" : "مساء الخير"
    }
    private var departureDate: Date {
        let s = data.muster
        return TimeFmt.nextSaturday(minutes: s.startMinutes)
            .addingTimeInterval(-Double(s.travelMinutes + s.bufferMinutes) * 60)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    if musterMode {
                        musterCard
                        financeCards
                    } else {
                        financeCards
                        musterCard
                    }
                    if Calendar.current.component(.weekday, from: Date()) >= 5 {
                        thursdaySummary
                    }
                    quickActions
                    tasksSection
                    upcomingSection
                }
                .padding(16)
            }
            .screenBG()
            .navigationTitle("أموري")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showPrep) {
                financeSheetWrap(store: store) { PrepChecklistView() }
            }
            .sheet(isPresented: $showWhatIf) {
                financeSheetWrap(store: store) { WhatIfView() }
            }
            .sheet(item: $detail) { item in
                financeSheetWrap(store: store) {
                    FinanceDetailView(detail: item)
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(data.displayName.isEmpty
                     ? greeting
                     : greeting + "، " + data.displayName)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(DS.beige)
                Text(musterMode ? "وضع التحضير: ركّز على انطلاقك السبت"
                                : "وضع الويكند: ماليتك باختصار")
                    .font(.subheadline)
                    .foregroundStyle(DS.muted)
            }
            Spacer()
            Button {
                store.data.hideAmounts.toggle()
            } label: {
                Image(systemName: data.hideAmounts ? "eye.slash.fill" : "eye.fill")
                    .foregroundStyle(DS.gold)
                    .padding(10)
                    .background(Circle().fill(DS.surface2))
            }
            .accessibilityLabel(data.hideAmounts ? "إظهار المبالغ"
                                                 : "إخفاء المبالغ")
        }
    }

    private var financeCards: some View {
        VStack(spacing: 12) {
            Button { detail = .todaySpend } label: {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 3) {
                        Text("تقدر تصرف اليوم")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(DS.onHeroMuted)
                        Image(systemName: "chevron.left")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(DS.onHeroGold)
                    }
                    Text(Money.fmt(data.spendTodayHeadline,
                                   hide: data.hideAmounts))
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(DS.onHero)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: data.spendTodayHeadline)
                    Text("صرفت اليوم \(Money.fmt(data.todayExpenses, hide: data.hideAmounts)) · \(data.riskLevel.title) · اضغط للتفصيل")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DS.riskColorOnHero(data.riskLevel))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .heroCard()
            .accessibilityLabel("تقدر تصرف اليوم، اضغط للتفصيل")
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("متاح للصرف بأمان").font(.caption).foregroundStyle(DS.muted)
                    Text(Money.fmt(data.safeAvailable, hide: data.hideAmounts))
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(DS.emerald)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: data.safeAvailable)
                    Text("سقفك اليومي \(Money.fmt(data.dailyCap, hide: data.hideAmounts)) · سقف الويكند \(Money.fmt(data.weekendDailyCap, hide: data.hideAmounts)) · \(data.riskLevel.title)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DS.riskColor(data.riskLevel))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()

                VStack(alignment: .leading, spacing: 6) {
                    Text("محجوز تلقائياً").font(.caption).foregroundStyle(DS.muted)
                    Text(Money.fmt(data.totalReserved, hide: data.hideAmounts))
                        .font(.system(.title, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(DS.amber)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: data.totalReserved)
                    Text(data.daysToSalary() == 0
                         ? "اليوم يوم الراتب"
                         : "باقي على راتب يوم \(data.salaryDay) \(data.daysToSalary()) يوم · تحضيرات \(data.upcomingPrepCount)")
                        .font(.caption)
                        .foregroundStyle(DS.muted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
            }
            if data.vacationMode {
                Label("وضع الإجازة مفعّل، حجز بنود الكلية متوقف",
                      systemImage: "sun.max.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.gold)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .noticeCard(padding: 14)
            }
            if !data.setupDone {
                EmptyState(icon: "wallet.pass",
                           title: "ابدأ من قسم المالية",
                           message: "حط أرقامك أو استوردها JSON، وتنحسب مظاريفك تلقائياً.")
            }
        }
    }

    private var musterCard: some View {
        let s = data.muster
        let departureMinutes = s.startMinutes - s.travelMinutes - s.bufferMinutes
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("تحضير السبت", systemImage: "shield.lefthalf.filled")
                    .font(.headline).foregroundStyle(DS.beige)
                Spacer()
                Text(TimeFmt.hm(s.startMinutes))
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .monospacedDigit().foregroundStyle(DS.gold)
            }
            TimelineView(.periodic(from: Date(), by: 60)) { context in
                HStack(spacing: 12) {
                    StatBlock(label: "انطلاقك المثالي",
                              value: TimeFmt.twelve(departureMinutes), color: DS.gold)
                    StatBlock(label: "باقي على الانطلاق",
                              value: TimeFmt.countdown(to: departureDate, from: context.date))
                    StatBlock(label: "التحضير",
                              value: TimeFmt.twelve(s.startMinutes))
                }
            }
        }
        .card()
    }

    private var thursdaySummary: some View {
        let due = data.bills.filter {
            $0.active && !$0.isSinkingFund && $0.daysUntilDue <= 7
        }.sorted { $0.daysUntilDue < $1.daysUntilDue }
        let departureMinutes = data.muster.startMinutes
            - data.muster.travelMinutes - data.muster.bufferMinutes
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "ملخص الخميس")
            if due.isEmpty {
                Text("ما عليك فواتير مستحقة هالأسبوع.")
                    .font(.subheadline).foregroundStyle(DS.muted)
            } else {
                ForEach(due) { bill in
                    HStack {
                        Text(bill.name).foregroundStyle(DS.beige)
                        Spacer()
                        Text("\(Money.fmt(bill.amount, hide: data.hideAmounts)) · \(bill.daysUntilDue <= 0 ? "مستحقة" : "بعد \(bill.daysUntilDue) يوم")")
                            .font(.caption).monospacedDigit()
                            .foregroundStyle(DS.amber)
                    }
                }
            }
            Divider().overlay(DS.line)
            HStack(spacing: 12) {
                StatBlock(label: "متاح الويكند",
                          value: Money.fmt(data.safeAvailable,
                                           hide: data.hideAmounts),
                          color: DS.emerald)
                StatBlock(label: "تقدر تصرف اليوم",
                          value: Money.fmt(data.spendTodayHeadline,
                                           hide: data.hideAmounts),
                          color: DS.gold)
                StatBlock(label: "انطلاقك السبت",
                          value: TimeFmt.twelve(departureMinutes))
            }
        }
        .noticeCard()
    }

    private var quickActions: some View {
        VStack(spacing: 12) {
            GoldButton(title: "إضافة سريعة", icon: "plus") { showQuickAdd = true }
            HStack(spacing: 12) {
                shortcutButton("تحضير الأسبوع", "checklist") { showPrep = true }
                shortcutButton("يمدي ولا لا؟", "questionmark.circle.fill") {
                    showWhatIf = true
                }
            }
        }
    }

    private func shortcutButton(_ title: String, _ icon: String,
                                _ action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                .foregroundStyle(DS.beige)
                .overlay(RoundedRectangle(cornerRadius: DS.controlRadius)
                    .stroke(DS.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var tasksSection: some View {
        let today = data.tasks.filter {
            !$0.isNote && (Calendar.current.isDateInToday($0.date)
                           || (!$0.done && $0.date
                               < Calendar.current.startOfDay(for: Date())))
        }
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "مهام اليوم")
            if today.isEmpty {
                EmptyState(icon: "checkmark.circle",
                           title: "ما عندك مهام اليوم",
                           message: "أضف مهمة من زر الإضافة السريعة.")
            } else {
                VStack(spacing: 0) {
                    ForEach(today) { task in
                        HStack(spacing: 12) {
                            Button {
                                Haptics.tap()
                                if let i = store.data.tasks.firstIndex(where: { $0.id == task.id }) {
                                    store.data.tasks[i].done.toggle()
                                }
                            } label: {
                                Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(task.done ? DS.emerald : DS.muted)
                                    .font(.title3)
                            }
                            Text(task.title)
                                .foregroundStyle(task.done ? DS.muted : DS.beige)
                                .strikethrough(task.done)
                            Spacer()
                        }
                        .padding(.vertical, 10)
                        if task.id != today.last?.id { Divider().overlay(DS.line) }
                    }
                }
                .card(padding: 14)
            }
        }
    }

    private var upcomingSection: some View {
        var items: [(String, String, String)] = []
        items.append(("الراتب", "يوم \(data.salaryDay) · بعد \(data.daysToSalary()) يوم", "banknote"))
        for debt in data.debts where !debt.isCompleted && debt.installment > 0 {
            items.append(("قسط \(debt.name)",
                          "\(Money.fmt(debt.installment, hide: data.hideAmounts)) · يوم \(debt.dueDay)",
                          "creditcard"))
        }
        for bill in data.bills where bill.active && !bill.isSinkingFund {
            let days = bill.daysUntilDue
            items.append((bill.name,
                          Money.fmt(bill.amount, hide: data.hideAmounts)
                              + (days <= 0 ? " · مستحقة" : " · بعد \(days) يوم"),
                          "doc.text.fill"))
        }
        if let first = data.firstPriorityDebt {
            items.append(("أول دين: \(first.name)",
                          "المتبقي \(Money.fmt(first.remaining, hide: data.hideAmounts))",
                          "flag.fill"))
        }
        for r in data.reservations where !r.spent {
            items.append((r.title, Money.fmt(r.amount, hide: data.hideAmounts), "lock.fill"))
        }
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "القادم عليك")
            VStack(spacing: 0) {
                ForEach(Array(items.prefix(6).enumerated()), id: \.offset) { pair in
                    HStack(spacing: 12) {
                        Image(systemName: pair.element.2)
                            .foregroundStyle(DS.gold)
                            .frame(width: 28)
                        Text(pair.element.0).foregroundStyle(DS.beige)
                        Spacer()
                        Text(pair.element.1)
                            .font(.subheadline).monospacedDigit()
                            .foregroundStyle(DS.muted)
                    }
                    .padding(.vertical, 10)
                    if pair.offset < min(items.count, 6) - 1 { Divider().overlay(DS.line) }
                }
            }
            .card(padding: 14)
        }
    }
}

// MARK: - Quick add

struct QuickAddView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var kind = 0   // 0 expense, 1 income, 2 task, 3 note
    @State private var title = ""
    @State private var amount: Double = 0
    @State private var category = "عام"

    private let categories = ["عام", "بنزين ومواصلات", "مقصف ومطاعم", "خدمات",
                              "محجوزات", "ديون وأقساط", "تسوق"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Picker("النوع", selection: $kind) {
                        Text("مصروف").tag(0)
                        Text("إيداع").tag(1)
                        Text("مهمة").tag(2)
                        Text("ملاحظة").tag(3)
                    }
                    .pickerStyle(.segmented)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(kind >= 2 ? "النص" : "الوصف").font(.caption).foregroundStyle(DS.muted)
                        TextField(kind == 0 ? "مثال: قهوة" : "اكتب هنا", text: $title)
                            .foregroundStyle(DS.beige)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
                    }

                    if kind < 2 {
                        AmountField(label: "المبلغ بالريال", value: $amount)
                        if kind == 0 {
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
                        }
                    }

                    GoldButton(title: "حفظ", icon: "checkmark") { save() }
                }
                .padding(16)
            }
            .keyboardDone()
            .screenBG()
            .navigationTitle("إضافة سريعة")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إلغاء") { dismiss() }.foregroundStyle(DS.gold)
                }
            }
        }
    }

    private func save() {
        let clean = title.trimmingCharacters(in: .whitespaces)
        switch kind {
        case 0:
            guard amount > 0 else { return }
            store.addExpense(amount: amount,
                             title: clean.isEmpty ? "مصروف" : clean,
                             category: category)
        case 1:
            guard amount > 0 else { return }
            store.addIncome(amount: amount, title: clean.isEmpty ? "إيداع" : clean)
        case 2:
            guard !clean.isEmpty else { return }
            store.data.tasks.append(TaskItem(title: clean))
        default:
            guard !clean.isEmpty else { return }
            store.data.tasks.append(TaskItem(title: clean, isNote: true))
        }
        Haptics.success()
        dismiss()
    }
}
