import SwiftUI

struct FinanceView: View {
    @EnvironmentObject var store: Store
    @State private var segment = 0   // 0 overview, 1 debts, 2 log/settings
    @State private var showCustom = false
    @State private var showQuickSpend = false
    @State private var showCatchUp = false
    @State private var showWhatIf = false
    @State private var showSMS = false
    @State private var showPrep = false
    @State private var showReconcile = false
    @State private var showPayday = false
    @State private var showAdvisor = false
    @State private var spendingFund: RecurringBill? = nil
    @State private var editingPresets = false
    @State private var detail: FinanceDetail? = nil

    private var data: AppData { store.data }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    TacticalSegmentedControl(selection: $segment, options: [
                        (0, "نظرة"),
                        (1, "ديون"),
                        (2, "السجل")
                    ])

                    if segment == 0 {
                        overview
                    } else if segment == 1 {
                        DebtsSection()
                        BillsSection()
                        ReservationsSection()
                    } else {
                        TransactionsSection()
                        NavigationLink {
                            SettingsView().environmentObject(store)
                        } label: {
                            HStack {
                                Label("الإعدادات", systemImage: "gearshape.fill")
                                    .foregroundStyle(DS.beige)
                                Spacer()
                                Image(systemName: "chevron.left")
                                    .foregroundStyle(DS.muted)
                            }
                            .card(padding: 14)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
            .keyboardDone()
            .screenBG()
            .navigationTitle("المالية")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        store.data.hideAmounts.toggle()
                    } label: {
                        Image(systemName: data.hideAmounts
                              ? "eye.slash.fill" : "eye.fill")
                            .foregroundStyle(DS.gold)
                    }
                    .accessibilityLabel(data.hideAmounts
                                        ? "إظهار المبالغ" : "إخفاء المبالغ")
                }
            }
            .sheet(isPresented: $showCustom) {
                financeSheetWrap(store: store) { CustomTxnView() }
            }
            .sheet(isPresented: $showQuickSpend) {
                financeSheetWrap(store: store) { QuickSpendView() }
            }
            .sheet(isPresented: $showCatchUp) {
                financeSheetWrap(store: store) { CatchUpView() }
            }
            .sheet(isPresented: $showWhatIf) {
                financeSheetWrap(store: store) { WhatIfView() }
            }
            .sheet(isPresented: $showSMS) {
                financeSheetWrap(store: store) { SMSPasteView() }
            }
            .sheet(isPresented: $showPrep) {
                financeSheetWrap(store: store) { PrepChecklistView() }
            }
            .sheet(isPresented: $showReconcile) {
                financeSheetWrap(store: store) { ReconcileView() }
            }
            .sheet(isPresented: $showPayday) {
                financeSheetWrap(store: store) { PaydayWizardView() }
            }
            .sheet(isPresented: $editingPresets) {
                financeSheetWrap(store: store) { PresetsEditView() }
            }
            .sheet(item: $detail) { item in
                financeSheetWrap(store: store) { FinanceDetailView(detail: item) }
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showAdvisor) {
                financeSheetWrap(store: store) { FinanceAdvisorView() }
            }
            .sheet(item: $spendingFund) { fund in
                financeSheetWrap(store: store) { FundSpendView(fund: fund) }
            }
        }
    }

    // MARK: overview
    // Only what is needed daily. Everything else lives in FinanceAnalysisView.

    private var overview: some View {
        VStack(spacing: 16) {
            if !data.setupDone { SetupCard() }
            if data.isSalaryDay { salaryDayBanner }
            heroHeadline
            HStack(spacing: 10) {
                GoldButton(title: "سجّل مصروف", icon: "plus") { showQuickSpend = true }
                Button {
                    Haptics.tap()
                    showAdvisor = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                        Text("المستشار AI")
                            .font(.subheadline.weight(.bold))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: DS.controlRadius, style: .continuous)
                            .fill(DS.hero)
                            .overlay(RoundedRectangle(cornerRadius: DS.controlRadius, style: .continuous)
                                .stroke(DS.onHeroGold.opacity(0.6), lineWidth: 1))
                    )
                    .foregroundStyle(DS.onHeroGold)
                }
                .buttonStyle(.plain)
                quickActions
            }
            if data.weekendBudgetExhausted {
                weekendExhaustedBanner
            }
            if data.setupDone {
                executiveSplitCard
            }
            completedFundsAlerts
            if let short = data.paceShortfall {
                Label("بصرفك الحالي بتنزل عن رصيد الأمان بـ \(Money.fmt(short, hide: data.hideAmounts)) قبل الراتب",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.amber)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .noticeCard(padding: 14)
            }
            MineAndOwedCard(data: data, onDetail: { detail = $0 })
            if data.prepTemplate != nil && !data.vacationMode {
                PrepStatusCard(onPay: { showPrep = true })
            }
            dueAlerts
            presetsSection
            analysisLink
            monthlyReportLink
        }
    }

    private var weekendExhaustedBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("ميزانية الويكند خلصت، وعندك فائض حر \(Money.fmt(data.surplusCarried, hide: data.hideAmounts))",
                  systemImage: "info.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.beige)
            Button {
                if let id = store.extendWeekendBudget(by: 150) {
                    store.showToast("مددنا ميزانية الويكند من الفائض", undoTxnId: id)
                }
                Haptics.success()
            } label: {
                Text("تمديد ميزانية الويكند (+150 ر.س من الفائض)")
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(DS.gold))
                    .foregroundStyle(DS.onGold)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .noticeCard(padding: 14)
    }

    private var executiveSplitCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "الزبدة التنفيذية")
            HStack(spacing: 12) {
                StatBlock(
                    label: "خلّ في بطاقة الصرف لهالويكند",
                    value: Money.fmt(data.spendingCardAmount, hide: data.hideAmounts),
                    color: DS.emerald)
                StatBlock(
                    label: "اعزل في الحساب الفرعي",
                    value: Money.fmt(data.subAccountAmount, hide: data.hideAmounts),
                    color: DS.gold)
            }
            Text("منها \(Money.fmt(data.restOfMonthInSubAccount, hide: data.hideAmounts)) لباقي الشهر، و\(Money.fmt(data.surplusCarried, hide: data.hideAmounts)) فائض للديون والأمان.")
                .font(.caption)
                .foregroundStyle(DS.muted)
        }
        .card(padding: 14)
    }

    private var completedFundsAlerts: some View {
        let completed = data.bills.filter {
            $0.active && $0.isSinkingFund && $0.targetAmount > 0 && $0.savedSoFar >= $0.targetAmount
        }
        return Group {
            ForEach(completed) { fund in
                HStack(spacing: 12) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.title3)
                        .foregroundStyle(DS.emerald)
                    Text("اكتمل مخصص \(fund.name) (\(Money.fmt(fund.savedSoFar, hide: data.hideAmounts))) — جاهز للصرف")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DS.beige)
                    Spacer()
                    Button("صرف") {
                        spendingFund = fund
                    }
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(DS.gold))
                    .foregroundStyle(DS.onGold)
                }
                .noticeCard(padding: 14)
            }
        }
    }

    private var monthlyReportLink: some View {
        NavigationLink {
            MonthlyReportView().environmentObject(store)
        } label: {
            HStack {
                Label("التقرير الشهري والمشاركة", systemImage: "doc.text.magnifyingglass")
                    .foregroundStyle(DS.beige)
                Spacer()
                Image(systemName: "chevron.left").foregroundStyle(DS.muted)
            }
            .card(padding: 14)
        }
        .buttonStyle(.plain)
    }

    private var salaryDayBanner: some View {
        Button { showPayday = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "banknote.fill")
                    .font(.title2).foregroundStyle(DS.emerald)
                VStack(alignment: .leading, spacing: 2) {
                    Text("اليوم يوم الراتب").font(.headline).foregroundStyle(DS.beige)
                    Text("افتح معالج الراتب ووزّع شهرك بضغطة")
                        .font(.caption).foregroundStyle(DS.muted)
                }
                Spacer()
                Image(systemName: "chevron.left").foregroundStyle(DS.muted)
            }
            .noticeCard()
        }
        .buttonStyle(.plain)
    }

    private var heroHeadline: some View {
        let cap = max(data.spendTodayHeadline, 0)
        let budgetTotal = cap + data.todayExpenses
        let spentRatio = budgetTotal > 0 ? min(data.todayExpenses / budgetTotal, 1) : 0
        return Button { detail = .todaySpend } label: {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 4) {
                        Text("تقدر تصرف اليوم").font(.subheadline.weight(.semibold))
                            .foregroundStyle(DS.onHeroMuted)
                        Image(systemName: "chevron.left")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(DS.onHeroGold)
                    }
                    Text(Money.fmt(data.spendTodayHeadline,
                                   hide: data.hideAmounts))
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(DS.onHero)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: data.spendTodayHeadline)
                    Text("صرفت اليوم \(Money.fmt(data.todayExpenses, hide: data.hideAmounts)) · \(data.heroStatusSummary)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(DS.riskColorOnHero(data.riskLevel))
                }
                Spacer()
                PrecisionGaugeRing(
                    progress: max(1 - spentRatio, 0),
                    tint: DS.riskColorOnHero(data.riskLevel),
                    size: 72) {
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
    }

    private var analysisLink: some View {
        NavigationLink {
            FinanceAnalysisView().environmentObject(store)
        } label: {
            HStack {
                Label("التفاصيل والرسوم", systemImage: "chart.bar.fill")
                    .foregroundStyle(DS.beige)
                Spacer()
                Image(systemName: "chevron.left").foregroundStyle(DS.muted)
            }
            .card(padding: 14)
        }
        .buttonStyle(.plain)
    }

    // MARK: due bill alerts (prompt mode)

    private var dueBills: [RecurringBill] {
        data.bills.filter { bill in
            bill.active && bill.deductionMode == "prompt"
                && !(data.vacationMode && bill.pauseInVacation)
                && bill.daysUntilDue <= bill.autoPromptBeforeDays
        }
        .sorted { $0.daysUntilDue < $1.daysUntilDue }
    }

    private var dueAlerts: some View {
        Group {
            if !dueBills.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(title: "مستحق قريباً")
                    ForEach(dueBills) { bill in
                        HStack(spacing: 12) {
                            Image(systemName: "bell.badge.fill")
                                .foregroundStyle(DS.amber)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(bill.name).foregroundStyle(DS.beige)
                                Text(dueText(bill))
                                    .font(.caption).foregroundStyle(DS.muted)
                            }
                            Spacer()
                            Text(Money.fmt(bill.amount, hide: data.hideAmounts))
                                .monospacedDigit().foregroundStyle(DS.beige)
                            Button("تم السداد") {
                                store.payBill(id: bill.id)
                                Haptics.success()
                            }
                            .font(.subheadline.weight(.bold))
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Capsule().fill(DS.gold))
                            .foregroundStyle(DS.onGold)
                        }
                        .card(padding: 14)
                    }
                }
            }
        }
    }

    private func dueText(_ bill: RecurringBill) -> String {
        let days = bill.daysUntilDue
        if days < 0 { return "متأخرة \(abs(days)) يوم" }
        if days == 0 { return "تستحق اليوم" }
        return "تستحق بعد \(days) يوم"
    }

    // MARK: quick actions

    private var quickActions: some View {
        Menu {
            Button { showCatchUp = true } label: {
                Label("لحّق أسبوعك", systemImage: "clock.arrow.circlepath")
            }
            Button { showCustom = true } label: {
                Label("إيداع أو عملية أخرى", systemImage: "plus.circle.fill")
            }
            Button { showPrep = true } label: {
                Label("تحضير الأسبوع", systemImage: "checklist")
            }
            Button { showWhatIf = true } label: {
                Label("يمدي ولا لا؟", systemImage: "questionmark.circle.fill")
            }
            Button { showReconcile = true } label: {
                Label("تسوية الرصيد", systemImage: "arrow.left.arrow.right")
            }
            Button { showSMS = true } label: {
                Label("لصق رسالة البنك", systemImage: "message.fill")
            }
            Button { showPayday = true } label: {
                Label("نزل الراتب", systemImage: "banknote.fill")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.headline)
                .frame(width: 52, height: 48)
                .background(RoundedRectangle(cornerRadius: DS.controlRadius,
                                             style: .continuous).fill(DS.surface))
                .overlay(RoundedRectangle(cornerRadius: DS.controlRadius,
                                          style: .continuous).stroke(DS.line, lineWidth: 1))
                .foregroundStyle(DS.gold)
        }
        .accessibilityLabel("إجراءات مالية أخرى")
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
                        let res = store.applySmartPreset(preset)
                        if let txnId = res.txnId {
                            store.showToast(res.message, undoTxnId: txnId)
                        }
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
                        .background(RoundedRectangle(cornerRadius: DS.radius).fill(DS.surface))
                        .overlay(RoundedRectangle(cornerRadius: DS.radius).stroke(DS.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - Details and charts (second level)

struct FinanceAnalysisView: View {
    @EnvironmentObject var store: Store
    @State private var showReconcile = false
    @State private var detail: FinanceDetail? = nil

    private var data: AppData { store.data }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                vacationRow
                pocketsBody
                if !data.categoryBudgets.isEmpty { categoryBudgetsSection }
                FinanceCharts(onDetail: { detail = $0 })
            }
            .padding(16)
        }
        .screenBG()
        .navigationTitle("التفاصيل")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showReconcile) {
            financeSheetWrap(store: store) { ReconcileView() }
        }
        .sheet(item: $detail) { item in
            financeSheetWrap(store: store) { FinanceDetailView(detail: item) }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var vacationRow: some View {
        HStack(spacing: 12) {
            Image(systemName: data.vacationMode ? "sun.max.fill" : "briefcase.fill")
                .foregroundStyle(DS.gold)
            VStack(alignment: .leading, spacing: 2) {
                Text("وضع الإجازة").font(.headline).foregroundStyle(DS.beige)
                Text(data.vacationMode
                     ? "حجز التحضير والحلاقة متوقف، المتاح أعلى"
                     : "فعّله بالإجازة ويتوقف حجز بنود الكلية")
                    .font(.caption).foregroundStyle(DS.muted)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { data.vacationMode },
                                     set: { store.data.vacationMode = $0 }))
                .labelsHidden()
                .tint(DS.gold)
        }
        .card(padding: 14)
    }

    private var pocketsBody: some View {
        VStack(spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Button { detail = .balance } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 3) {
                                Text("الرصيد الفعلي").font(.caption)
                                    .foregroundStyle(DS.muted)
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundStyle(DS.gold.opacity(0.85))
                            }
                            Text(Money.fmt(data.balance, hide: data.hideAmounts))
                                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(DS.beige)
                                .contentTransition(.numericText())
                                .animation(.snappy, value: data.balance)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button("تسوية مع البنك") { showReconcile = true }
                        .font(.caption.weight(.bold)).foregroundStyle(DS.gold)
                }
                Spacer()
                Button { detail = .salary } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 3) {
                            Text("باقي على راتب يوم \(data.salaryDay)")
                                .font(.caption).foregroundStyle(DS.muted)
                            Image(systemName: "chevron.left")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(DS.gold.opacity(0.85))
                        }
                        Text(data.daysToSalary() == 0
                             ? "اليوم"
                             : "\(data.daysToSalary()) يوم")
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .monospacedDigit().foregroundStyle(DS.gold)
                        Text("تحضيرات متبقية: \(data.upcomingPrepCount)")
                            .font(.caption2).foregroundStyle(DS.muted)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            SegmentedEnvelopeBar(
                safe: data.safeAvailable,
                reserved: data.totalReserved,
                surplus: data.surplusCarried,
                total: data.balance)

            LazyVGrid(columns: [GridItem(.flexible()),
                                GridItem(.flexible())], spacing: 12) {
                tappableStat(.safe, label: "متاح للصرف بأمان",
                             value: Money.fmt(data.safeAvailable, hide: data.hideAmounts),
                             color: DS.emerald)
                tappableStat(.reserved, label: "محجوز تلقائياً",
                             value: Money.fmt(data.totalReserved, hide: data.hideAmounts),
                             color: DS.amber)
                tappableStat(.surplus, label: "فائض للديون والأمان",
                             value: Money.fmt(data.surplusCarried, hide: data.hideAmounts),
                             color: data.surplusCarried >= 0 ? DS.gold : DS.red)
                tappableStat(.cash, label: "كاش",
                             value: Money.fmt(data.cashBalance, hide: data.hideAmounts))
            }

            VStack(spacing: 6) {
                reservedLine("تحضيرات الكلية (\(data.upcomingPrepCount))",
                             data.prepReserved, detail: .prepReserved)
                reservedLine("فواتير قبل الراتب", data.billsReserved,
                             detail: .billsReserved)
                reservedLine("مخصصات ادخار", data.sinkingReserved,
                             detail: .sinkingReserved)
                if data.goalsReserved > 0 {
                    reservedLine("أهداف ادخار محجوزة", data.goalsReserved,
                                 detail: .goalsReserved)
                }
                if data.manualReservationsTotal > 0 {
                    reservedLine("محجوزات يدوية", data.manualReservationsTotal,
                                 detail: .manualReserved)
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()),
                                GridItem(.flexible())], spacing: 12) {
                tappableStat(.dailyCap, label: "سقفك اليومي",
                             value: Money.fmt(data.dailyCap, hide: data.hideAmounts),
                             color: DS.riskColor(data.riskLevel))
                tappableStat(.weekendCap, label: "سقف الويكند",
                             value: Money.fmt(data.weekendDailyCap,
                                              hide: data.hideAmounts),
                             color: DS.emerald)
                tappableStat(.risk, label: "مؤشر الخطر",
                             value: data.riskLevel.title,
                             color: DS.riskColor(data.riskLevel))
                tappableStat(.monthExpenses, label: "مصاريف هالشهر",
                             value: Money.fmt(data.monthActualSpending,
                                              hide: data.hideAmounts),
                             color: DS.orange)
            }
            Text("سقف الويكند = المتاح موزعاً على \(data.remainingWeekendDaysUntilSalary) يوم ويكند (خميس/جمعة/سبت) باقية قبل الراتب.")
                .font(.caption2).foregroundStyle(DS.muted)
        }
        .card()
    }

    private func tappableStat(_ target: FinanceDetail, label: String,
                              value: String, color: Color = DS.beige) -> some View {
        Button { detail = target } label: {
            StatBlock(label: label, value: value, color: color, tappable: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func reservedLine(_ title: String, _ amount: Double,
                              detail target: FinanceDetail) -> some View {
        Button { detail = target } label: {
            HStack(spacing: 4) {
                Text(title).font(.caption).foregroundStyle(DS.muted)
                Image(systemName: "chevron.left")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(DS.gold.opacity(0.85))
                Spacer()
                Text(Money.fmt(amount, hide: data.hideAmounts))
                    .font(.caption.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(DS.beige)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var splitBar: some View {
        let total = max(data.balance, 1)
        let safeFrac = min(max(data.safeAvailable / total, 0), 1)
        let reservedFrac = min(max(data.totalReserved / total, 0), 1 - safeFrac)
        let surplusFrac = max(1 - safeFrac - reservedFrac, 0)
        return GeometryReader { geo in
            HStack(spacing: 2) {
                RoundedRectangle(cornerRadius: 6).fill(DS.emerald)
                    .frame(width: geo.size.width * safeFrac)
                RoundedRectangle(cornerRadius: 6).fill(DS.amber)
                    .frame(width: geo.size.width * reservedFrac)
                RoundedRectangle(cornerRadius: 6).fill(DS.gold)
                    .frame(width: geo.size.width * surplusFrac)
            }
        }
        .frame(height: 12)
    }

    private var categoryBudgetsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "ميزانيات الفئات")
            ForEach(data.categoryBudgets) { budget in
                let spent = data.monthSpend(category: budget.category)
                let ratio = budget.monthlyLimit > 0
                    ? min(spent / budget.monthlyLimit, 1) : 0
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(budget.category).foregroundStyle(DS.beige)
                        Spacer()
                        Text("\(Money.fmt(spent, hide: data.hideAmounts)) من \(Money.fmt(budget.monthlyLimit, hide: data.hideAmounts)) · \(Int(ratio * 100))٪")
                            .font(.caption).monospacedDigit()
                            .foregroundStyle(ratio >= 1 ? DS.red
                                             : (ratio >= 0.8 ? DS.amber
                                                : DS.muted))
                    }
                    TacticalProgressBar(
                        value: ratio,
                        tint: ratio >= 1 ? DS.red
                              : (ratio >= 0.8 ? DS.amber : DS.emerald),
                        threshold: 0.8)
                    if ratio >= 0.8 {
                        Text(ratio >= 1 ? "تجاوزت حد هالفئة هالشهر"
                                        : "وصلت 80٪ من حد هالفئة، خففها")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(ratio >= 1 ? DS.red : DS.amber)
                    }
                }
                .card(padding: 14)
            }
        }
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
            Text("حط أرقامك الحالية مرة وحدة، أو استوردها JSON من السجل والإعدادات. كلها تنحفظ على جهازك بس.")
                .font(.subheadline).foregroundStyle(DS.muted)
            AmountField(label: "رصيدك الفعلي بالحساب", value: $balance)
            AmountField(label: "راتبك الشهري (ينزل يوم \(store.data.salaryDay))", value: $salary)
            AmountField(label: "هدف رصيد الأمان", value: $buffer)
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

// MARK: - Manual reservations

struct ReservationsSection: View {
    @EnvironmentObject var store: Store
    @State private var showAdd = false
    @State private var editing: Reservation? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "محجوزات يدوية إضافية", actionTitle: "إضافة") {
                showAdd = true
            }
            if store.data.reservations.isEmpty {
                Text("المحجوزات الأساسية تنحسب تلقائياً بالمظاريف. هذي لأي مبلغ إضافي تبي تعزله بنفسك.")
                    .font(.subheadline).foregroundStyle(DS.muted)
            } else {
                VStack(spacing: 0) {
                    ForEach(store.data.reservations) { r in
                        HStack(spacing: 12) {
                            Button {
                                toggleSpent(r)
                            } label: {
                                Image(systemName: r.spent
                                      ? "checkmark.circle.fill" : "circle")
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
            financeSheetWrap(store: store) { ReservationEditView(reservation: nil) }
        }
        .sheet(item: $editing) { r in
            financeSheetWrap(store: store) { ReservationEditView(reservation: r) }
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
        financeSheet(title: reservation == nil ? "محجوز جديد" : "تعديل محجوز") {
            VStack(alignment: .leading, spacing: 6) {
                Text("العنوان").font(.caption).foregroundStyle(DS.muted)
                TextField("مثال: مخصص استثمار", text: $title)
                    .foregroundStyle(DS.beige).padding(12)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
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
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .onAppear {
            if let r = reservation { title = r.title; amount = r.amount }
        }
    }
}

// MARK: - Transactions log (filterable)

struct TransactionsSection: View {
    @EnvironmentObject var store: Store
    @State private var undoCandidate: Txn? = nil
    @State private var editingTxn: Txn? = nil
    @State private var searchText = ""
    @State private var filter = "الكل"

    private let filters = ["الكل", "مصاريف", "إيداعات", "ديون", "فواتير", "تحضير"]

    private var shown: [Txn] {
        var all = Array(store.data.transactions.reversed())
        let query = searchText.trimmingCharacters(in: .whitespaces)
        if !query.isEmpty {
            all = all.filter {
                $0.title.localizedCaseInsensitiveContains(query)
                    || $0.category.localizedCaseInsensitiveContains(query)
            }
        }
        switch filter {
        case "مصاريف": return all.filter { $0.amount < 0 }
        case "إيداعات": return all.filter { $0.amount > 0 }
        case "ديون": return all.filter { $0.category == "ديون وأقساط" }
        case "فواتير": return all.filter { $0.category == "فواتير" }
        case "تحضير": return all.filter { $0.category == "تحضير الكلية" }
        default: return all
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "سجل العمليات")
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(DS.muted)
                TextField("ابحث بالاسم أو الفئة", text: $searchText)
                    .foregroundStyle(DS.beige)
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(DS.muted)
                    }
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(filters, id: \.self) { f in
                        Chip(title: f, selected: filter == f) { filter = f }
                    }
                }
            }
            if shown.isEmpty {
                EmptyState(icon: "list.bullet.rectangle",
                           title: "ما فيه عمليات هنا",
                           message: "كل مصروف أو إيداع أو سداد بيظهر هنا مع زر تراجع.")
            } else {
                VStack(spacing: 0) {
                    let displayList = Array(shown.prefix(50))
                    ForEach(displayList) { txn in
                        HStack(spacing: 12) {
                            Image(systemName: AppCategories.icon(for: txn.category))
                                .font(.subheadline)
                                .foregroundStyle(txn.amount >= 0 ? DS.emerald : DS.gold)
                                .frame(width: 28, height: 28)
                                .background(Circle().fill((txn.amount >= 0 ? DS.emerald : DS.gold).opacity(0.12)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(txn.title).foregroundStyle(DS.beige).lineLimit(1)
                                Text("\(txn.category) · \(txn.date.formatted(date: .abbreviated, time: .shortened))")
                                    .font(.caption).foregroundStyle(DS.muted)
                            }
                            Spacer()
                            Text(verbatim: (txn.amount >= 0 ? "+" : "")
                                 + Money.fmt(txn.amount, hide: store.data.hideAmounts))
                                .monospacedDigit()
                                .foregroundStyle(txn.amount >= 0 ? DS.emerald : DS.beige)
                            if !txn.snapshot.isEmpty {
                                Button { undoCandidate = txn } label: {
                                    Image(systemName: "arrow.uturn.backward.circle")
                                        .foregroundStyle(DS.gold)
                                }
                            }
                        }
                        .padding(.vertical, 9)
                        .contentShape(Rectangle())
                        .onTapGesture { editingTxn = txn }
                        if txn.id != displayList.last?.id {
                            Divider().overlay(DS.line)
                        }
                    }
                }
                .card(padding: 14)
                Text("اضغط أي عملية لتعديل عنوانها وفئتها. التراجع متاح لآخر 25 عملية.")
                    .font(.caption2).foregroundStyle(DS.muted)
            }
        }
        .sheet(item: $editingTxn) { txn in
            financeSheetWrap(store: store) { TxnEditView(txn: txn) }
        }
        .confirmationDialog("تراجع عن العملية؟", isPresented: Binding(
            get: { undoCandidate != nil },
            set: { if !$0 { undoCandidate = nil } }),
            titleVisibility: .visible) {
            Button("تراجع عن هذي العملية بس", role: .destructive) {
                if let txn = undoCandidate { store.undo(txnId: txn.id) }
                undoCandidate = nil
            }
            Button("إلغاء", role: .cancel) { undoCandidate = nil }
        } message: {
            Text("بينعكس أثر هذي العملية وحدها، وعملياتك وإضافاتك اللي بعدها تبقى مثل ما هي.")
        }
    }
}

/// Edit a transaction's title/category only — amount and balance untouched.
struct TxnEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let txn: Txn
    @State private var title = ""
    @State private var category = "عام"
    @State private var loaded = false

    private let categories = AppCategories.editable

    var body: some View {
        financeSheet(title: "تعديل العملية") {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    StatBlock(label: "المبلغ (ثابت)",
                              value: Money.fmt(txn.amount,
                                               hide: store.data.hideAmounts))
                    StatBlock(label: "التاريخ",
                              value: txn.date.formatted(date: .abbreviated,
                                                        time: .shortened))
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("العنوان").font(.caption).foregroundStyle(DS.muted)
                    TextField("عنوان العملية", text: $title)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                            .fill(DS.surface2))
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("الفئة").font(.caption).foregroundStyle(DS.muted)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(categories, id: \.self) { c in
                                Chip(title: c, selected: category == c) {
                                    category = c
                                }
                            }
                        }
                    }
                }
                Text("التعديل على العنوان والفئة بس، المبلغ والرصيد ما يتغيرون.")
                    .font(.caption).foregroundStyle(DS.muted)
            }
            .card()
            GoldButton(title: "حفظ", icon: "checkmark") {
                let clean = title.trimmingCharacters(in: .whitespaces)
                if let i = store.data.transactions
                    .firstIndex(where: { $0.id == txn.id }) {
                    if !clean.isEmpty { store.data.transactions[i].title = clean }
                    store.data.transactions[i].category = category
                }
                Haptics.success()
                dismiss()
            }
        }
        .onAppear {
            if !loaded {
                title = txn.title
                category = txn.category
                loaded = true
            }
        }
    }
}
