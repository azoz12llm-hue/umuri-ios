import SwiftUI
import UniformTypeIdentifiers

struct MoreView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink {
                        CalendarView().environmentObject(store)
                    } label: { row("تقويمي الموحّد", "calendar", "راتب وأقساط وتحضير ومواعيدك") }
                    NavigationLink {
                        GoalsView().environmentObject(store)
                    } label: { row("أهداف الادخار", "target", "أهدافك وتقدمك فيها") }
                    NavigationLink {
                        WishlistView().environmentObject(store)
                    } label: { row("مشتريات مؤجلة", "bag.fill", "أشياء تنتظر وضعك يسمح") }
                    NavigationLink {
                        TasksNotesView().environmentObject(store)
                    } label: { row("مهامي وملاحظاتي", "checklist",
                                    "كل مهامك وملاحظاتك، ما تختفي بعد يومها") }
                    NavigationLink {
                        BillsListView().environmentObject(store)
                    } label: { row("الفواتير والاشتراكات الدورية",
                                    "repeat.circle.fill",
                                    "باقة النت والحلاقة وكل متكرراتك بمكان واحد") }
                }
                .listRowBackground(DS.surface)

                Section {
                    NavigationLink {
                        SettingsView().environmentObject(store)
                    } label: { row("الإعدادات والنسخ الاحتياطي", "gearshape.fill",
                                    "راتب وطريق وتصدير واستيراد") }
                    NavigationLink {
                        UpdateCheckView().environmentObject(store)
                    } label: { row("التحديثات", "arrow.down.circle.fill",
                                    "شيّك على نسخة جديدة") }
                }
                .listRowBackground(DS.surface)

                Section {
                    HStack {
                        Text("أموري").foregroundStyle(DS.beige)
                        Spacer()
                        Text("إصدار \(appVersion) (\(buildNumber))")
                            .font(.caption).monospacedDigit().foregroundStyle(DS.muted)
                    }
                }
                .listRowBackground(DS.surface)
            }
            .scrollContentBackground(.hidden)
            .listRowSeparatorTint(DS.line)
            .screenBG()
            .navigationTitle("المزيد")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }
    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }

    private func row(_ title: String, _ icon: String, _ subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(DS.gold).frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(DS.beige)
                Text(subtitle).font(.caption).foregroundStyle(DS.muted)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Unified calendar (next 45 days)

struct CalendarView: View {
    @EnvironmentObject var store: Store
    @State private var newTitle = ""
    @State private var newDate = Date()

    private var items: [(Date, String, String)] {
        var out: [(Date, String, String)] = []
        let cal = Calendar.current
        let now = Date()
        let horizon = cal.date(byAdding: .day, value: 45, to: now) ?? now

        // Salary days
        var salary = store.data.nextSalaryDate()
        while salary <= horizon {
            out.append((salary, "نزول الراتب", "banknote.fill"))
            salary = cal.date(byAdding: .month, value: 1, to: salary) ?? horizon
        }
        // Saturday musters
        var muster = TimeFmt.nextSaturday(minutes: store.data.muster.startMinutes)
        while muster <= horizon {
            out.append((muster, "تحضير \(TimeFmt.hm(store.data.muster.startMinutes))",
                        "shield.lefthalf.filled"))
            muster = cal.date(byAdding: .day, value: 7, to: muster) ?? horizon
        }
        // Installments + subscriptions by day-of-month
        for debt in store.data.debts where !debt.isCompleted && debt.installment > 0 {
            if let d = nextDayOfMonth(debt.dueDay) {
                out.append((d, "قسط \(debt.name) · \(Money.fmt(debt.installment))",
                            "creditcard.fill"))
            }
        }
        for sub in store.data.subscriptions {
            if let d = nextDayOfMonth(sub.renewalDay) {
                out.append((d, "تجديد \(sub.name) · \(Money.fmt(sub.amount))",
                            "repeat.circle.fill"))
            }
        }
        for bill in store.data.bills where bill.active {
            out.append((bill.effectiveNextDue,
                        "\(bill.name) · \(Money.fmt(bill.amount))",
                        "doc.text.fill"))
        }
        for r in store.data.reservations where !r.spent {
            if let d = r.date { out.append((d, r.title, "lock.fill")) }
        }
        for e in store.data.events where e.date >= cal.startOfDay(for: now) {
            out.append((e.date, e.title, "star.fill"))
        }
        return out.filter { $0.0 <= horizon }.sorted { $0.0 < $1.0 }
    }

    private func nextDayOfMonth(_ day: Int) -> Date? {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month], from: Date())
        comps.day = min(max(day, 1), 28)
        guard let thisMonth = cal.date(from: comps) else { return nil }
        if thisMonth >= cal.startOfDay(for: Date()) { return thisMonth }
        return cal.date(byAdding: .month, value: 1, to: thisMonth)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.offset) { pair in
                        HStack(spacing: 12) {
                            Image(systemName: pair.element.2)
                                .foregroundStyle(DS.gold).frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(pair.element.1).foregroundStyle(DS.beige)
                                Text(pair.element.0.formatted(
                                    .dateTime.weekday(.wide).day().month(.wide)))
                                    .font(.caption).foregroundStyle(DS.muted)
                            }
                            Spacer()
                            Text(TimeFmt.countdown(to: pair.element.0))
                                .font(.caption).foregroundStyle(DS.muted)
                        }
                        .padding(.vertical, 10)
                        Divider().overlay(DS.line)
                    }
                }
                .card(padding: 14)

                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "موعد جديد")
                    TextField("عنوان الموعد", text: $newTitle)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
                    DatePicker("التاريخ", selection: $newDate,
                               displayedComponents: [.date, .hourAndMinute])
                        .foregroundStyle(DS.beige)
                    GoldButton(title: "أضف الموعد", icon: "plus") {
                        let clean = newTitle.trimmingCharacters(in: .whitespaces)
                        guard !clean.isEmpty else { return }
                        store.data.events.append(CalEvent(title: clean, date: newDate))
                        newTitle = ""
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
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
                    AmountField(label: "المبلغ المستهدف", value: $target)
                    GoldButton(title: "أضف الهدف", icon: "plus") {
                        let clean = name.trimmingCharacters(in: .whitespaces)
                        guard !clean.isEmpty, target > 0 else { return }
                        store.data.goals.append(SavingsGoal(name: clean, target: target))
                        name = ""; target = 0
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
                Spacer()
                Text("\(Int(goal.progress * 100))٪")
                    .font(.headline).monospacedDigit().foregroundStyle(DS.gold)
            }
            ProgressView(value: goal.progress).tint(DS.gold)
            Text("جمعت \(Money.fmt(goal.saved, hide: store.data.hideAmounts)) من \(Money.fmt(goal.target, hide: store.data.hideAmounts)) · باقي \(Money.fmt(max(goal.target - goal.saved, 0), hide: store.data.hideAmounts))")
                .font(.caption).foregroundStyle(DS.muted)
            HStack(spacing: 10) {
                AmountField(label: "إضافة للهدف", value: $addAmount)
                Button("أضف") {
                    guard addAmount > 0,
                          let i = store.data.goals.firstIndex(where: { $0.id == goal.id })
                    else { return }
                    store.record(amount: -addAmount, title: "ادخار: \(goal.name)",
                                 category: "ادخار", source: "حر") { d in
                        d.balance -= addAmount
                        d.goals[i].saved += addAmount
                    }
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
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
                    AmountField(label: "السعر", value: $price)
                    TextField("ملاحظة (اختياري)", text: $note)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 1))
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
                    SectionTitle(title: "الشخصي")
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
                }
                .card()

                // All finance settings, budgets, spend-link key and
                // backup/import live here — one settings place.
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
                        store.showToast("فعّلنا التنبيهات: تحضير وفواتير وملخص خميس")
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

// MARK: - Update check

struct UpdateCheckView: View {
    @State private var status = "اضغط الزر للتحقق من نسخة جديدة على GitHub."
    @State private var checking = false

    private var buildNumber: Int {
        Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1") ?? 1
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                EmptyState(icon: "arrow.down.circle",
                           title: "تحديثات أموري",
                           message: status)
                GoldButton(title: checking ? "جاري التحقق..." : "تحقق من التحديثات",
                           icon: "arrow.clockwise") {
                    Task { await check() }
                }
                Text("النسخ الجديدة تنزل من صفحة Releases بمستودع التطبيق، وتثبتها فوق نسختك وبياناتك تبقى.")
                    .font(.caption).foregroundStyle(DS.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(16)
        }
        .screenBG()
        .navigationTitle("التحديثات")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func check() async {
        checking = true
        defer { checking = false }
        guard let url = URL(string:
            "https://api.github.com/repos/azoz12llm-hue/umuri-ios/releases/latest")
        else { return }
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        do {
            let (raw, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                status = "ما قدرنا نوصل للمستودع الحين، يمكنه خاص أو ما فيه نسخ منشورة بعد."
                return
            }
            struct Release: Decodable { let tag_name: String }
            let release = try JSONDecoder().decode(Release.self, from: raw)
            let latestBuild = Int(release.tag_name.split(separator: ".").last ?? "0") ?? 0
            if latestBuild > buildNumber {
                status = "فيه نسخة جديدة \(release.tag_name)، نزّلها من Releases وثبّتها فوق نسختك."
            } else {
                status = "أنت على أحدث نسخة (\(release.tag_name))."
            }
        } catch {
            status = "تعذر التحقق، تأكد من اتصالك وحاول مرة ثانية."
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
                    Picker("النوع", selection: $newIsNote) {
                        Text("مهمة").tag(false)
                        Text("ملاحظة").tag(true)
                    }
                    .pickerStyle(.segmented)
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
