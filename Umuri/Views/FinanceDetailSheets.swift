import SwiftUI

/// Which finance number the user tapped on the overview. Each case opens a
/// small interactive sheet breaking that exact number down from real data,
/// using the same definition that produced the displayed value.
enum FinanceDetail: Identifiable {
    case balance
    case salary
    case safe
    case reserved
    case surplus
    case prepReserved
    case billsReserved
    case sinkingReserved
    case goalsReserved
    case manualReserved
    case dailyCap
    case weekendCap
    case risk
    case cash
    case monthIncome
    case monthExpenses
    case monthNet
    case category(String)
    case todaySpend

    var id: String {
        switch self {
        case .balance: return "balance"
        case .salary: return "salary"
        case .safe: return "safe"
        case .reserved: return "reserved"
        case .surplus: return "surplus"
        case .prepReserved: return "prepReserved"
        case .billsReserved: return "billsReserved"
        case .sinkingReserved: return "sinkingReserved"
        case .goalsReserved: return "goalsReserved"
        case .manualReserved: return "manualReserved"
        case .dailyCap: return "dailyCap"
        case .weekendCap: return "weekendCap"
        case .risk: return "risk"
        case .cash: return "cash"
        case .monthIncome: return "monthIncome"
        case .monthExpenses: return "monthExpenses"
        case .monthNet: return "monthNet"
        case .category(let name): return "category-\(name)"
        case .todaySpend: return "todaySpend"
        }
    }

    var title: String {
        switch self {
        case .balance: return "الرصيد الفعلي"
        case .salary: return "الراتب القادم"
        case .safe: return "متاح للصرف بأمان"
        case .reserved: return "محجوز تلقائياً"
        case .surplus: return "فائض للديون والأمان"
        case .prepReserved: return "تحضيرات الكلية"
        case .billsReserved: return "فواتير قبل الراتب"
        case .sinkingReserved: return "مخصصات ادخار"
        case .goalsReserved: return "أهداف ادخار محجوزة"
        case .manualReserved: return "محجوزات يدوية"
        case .dailyCap: return "سقفك اليومي"
        case .weekendCap: return "سقف الويكند"
        case .risk: return "مؤشر الخطر"
        case .cash: return "كاش"
        case .monthIncome: return "إيداعات هذا الشهر"
        case .monthExpenses: return "مصاريف هذا الشهر"
        case .monthNet: return "صافي هذا الشهر"
        case .category(let name): return "مصاريف: \(name)"
        case .todaySpend: return "تقدر تصرف اليوم"
        }
    }
}

struct FinanceDetailView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let detail: FinanceDetail
    @State private var editingTxn: Txn? = nil

    private var data: AppData { store.data }
    private var hide: Bool { data.hideAmounts }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    content
                }
                .padding(16)
            }
            .keyboardDone()
            .screenBG()
            .navigationTitle(detail.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(DS.muted)
                    }
                    .accessibilityLabel("إغلاق")
                }
            }
        }
        .sheet(item: $editingTxn) { txn in
            financeSheetWrap(store: store) { TxnEditView(txn: txn) }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch detail {
        case .balance: balanceDetail
        case .salary: salaryDetail
        case .safe: safeDetail
        case .reserved: reservedDetail
        case .surplus: surplusDetail
        case .prepReserved: prepDetail
        case .billsReserved: billsDetail
        case .sinkingReserved: sinkingDetail
        case .goalsReserved: goalsDetail
        case .manualReserved: manualDetail
        case .dailyCap: dailyCapDetail
        case .weekendCap: weekendCapDetail
        case .risk: riskDetail
        case .cash: cashDetail
        case .monthIncome: monthIncomeDetail
        case .monthExpenses: monthExpensesDetail
        case .monthNet: monthNetDetail
        case .category(let name): categoryDetail(name)
        case .todaySpend: todaySpendDetail
        }
    }

    // MARK: shared pieces

    private func hero(_ label: String, _ value: String,
                      color: Color = DS.beige) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption).foregroundStyle(DS.onHeroMuted)
            Text(value)
                .font(.system(.largeTitle, design: .rounded).weight(.bold))
                .monospacedDigit().foregroundStyle(DS.onHero)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .heroCard()
    }

    private func money(_ v: Double) -> String { Money.fmt(v, hide: hide) }

    private func row(_ title: String, _ amount: Double? = nil,
                     subtitle: String? = nil, color: Color = DS.beige,
                     bold: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(bold ? .subheadline.weight(.bold) : .subheadline)
                    .foregroundStyle(DS.beige)
                if let subtitle {
                    Text(subtitle).font(.caption).foregroundStyle(DS.muted)
                }
            }
            Spacer()
            if let amount {
                Text(money(amount))
                    .font(bold ? .subheadline.weight(.bold)
                               : .subheadline.weight(.semibold))
                    .monospacedDigit().foregroundStyle(color)
            }
        }
        .padding(.vertical, 7)
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(DS.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title).font(.headline).foregroundStyle(DS.beige)
    }

    /// Tappable transaction row: opens the existing title/category editor.
    private func txnRow(_ txn: Txn) -> some View {
        Button { editingTxn = txn } label: {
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
                Text(verbatim: (txn.amount >= 0 ? "+" : "") + money(txn.amount))
                    .monospacedDigit()
                    .foregroundStyle(txn.amount >= 0 ? DS.emerald : DS.beige)
                Image(systemName: "chevron.left")
                    .font(.caption2).foregroundStyle(DS.muted)
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func txnList(_ txns: [Txn], emptyText: String) -> some View {
        Group {
            if txns.isEmpty {
                note(emptyText)
            } else {
                VStack(spacing: 0) {
                    ForEach(txns) { txn in
                        txnRow(txn)
                        if txn.id != txns.last?.id {
                            Divider().overlay(DS.line)
                        }
                    }
                }
                .card(padding: 14)
                note("اضغط أي عملية لتعديل عنوانها وفئتها.")
            }
        }
    }

    private func categoryBreakdown(_ txns: [Txn]) -> [(String, Double)] {
        var dict: [String: Double] = [:]
        for txn in txns where txn.amount < 0 {
            dict[txn.category, default: 0] += -txn.amount
        }
        return dict.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }

    // MARK: balance / salary / pockets

    private var balanceDetail: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero("رصيدك الفعلي بالحساب", money(data.balance))
            VStack(spacing: 0) {
                row("متاح للصرف بأمان", data.safeAvailable, color: DS.emerald)
                Divider().overlay(DS.line)
                row("محجوز تلقائياً", data.totalReserved, color: DS.amber)
                Divider().overlay(DS.line)
                row("فائض للديون والأمان", data.surplusCarried, color: DS.gold)
                Divider().overlay(DS.line)
                row("المجموع = رصيدك", data.safeAvailable + data.totalReserved
                    + data.surplusCarried, bold: true)
            }
            .card(padding: 14)
            note("رصيدك متقسم على ثلاث جيوب افتراضية، مجموعها يساوي رصيدك بالضبط. الكاش منفصل وما يدخل هنا.")
            sectionTitle("آخر عملياتك")
            txnList(Array(data.transactions.reversed().prefix(15)),
                    emptyText: "ما فيه عمليات مسجلة بعد.")
        }
    }

    private var salaryDetail: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero("باقي على راتب يوم \(data.salaryDay)",
                 data.daysToSalary() == 0 ? "اليوم" : "\(data.daysToSalary()) يوم",
                 color: DS.gold)
            VStack(spacing: 0) {
                row("تاريخ الراتب القادم", nil,
                    subtitle: data.nextSalaryDate()
                        .formatted(date: .complete, time: .omitted))
                Divider().overlay(DS.line)
                row("مبلغ راتبك الشهري", data.salaryAmount)
                Divider().overlay(DS.line)
                row("تحضيرات متبقية قبل الراتب", nil,
                    subtitle: "\(data.upcomingPrepCount) تحضير")
                Divider().overlay(DS.line)
                row("فواتير محجوزة قبل الراتب", data.billsReserved,
                    subtitle: "\(data.billsDueBeforeSalary.count) فاتورة",
                    color: DS.amber)
            }
            .card(padding: 14)
            if !data.billsDueBeforeSalary.isEmpty {
                sectionTitle("الفواتير اللي قبل الراتب")
                billsList(data.billsDueBeforeSalary)
            }
        }
    }

    private var safeDetail: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero("تقدر تصرف بأمان", money(data.safeAvailable), color: DS.emerald)
            VStack(spacing: 0) {
                row("رصيدك الفعلي", data.balance)
                Divider().overlay(DS.line)
                row("ناقص المحجوز تلقائياً", -data.totalReserved, color: DS.amber)
                Divider().overlay(DS.line)
                row("الصافي بعد المحجوز", data.netAfterReserved, bold: true)
                if data.weekendConfigured {
                    Divider().overlay(DS.line)
                    row("متبقي ميزانية الويكند", data.weekendAllowanceRemaining)
                    Divider().overlay(DS.line)
                    row("المتاح = الأصغر بينهما", data.safeAvailable,
                        color: DS.emerald, bold: true)
                } else {
                    Divider().overlay(DS.line)
                    row("ناقص هدف رصيد الأمان", -data.buffer)
                    Divider().overlay(DS.line)
                    row("المتاح للصرف", data.safeAvailable,
                        color: DS.emerald, bold: true)
                }
            }
            .card(padding: 14)
            note(data.weekendConfigured
                 ? "عندك ميزانية ويكند مضبوطة، فالمتاح هو الأصغر بين متبقيها والصافي بعد المحجوز، وما ينزل تحت الصفر."
                 : "المتاح هو الصافي بعد المحجوز ناقص هدف رصيد الأمان، وما ينزل تحت الصفر.")
        }
    }

    private var reservedDetail: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero("محجوز تلقائياً من رصيدك", money(data.totalReserved),
                 color: DS.amber)
            VStack(spacing: 0) {
                row("تحضيرات الكلية (\(data.upcomingPrepCount))",
                    data.prepReserved)
                Divider().overlay(DS.line)
                row("فواتير قبل الراتب", data.billsReserved)
                Divider().overlay(DS.line)
                row("مخصصات ادخار", data.sinkingReserved)
                if data.goalsReserved > 0 {
                    Divider().overlay(DS.line)
                    row("أهداف ادخار محجوزة", data.goalsReserved)
                }
                if data.manualReservationsTotal > 0 {
                    Divider().overlay(DS.line)
                    row("محجوزات يدوية", data.manualReservationsTotal)
                }
                Divider().overlay(DS.line)
                row("المجموع المحجوز", data.totalReserved,
                    color: DS.amber, bold: true)
            }
            .card(padding: 14)
            note("هذي مبالغ معزولة افتراضياً من رصيدك لالتزامات جاية، فما تنحسب ضمن المتاح للصرف. اضغط أي سطر محجوز بشاشة المالية لتفصيل بنوده.")
            if !data.billsDueBeforeSalary.isEmpty {
                sectionTitle("الفواتير المحجوزة")
                billsList(data.billsDueBeforeSalary)
            }
        }
    }

    private var surplusDetail: some View {
        let debts = data.activeDebts + data.deferredDebts
        return VStack(alignment: .leading, spacing: 16) {
            hero("فائض للديون والأمان", money(data.surplusCarried),
                 color: data.surplusCarried >= 0 ? DS.gold : DS.red)
            VStack(spacing: 0) {
                row("الصافي بعد المحجوز", data.netAfterReserved)
                Divider().overlay(DS.line)
                row("ناقص المتاح للصرف بأمان", -data.safeAvailable,
                    color: DS.emerald)
                Divider().overlay(DS.line)
                row("الفائض", data.surplusCarried, color: DS.gold, bold: true)
            }
            .card(padding: 14)
            note("الفائض هو اللي يبقى من رصيدك بعد المحجوز والمتاح، وهو المبلغ المرشح لسداد الديون أو تعزيز الأمان. ما انخصم منه شيء تلقائياً.")
            sectionTitle("ديونك المتبقية")
            if debts.isEmpty {
                note("ما عندك ديون نشطة أو مؤجلة مسجلة.")
            } else {
                VStack(spacing: 0) {
                    ForEach(debts) { debt in
                        row(debt.name, debt.remaining,
                            subtitle: debt.isDeferred ? "مؤجل" : "نشط")
                        if debt.id != debts.last?.id {
                            Divider().overlay(DS.line)
                        }
                    }
                    Divider().overlay(DS.line)
                    row("مجموع المتبقي", data.totalActiveDebtRemaining,
                        bold: true)
                }
                .card(padding: 14)
            }
        }
    }

    // MARK: reserved parts

    private var prepDetail: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero("محجوز لتحضيرات الكلية", money(data.prepReserved),
                 color: DS.amber)
            VStack(spacing: 0) {
                row("تحضيرات متبقية قبل الراتب", nil,
                    subtitle: "\(data.upcomingPrepCount) تحضير")
                Divider().overlay(DS.line)
                row("المتبقي من تحضير هالأسبوع", data.currentWeekPrepRemaining,
                    color: DS.gold)
                Divider().overlay(DS.line)
                row("تكلفة التحضير الواحد (القالب)", data.prepTemplateTotal)
                Divider().overlay(DS.line)
                row("إجمالي محجوز التحضيرات", data.prepReserved,
                    color: DS.amber, bold: true)
            }
            .card(padding: 14)
            if data.vacationMode {
                note("وضع الإجازة مفعّل، فحجز التحضير متوقف والمحجوز صفر مهما كان عدد التحضيرات.")
            }
            if let template = data.prepTemplate, !template.items.isEmpty {
                let paidIds = Set(data.currentWeekPrepPaidItemIds)
                sectionTitle("بنود قالب التحضير")
                VStack(spacing: 0) {
                    ForEach(template.items) { item in
                        let isPaid = paidIds.contains(item.id)
                        row(item.label, item.amount,
                            subtitle: isPaid ? "مدفوع هالأسبوع" : "متبقي لهالأسبوع",
                            color: isPaid ? DS.emerald : DS.beige)
                        if item.id != template.items.last?.id {
                            Divider().overlay(DS.line)
                        }
                    }
                    Divider().overlay(DS.line)
                    row("مجموع القالب", template.total, bold: true)
                }
                .card(padding: 14)
            } else {
                note("ما عندك قالب تحضير ببنود بعد، فتكلفة التحضير صفر.")
            }
        }
    }

    private func billsList(_ bills: [RecurringBill]) -> some View {
        let sorted = bills.sorted { $0.effectiveNextDue < $1.effectiveNextDue }
        return VStack(spacing: 0) {
            ForEach(sorted) { bill in
                let count = data.billOccurrences(
                    bill, until: data.nextSalaryDate()).count
                row(bill.name, data.billReservedAmount(bill),
                    subtitle: "\(bill.cycleTitle) · تستحق \(bill.effectiveNextDue.formatted(date: .abbreviated, time: .omitted))"
                        + (count > 1 ? " · \(count) دفعات قبل الراتب" : ""))
                if bill.id != sorted.last?.id {
                    Divider().overlay(DS.line)
                }
            }
            Divider().overlay(DS.line)
            row("المجموع", sorted.reduce(0) {
                $0 + data.billReservedAmount($1)
            }, bold: true)
        }
        .card(padding: 14)
    }

    private var billsDetail: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero("محجوز لفواتير قبل الراتب", money(data.billsReserved),
                 color: DS.amber)
            if data.billsDueBeforeSalary.isEmpty {
                note("ما فيه فواتير نشطة تستحق قبل راتب يوم \(data.salaryDay).")
            } else {
                billsList(data.billsDueBeforeSalary)
                note("المحجوز يجمع كل دفعة تستحق قبل الراتب أو بيومه، فالفاتورة الأسبوعية تنحجز بعدد مرات استحقاقها.")
            }
        }
    }

    private var sinkingDetail: some View {
        let funds = data.bills.filter {
            $0.active && $0.isSinkingFund && !(data.vacationMode && $0.pauseInVacation)
        }
        return VStack(alignment: .leading, spacing: 16) {
            hero("مخصصات ادخار محجوزة", money(data.sinkingReserved),
                 color: DS.amber)
            if funds.isEmpty {
                note("ما عندك مخصصات ادخار نشطة محجوزة حالياً.")
            } else {
                VStack(spacing: 0) {
                    ForEach(funds) { fund in
                        row(fund.name, fund.savedSoFar,
                            subtitle: fund.targetAmount > 0
                                ? "الهدف \(money(fund.targetAmount))"
                                : nil)
                        if fund.id != funds.last?.id {
                            Divider().overlay(DS.line)
                        }
                    }
                    Divider().overlay(DS.line)
                    row("المجموع المحجوز", data.sinkingReserved, bold: true)
                }
                .card(padding: 14)
                note("المحجوز هو اللي جمعته فعلياً بكل مخصص، مو مبلغه الكامل.")
            }
        }
    }

    private var goalsDetail: some View {
        let reservedGoals = data.goals.filter { $0.isReservedInBank && $0.saved > 0 }
        return VStack(alignment: .leading, spacing: 16) {
            hero("أهداف ادخار محجوزة بالحساب", money(data.goalsReserved), color: DS.amber)
            if reservedGoals.isEmpty {
                note("ما عندك أهداف ادخار محجوزة داخل الحساب.")
            } else {
                VStack(spacing: 0) {
                    ForEach(reservedGoals) { goal in
                        row(goal.name, goal.saved,
                            subtitle: goal.target > 0 ? "الهدف \(money(goal.target))" : nil)
                        if goal.id != reservedGoals.last?.id {
                            Divider().overlay(DS.line)
                        }
                    }
                    Divider().overlay(DS.line)
                    row("المجموع المحجوز", data.goalsReserved, bold: true)
                }
                .card(padding: 14)
                note("هذي المبالغ معزولة داخل حسابك لأهدافك بدون ما تخصم من رصيد البنك.")
            }
        }
    }

    private var manualDetail: some View {
        let open = data.reservations.filter { !$0.spent }
        return VStack(alignment: .leading, spacing: 16) {
            hero("محجوزاتك اليدوية", money(data.manualReservationsTotal),
                 color: DS.amber)
            if open.isEmpty {
                note("ما عندك محجوزات يدوية مفتوحة.")
            } else {
                VStack(spacing: 0) {
                    ForEach(open) { item in
                        row(item.title, item.amount, subtitle: item.category)
                        if item.id != open.last?.id {
                            Divider().overlay(DS.line)
                        }
                    }
                    Divider().overlay(DS.line)
                    row("المجموع المحجوز", data.manualReservationsTotal,
                        bold: true)
                }
                .card(padding: 14)
                note("المحجوزات اللي انصرفت ما تنحسب هنا.")
            }
        }
    }

    // MARK: caps / risk / cash

    private var dailyCapDetail: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero("سقفك اليومي", money(data.dailyCap),
                 color: DS.riskColor(data.riskLevel))
            VStack(spacing: 0) {
                row("رصيدك الفعلي", data.balance)
                Divider().overlay(DS.line)
                row("ناقص المحجوز تلقائياً", -data.totalReserved, color: DS.amber)
                Divider().overlay(DS.line)
                row("ناقص هدف رصيد الأمان", -data.buffer)
                Divider().overlay(DS.line)
                row("الحر بعد المحجوز والأمان", data.freeBalance, bold: true)
                Divider().overlay(DS.line)
                row("مقسوم على أيام باقية للراتب", nil,
                    subtitle: "\(max(data.daysToSalary(), 1)) يوم")
                Divider().overlay(DS.line)
                row("سقفك اليومي", data.dailyCap,
                    color: DS.riskColor(data.riskLevel), bold: true)
            }
            .card(padding: 14)
            note("لو صرفت بهذا السقف كل يوم، توصل يوم الراتب ورصيد الأمان والمحجوزات سليمة.")
        }
    }

    private var weekendDates: [Date] {
        let cal = Calendar.current
        var day = cal.startOfDay(for: Date())
        let end = cal.startOfDay(for: data.nextSalaryDate())
        var dates: [Date] = []
        var guardSteps = 0
        while day <= end && guardSteps < 70 {
            if cal.component(.weekday, from: day) >= 5 { dates.append(day) }
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day
            guardSteps += 1
        }
        return dates
    }

    private var weekendCapDetail: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero("سقف الويكند باليوم", money(data.weekendDailyCap),
                 color: DS.emerald)
            VStack(spacing: 0) {
                row("المتاح للصرف بأمان", data.safeAvailable, color: DS.emerald)
                Divider().overlay(DS.line)
                row("مقسوم على أيام ويكند باقية", nil,
                    subtitle: "\(data.remainingWeekendDaysUntilSalary) يوم (خميس/جمعة/سبت)")
                Divider().overlay(DS.line)
                row("سقف كل يوم ويكند", data.weekendDailyCap,
                    color: DS.emerald, bold: true)
            }
            .card(padding: 14)
            if weekendDates.isEmpty {
                note("ما باقي أيام ويكند قبل الراتب، فانحسب السقف على يوم واحد.")
            } else {
                sectionTitle("أيام الويكند الباقية")
                VStack(spacing: 0) {
                    ForEach(weekendDates, id: \.self) { day in
                        row(day.formatted(date: .complete, time: .omitted),
                            data.weekendDailyCap)
                        if day != weekendDates.last {
                            Divider().overlay(DS.line)
                        }
                    }
                }
                .card(padding: 14)
            }
        }
    }

    private var riskDetail: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero("مؤشر الخطر", data.riskLevel.title,
                 color: DS.riskColor(data.riskLevel))
            note(data.riskLevel.message)
            VStack(spacing: 0) {
                row("رصيدك الفعلي", data.balance)
                Divider().overlay(DS.line)
                row("المحجوز تلقائياً", data.totalReserved, color: DS.amber)
                Divider().overlay(DS.line)
                row("الحر بعد المحجوز والأمان", data.freeBalance)
                Divider().overlay(DS.line)
                row("سقفك اليومي", data.dailyCap,
                    color: DS.riskColor(data.riskLevel))
            }
            .card(padding: 14)
            note("المؤشر ينحسب من سقفك اليومي والحر بعد المحجوز والأمان: سقف فوق 40 بالسليم، وبين 20 و40 انتبه، وتحت 20 منطقة خطر، وإذا الرصيد صار قد المحجوز أو أقل فهي طوارئ.")
        }
    }

    private var cashDetail: some View {
        let cashTxns = data.transactions
            .filter { $0.source == "كاش" }
            .sorted { $0.date > $1.date }
        return VStack(alignment: .leading, spacing: 16) {
            hero("كاش معك", money(data.cashBalance))
            note("الكاش محفظة منفصلة عن رصيد الحساب، وعملياته ما تخصم من الرصيد الفعلي.")
            sectionTitle("عمليات الكاش المسجلة")
            txnList(cashTxns, emptyText: "ما فيه عمليات كاش مسجلة بعد.")
            if !cashTxns.isEmpty {
                note("رصيد الكاش قد يشمل مبلغ التهيئة أو تسويات، فمجموع العمليات هنا ما يلزم يساويه.")
            }
        }
    }

    private var todaySpendDetail: some View {
        VStack(alignment: .leading, spacing: 16) {
            hero("تقدر تصرف اليوم", money(data.spendTodayHeadline),
                 color: DS.emerald)
            VStack(spacing: 0) {
                row("سقفك اليومي لين الراتب", data.dailyCap)
                Divider().overlay(DS.line)
                row("سقف الويكند اليومي", data.weekendDailyCap)
                Divider().overlay(DS.line)
                row("متاح للصرف بأمان", data.safeAvailable, color: DS.emerald)
                Divider().overlay(DS.line)
                row("صرفت اليوم فعلياً", data.todayExpenses, color: DS.orange)
                Divider().overlay(DS.line)
                row("تقدر تصرف اليوم", data.spendTodayHeadline,
                    color: DS.emerald, bold: true)
            }
            .card(padding: 14)
            note(data.weekendBudgetExhausted
                 ? "ميزانية الويكند منتهية، لكن عندك فائض حر بعد الأمان، فالسقف المعروض محسوب من الفائض."
                 : (data.weekendConfigured
                    ? "في الويكند (الخميس–السبت) يُحسب سقف الويكند مباشرة بدون تقييده بأيام الدوام بالكلية."
                    : "الرقم الرئيسي هو سقفك اليومي: الحر بعد المحجوز ورصيد الأمان مقسوم على أيام الراتب."))
        }
    }

    // MARK: month numbers

    private var monthExpenseTxns: [Txn] {
        let cal = Calendar.current
        return data.transactions
            .filter { $0.amount < 0
                && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .sorted { $0.date > $1.date }
    }

    private var monthIncomeTxns: [Txn] {
        let cal = Calendar.current
        return data.transactions
            .filter { $0.amount > 0
                && cal.isDate($0.date, equalTo: Date(), toGranularity: .month) }
            .sorted { $0.date > $1.date }
    }

    private var monthExpensesDetail: some View {
        let txns = monthExpenseTxns
        let categories = categoryBreakdown(txns)
        return VStack(alignment: .leading, spacing: 16) {
            hero("مصاريف هذا الشهر", money(data.monthExpenses), color: DS.orange)
            VStack(spacing: 0) {
                row("المصاريف الفعلية (مثل الرسم)", data.monthActualSpending, color: DS.orange)
                Divider().overlay(DS.line)
                row("سداد ديون وادخار", data.monthDebtAndSavingsOutflow, color: DS.gold)
                Divider().overlay(DS.line)
                row("الإجمالي الصادر", data.monthExpenses, bold: true)
            }
            .card(padding: 14)
            if !categories.isEmpty {
                sectionTitle("حسب التصنيف")
                VStack(spacing: 0) {
                    ForEach(Array(categories.enumerated()), id: \.offset) { pair in
                        row(pair.element.0, pair.element.1)
                        if pair.offset != categories.count - 1 {
                            Divider().overlay(DS.line)
                        }
                    }
                    Divider().overlay(DS.line)
                    row("المجموع", data.monthExpenses, color: DS.orange,
                        bold: true)
                }
                .card(padding: 14)
            }
            sectionTitle("العمليات (\(txns.count))")
            txnList(txns, emptyText: "ما فيه مصاريف مسجلة هالشهر بعد.")
        }
    }

    private var monthIncomeDetail: some View {
        let txns = monthIncomeTxns
        return VStack(alignment: .leading, spacing: 16) {
            hero("إيداعات هذا الشهر", money(data.monthIncome), color: DS.emerald)
            sectionTitle("العمليات (\(txns.count))")
            txnList(txns, emptyText: "ما فيه إيداعات مسجلة هالشهر بعد.")
        }
    }

    private var monthNetDetail: some View {
        let net = data.monthIncome - data.monthExpenses
        return VStack(alignment: .leading, spacing: 16) {
            hero("صافي هذا الشهر", money(net),
                 color: net >= 0 ? DS.emerald : DS.red)
            VStack(spacing: 0) {
                row("الإيداعات", data.monthIncome, color: DS.emerald)
                Divider().overlay(DS.line)
                row("ناقص المصاريف", -data.monthExpenses, color: DS.orange)
                Divider().overlay(DS.line)
                row("الصافي", net, color: net >= 0 ? DS.emerald : DS.red,
                    bold: true)
            }
            .card(padding: 14)
            sectionTitle("إيداعات الشهر")
            txnList(monthIncomeTxns, emptyText: "ما فيه إيداعات مسجلة هالشهر بعد.")
            sectionTitle("مصاريف الشهر")
            txnList(monthExpenseTxns, emptyText: "ما فيه مصاريف مسجلة هالشهر بعد.")
        }
    }

    private func categoryDetail(_ name: String) -> some View {
        let cal = Calendar.current
        let txns = data.transactions
            .filter { $0.amount < 0 && $0.category == name
                && cal.isDate($0.date, equalTo: Date(),
                              toGranularity: .month) }
            .sorted { $0.date > $1.date }
        let total = txns.reduce(0) { $0 - $1.amount }
        return VStack(alignment: .leading, spacing: 16) {
            hero("مصاريف \(name) هالشهر", money(total), color: DS.orange)
            note("هذا مجموع التصنيف هالشهر بس، مثل رسم «وين تروح فلوسك؟» اللي يستبعد الديون والتسويات.")
            sectionTitle("العمليات (\(txns.count))")
            txnList(txns, emptyText: "ما فيه عمليات بهذا التصنيف.")
        }
    }
}
