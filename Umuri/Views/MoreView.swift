import SwiftUI
import UniformTypeIdentifiers

struct MoreView: View {
    @EnvironmentObject var store: Store

    private var carAlertText: String? {
        let car = store.data.car
        guard car.enabled else { return nil }
        if let km = car.kmUntilOilChange, km <= 500 {
            return km <= 0 ? "الزيت مستحق" : "باقي \(km) كم"
        }
        let expiries = [car.insuranceExpiry, car.inspectionExpiry, car.registrationExpiry]
        if let soon = expiries.compactMap({ CarProfile.daysUntil($0) }).min(), soon <= 30 {
            return soon <= 0 ? "وثيقة منتهية" : "تجديد خلال \(soon) يوم"
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 0) {
                        NavigationLink {
                            CalendarView().environmentObject(store)
                        } label: {
                            moreRow("تقويمي الموحّد", "calendar",
                                    "راتب وأقساط وتحضير ومواعيدك")
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(DS.line)
                        NavigationLink {
                            TasksNotesView().environmentObject(store)
                        } label: {
                            moreRow("مهامي وملاحظاتي", "checklist",
                                    "كل مهامك وملاحظاتك، ما تختفي بعد يومها")
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(DS.line)
                        NavigationLink {
                            CarTrackerView().environmentObject(store)
                        } label: {
                            moreRow("متابعة السيارة", "car.fill",
                                    "الزيت، التأمين، الفحص، والبنزين",
                                    badge: carAlertText)
                        }
                        .buttonStyle(.plain)
                    }
                    .card(padding: 14)

                    VStack(spacing: 0) {
                        NavigationLink {
                            MonthlyReportView().environmentObject(store)
                        } label: {
                            moreRow("التقرير الشهري", "doc.text.magnifyingglass",
                                    "ملخص دخلك وصرفك وديونك مع المشاركة")
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(DS.line)
                        NavigationLink {
                            GoalsView().environmentObject(store)
                        } label: {
                            moreRow("أهداف الادخار", "target",
                                    "أهدافك وتقدمك فيها")
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(DS.line)
                        NavigationLink {
                            WishlistView().environmentObject(store)
                        } label: {
                            moreRow("مشتريات مؤجلة", "bag.fill",
                                    "أشياء تنتظر وضعك يسمح")
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(DS.line)
                        NavigationLink {
                            BillsListView().environmentObject(store)
                        } label: {
                            moreRow("الفواتير والاشتراكات الدورية",
                                    "repeat.circle.fill",
                                    "باقة النت والحلاقة وكل متكرراتك بمكان واحد")
                        }
                        .buttonStyle(.plain)
                    }
                    .card(padding: 14)

                    VStack(spacing: 0) {
                        NavigationLink {
                            SettingsView().environmentObject(store)
                        } label: {
                            moreRow("الإعدادات والنسخ الاحتياطي", "gearshape.fill",
                                    "راتب وطريق وخرائط وتصدير واستيراد")
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(DS.line)
                        HStack {
                            Image(systemName: "shield.lefthalf.filled")
                                .foregroundStyle(DS.gold)
                                .frame(width: 30)
                            Text("أموري").foregroundStyle(DS.beige)
                            Spacer()
                            Text("إصدار \(appVersion) (بناء \(buildNumber))")
                                .font(.caption).monospacedDigit().foregroundStyle(DS.muted)
                        }
                        .padding(.vertical, 10)
                    }
                    .card(padding: 14)
                }
                .padding(16)
            }
            .screenBG()
            .navigationTitle("المزيد")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.0"
    }
    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "13"
    }

    private func moreRow(_ title: String, _ icon: String, _ subtitle: String,
                         badge: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.gold)
                .frame(width: 32, height: 32)
                .background(RoundedRectangle(cornerRadius: 9).fill(DS.gold.opacity(0.12)))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(DS.beige)
                Text(subtitle).font(.caption).foregroundStyle(DS.muted)
            }
            Spacer()
            if let badge {
                Text(badge)
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(DS.amber.opacity(0.2)))
                    .foregroundStyle(DS.amber)
            }
            Image(systemName: "chevron.left")
                .font(.caption.weight(.bold))
                .foregroundStyle(DS.muted)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

// MARK: - Unified calendar (next 45 days)

struct CalendarView: View {
    @EnvironmentObject var store: Store
    @State private var newTitle = ""
    @State private var newDate = Date()

    private struct Entry: Identifiable {
        let id = UUID()
        let date: Date
        let title: String
        let icon: String
        let customEventId: UUID?
    }

    private var items: [Entry] {
        var out: [Entry] = []
        let cal = Calendar.current
        let now = Date()
        let horizon = cal.date(byAdding: .day, value: 45, to: now) ?? now

        // Salary days
        var salary = store.data.nextSalaryDate()
        while salary <= horizon {
            out.append(Entry(date: salary, title: "نزول الراتب",
                             icon: "banknote.fill", customEventId: nil))
            salary = cal.date(byAdding: .month, value: 1, to: salary) ?? horizon
        }
        // Saturday musters
        var muster = TimeFmt.nextSaturday(minutes: store.data.muster.startMinutes)
        while muster <= horizon {
            out.append(Entry(date: muster,
                             title: "تحضير \(TimeFmt.hm(store.data.muster.startMinutes))",
                             icon: "shield.lefthalf.filled", customEventId: nil))
            muster = cal.date(byAdding: .day, value: 7, to: muster) ?? horizon
        }
        // Installments + subscriptions using full day-of-month support (1..31)
        for debt in store.data.debts where !debt.isCompleted && debt.installment > 0 {
            let d = debt.dueDate ?? DateHelpers.nextDate(dayOfMonth: debt.dueDay)
            out.append(Entry(date: d,
                             title: "قسط \(debt.name) · \(Money.fmt(debt.installment))",
                             icon: "creditcard.fill", customEventId: nil))
        }
        for sub in store.data.subscriptions {
            let d = DateHelpers.nextDate(dayOfMonth: sub.renewalDay)
            out.append(Entry(date: d,
                             title: "تجديد \(sub.name) · \(Money.fmt(sub.amount))",
                             icon: "repeat.circle.fill", customEventId: nil))
        }
        // All occurrences of recurring bills within the 45-day horizon
        for bill in store.data.bills where bill.active && !bill.isSinkingFund {
            for occ in store.data.billOccurrences(bill, until: horizon) {
                out.append(Entry(date: occ,
                                 title: "\(bill.name) · \(Money.fmt(bill.amount))",
                                 icon: "doc.text.fill", customEventId: nil))
            }
        }
        for r in store.data.reservations where !r.spent {
            if let d = r.date {
                out.append(Entry(date: d, title: r.title,
                                 icon: "lock.fill", customEventId: nil))
            }
        }
        for e in store.data.events where e.date >= cal.startOfDay(for: now) {
            out.append(Entry(date: e.date, title: e.title,
                             icon: "star.fill", customEventId: e.id))
        }
        return out.filter { $0.date <= horizon }.sorted { $0.date < $1.date }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 0) {
                    ForEach(items) { entry in
                        HStack(spacing: 12) {
                            Image(systemName: entry.icon)
                                .foregroundStyle(DS.gold).frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.title).foregroundStyle(DS.beige)
                                Text(entry.date.formatted(
                                    .dateTime.weekday(.wide).day().month(.wide)))
                                    .font(.caption).foregroundStyle(DS.muted)
                            }
                            Spacer()
                            Text(TimeFmt.countdown(to: entry.date))
                                .font(.caption).foregroundStyle(DS.muted)
                            if let eventId = entry.customEventId {
                                Button(role: .destructive) {
                                    store.data.events.removeAll { $0.id == eventId }
                                } label: {
                                    Image(systemName: "trash").font(.caption)
                                }
                                .accessibilityLabel("حذف الموعد")
                            }
                        }
                        .padding(.vertical, 10)
                        if entry.id != items.last?.id {
                            Divider().overlay(DS.line)
                        }
                    }
                }
                .card(padding: 14)

                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "موعد جديد")
                    TextField("عنوان الموعد", text: $newTitle)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 0.85))
                    DatePicker("التاريخ", selection: $newDate,
                               displayedComponents: [.date, .hourAndMinute])
                        .foregroundStyle(DS.beige)
                    GoldButton(title: "أضف الموعد", icon: "plus") {
                        let clean = newTitle.trimmingCharacters(in: .whitespaces)
                        guard !clean.isEmpty else { return }
                        store.data.events.append(CalEvent(title: clean, date: newDate))
                        newTitle = ""
                        Haptics.success()
                    }
                }
                .card()
            }
            .padding(16)
        }
        .keyboardDone()
        .screenBG()
        .navigationTitle("تقويمي")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Savings goals

struct GoalsView: View {
    @EnvironmentObject var store: Store
    @State private var name = ""
    @State private var target: Double = 0
    @State private var reservedInBank = true

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if store.data.goals.isEmpty {
                    EmptyState(icon: "target", title: "ما عندك أهداف ادخار",
                               message: "حط هدف مثل موتر البر، وتابع تقدمك وكم تأخره مشترياتك.")
                }
                ForEach(store.data.goals) { goal in
                    GoalCard(goal: goal)
                }
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "هدف جديد")
                    TextField("اسم الهدف", text: $name)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 0.85))
                    AmountField(label: "المبلغ المستهدف", value: $target)
                    Toggle("محجوز داخل حسابك البنكي (لا يغيّر رصيد البنك)",
                           isOn: $reservedInBank)
                        .tint(DS.gold)
                        .font(.subheadline)
                        .foregroundStyle(DS.beige)
                    GoldButton(title: "أضف الهدف", icon: "plus") {
                        let clean = name.trimmingCharacters(in: .whitespaces)
                        guard !clean.isEmpty, target > 0 else { return }
                        store.data.goals.append(
                            SavingsGoal(name: clean, target: target,
                                        isReservedInBank: reservedInBank))
                        name = ""; target = 0
                        Haptics.success()
                    }
                }
                .card()
            }
            .padding(16)
        }
        .keyboardDone()
        .screenBG()
        .navigationTitle("أهداف الادخار")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct GoalCard: View {
    @EnvironmentObject var store: Store
    let goal: SavingsGoal
    @State private var addAmount: Double = 0
    @State private var confirmDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(goal.name).font(.headline).foregroundStyle(DS.beige)
                Text(goal.isReservedInBank ? "محجوز بالحساب" : "حساب خارجي")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(
                        (goal.isReservedInBank ? DS.amber : DS.emerald).opacity(0.16)))
                    .foregroundStyle(goal.isReservedInBank ? DS.amber : DS.emerald)
                Spacer()
                Text("\(Int(goal.progress * 100))٪")
                    .font(.headline).monospacedDigit().foregroundStyle(DS.gold)
            }
            TacticalProgressBar(value: goal.progress, tint: DS.gold, height: 8)
            Text("جمعت \(Money.fmt(goal.saved, hide: store.data.hideAmounts)) من \(Money.fmt(goal.target, hide: store.data.hideAmounts)) · باقي \(Money.fmt(max(goal.target - goal.saved, 0), hide: store.data.hideAmounts))")
                .font(.caption).foregroundStyle(DS.muted)
            HStack(spacing: 10) {
                AmountField(label: "إضافة للهدف", value: $addAmount)
                Button("أضف") {
                    guard addAmount > 0 else { return }
                    store.addGoalContribution(goalId: goal.id, amount: addAmount)
                    addAmount = 0
                    Haptics.success()
                }
                .font(.headline).foregroundStyle(DS.gold)
                .padding(.top, 18)
                Button(role: .destructive) {
                    confirmDelete = true
                } label: { Image(systemName: "trash") }
                    .padding(.top, 18)
                    .confirmationDialog("حذف هدف \(goal.name)؟",
                                        isPresented: $confirmDelete,
                                        titleVisibility: .visible) {
                        Button("احذفه", role: .destructive) {
                            store.data.goals.removeAll { $0.id == goal.id }
                        }
                        Button("إلغاء", role: .cancel) {}
                    } message: {
                        Text("بينحذف الهدف وسجل جمعه من التطبيق.")
                    }
            }
        }
        .card()
    }
}

// MARK: - Wishlist

struct WishlistView: View {
    @EnvironmentObject var store: Store
    @State private var name = ""
    @State private var price: Double = 0
    @State private var note = ""
    @State private var deleteCandidate: WishItem? = nil

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if store.data.wishlist.isEmpty {
                    EmptyState(icon: "bag", title: "قائمتك فاضية",
                               message: "شي عجبك وسعره ما يناسب سقفك الحين؟ احفظه هنا ونعلمك إذا صار يناسب.")
                }
                ForEach(store.data.wishlist) { item in
                    let affordable = item.price <= store.data.freeBalance
                        && store.data.riskLevel == .excellent
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(item.name).font(.headline).foregroundStyle(DS.beige)
                            Spacer()
                            Text(Money.fmt(item.price, hide: store.data.hideAmounts))
                                .monospacedDigit().foregroundStyle(DS.beige)
                        }
                        if !item.note.isEmpty {
                            Text(item.note).font(.caption).foregroundStyle(DS.muted)
                        }
                        HStack {
                            Text(affordable ? "وضعك يسمح الحين" : "أجلّها، سقفك ما يسمح بعد")
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 9).padding(.vertical, 4)
                                .background(Capsule().fill(
                                    (affordable ? DS.emerald : DS.amber).opacity(0.2)))
                                .foregroundStyle(affordable ? DS.emerald : DS.amber)
                            Spacer()
                            Button("اشتريتها") {
                                store.addExpense(amount: item.price, title: item.name,
                                                 category: "تسوق")
                                store.data.wishlist.removeAll { $0.id == item.id }
                                Haptics.success()
                            }
                            .font(.subheadline.weight(.bold)).foregroundStyle(DS.gold)
                            Button(role: .destructive) {
                                deleteCandidate = item
                            } label: { Image(systemName: "trash") }
                        }
                    }
                    .card(padding: 14)
                }
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "شي جديد")
                    TextField("وش تبي تشتري؟", text: $name)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 0.85))
                    AmountField(label: "السعر", value: $price)
                    TextField("ملاحظة (اختياري)", text: $note)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 0.85))
                    GoldButton(title: "احفظها", icon: "plus") {
                        let clean = name.trimmingCharacters(in: .whitespaces)
                        guard !clean.isEmpty, price > 0 else { return }
                        store.data.wishlist.append(
                            WishItem(name: clean, price: price, note: note))
                        name = ""; price = 0; note = ""
                    }
                }
                .card()
            }
            .padding(16)
        }
        .keyboardDone()
        .screenBG()
        .confirmationDialog("حذف المشترى المؤجل؟", isPresented: Binding(
            get: { deleteCandidate != nil },
            set: { if !$0 { deleteCandidate = nil } }),
            titleVisibility: .visible) {
            Button("احذفه", role: .destructive) {
                if let item = deleteCandidate {
                    store.data.wishlist.removeAll { $0.id == item.id }
                }
                deleteCandidate = nil
            }
            Button("إلغاء", role: .cancel) { deleteCandidate = nil }
        } message: {
            Text(deleteCandidate.map { "بينحذف \($0.name) من قائمة المؤجلات." } ?? "")
        }
        .navigationTitle("مشتريات مؤجلة")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Bills & subscriptions (engine bills)

struct BillsListView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                BillsSection()
            }
            .padding(16)
        }
        .screenBG()
        .navigationTitle("الفواتير والاشتراكات")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Settings + backup

struct JSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct SettingsView: View {
    @EnvironmentObject var store: Store
    @State private var confirmReset = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    SectionTitle(title: "الشخصي والخرائط")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("اسمك (يظهر بالتحية)").font(.caption)
                            .foregroundStyle(DS.muted)
                        TextField("اسمك", text: Binding(
                            get: { store.data.displayName },
                            set: { store.data.displayName = $0 }))
                            .foregroundStyle(DS.beige).padding(12)
                            .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                                .fill(DS.surface2))
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("وجهة التحضير (للخرائط)").font(.caption)
                            .foregroundStyle(DS.muted)
                        TextField("اسم الوجهة أو عنوانها", text: Binding(
                            get: { store.data.muster.destinationQuery },
                            set: { store.data.muster.destinationQuery = $0 }))
                            .foregroundStyle(DS.beige).padding(12)
                            .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                                .fill(DS.surface2))
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("تطبيق الخرائط المفضل").font(.caption)
                            .foregroundStyle(DS.muted)
                        TacticalSegmentedControl(selection: Binding(
                            get: { store.data.muster.preferredMapsApp },
                            set: { store.data.muster.preferredMapsApp = $0 }),
                            options: [
                                ("apple", "Apple Maps"),
                                ("google", "Google Maps"),
                                ("waze", "Waze")
                            ])
                    }
                    AmountField(label: "سعر صرف الدولار (USD ⇄ SAR)", value: Binding(
                        get: { store.data.usdToSarRate },
                        set: { if $0 > 0 { store.data.usdToSarRate = $0 } }))
                }
                .card()

                FinanceSettingsSection()

                VStack(alignment: .leading, spacing: 14) {
                    SectionTitle(title: "التحضير")
                    Stepper("مدة السفر: \(store.data.muster.travelMinutes) دقيقة",
                            value: Binding(
                                get: { store.data.muster.travelMinutes },
                                set: { store.data.muster.travelMinutes = $0 }),
                            in: 0...600, step: 10)
                        .foregroundStyle(DS.beige)
                    Stepper("احتياط الطريق: \(store.data.muster.bufferMinutes) دقيقة",
                            value: Binding(
                                get: { store.data.muster.bufferMinutes },
                                set: { store.data.muster.bufferMinutes = $0 }),
                            in: 0...180, step: 15)
                        .foregroundStyle(DS.beige)
                    Button {
                        Notifier.requestPermission()
                        Notifier.scheduleAll(data: store.data)
                        Haptics.success()
                        store.showToast("فعّلنا التنبيهات: تحضير وفواتير وملخص خميس ووثائق السيارة")
                    } label: {
                        Label("تفعيل التنبيهات", systemImage: "bell.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                                .fill(DS.surface2))
                            .foregroundStyle(DS.beige)
                    }
                    .buttonStyle(.plain)
                }
                .card()

                Button(role: .destructive) { confirmReset = true } label: {
                    Text("تصفير كل البيانات").font(.headline)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                            .fill(DS.red.opacity(0.15)))
                }
            }
            .padding(16)
        }
        .keyboardDone()
        .screenBG()
        .navigationTitle("الإعدادات")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("تصفير كل البيانات؟", isPresented: $confirmReset,
                            titleVisibility: .visible) {
            Button("صفّر كل شي", role: .destructive) {
                store.resetAllData()
            }
            Button("إلغاء", role: .cancel) {}
        } message: {
            Text("بناخذ نسخة احتياطية تلقائية قبل التصفير تقدر تسترجعها من الإعدادات، وبعدها تنمسح البيانات الحالية.")
        }
    }
}

// MARK: - Tasks & notes (all of them, not just today's)

struct TasksNotesView: View {
    @EnvironmentObject var store: Store
    @State private var newText = ""
    @State private var newIsNote = false
    @State private var deleteCandidate: TaskItem? = nil

    private var tasks: [TaskItem] {
        store.data.tasks.filter { !$0.isNote }
            .sorted { ($0.done ? 1 : 0, $0.date) < ($1.done ? 1 : 0, $1.date) }
    }
    private var notes: [TaskItem] {
        store.data.tasks.filter { $0.isNote }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(title: "المهام")
                    if tasks.isEmpty {
                        Text("ما عندك مهام. أضف وحدة تحت أو من الإضافة السريعة.")
                            .font(.subheadline).foregroundStyle(DS.muted)
                    }
                    ForEach(tasks) { task in
                        HStack(spacing: 12) {
                            Button {
                                if let i = store.data.tasks
                                    .firstIndex(where: { $0.id == task.id }) {
                                    store.data.tasks[i].done.toggle()
                                }
                                Haptics.tap()
                            } label: {
                                Image(systemName: task.done
                                      ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(task.done ? DS.emerald
                                                               : DS.muted)
                                    .font(.title3)
                            }
                            .accessibilityLabel(task.done
                                ? "إلغاء إنجاز المهمة" : "إنجاز المهمة")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(task.title)
                                    .foregroundStyle(task.done ? DS.muted
                                                               : DS.beige)
                                    .strikethrough(task.done)
                                Text(taskDateText(task))
                                    .font(.caption)
                                    .foregroundStyle(isOverdue(task)
                                                     ? DS.orange : DS.muted)
                            }
                            Spacer()
                            deleteButton(task)
                        }
                        .padding(.vertical, 6)
                    }
                }
                .card(padding: 14)

                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(title: "الملاحظات")
                    if notes.isEmpty {
                        Text("ما عندك ملاحظات محفوظة.")
                            .font(.subheadline).foregroundStyle(DS.muted)
                    }
                    ForEach(notes) { note in
                        HStack(spacing: 12) {
                            Image(systemName: "note.text")
                                .foregroundStyle(DS.gold)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(note.title).foregroundStyle(DS.beige)
                                Text(note.date.formatted(
                                    date: .abbreviated, time: .shortened))
                                    .font(.caption).foregroundStyle(DS.muted)
                            }
                            Spacer()
                            deleteButton(note)
                        }
                        .padding(.vertical, 6)
                    }
                }
                .card(padding: 14)

                VStack(alignment: .leading, spacing: 12) {
                    TacticalSegmentedControl(selection: $newIsNote, options: [
                        (false, "مهمة"),
                        (true, "ملاحظة")
                    ])
                    TextField(newIsNote ? "اكتب ملاحظتك" : "اكتب مهمتك",
                              text: $newText)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                            .fill(DS.surface2))
                    GoldButton(title: "أضف", icon: "plus") {
                        let clean = newText.trimmingCharacters(
                            in: .whitespaces)
                        guard !clean.isEmpty else { return }
                        store.data.tasks.append(
                            TaskItem(title: clean, isNote: newIsNote))
                        newText = ""
                        Haptics.success()
                    }
                }
                .card()
            }
            .padding(16)
        }
        .keyboardDone()
        .screenBG()
        .navigationTitle("مهامي وملاحظاتي")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("حذف العنصر؟", isPresented: Binding(
            get: { deleteCandidate != nil },
            set: { if !$0 { deleteCandidate = nil } }),
            titleVisibility: .visible) {
            Button("احذفه", role: .destructive) {
                if let item = deleteCandidate {
                    store.data.tasks.removeAll { $0.id == item.id }
                }
                deleteCandidate = nil
            }
            Button("إلغاء", role: .cancel) { deleteCandidate = nil }
        } message: {
            Text(deleteCandidate.map { "بينحذف: \($0.title)" } ?? "")
        }
    }

    private func deleteButton(_ item: TaskItem) -> some View {
        Button(role: .destructive) {
            deleteCandidate = item
        } label: { Image(systemName: "trash") }
            .accessibilityLabel(item.isNote ? "حذف الملاحظة" : "حذف المهمة")
    }

    private func isOverdue(_ task: TaskItem) -> Bool {
        !task.done && task.date < Calendar.current.startOfDay(for: Date())
    }
    private func taskDateText(_ task: TaskItem) -> String {
        if Calendar.current.isDateInToday(task.date) { return "اليوم" }
        if isOverdue(task) { return "متأخرة من " + task.date.formatted(
            date: .abbreviated, time: .omitted) }
        return task.date.formatted(date: .abbreviated, time: .omitted)
    }
}
