import SwiftUI

struct HomeView: View {
    @EnvironmentObject var store: Store
    @Binding var showQuickAdd: Bool
    @State private var showQuickSpend = false
    @State private var showCatchUp = false
    @State private var showWhatIf = false
    @State private var detail: FinanceDetail? = nil

    private var data: AppData { store.data }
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
            .addingTimeInterval(-Double(s.effectiveTravelMinutes + s.bufferMinutes) * 60)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    dayOrderedSections
                    quickActions
                    tasksSection
                    upcomingSection
                }
                .padding(16)
            }
            .screenBG()
            .navigationTitle("أموري")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showQuickSpend) {
                financeSheetWrap(store: store) { QuickSpendView() }
            }
            .sheet(isPresented: $showCatchUp) {
                financeSheetWrap(store: store) { CatchUpView() }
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

    @ViewBuilder
    private var dayOrderedSections: some View {
        switch Calendar.current.component(.weekday, from: Date()) {
        case 5: // Thursday: Re-Entry Briefing -> Finance Hero & Bento -> Muster
            if data.showThursdayReEntry {
                ReEntryBriefingCard { showCatchUp = true }
            }
            financeHeroAndBento
            musterCard
        case 6: // Friday: Muster -> Prepare Tonight Checklist -> Finance Hero & Bento
            musterCard
            fridayChecklist
            financeHeroAndBento
        case 7: // Saturday: Muster first -> Finance Hero & Bento
            musterCard
            financeHeroAndBento
        default: // Sun-Wed: Finance Hero & Bento -> Muster
            financeHeroAndBento
            musterCard
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 5) {
                Text(data.displayName.isEmpty
                     ? greeting
                     : greeting + "، " + data.displayName)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(DS.beige)
                HStack(spacing: 6) {
                    Text(Date().formatted(.dateTime.weekday(.wide).day().month()))
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(Capsule().fill(DS.surface2))
                        .foregroundStyle(DS.gold)
                    Text(musterMode ? "وضع التحضير" : "وضع الويكند")
                        .font(.caption)
                        .foregroundStyle(DS.muted)
                }
            }
            Spacer()
            Button {
                Haptics.tap()
                store.data.hideAmounts.toggle()
            } label: {
                Image(systemName: data.hideAmounts ? "eye.slash.fill" : "eye.fill")
                    .foregroundStyle(DS.gold)
                    .padding(10)
                    .background(Circle().fill(DS.surface2)
                        .overlay(Circle().stroke(DS.line, lineWidth: 0.75)))
            }
            .accessibilityLabel(data.hideAmounts ? "إظهار المبالغ" : "إخفاء المبالغ")
        }
    }

    private var financeHeroAndBento: some View {
        let cap = max(data.spendTodayHeadline, 0)
        let budgetTotal = cap + data.todayExpenses
        let spentRatio = budgetTotal > 0 ? min(data.todayExpenses / budgetTotal, 1) : 0
        return VStack(spacing: 12) {
            Button { detail = .todaySpend } label: {
                HStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 4) {
                            Text("تقدر تصرف اليوم")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(DS.onHeroMuted)
                            Image(systemName: "chevron.left")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(DS.onHeroGold)
                        }
                        Text(Money.fmt(data.spendTodayHeadline, hide: data.hideAmounts))
                            .font(.system(.largeTitle, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(DS.onHero)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .contentTransition(.numericText())
                            .animation(.snappy, value: data.spendTodayHeadline)
                        HStack(spacing: 6) {
                            Circle()
                                .fill(DS.riskColorOnHero(data.riskLevel))
                                .frame(width: 7, height: 7)
                            Text("صرفت اليوم \(Money.fmt(data.todayExpenses, hide: data.hideAmounts)) · \(data.heroStatusSummary)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(DS.riskColorOnHero(data.riskLevel))
                        }
                    }
                    Spacer()
                    PrecisionGaugeRing(
                        progress: max(1 - spentRatio, 0),
                        tint: DS.riskColorOnHero(data.riskLevel),
                        size: 74) {
                        VStack(spacing: 0) {
                            Text("\(Int((1 - spentRatio) * 100))٪")
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .foregroundStyle(DS.onHero)
                            Text("متاح")
                                .font(.system(size: 9))
                                .foregroundStyle(DS.onHeroMuted)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .heroCard()
            .accessibilityLabel("تقدر تصرف اليوم، اضغط للتفصيل")

            bentoGrid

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

    private var bentoGrid: some View {
        let owedToMe = data.owedToMeDebts.reduce(0) { $0 + $1.remaining }
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())],
                         spacing: 10) {
            Button { detail = .balance } label: {
                BentoTile(
                    icon: "building.columns.fill",
                    label: "في الحساب",
                    value: Money.fmt(data.balance, hide: data.hideAmounts),
                    subtitle: data.cashBalance > 0
                        ? "كاش \(Money.fmt(data.cashBalance, hide: data.hideAmounts))"
                        : "اضغط للتفصيل",
                    accent: DS.emerald)
            }
            .buttonStyle(.plain)

            Button { detail = .reserved } label: {
                BentoTile(
                    icon: "lock.fill",
                    label: "محجوز قبل الراتب",
                    value: Money.fmt(data.totalReserved, hide: data.hideAmounts),
                    subtitle: data.vacationMode
                        ? "وضع الإجازة"
                        : "\(data.upcomingPrepCount) تحضير متبقي",
                    accent: DS.amber,
                    valueColor: DS.amber)
            }
            .buttonStyle(.plain)

            Button { detail = .surplus } label: {
                BentoTile(
                    icon: "creditcard.fill",
                    label: "ديونك المتبقية",
                    value: Money.fmt(data.totalActiveDebtRemaining, hide: data.hideAmounts),
                    subtitle: owedToMe > 0
                        ? "لك عند الناس \(Money.fmt(owedToMe, hide: data.hideAmounts))"
                        : (data.firstPriorityDebt.map { "أولوية: \($0.name)" } ?? "صفر ديون"),
                    accent: DS.gold)
            }
            .buttonStyle(.plain)

            Button { detail = .salary } label: {
                BentoTile(
                    icon: "banknote.fill",
                    label: "باقي على الراتب",
                    value: data.daysToSalary() == 0 ? "اليوم" : "\(data.daysToSalary()) يوم",
                    subtitle: "ينزل يوم \(data.salaryDay)",
                    accent: DS.gold,
                    valueColor: DS.gold)
            }
            .buttonStyle(.plain)
        }
    }

    private var fridayChecklist: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "جهّز الليلة")
            ForEach(data.muster.checklist) { item in
                Button {
                    Haptics.tap()
                    if let i = store.data.muster.checklist.firstIndex(where: { $0.id == item.id }) {
                        store.data.muster.checklist[i].done.toggle()
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: item.done ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(item.done ? DS.emerald : DS.muted)
                        Text(item.title)
                            .foregroundStyle(item.done ? DS.muted : DS.beige)
                            .strikethrough(item.done)
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .card(padding: 14)
    }

    private var musterCard: some View {
        let s = data.muster
        let departureMinutes = s.startMinutes - s.effectiveTravelMinutes - s.bufferMinutes
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("تحضير السبت", systemImage: "shield.lefthalf.filled")
                    .font(.headline).foregroundStyle(DS.beige)
                Spacer()
                Text(TimeFmt.hm(s.startMinutes))
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(Capsule().fill(DS.surface2))
                    .foregroundStyle(DS.gold)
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
        .card(padding: 15)
    }

    private var quickActions: some View {
        VStack(spacing: 10) {
            GoldButton(title: "سجّل مصروف", icon: "minus.circle.fill") {
                showQuickSpend = true
            }
            HStack(spacing: 8) {
                shortcutButton("لحّق أسبوعك", "clock.arrow.circlepath") { showCatchUp = true }
                shortcutButton("يمدي ولا لا؟", "questionmark.circle.fill") { showWhatIf = true }
                shortcutButton("إضافة سريعة", "plus.circle.fill") { showQuickAdd = true }
            }
        }
    }

    private func shortcutButton(_ title: String, _ icon: String,
                                _ action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.subheadline)
                    .foregroundStyle(DS.gold)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DS.beige)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface))
            .overlay(RoundedRectangle(cornerRadius: DS.controlRadius)
                .stroke(DS.line, lineWidth: 0.75))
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
        var entries: [(date: Date, title: String, detail: String, icon: String)] = []
        let now = Calendar.current.startOfDay(for: Date())
        entries.append((data.nextSalaryDate(), "الراتب",
                        "يوم \(data.salaryDay) · بعد \(data.daysToSalary()) يوم", "banknote"))
        for bill in data.bills where bill.active && !bill.isSinkingFund {
            let days = bill.daysUntilDue
            entries.append((bill.effectiveNextDue, bill.name,
                            Money.fmt(bill.amount, hide: data.hideAmounts)
                                + (days <= 0 ? " · مستحقة" : " · بعد \(days) يوم"),
                            "doc.text.fill"))
        }
        for debt in data.debts where !debt.isCompleted && debt.installment > 0 {
            let dueDate = debt.dueDate ?? DateHelpers.nextDate(dayOfMonth: debt.dueDay)
            entries.append((dueDate, "قسط \(debt.name)",
                            "\(Money.fmt(debt.installment, hide: data.hideAmounts)) · يوم \(debt.dueDay)",
                            "creditcard"))
        }
        for e in data.events where e.date >= now {
            entries.append((e.date, e.title,
                            e.date.formatted(date: .abbreviated, time: .omitted),
                            "star.fill"))
        }
        for r in data.reservations where !r.spent {
            entries.append((r.date ?? Date.distantFuture, r.title,
                            Money.fmt(r.amount, hide: data.hideAmounts), "lock.fill"))
        }
        let sorted = entries.sorted { $0.date < $1.date }
        let shown = Array(sorted.prefix(6))
        return VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "القادم عليك")
            VStack(spacing: 0) {
                ForEach(Array(shown.enumerated()), id: \.offset) { pair in
                    HStack(spacing: 12) {
                        Image(systemName: pair.element.icon)
                            .foregroundStyle(DS.gold)
                            .frame(width: 28)
                        Text(pair.element.title).foregroundStyle(DS.beige)
                        Spacer()
                        Text(pair.element.detail)
                            .font(.subheadline).monospacedDigit()
                            .foregroundStyle(DS.muted)
                    }
                    .padding(.vertical, 10)
                    if pair.offset < shown.count - 1 { Divider().overlay(DS.line) }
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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    TacticalSegmentedControl(selection: $kind, options: [
                        (0, "مصروف"),
                        (1, "إيداع"),
                        (2, "مهمة"),
                        (3, "ملاحظة")
                    ])

                    VStack(alignment: .leading, spacing: 6) {
                        Text(kind >= 2 ? "النص" : "الوصف").font(.caption).foregroundStyle(DS.muted)
                        TextField(kind == 0 ? "مثال: قهوة" : "اكتب هنا", text: $title)
                            .foregroundStyle(DS.beige)
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                            .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 0.85))
                    }

                    if kind < 2 {
                        AmountField(label: "المبلغ بالريال", value: $amount)
                        if kind == 0 {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("الفئة").font(.caption).foregroundStyle(DS.muted)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 8) {
                                        ForEach(AppCategories.all, id: \.self) { c in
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
