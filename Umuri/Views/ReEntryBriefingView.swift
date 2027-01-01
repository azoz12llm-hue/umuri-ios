import SwiftUI

/// Thursday re-entry briefing card: shows auto-paid bills while offline,
/// due bills, weekend allowance, departure time, and one-tap "لحّق أسبوعك".
struct ReEntryBriefingCard: View {
    @EnvironmentObject var store: Store
    let onCatchUp: () -> Void

    private var data: AppData { store.data }
    private var autoPaid: [Txn] { data.recentAutoPaidBills() }
    private var dueBills: [RecurringBill] {
        data.bills.filter { $0.active && !$0.isSinkingFund && $0.daysUntilDue <= 7 }
            .sorted { $0.daysUntilDue < $1.daysUntilDue }
    }
    private var departureMinutes: Int {
        data.muster.startMinutes - data.muster.effectiveTravelMinutes - data.muster.bufferMinutes
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "hand.wave.fill")
                        .foregroundStyle(DS.gold)
                    Text("أهلاً بعودتك · ملخص الخميس")
                        .font(.headline)
                        .foregroundStyle(DS.beige)
                }
                Spacer()
                Button {
                    Haptics.tap()
                    store.data.lastReEntryDismissedDate = Date()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(DS.muted)
                }
                .accessibilityLabel("إخفاء ملخص العودة")
            }

            if !autoPaid.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("انخصمت تلقائياً وأنت بالكلية:")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(DS.muted)
                    ForEach(autoPaid.prefix(3)) { txn in
                        HStack {
                            Text(txn.title).font(.caption).foregroundStyle(DS.beige)
                            Spacer()
                            Text(Money.fmt(-txn.amount, hide: data.hideAmounts))
                                .font(.caption.weight(.semibold)).monospacedDigit()
                                .foregroundStyle(DS.orange)
                        }
                    }
                }
            }

            if !dueBills.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("فواتير هالأسبوع:")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(DS.muted)
                    ForEach(dueBills.prefix(3)) { bill in
                        HStack {
                            Text(bill.name).font(.caption).foregroundStyle(DS.beige)
                            Spacer()
                            Text("\(Money.fmt(bill.amount, hide: data.hideAmounts)) · \(bill.daysUntilDue <= 0 ? "مستحقة" : "بعد \(bill.daysUntilDue) يوم")")
                                .font(.caption.weight(.semibold)).monospacedDigit()
                                .foregroundStyle(DS.amber)
                        }
                    }
                }
            } else {
                Text("ما عليك فواتير مستحقة هالأسبوع.")
                    .font(.caption)
                    .foregroundStyle(DS.muted)
            }

            Divider().overlay(DS.noticeLine)

            HStack(spacing: 12) {
                StatBlock(label: "متاح الويكند",
                          value: Money.fmt(data.safeAvailable, hide: data.hideAmounts),
                          color: DS.emerald)
                StatBlock(label: "انطلاقك السبت",
                          value: TimeFmt.twelve(departureMinutes),
                          color: DS.gold)
            }

            Button {
                Haptics.tap()
                onCatchUp()
            } label: {
                Label("لحّق أسبوعك وسجّل مصاريفك", systemImage: "clock.arrow.circlepath")
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                        .fill(DS.goldGradient))
                    .foregroundStyle(DS.onGold)
            }
            .buttonStyle(.plain)
        }
        .noticeCard()
    }
}

/// Client-side USD ⇄ SAR converter sheet for the Bot tab.
struct CurrencyConverterSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State private var usdToSar = true
    @State private var amount: Double = 100
    @State private var rate: Double = 3.75
    @State private var loaded = false

    private var converted: Double {
        let safeRate = rate > 0 ? rate : 3.75
        return usdToSar ? amount * safeRate : amount / safeRate
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(usdToSar ? "دولار ← ريال" : "ريال ← دولار")
                                .font(.headline)
                                .foregroundStyle(DS.onHero)
                            Spacer()
                            Button {
                                Haptics.tap()
                                usdToSar.toggle()
                            } label: {
                                Label("اعكس", systemImage: "arrow.left.arrow.right")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 12).padding(.vertical, 6)
                                    .background(Capsule().fill(DS.onHeroGold.opacity(0.22)))
                                    .foregroundStyle(DS.onHeroGold)
                            }
                            .buttonStyle(.plain)
                        }
                        Text(formattedResult)
                            .font(.system(.largeTitle, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(DS.onHeroGold)
                            .contentTransition(.numericText())
                        Text("بسعر صرف \(String(format: "%.2f", rate > 0 ? rate : 3.75)) ر.س للدولار")
                            .font(.caption)
                            .foregroundStyle(DS.onHeroMuted)
                    }
                    .heroCard()

                    VStack(alignment: .leading, spacing: 12) {
                        AmountField(label: usdToSar ? "المبلغ بالدولار ($)" : "المبلغ بالريال (ر.س)",
                                    value: $amount)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach([10.0, 50.0, 100.0, 500.0, 1000.0], id: \.self) { q in
                                    Chip(title: usdToSar ? "$\(Int(q))" : "\(Int(q)) ر.س",
                                         selected: amount == q) {
                                        amount = q
                                    }
                                }
                            }
                        }
                        AmountField(label: "سعر الصرف (الافتراضي 3.75)", value: $rate)
                            .onChange(of: rate) { _, newRate in
                                if newRate > 0 {
                                    store.data.usdToSarRate = newRate
                                }
                            }
                    }
                    .card()
                }
                .padding(16)
            }
            .keyboardDone()
            .screenBG()
            .navigationTitle("محوّل العملات")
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
            .onAppear {
                if !loaded {
                    rate = store.data.usdToSarRate > 0 ? store.data.usdToSarRate : 3.75
                    loaded = true
                }
            }
        }
    }

    private var formattedResult: String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 0
        let num = f.string(from: NSNumber(value: converted)) ?? "0"
        return usdToSar ? "\(num) ر.س" : "$\(num)"
    }
}
