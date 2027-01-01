import SwiftUI

struct CarTrackerView: View {
    @EnvironmentObject var store: Store
    @State private var odometerText = ""
    @State private var lastOilText = ""
    @State private var intervalText = ""
    @State private var loaded = false

    private var car: CarProfile { store.data.car }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                headerCard
                if car.enabled {
                    oilCard
                    documentsCard
                    fuelCard
                }
            }
            .padding(16)
        }
        .keyboardDone()
        .screenBG()
        .navigationTitle("متابعة السيارة")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !loaded {
                odometerText = car.currentOdometer > 0 ? "\(car.currentOdometer)" : ""
                lastOilText = car.lastOilChangeKm > 0 ? "\(car.lastOilChangeKm)" : ""
                intervalText = "\(max(car.oilIntervalKm, 1000))"
                loaded = true
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("تفعيل متابعة السيارة والتنبيهات", isOn: Binding(
                get: { store.data.car.enabled },
                set: { store.data.car.enabled = $0 }))
                .tint(DS.gold)
                .foregroundStyle(DS.beige)
            if car.enabled {
                VStack(alignment: .leading, spacing: 6) {
                    Text("اسم السيارة").font(.caption).foregroundStyle(DS.muted)
                    TextField("مثال: كامري", text: Binding(
                        get: { store.data.car.name },
                        set: { store.data.car.name = $0 }))
                        .foregroundStyle(DS.beige)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                            .fill(DS.surface2))
                        .overlay(RoundedRectangle(cornerRadius: DS.controlRadius)
                            .stroke(DS.line, lineWidth: 0.85))
                }
            } else {
                Text("فعّل المتابعة عشان تحسب موعد تغيير الزيت، وتصلك تنبيهات التأمين والفحص الدوري والاستمارة قبل انتهائها.")
                    .font(.subheadline)
                    .foregroundStyle(DS.muted)
            }
        }
        .card()
    }

    private var oilCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title: "تغيير الزيت")
            if let rem = car.kmUntilOilChange {
                HStack(spacing: 12) {
                    StatBlock(label: "باقي على الزيت",
                              value: rem <= 0 ? "مستحق الآن!" : "\(rem) كم",
                              color: rem <= 500 ? DS.red : (rem <= 1200 ? DS.amber : DS.emerald))
                    StatBlock(label: "التغيير القادم",
                              value: "\(car.nextOilChangeKm) كم",
                              color: DS.gold)
                }
                TacticalProgressBar(
                    value: car.oilProgress,
                    tint: rem <= 500 ? DS.red : (rem <= 1200 ? DS.amber : DS.gold),
                    threshold: 0.85)
            } else {
                Text("حط قراءة العداد الحالية وآخر تغيير زيت عشان نحسب لك المتبقي.")
                    .font(.caption)
                    .foregroundStyle(DS.muted)
            }

            HStack(spacing: 10) {
                kmField("العداد الحالي (كم)", text: $odometerText) { val in
                    store.data.car.currentOdometer = val
                }
                kmField("آخر تغيير (كم)", text: $lastOilText) { val in
                    store.data.car.lastOilChangeKm = val
                }
            }
            kmField("كل كم تغيّر الزيت؟ (كم)", text: $intervalText) { val in
                store.data.car.oilIntervalKm = max(val, 1000)
            }

            GoldButton(title: "غيّرت الزيت اليوم", icon: "checkmark.circle.fill") {
                if store.data.car.currentOdometer > 0 {
                    store.data.car.lastOilChangeKm = store.data.car.currentOdometer
                    lastOilText = "\(store.data.car.currentOdometer)"
                }
                store.data.car.lastOilChangeDate = Date()
                Haptics.success()
                store.showToast("حدّثنا عداد الزيت، الله يبارك لك")
            }
        }
        .card()
    }

    private func kmField(_ label: String, text: Binding<String>,
                         onCommit: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.caption).foregroundStyle(DS.muted)
            TextField("0", text: text)
                .keyboardType(.numberPad)
                .font(.system(.headline, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(DS.beige)
                .padding(11)
                .background(RoundedRectangle(cornerRadius: DS.controlRadius).fill(DS.surface2))
                .overlay(RoundedRectangle(cornerRadius: DS.controlRadius).stroke(DS.line, lineWidth: 0.85))
                .onChange(of: text.wrappedValue) { _, new in
                    let digits = ArabicText.normalizeDigits(new).filter { $0.isNumber }
                    if digits != new { text.wrappedValue = digits }
                    if let v = Int(digits) { onCommit(v) }
                    else if digits.isEmpty { onCommit(0) }
                }
        }
    }

    private var documentsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "الوثائق والتجديد")
            docRow(title: "التأمين", date: Binding(
                get: { store.data.car.insuranceExpiry },
                set: { store.data.car.insuranceExpiry = $0 }))
            Divider().overlay(DS.line)
            docRow(title: "الفحص الدوري", date: Binding(
                get: { store.data.car.inspectionExpiry },
                set: { store.data.car.inspectionExpiry = $0 }))
            Divider().overlay(DS.line)
            docRow(title: "الاستمارة", date: Binding(
                get: { store.data.car.registrationExpiry },
                set: { store.data.car.registrationExpiry = $0 }))
            Text("نرسل لك تنبيهين قبل الانتهاء بـ 14 يوم و3 أيام.")
                .font(.caption2)
                .foregroundStyle(DS.muted)
        }
        .card()
    }

    private func docRow(title: String, date: Binding<Date?>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(DS.beige)
                Spacer()
                if let d = date.wrappedValue, let days = CarProfile.daysUntil(d) {
                    Text(days < 0 ? "منتهي من \(abs(days)) يوم"
                         : (days == 0 ? "ينتهي اليوم" : "باقي \(days) يوم"))
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .background(Capsule().fill(expiryColor(days).opacity(0.18)))
                        .foregroundStyle(expiryColor(days))
                }
                Toggle("", isOn: Binding(
                    get: { date.wrappedValue != nil },
                    set: { enabled in
                        if enabled {
                            date.wrappedValue = Calendar.current.date(byAdding: .month, value: 6, to: Date()) ?? Date()
                        } else {
                            date.wrappedValue = nil
                        }
                    }))
                    .labelsHidden()
                    .tint(DS.gold)
            }
            if let current = date.wrappedValue {
                DatePicker("تاريخ الانتهاء", selection: Binding(
                    get: { current },
                    set: { date.wrappedValue = $0 }),
                    displayedComponents: [.date])
                    .foregroundStyle(DS.muted)
            }
        }
    }

    private func expiryColor(_ days: Int) -> Color {
        if days <= 7 { return DS.red }
        if days <= 30 { return DS.amber }
        return DS.emerald
    }

    private var fuelCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "fuelpump.fill")
                .font(.title2)
                .foregroundStyle(DS.gold)
            VStack(alignment: .leading, spacing: 3) {
                Text("بنزين ومواصلات هالشهر")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.beige)
                Text("يُحسب تلقائياً من عمليات فئة «بنزين ومواصلات»")
                    .font(.caption)
                    .foregroundStyle(DS.muted)
            }
            Spacer()
            Text(Money.fmt(store.data.monthFuelSpend, hide: store.data.hideAmounts))
                .font(.headline.weight(.bold)).monospacedDigit()
                .foregroundStyle(DS.gold)
        }
        .card(padding: 14)
    }
}
