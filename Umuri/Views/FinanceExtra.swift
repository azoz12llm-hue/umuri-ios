import UIKit
import SwiftUI
import UniformTypeIdentifiers

func financeSheet<Content: View>(title: String,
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

func financeSheetWrap<Content: View>(store: Store,
                                     @ViewBuilder content: () -> Content) -> some View {
    content()
        .environmentObject(store)
        .environment(\.layoutDirection, .rightToLeft)
}

// MARK: - Quick college prep checklist

struct PrepChecklistView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var items: [PrepTemplateItem] = []
    @State private var selectedIds: Set<String> = []
    @State private var loaded = false

    private var paidIds: Set<String> { Set(store.data.currentWeekPrepPaidItemIds) }
    private var remainingItems: [PrepTemplateItem] {
        items.filter { !paidIds.contains($0.id) }
    }
    private var checkedTotal: Double {
        remainingItems.filter { selectedIds.contains($0.id) }.reduce(0) { $0 + $1.amount }
    }

    var body: some View {
        financeSheet(title: "تحضير الأسبوع") {
            if store.data.prepTemplate == nil {
                EmptyState(icon: "checklist",
                           title: "ما عندك قالب تحضير بعد",
                           message: "أضف بنود تحضيرك من إعدادات المالية، أو استورد بياناتك JSON.")
                GoldButton(title: "إنشاء قالب فارغ", icon: "plus") {
                    store.data.prepTemplates = [PrepTemplate(name: "تحضير الكلية الأسبوعي")]
                    items = []
                    selectedIds = []
                    loaded = true
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    if store.data.prepDoneThisWeek {
                        Label("تحضير هالأسبوع خالص بالكامل",
                              systemImage: "checkmark.seal.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(DS.emerald)
                    } else if !paidIds.isEmpty {
                        Label("مدفوع جزئياً · باقي \(Money.fmt(store.data.currentWeekPrepRemaining, hide: store.data.hideAmounts))",
                              systemImage: "clock.badge.checkmark.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(DS.gold)
                    }
                    Text("علّم على البنود اللي خلصتها وعدّل أي مبلغ قبل الدفع.")
                        .font(.subheadline).foregroundStyle(DS.muted)
                    ForEach(Array(items.enumerated()), id: \.element.id) { pair in
                        let isPaid = paidIds.contains(pair.element.id)
                        let isSelected = selectedIds.contains(pair.element.id)
                        HStack(spacing: 12) {
                            if isPaid {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.title2)
                                    .foregroundStyle(DS.emerald)
                            } else {
                                Button {
                                    if isSelected { selectedIds.remove(pair.element.id) }
                                    else { selectedIds.insert(pair.element.id) }
                                    Haptics.tap()
                                } label: {
                                    Image(systemName: isSelected
                                          ? "checkmark.square.fill" : "square")
                                        .font(.title2)
                                        .foregroundStyle(isSelected ? DS.emerald : DS.muted)
                                }
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(pair.element.label)
                                    .foregroundStyle(isPaid ? DS.muted : DS.beige)
                                    .strikethrough(isPaid)
                                    .lineLimit(2)
                                if isPaid {
                                    Text("تم دفعه هالأسبوع")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(DS.emerald)
                                }
                            }
                            Spacer()
                            if isPaid {
                                Text(Money.fmt(pair.element.amount, hide: store.data.hideAmounts))
                                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                                    .foregroundStyle(DS.muted)
                            } else {
                                AmountField(label: "ريال", value: Binding(
                                    get: { items[pair.offset].amount },
                                    set: { items[pair.offset].amount = $0 }))
                                    .frame(width: 120)
                            }
                        }
                        .padding(.vertical, 6)
                        if pair.offset < items.count - 1 {
                            Divider().overlay(DS.line)
                        }
                    }
                    HStack {
                        Text("مجموع المحدد").font(.headline).foregroundStyle(DS.beige)
                        Spacer()
                        Text(Money.fmt(checkedTotal, hide: store.data.hideAmounts))
                            .font(.title3.weight(.bold)).monospacedDigit()
                            .foregroundStyle(DS.gold)
                    }
                }
                .card()

                GoldButton(title: store.data.prepDoneThisWeek
                               ? "معتمد هالأسبوع" : "دفع المحدد وخصمه",
                           icon: "checkmark") { approve(deduct: true) }
                    .opacity(store.data.prepDoneThisWeek || selectedIds.isEmpty ? 0.45 : 1)
                    .disabled(store.data.prepDoneThisWeek || selectedIds.isEmpty)

                if !store.data.prepDoneThisWeek && !selectedIds.isEmpty {
                    Button("تعليم المحدد كمدفوع بدون خصم") {
                        approve(deduct: false)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.gold)
                }

                Text("تقدر تدفع التحضير على دفعات، والمحجوز ينقص بقدر البنود اللي خلصتها فقط.")
                    .font(.caption).foregroundStyle(DS.muted)
                    .multilineTextAlignment(.center)
            }
        }
        .onAppear {
            if !loaded {
                let templateItems = store.data.prepTemplate?.items ?? []
                items = templateItems
                let paid = Set(store.data.currentWeekPrepPaidItemIds)
                selectedIds = Set(templateItems.filter { !paid.contains($0.id) }.map { $0.id })
                loaded = true
            }
        }
    }

    private func approve(deduct: Bool) {
        guard !store.data.prepDoneThisWeek else {
            store.showToast("تحضير هالأسبوع مكتمل من قبل")
            return
        }
        let ids = remainingItems.filter { selectedIds.contains($0.id) }.map { $0.id }
        guard !ids.isEmpty else { return }
        let total = checkedTotal
        let editedItems = items
        if let txnId = store.payPrepItems(itemIds: ids,
                                          editedItems: editedItems,
                                          deductFromBalance: deduct) {
            let msg = deduct
                ? "خصمنا \(Money.fmt(total)) للتحضير"
                : "علّمنا بنود التحضير كمدفوعة بدون خصم"
            store.showToast(msg, undoTxnId: txnId)
        }
        Haptics.success()
        dismiss()
    }
}

// MARK: - One-tap balance reconciliation

struct ReconcileView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var bankBalance: Double = 0
    @State private var loaded = false

    private var diff: Double { bankBalance - store.data.balance }

    var body: some View {
        financeSheet(title: "تسوية الرصيد") {
            VStack(alignment: .leading, spacing: 14) {
                Text("اكتب الرقم الظاهر الحين في تطبيق البنك، ونطابق التطبيق عليه.")
                    .font(.subheadline).foregroundStyle(DS.muted)
                HStack(spacing: 12) {
                    StatBlock(label: "رصيد التطبيق",
                              value: Money.fmt(store.data.balance,
                                               hide: store.data.hideAmounts))
                    StatBlock(label: "الفرق",
                              value: Money.fmt(diff, hide: store.data.hideAmounts),
                              color: diff == 0 ? DS.muted
                                  : (diff > 0 ? DS.emerald : DS.orange))
                }
                AmountField(label: "رصيد البنك الفعلي", value: $bankBalance)
                if diff != 0 {
                    Text(diff > 0
                         ? "بينسجل الفرق كدخل إضافي."
                         : "بينسجل الفرق كتسوية / نثريات.")
                        .font(.caption).foregroundStyle(DS.muted)
                }
            }
            .card()
            GoldButton(title: "طابق الرصيد", icon: "checkmark") {
                let target = bankBalance
                let difference = diff
                if difference != 0 {
                    store.record(amount: difference,
                                 title: difference > 0 ? "دخل إضافي (تسوية)"
                                     : "تسوية رصيد / نثريات",
                                 category: "تسوية", source: "تعديل") { d in
                        d.balance = target
                    }
                }
                Haptics.success()
                dismiss()
            }
        }
        .onAppear {
            if !loaded {
                bankBalance = store.data.balance
                loaded = true
            }
        }
    }
}

// MARK: - Payday wizard

struct PaydayWizardView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var salary: Double = 0
    @State private var debtPayment: Double = 0
    @State private var weekendBudget: Double = 0
    @State private var investment: Double = 0
    @State private var overrideDuplicate = false
    @State private var loaded = false

    private var data: AppData { store.data }
    private var recentPayday: Bool {
        guard let last = data.lastPaydayAt else { return false }
        return Date().timeIntervalSince(last) < 25 * 86400
    }
    /// Estimated basic reservations for the coming salary period.
    private var basicReservedEstimate: Double {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .month, value: 1, to: start) ?? start
        var sundays = 0
        if !data.vacationMode {
            var day = start
            var steps = 0
            while day <= end && steps < 40 {
                if cal.component(.weekday, from: day) == 7 { sundays += 1 }
                day = cal.date(byAdding: .day, value: 1, to: day) ?? day
                steps += 1
            }
        }
        let billsTotal = data.bills
            .filter { $0.active && !$0.isSinkingFund && !(data.vacationMode && $0.pauseInVacation) }
            .reduce(0) {
                $0 + Double(data.billOccurrences($1, until: end).count)
                    * $1.amount
            }
        return Double(sundays) * (data.vacationMode ? 0 : data.prepTemplateTotal) + billsTotal
    }
    private var plannedOut: Double { debtPayment + investment }
    private var leftAfterPlan: Double {
        data.balance + salary - basicReservedEstimate - plannedOut - weekendBudget
    }

    var body: some View {
        financeSheet(title: "يوم الراتب") {
            VStack(alignment: .leading, spacing: 14) {
                if recentPayday {
                    Label("سجلت نزول راتب قريب، تأكد إنه مو تكرار",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(DS.amber)
                    Toggle("هذا راتب جديد فعلاً", isOn: $overrideDuplicate)
                        .tint(DS.gold).foregroundStyle(DS.beige)
                }
                AmountField(label: "مبلغ الراتب", value: $salary)
                HStack(spacing: 12) {
                    StatBlock(label: "محجوزات أساسية تقريبية",
                              value: Money.fmt(basicReservedEstimate,
                                               hide: data.hideAmounts),
                              color: DS.amber)
                    StatBlock(label: "بيبقى بعد الخطة",
                              value: Money.fmt(leftAfterPlan, hide: data.hideAmounts),
                              color: leftAfterPlan >= 0 ? DS.emerald : DS.red)
                }
                Text("المحجوزات الأساسية تنعزل تلقائياً بالمظاريف، ما تنخصم من رصيدك.")
                    .font(.caption).foregroundStyle(DS.muted)
            }
            .card()

            VStack(alignment: .leading, spacing: 16) {
                SectionTitle(title: "توزيع الشهر")
                amountRow(title: "دفعات ديون نشطة", value: $debtPayment,
                          maxValue: data.totalActiveDebtRemaining)
                if let first = data.firstPriorityDebt {
                    Text("تبدأ بأولوية: \(first.name) · المتبقي \(Money.fmt(first.remaining, hide: data.hideAmounts))")
                        .font(.caption).foregroundStyle(DS.muted)
                }
                amountRow(title: "ميزانية الويكند واليوميات", value: $weekendBudget,
                          maxValue: salary)
                amountRow(title: "مخصص استثمار / أسهم (اختياري)", value: $investment,
                          maxValue: salary)
            }
            .card()

            GoldButton(title: "اعتماد الشهر", icon: "checkmark") { approve() }
                .opacity(recentPayday && !overrideDuplicate ? 0.4 : 1)
                .disabled(recentPayday && !overrideDuplicate)
        }
        .onAppear {
            if !loaded {
                salary = SliderRange.clamp(data.salaryAmount,
                                           max: .greatestFiniteMagnitude)
                // Weekend default can exceed the salary (or salary can be
                // zero): an unclamped value above the slider's upper bound
                // crashed the sheet on open.
                weekendBudget = SliderRange.clamp(
                    data.defaultMonthlyWeekendBudget, max: salary)
                if let first = data.firstPriorityDebt {
                    debtPayment = SliderRange.clamp(
                        min(first.remaining, max(data.surplusCarried, 0)),
                        max: data.totalActiveDebtRemaining)
                }
                loaded = true
            }
        }
        .onChange(of: salary) { _, newSalary in
            weekendBudget = SliderRange.clamp(weekendBudget, max: newSalary)
            investment = SliderRange.clamp(investment, max: newSalary)
        }
    }

    // No Slider here on purpose: on first render salary is still 0, so
    // the range was 0...1 with step 5 (step wider than the whole range),
    // which crashed the sheet the moment it opened. Amount field plus
    // quick +/- chips cannot leave a valid range.
    private func amountRow(title: String, value: Binding<Double>,
                           maxValue: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).foregroundStyle(DS.beige)
                Spacer()
                Text(Money.fmt(value.wrappedValue, hide: data.hideAmounts))
                    .font(.headline).monospacedDigit().foregroundStyle(DS.gold)
            }
            AmountField(label: "اكتب المبلغ", value: value, maxValue: maxValue)
            HStack(spacing: 8) {
                Chip(title: "-100") { adjust(value, by: -100, maxValue: maxValue) }
                Chip(title: "+50") { adjust(value, by: 50, maxValue: maxValue) }
                Chip(title: "+100") { adjust(value, by: 100, maxValue: maxValue) }
                Chip(title: "+500") { adjust(value, by: 500, maxValue: maxValue) }
                Chip(title: "تصفير") { value.wrappedValue = 0 }
            }
        }
    }

    private func adjust(_ value: Binding<Double>, by delta: Double,
                        maxValue: Double) {
        let current = value.wrappedValue.isFinite ? value.wrappedValue : 0
        value.wrappedValue = SliderRange.clamp(current + delta, max: maxValue)
    }

    private func approve() {
        let salaryAmount = salary
        var remainingDebtPayment = debtPayment
        let weekend = weekendBudget
        let invest = investment
        // 1) Salary landing as its own transaction.
        store.record(amount: salaryAmount, title: "نزول الراتب",
                     category: "راتب", source: "راتب") { d in
            d.balance += salaryAmount
            d.salaryAmount = salaryAmount
            d.weekendAllowanceRemaining = weekend
            if weekend > 0 { d.defaultMonthlyWeekendBudget = weekend }
            d.lastPaydayAt = Date()
            // A prep already paid for the coming Sunday stays paid;
            // payday must not reset its state.
            if invest > 0 {
                d.reservations.append(Reservation(title: "مخصص استثمار",
                                                  amount: invest,
                                                  category: "استثمار"))
            }
        }
        // 2) Each debt payment as its own transaction, in priority order,
        //    so charts and month expenses reflect them accurately.
        let order = store.data.activeDebts.map { $0.id }
        for debtId in order {
            if remainingDebtPayment <= 0.005 { break }
            guard let debt = store.data.debts.first(where: { $0.id == debtId })
            else { continue }
            let pay = min(remainingDebtPayment, debt.remaining)
            if pay <= 0 { continue }
            let debtName = debt.name
            store.record(amount: -pay, title: "سداد \(debtName)",
                         category: "ديون وأقساط", source: "دين") { d in
                d.balance -= pay
                if let i = d.debts.firstIndex(where: { $0.id == debtId }) {
                    d.debts[i].payments.append(DebtPayment(amount: pay))
                    if d.debts[i].remaining <= 0.005 {
                        d.debts[i].completedAt = Date()
                        d.debts[i].status = "completed"
                    }
                }
            }
            remainingDebtPayment -= pay
        }
        Haptics.success()
        store.showToast("نزل الراتب واعتمدنا توزيع الشهر")
        dismiss()
    }
}

// MARK: - Bills list + editor

struct BillsSection: View {
    @EnvironmentObject var store: Store
    @State private var showAdd = false
    @State private var editing: RecurringBill? = nil
    @State private var spending: RecurringBill? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "الفواتير والالتزامات الدورية",
                         actionTitle: "فاتورة جديدة") { showAdd = true }
            if store.data.bills.isEmpty {
                EmptyState(icon: "doc.text",
                           title: "ما عندك فواتير دورية",
                           message: "أضف باقة النت والحلاقة وغيرها، وينحجز مبلغها تلقائياً قبل الراتب.")
            } else {
                VStack(spacing: 0) {
                    ForEach(store.data.bills) { bill in
                        billRow(bill)
                        if bill.id != store.data.bills.last?.id {
                            Divider().overlay(DS.line)
                        }
                    }
                }
                .card(padding: 14)
            }
        }
        .sheet(isPresented: $showAdd) {
            financeSheetWrap(store: store) { BillEditView(bill: nil) }
        }
        .sheet(item: $editing) { bill in
            financeSheetWrap(store: store) { BillEditView(bill: bill) }
        }
        .sheet(item: $spending) { bill in
            financeSheetWrap(store: store) { FundSpendView(fund: bill) }
        }
    }

    private func billRow(_ bill: RecurringBill) -> some View {
        HStack(spacing: 12) {
            Image(systemName: bill.isSinkingFund ? "archivebox.fill" : "doc.text.fill")
                .foregroundStyle(DS.gold)
            VStack(alignment: .leading, spacing: 2) {
                Text(bill.name).foregroundStyle(DS.beige)
                Text(billSubtitle(bill))
                    .font(.caption).foregroundStyle(DS.muted)
            }
            Spacer()
            VStack(alignment: .leading, spacing: 2) {
                Text(Money.fmt(bill.amount, hide: store.data.hideAmounts))
                    .monospacedDigit().foregroundStyle(DS.beige)
                Text(bill.deductionMode == "auto" ? "خصم تلقائي" : "تنبيه وسداد")
                    .font(.caption2).foregroundStyle(DS.muted)
            }
            if bill.isSinkingFund && bill.savedSoFar > 0 {
                Button("صرفت منها") { spending = bill }
                    .font(.caption.weight(.bold)).foregroundStyle(DS.gold)
                    .buttonStyle(.borderless)
            }
            Button { editing = bill } label: {
                Image(systemName: "pencil").foregroundStyle(DS.gold)
            }
        }
        .padding(.vertical, 10)
        .opacity(bill.active ? 1 : 0.45)
    }

    private func billSubtitle(_ bill: RecurringBill) -> String {
        var parts = [bill.cycleTitle]
        if bill.isSinkingFund {
            parts.append("المجموع \(Money.fmt(bill.savedSoFar, hide: store.data.hideAmounts))")
            if bill.targetAmount > 0 {
                parts.append("من \(Money.fmt(bill.targetAmount, hide: store.data.hideAmounts))")
            }
        } else {
            let days = bill.daysUntilDue
            if days < 0 { parts.append("متأخرة \(abs(days)) يوم") }
            else if days == 0 { parts.append("تستحق اليوم") }
            else { parts.append("بعد \(days) يوم") }
        }
        if bill.pauseInVacation { parts.append("تتوقف بالإجازة") }
        if !bill.active { parts.append("موقوفة") }
        return parts.joined(separator: " · ")
    }
}

struct FundSpendView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let fund: RecurringBill
    @State private var amount: Double = 0

    var body: some View {
        financeSheet(title: "صرف من \(fund.name)") {
            Text("المجموع بالمخصص \(Money.fmt(fund.savedSoFar, hide: store.data.hideAmounts)). المبلغ ينخصم من رصيدك ومن المخصص.")
                .font(.subheadline).foregroundStyle(DS.muted)
            AmountField(label: "كم صرفت؟", value: $amount)
            if amount > fund.savedSoFar {
                Label("المبلغ أكبر من المتاح بالمخصص (\(Money.fmt(fund.savedSoFar)))؛ الفرق بينخصم من رصيدك الحر.",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DS.amber)
                    .noticeCard(padding: 12)
            }
            GoldButton(title: "تسجيل الصرف", icon: "checkmark") {
                guard amount > 0 else { return }
                store.spendFromFund(id: fund.id, amount: amount)
                dismiss()
            }
        }
    }
}

struct BillEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    let bill: RecurringBill?
    @State private var name = ""
    @State private var amount: Double = 0
    @State private var cycleType = "monthly_fixed_day"
    @State private var cycleValue: Int = 28
    @State private var dayOfMonth: Int = 1
    @State private var nextDue = Date()
    @State private var promptDays: Int = 3
    @State private var mode = "prompt"
    @State private var pauseVacation = false
    @State private var sinking = false
    @State private var savedSoFar: Double = 0
    @State private var target: Double = 0
    @State private var active = true
    @State private var loaded = false
    @State private var confirmDelete = false

    var body: some View {
        financeSheet(title: bill == nil ? "فاتورة جديدة" : "تعديل الفاتورة") {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("الاسم").font(.caption).foregroundStyle(DS.muted)
                    TextField("مثال: باقة النت", text: $name)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
                }
                AmountField(label: sinking ? "مبلغ المخصص الدوري" : "المبلغ",
                            value: $amount)
                Picker("الدورة", selection: $cycleType) {
                    Text("كل كم يوم").tag("every_n_days")
                    Text("أسبوعي").tag("weekly")
                    Text("شهري بيوم ثابت").tag("monthly_fixed_day")
                }
                .pickerStyle(.segmented)
                if cycleType == "every_n_days" {
                    Stepper("كل \(cycleValue) يوم", value: $cycleValue, in: 1...120)
                        .foregroundStyle(DS.beige)
                }
                if cycleType == "monthly_fixed_day" {
                    Stepper("يوم الاستحقاق: \(dayOfMonth)", value: $dayOfMonth, in: 1...31)
                        .foregroundStyle(DS.beige)
                }
                DatePicker("الاستحقاق القادم", selection: $nextDue,
                           displayedComponents: [.date])
                    .foregroundStyle(DS.beige)
                Picker("طريقة الخصم", selection: $mode) {
                    Text("تنبيه ثم سداد").tag("prompt")
                    Text("خصم تلقائي").tag("auto")
                }
                .pickerStyle(.segmented)
                if mode == "prompt" {
                    Stepper("التنبيه قبل الاستحقاق بـ \(promptDays) يوم",
                            value: $promptDays, in: 0...14)
                        .foregroundStyle(DS.beige)
                }
                Toggle("تتوقف في وضع الإجازة", isOn: $pauseVacation)
                    .tint(DS.gold).foregroundStyle(DS.beige)
                Toggle("مخصص ادخار دوري (مثل زيت السيارة)", isOn: $sinking)
                    .tint(DS.gold).foregroundStyle(DS.beige)
                if sinking {
                    AmountField(label: "المجموع الحالي بالمخصص", value: $savedSoFar)
                    AmountField(label: "الهدف (اختياري)", value: $target)
                }
                Toggle("مفعّلة", isOn: $active)
                    .tint(DS.gold).foregroundStyle(DS.beige)
            }
            .card()

            GoldButton(title: "حفظ", icon: "checkmark") { save() }
            if let bill {
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Text("حذف الفاتورة").font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .confirmationDialog("حذف فاتورة \(bill.name)؟",
                                    isPresented: $confirmDelete,
                                    titleVisibility: .visible) {
                    Button("احذفها", role: .destructive) {
                        store.data.bills.removeAll { $0.id == bill.id }
                        dismiss()
                    }
                    Button("إلغاء", role: .cancel) {}
                } message: {
                    Text("بينحذف بندها ومحجوزها من المحرك. تقدر ترجعها من نسخة احتياطية لو احتجتها.")
                }
            }
        }
        .onAppear {
            if !loaded, let bill {
                name = bill.name
                amount = bill.amount
                cycleType = bill.cycleType
                cycleValue = max(bill.cycleValue, 1)
                dayOfMonth = bill.dayOfMonth ?? 1
                nextDue = bill.effectiveNextDue
                promptDays = bill.autoPromptBeforeDays
                mode = bill.deductionMode
                pauseVacation = bill.pauseInVacation
                sinking = bill.isSinkingFund
                savedSoFar = bill.savedSoFar
                target = bill.targetAmount
                active = bill.active
            }
            loaded = true
        }
    }

    private func save() {
        let clean = name.trimmingCharacters(in: .whitespaces)
        guard !clean.isEmpty, amount > 0 else { return }
        var updated = bill ?? RecurringBill(name: clean, amount: amount)
        updated.name = clean
        updated.amount = amount
        updated.cycleType = cycleType
        updated.cycleValue = cycleType == "weekly" ? 7 : cycleValue
        updated.dayOfMonth = cycleType == "monthly_fixed_day" ? dayOfMonth : nil
        updated.nextDueDate = Calendar.current.startOfDay(for: nextDue)
        updated.autoPromptBeforeDays = promptDays
        updated.deductionMode = mode
        updated.pauseInVacation = pauseVacation
        updated.isSinkingFund = sinking
        updated.savedSoFar = savedSoFar
        updated.targetAmount = target
        updated.active = active
        if let bill, let i = store.data.bills.firstIndex(where: { $0.id == bill.id }) {
            store.data.bills[i] = updated
        } else {
            store.data.bills.append(updated)
        }
        store.processAutoBills()
        dismiss()
    }
}

// MARK: - Prep template editor

struct PrepTemplateEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var items: [PrepTemplateItem] = []
    @State private var newLabel = ""
    @State private var newAmount: Double = 0
    @State private var loaded = false

    var body: some View {
        financeSheet(title: "قالب تحضير الكلية") {
            VStack(alignment: .leading, spacing: 12) {
                Text("هذي بنود تحضيرك الأسبوعي، ومجموعها ينحجز تلقائياً لكل أحد قبل الراتب.")
                    .font(.subheadline).foregroundStyle(DS.muted)
                ForEach(Array(items.enumerated()), id: \.element.id) { pair in
                    HStack(spacing: 10) {
                        TextField("البند", text: Binding(
                            get: { items[pair.offset].label },
                            set: { items[pair.offset].label = $0 }))
                            .foregroundStyle(DS.beige).padding(10)
                            .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        AmountField(label: "ريال", value: Binding(
                            get: { items[pair.offset].amount },
                            set: { items[pair.offset].amount = $0 }))
                            .frame(width: 110)
                        Button(role: .destructive) {
                            items.removeAll { $0.id == pair.element.id }
                        } label: { Image(systemName: "trash") }
                    }
                }
                Divider().overlay(DS.line)
                HStack(spacing: 10) {
                    TextField("بند جديد", text: $newLabel)
                        .foregroundStyle(DS.beige).padding(10)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                    AmountField(label: "ريال", value: $newAmount)
                        .frame(width: 110)
                    Button("أضف") {
                        let clean = newLabel.trimmingCharacters(in: .whitespaces)
                        guard !clean.isEmpty else { return }
                        items.append(PrepTemplateItem(label: clean, amount: newAmount))
                        newLabel = ""
                        newAmount = 0
                    }
                    .font(.subheadline.weight(.bold)).foregroundStyle(DS.gold)
                }
                HStack {
                    Text("إجمالي القالب").font(.headline).foregroundStyle(DS.beige)
                    Spacer()
                    Text(Money.fmt(items.reduce(0) { $0 + $1.amount },
                                   hide: store.data.hideAmounts))
                        .font(.headline).monospacedDigit().foregroundStyle(DS.gold)
                }
            }
            .card()
            GoldButton(title: "حفظ القالب", icon: "checkmark") {
                if store.data.prepTemplates.isEmpty {
                    store.data.prepTemplates = [
                        PrepTemplate(name: "تحضير الكلية الأسبوعي", items: items)
                    ]
                } else {
                    store.data.prepTemplates[0].items = items
                }
                Haptics.success()
                dismiss()
            }
        }
        .onAppear {
            if !loaded {
                items = store.data.prepTemplate?.items ?? []
                loaded = true
            }
        }
    }
}

// MARK: - Finance settings + backup

struct FinanceSettingsSection: View {
    @EnvironmentObject var store: Store
    @State private var showTemplate = false
    @State private var showImport = false
    @State private var exportingBackup = false
    @State private var importingFile = false
    @State private var message = ""
    @State private var pendingImport: Data? = nil
    @State private var pendingSummary = ""
    @State private var restoreCandidate: BackupFile? = nil
    @State private var backups: [BackupFile] = []
    @State private var budgetCategory = "مقصف ومطاعم"
    @State private var budgetLimit: Double = 0
    @State private var spendKey = Keychain.get("spendLinkKey")
    @State private var geminiKey = Keychain.get("geminiApiKey")
    @State private var geminiModels: [GeminiModelInfo] = []
    @State private var geminiStatus = ""
    @State private var testingGemini = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 14) {
                SectionTitle(title: "إعدادات المالية")
                Stepper("يوم الراتب: \(store.data.salaryDay)",
                        value: Binding(get: { store.data.salaryDay },
                                       set: { store.data.salaryDay = $0 }),
                        in: 1...31)
                    .foregroundStyle(DS.beige)
                AmountField(label: "الراتب الشهري", value: Binding(
                    get: { store.data.salaryAmount },
                    set: { store.data.salaryAmount = $0 }))
                AmountField(label: "هدف رصيد الأمان", value: Binding(
                    get: { store.data.buffer },
                    set: { store.data.buffer = $0 }))
                AmountField(label: "ميزانية الويكند الشهرية", value: Binding(
                    get: { store.data.defaultMonthlyWeekendBudget },
                    set: { store.data.defaultMonthlyWeekendBudget = $0 }))
                AmountField(label: "المتبقي من ميزانية الويكند", value: Binding(
                    get: { store.data.weekendAllowanceRemaining },
                    set: { store.data.weekendAllowanceRemaining = $0 }))
                Toggle("وضع الإجازة", isOn: Binding(
                    get: { store.data.vacationMode },
                    set: { store.data.vacationMode = $0 }))
                    .tint(DS.gold).foregroundStyle(DS.beige)
                Toggle("إخفاء المبالغ", isOn: Binding(
                    get: { store.data.hideAmounts },
                    set: { store.data.hideAmounts = $0 }))
                    .tint(DS.gold).foregroundStyle(DS.beige)
                Toggle("ملخص الخميس (تنبيه 6 مساءً)", isOn: Binding(
                    get: { store.data.thursdaySummaryEnabled },
                    set: { store.data.thursdaySummaryEnabled = $0 }))
                    .tint(DS.gold).foregroundStyle(DS.beige)
                Button {
                    showTemplate = true
                } label: {
                    HStack {
                        Label("قالب تحضير الكلية", systemImage: "checklist")
                            .foregroundStyle(DS.beige)
                        Spacer()
                        Text(Money.fmt(store.data.prepTemplateTotal,
                                       hide: store.data.hideAmounts))
                            .monospacedDigit().foregroundStyle(DS.muted)
                        Image(systemName: "chevron.left").foregroundStyle(DS.muted)
                    }
                }
                .buttonStyle(.plain)
            }
            .card()

            categoryBudgetsCard
            spendLinkCard
            geminiAdvisorSettingsCard

            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(title: "النسخ الاحتياطي والاستيراد")
                Text("التصدير دايماً نسخة احتياطية كاملة. الاستيراد يقبل نسخة كاملة، أو بيانات بذرة أولية مرة وحدة، وبعد تأكيدك وناخذ نسخة من الحالية قبل أي استبدال.")
                    .font(.subheadline).foregroundStyle(DS.muted)
                GoldButton(title: "استيراد JSON (لصق)", icon: "doc.on.clipboard.fill") {
                    showImport = true
                }
                HStack(spacing: 12) {
                    Button("استيراد ملف") { importingFile = true }
                        .font(.headline).foregroundStyle(DS.gold)
                        .frame(maxWidth: .infinity)
                    Button("تصدير نسخة كاملة") { exportingBackup = true }
                        .font(.headline).foregroundStyle(DS.gold)
                        .frame(maxWidth: .infinity)
                }
                if !message.isEmpty {
                    Text(message).font(.subheadline).foregroundStyle(DS.amber)
                }
                Divider().overlay(DS.line)
                Text("نسخ احتياطية تلقائية يومية (آخر 7 أيام):")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(DS.beige)
                if backups.isEmpty {
                    Text("ما فيه نسخ بعد، بتتكون مع أول حفظ.")
                        .font(.caption).foregroundStyle(DS.muted)
                } else {
                    ForEach(backups) { backup in
                        HStack {
                            Text(backup.title)
                                .font(.caption).foregroundStyle(DS.muted)
                            Spacer()
                            Button("استرجاع") { restoreCandidate = backup }
                                .font(.caption.weight(.bold))
                                .foregroundStyle(DS.gold)
                        }
                    }
                }
                Divider().overlay(DS.line)
                Text("رابط الخصم السريع من الاختصارات مضبوط من بطاقة «مفتاح رابط الخصم» فوق.")
                    .font(.caption).foregroundStyle(DS.muted)
            }
            .card()
        }
        .sheet(isPresented: $showTemplate) {
            financeSheetWrap(store: store) { PrepTemplateEditView() }
        }
        .sheet(isPresented: $showImport) {
            financeSheetWrap(store: store) { SeedImportView() }
        }
        .onAppear { backups = DataFile.listBackups() }
        .confirmationDialog("تأكيد الاستيراد", isPresented: Binding(
            get: { pendingImport != nil },
            set: { if !$0 { pendingImport = nil } }),
            titleVisibility: .visible) {
            Button("استبدل بياناتي", role: .destructive) {
                if let raw = pendingImport {
                    message = store.applyImport(raw)
                    backups = DataFile.listBackups()
                }
                pendingImport = nil
            }
            Button("إلغاء", role: .cancel) { pendingImport = nil }
        } message: {
            Text(pendingSummary)
        }
        .confirmationDialog("استرجاع النسخة الاحتياطية؟", isPresented: Binding(
            get: { restoreCandidate != nil },
            set: { if !$0 { restoreCandidate = nil } }),
            titleVisibility: .visible) {
            Button("استرجعها", role: .destructive) {
                if let backup = restoreCandidate {
                    message = store.restoreBackup(backup)
                    backups = DataFile.listBackups()
                }
                restoreCandidate = nil
            }
            Button("إلغاء", role: .cancel) { restoreCandidate = nil }
        } message: {
            Text("بياناتك الحالية بتستبدل بالنسخة المختارة، وبناخذ نسخة منها قبل الاستبدال.")
        }
        .fileExporter(isPresented: $exportingBackup,
                      document: JSONDocument(data: store.backupExportData()),
                      contentType: .json,
                      defaultFilename: "umuri-backup") { _ in }
        .fileImporter(isPresented: $importingFile,
                      allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let raw = try? Data(contentsOf: url) {
                    switch store.validateImport(raw) {
                    case .success(let preview):
                        pendingSummary = preview.summary
                        pendingImport = raw
                    case .failure(let error):
                        message = error
                    }
                } else {
                    message = "تعذر قراءة الملف."
                }
            case .failure:
                message = "تعذر قراءة الملف."
            }
        }
    }
}

extension FinanceSettingsSection {
    fileprivate var categoryBudgetsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "ميزانية كل فئة")
            Text("حط حداً شهرياً لأي فئة، وننبهك إذا وصل صرفك 80٪ منه.")
                .font(.subheadline).foregroundStyle(DS.muted)
            ForEach(store.data.categoryBudgets) { budget in
                let spent = store.data.monthSpend(category: budget.category)
                let ratio = budget.monthlyLimit > 0
                    ? min(spent / budget.monthlyLimit, 1) : 0
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(budget.category).foregroundStyle(DS.beige)
                        Spacer()
                        Text("\(Money.fmt(spent, hide: store.data.hideAmounts)) من \(Money.fmt(budget.monthlyLimit, hide: store.data.hideAmounts)) · \(Int(ratio * 100))٪")
                            .font(.caption).monospacedDigit()
                            .foregroundStyle(ratio >= 1 ? DS.red
                                             : (ratio >= 0.8 ? DS.amber
                                                : DS.muted))
                        Button(role: .destructive) {
                            store.data.categoryBudgets
                                .removeAll { $0.id == budget.id }
                        } label: { Image(systemName: "trash") }
                            .accessibilityLabel("حذف ميزانية \(budget.category)")
                    }
                    ProgressView(value: ratio)
                        .tint(ratio >= 1 ? DS.red
                              : (ratio >= 0.8 ? DS.amber : DS.emerald))
                }
            }
            HStack(spacing: 10) {
                TextField("الفئة", text: $budgetCategory)
                    .foregroundStyle(DS.beige).padding(12)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                        .fill(DS.surface2))
                AmountField(label: "الحد الشهري", value: $budgetLimit)
                    .frame(width: 130)
            }
            Button("حفظ الميزانية") {
                let clean = budgetCategory.trimmingCharacters(
                    in: .whitespaces)
                guard !clean.isEmpty, budgetLimit > 0 else { return }
                if let i = store.data.categoryBudgets
                    .firstIndex(where: { $0.category == clean }) {
                    store.data.categoryBudgets[i].monthlyLimit = budgetLimit
                } else {
                    store.data.categoryBudgets.append(
                        CategoryBudget(category: clean,
                                       monthlyLimit: budgetLimit))
                }
                budgetLimit = 0
                Haptics.success()
            }
            .font(.headline).foregroundStyle(DS.gold)
        }
        .card()
    }

    fileprivate var spendLinkCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "مفتاح رابط الخصم")
            Text("رابط umuri://spend يخصم من رصيدك، فاحمه بمفتاح سري تحطه باختصارك. ما ينفرض المفتاح إلا إذا فعّلت المفتاح تحت، عشان اختصارك الحالي ما ينكسر فجأة: ولّد المفتاح، ضيفه لاختصارك، وبعدها فعّل الفرض.")
                .font(.subheadline).foregroundStyle(DS.muted)
            if spendKey.isEmpty {
                Button("توليد مفتاح سري") {
                    let key = String(UUID().uuidString
                        .replacingOccurrences(of: "-", with: "")
                        .prefix(20)).lowercased()
                    Keychain.set(key, for: "spendLinkKey")
                    spendKey = key
                    Haptics.success()
                }
                .font(.headline).foregroundStyle(DS.gold)
            } else {
                Text(verbatim: "key=" + spendKey)
                    .font(.caption.monospaced())
                    .foregroundStyle(DS.beige)
                    .textSelection(.enabled)
                Text(verbatim: "umuri://spend?amount=31&note=غداء&key="
                     + spendKey)
                    .font(.caption.monospaced())
                    .foregroundStyle(DS.muted)
                    .textSelection(.enabled)
                HStack(spacing: 16) {
                    Button("نسخ الرابط") {
                        UIPasteboard.general.string =
                            "umuri://spend?amount=31&note=غداء&key="
                            + spendKey
                        store.showToast("نسخنا رابط الخصم بمفتاحه")
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DS.gold)
                    Button("توليد مفتاح جديد") {
                        let key = String(UUID().uuidString
                            .replacingOccurrences(of: "-", with: "")
                            .prefix(20)).lowercased()
                        Keychain.set(key, for: "spendLinkKey")
                        spendKey = key
                        store.showToast("مفتاح جديد، حدّث اختصارك عليه")
                    }
                    .font(.subheadline).foregroundStyle(DS.amber)
                }
                Toggle("فرض المفتاح على كل رابط خصم", isOn: Binding(
                    get: { store.data.spendLinkKeyEnabled },
                    set: { store.data.spendLinkKeyEnabled = $0 }))
                    .tint(DS.gold).foregroundStyle(DS.beige)
                if !store.data.spendLinkKeyEnabled {
                    Label("الفرض موقوف: رابط الخصم يشتغل بدون مفتاح لين تفعّله",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(.caption).foregroundStyle(DS.amber)
                }
            }
        }
        .card()
    }

    fileprivate var geminiAdvisorSettingsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "المستشار الذكي (Gemini API)")
            Text("أدخل مفتاح Google AI Studio لحسابك، ويُحفظ في Keychain جهازك فقط (لا يُصدّر مع النسخ الاحتياطية).")
                .font(.caption)
                .foregroundStyle(DS.muted)
            SecureField("AIza...", text: $geminiKey)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundStyle(DS.beige)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 0.85))
                .onChange(of: geminiKey) { _, newVal in
                    Keychain.set(newVal.trimmingCharacters(in: .whitespacesAndNewlines),
                                 for: "geminiApiKey")
                }

            Button {
                let clean = geminiKey.trimmingCharacters(in: .whitespacesAndNewlines)
                Keychain.set(clean, for: "geminiApiKey")
                testingGemini = true
                geminiStatus = ""
                Task {
                    defer { testingGemini = false }
                    do {
                        let list = try await GeminiAdvisor.fetchAvailableModels(apiKey: clean)
                        geminiModels = list
                        if store.data.selectedGeminiModel.isEmpty, let best = list.first?.id {
                            store.data.selectedGeminiModel = best
                        }
                        geminiStatus = "تم الاتصال · \(list.count) موديل متاح (الأفضل: \(store.data.selectedGeminiModel))"
                        Haptics.success()
                    } catch {
                        geminiStatus = error.localizedDescription
                    }
                }
            } label: {
                Label(testingGemini ? "جاري الاتصال..." : "اختبار الاتصال وجلب الموديلات",
                      systemImage: "sparkles")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DS.gold)
            }
            .disabled(testingGemini)

            if !geminiModels.isEmpty {
                Picker("الموديل المتاح", selection: Binding(
                    get: { store.data.selectedGeminiModel },
                    set: { store.data.selectedGeminiModel = $0 })) {
                    ForEach(geminiModels) { m in
                        Text(m.id).tag(m.id)
                    }
                }
                .tint(DS.gold)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("معرّف الموديل اليدوي").font(.caption).foregroundStyle(DS.muted)
                TextField("مثال: gemini-2.5-pro أو اسم موديل Neon/Helium",
                          text: Binding(
                            get: { store.data.selectedGeminiModel },
                            set: { store.data.selectedGeminiModel = $0 }))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.caption.monospaced())
                    .foregroundStyle(DS.beige)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
            }

            if !geminiStatus.isEmpty {
                Text(geminiStatus)
                    .font(.caption)
                    .foregroundStyle(DS.amber)
            }

            Button("مسح سجل محادثة المستشار", role: .destructive) {
                AdvisorChatFile.clear()
                store.showToast("مسحنا سجل محادثة المستشار")
            }
            .font(.subheadline)
        }
        .card()
    }
}

struct SeedImportView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var text = ""
    @State private var message = ""
    @State private var pendingRaw: Data? = nil
    @State private var pendingSummary = ""

    var body: some View {
        financeSheet(title: "استيراد JSON") {
            VStack(alignment: .leading, spacing: 12) {
                Text("الصق بياناتك بصيغة JSON، وتتطبق مرة وحدة على المحرك.")
                    .font(.subheadline).foregroundStyle(DS.muted)
                TextEditor(text: $text)
                    .frame(minHeight: 220)
                    .font(.caption.monospaced())
                    .foregroundStyle(DS.beige)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
                HStack(spacing: 12) {
                    Button("لصق من الحافظة") {
                        text = UIPasteboard.general.string ?? ""
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(DS.gold)
                    Spacer()
                    Button("مسح") { text = "" }
                        .font(.subheadline).foregroundStyle(DS.muted)
                }
                if !message.isEmpty {
                    Text(message).font(.subheadline).foregroundStyle(DS.amber)
                }
            }
            .card()
            GoldButton(title: "تحقق واستورد", icon: "checkmark") {
                guard let raw = text.data(using: .utf8), !text.isEmpty else {
                    message = "الصق الـ JSON أولاً."
                    return
                }
                switch store.validateImport(raw) {
                case .success(let preview):
                    pendingSummary = preview.summary
                    pendingRaw = raw
                case .failure(let error):
                    message = error
                }
            }
            .confirmationDialog("تأكيد الاستيراد", isPresented: Binding(
                get: { pendingRaw != nil },
                set: { if !$0 { pendingRaw = nil } }),
                titleVisibility: .visible) {
                Button("استبدل بياناتي", role: .destructive) {
                    if let raw = pendingRaw {
                        message = store.applyImport(raw)
                        if message.contains("تم") {
                            Haptics.success()
                            dismiss()
                        }
                    }
                    pendingRaw = nil
                }
                Button("إلغاء", role: .cancel) { pendingRaw = nil }
            } message: {
                Text(pendingSummary)
            }
        }
    }
}
