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
                        SubscriptionsView().environmentObject(store)
                    } label: { row("اشتراكاتي", "repeat.circle.fill", "متكرراتك وتجديداتها") }
                    NavigationLink {
                        RecurringView().environmentObject(store)
                    } label: { row("التزامات متكررة", "arrow.triangle.2.circlepath",
                                    "تتجهز محجوزاتها مع الراتب") }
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
                        .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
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
                        .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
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
        .screenBG()
        .navigationTitle("أهداف الادخار")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct GoalCard: View {
    @EnvironmentObject var store: Store
    let goal: SavingsGoal
    @State private var addAmount: Double = 0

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
                    store.data.goals.removeAll { $0.id == goal.id }
                } label: { Image(systemName: "trash") }
                    .padding(.top, 18)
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
                                store.data.wishlist.removeAll { $0.id == item.id }
                            } label: { Image(systemName: "trash") }
                        }
                    }
                    .card(padding: 14)
                }
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "شي جديد")
                    TextField("وش تبي تشتري؟", text: $name)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
                    AmountField(label: "السعر", value: $price)
                    TextField("ملاحظة (اختياري)", text: $note)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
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
        .screenBG()
        .navigationTitle("مشتريات مؤجلة")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Subscriptions

struct SubscriptionsView: View {
    @EnvironmentObject var store: Store
    @State private var name = ""
    @State private var amount: Double = 0
    @State private var day: Int = 1

    var body: some View {
        let total = store.data.subscriptions.reduce(0) { $0 + $1.amount }
        let today = Calendar.current.component(.day, from: Date())
        return ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    Text("مجموع اشتراكاتك الشهري").font(.caption).foregroundStyle(DS.muted)
                    Text(Money.fmt(total, hide: store.data.hideAmounts))
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .monospacedDigit().foregroundStyle(DS.beige)
                }
                .frame(maxWidth: .infinity)
                .card()

                if store.data.subscriptions.isEmpty {
                    EmptyState(icon: "repeat.circle", title: "ما عندك اشتراكات مسجلة",
                               message: "سجل اشتراكاتك وننبهك قبل تجديدها.")
                }
                ForEach(store.data.subscriptions) { sub in
                    let daysLeft = sub.renewalDay >= today
                        ? sub.renewalDay - today : sub.renewalDay + 30 - today
                    HStack(spacing: 12) {
                        Image(systemName: "repeat.circle.fill").foregroundStyle(DS.gold)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sub.name).foregroundStyle(DS.beige)
                            Text("يتجدد يوم \(sub.renewalDay) · بعد \(daysLeft) يوم")
                                .font(.caption)
                                .foregroundStyle(daysLeft <= 3 ? DS.amber : DS.muted)
                        }
                        Spacer()
                        Text(Money.fmt(sub.amount, hide: store.data.hideAmounts))
                            .monospacedDigit().foregroundStyle(DS.beige)
                        Button(role: .destructive) {
                            store.data.subscriptions.removeAll { $0.id == sub.id }
                        } label: { Image(systemName: "trash") }
                    }
                    .card(padding: 14)
                }

                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "اشتراك جديد")
                    TextField("اسم الاشتراك", text: $name)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
                    AmountField(label: "المبلغ الشهري", value: $amount)
                    Stepper("يوم التجديد: \(day)", value: $day, in: 1...28)
                        .foregroundStyle(DS.beige)
                    GoldButton(title: "أضف الاشتراك", icon: "plus") {
                        let clean = name.trimmingCharacters(in: .whitespaces)
                        guard !clean.isEmpty, amount > 0 else { return }
                        store.data.subscriptions.append(
                            Subscription(name: clean, amount: amount, renewalDay: day))
                        name = ""; amount = 0
                    }
                }
                .card()
            }
            .padding(16)
        }
        .screenBG()
        .navigationTitle("اشتراكاتي")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Recurring commitments

struct RecurringView: View {
    @EnvironmentObject var store: Store
    @State private var title = ""
    @State private var amount: Double = 0
    @State private var day: Int = 26

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("هذي الالتزامات تتجهز كمحجوزات تلقائياً لما تضغط «نزل الراتب الجديد» بقسم المالية.")
                    .font(.subheadline).foregroundStyle(DS.muted)
                if store.data.recurring.isEmpty {
                    EmptyState(icon: "arrow.triangle.2.circlepath",
                               title: "ما عندك التزامات متكررة",
                               message: "أضف فواتيرك وأسابيع الكلية وغيرها.")
                }
                ForEach(store.data.recurring) { item in
                    HStack(spacing: 12) {
                        Image(systemName: "repeat").foregroundStyle(DS.gold)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).foregroundStyle(DS.beige)
                            Text("يوم \(item.day) من كل شهر")
                                .font(.caption).foregroundStyle(DS.muted)
                        }
                        Spacer()
                        Text(Money.fmt(item.amount, hide: store.data.hideAmounts))
                            .monospacedDigit().foregroundStyle(DS.beige)
                        Button(role: .destructive) {
                            store.data.recurring.removeAll { $0.id == item.id }
                        } label: { Image(systemName: "trash") }
                    }
                    .card(padding: 14)
                }
                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "التزام جديد")
                    TextField("مثال: فاتورة الجوال", text: $title)
                        .foregroundStyle(DS.beige).padding(12)
                        .background(RoundedRectangle(cornerRadius: 14).fill(DS.surface2))
                    AmountField(label: "المبلغ", value: $amount)
                    Stepper("اليوم: \(day)", value: $day, in: 1...28)
                        .foregroundStyle(DS.beige)
                    GoldButton(title: "أضف الالتزام", icon: "plus") {
                        let clean = title.trimmingCharacters(in: .whitespaces)
                        guard !clean.isEmpty, amount > 0 else { return }
                        store.data.recurring.append(
                            Recurring(title: clean, amount: amount, day: day))
                        title = ""; amount = 0
                    }
                }
                .card()
            }
            .padding(16)
        }
        .screenBG()
        .navigationTitle("التزامات متكررة")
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
    @State private var exporting = false
    @State private var importing = false
    @State private var confirmReset = false
    @State private var importMessage = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    SectionTitle(title: "المالية")
                    Stepper("يوم الراتب: \(store.data.salaryDay)",
                            value: Binding(get: { store.data.salaryDay },
                                           set: { store.data.salaryDay = $0 }),
                            in: 1...31)
                        .foregroundStyle(DS.beige)
                    AmountField(label: "الراتب الشهري", value: Binding(
                        get: { store.data.salaryAmount },
                        set: { store.data.salaryAmount = $0 }))
                    AmountField(label: "درع الطوارئ", value: Binding(
                        get: { store.data.buffer },
                        set: { store.data.buffer = $0 }))
                    AmountField(label: "تعديل الرصيد الفعلي (مطابقة البنك)", value: Binding(
                        get: { store.data.balance },
                        set: { newValue in
                            let diff = newValue - store.data.balance
                            if diff != 0 {
                                store.record(amount: diff, title: "مطابقة رصيد",
                                             category: "تعديل", source: "تعديل") { d in
                                    d.balance = newValue
                                }
                            }
                        }))
                    Toggle("إخفاء المبالغ", isOn: Binding(
                        get: { store.data.hideAmounts },
                        set: { store.data.hideAmounts = $0 }))
                        .tint(DS.gold).foregroundStyle(DS.beige)
                }
                .card()

                VStack(alignment: .leading, spacing: 14) {
                    SectionTitle(title: "التحضير")
                    Stepper("مدة السفر: \(store.data.muster.travelMinutes) دقيقة",
                            value: Binding(get: { store.data.muster.travelMinutes },
                                           set: { store.data.muster.travelMinutes = $0 }),
                            in: 0...600, step: 10)
                        .foregroundStyle(DS.beige)
                    Stepper("احتياط الطريق: \(store.data.muster.bufferMinutes) دقيقة",
                            value: Binding(get: { store.data.muster.bufferMinutes },
                                           set: { store.data.muster.bufferMinutes = $0 }),
                            in: 0...180, step: 15)
                        .foregroundStyle(DS.beige)
                }
                .card()

                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "النسخ الاحتياطي")
                    Text("صدّر نسخة من بياناتك واحفظها بمكان آمن، وتقدر تسترجعها بأي وقت.")
                        .font(.subheadline).foregroundStyle(DS.muted)
                    GoldButton(title: "تصدير نسخة احتياطية", icon: "square.and.arrow.up") {
                        exporting = true
                    }
                    Button("استيراد نسخة احتياطية") { importing = true }
                        .font(.headline).foregroundStyle(DS.gold)
                        .frame(maxWidth: .infinity)
                    if !importMessage.isEmpty {
                        Text(importMessage).font(.subheadline).foregroundStyle(DS.amber)
                    }
                }
                .card()

                Button(role: .destructive) { confirmReset = true } label: {
                    Text("تصفير كل البيانات").font(.headline)
                        .frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(RoundedRectangle(cornerRadius: 16)
                            .fill(DS.red.opacity(0.15)))
                }
            }
            .padding(16)
        }
        .screenBG()
        .navigationTitle("الإعدادات")
        .navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: $exporting,
                      document: JSONDocument(
                        data: (try? JSONEncoder().encode(store.data)) ?? Data()),
                      contentType: .json,
                      defaultFilename: "umuri-backup") { _ in }
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let raw = try? Data(contentsOf: url) {
                    importMessage = store.importJSON(raw)
                } else {
                    importMessage = "الملف غير صالح."
                }
            case .failure:
                importMessage = "تعذر قراءة الملف."
            }
        }
        .confirmationDialog("تصفير كل البيانات؟", isPresented: $confirmReset,
                            titleVisibility: .visible) {
            Button("صفّر كل شي", role: .destructive) {
                store.data = AppData()
            }
            Button("إلغاء", role: .cancel) {}
        } message: {
            Text("بينحذف كل شي نهائياً. صدّر نسخة احتياطية أولاً لو تحتاجها.")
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
