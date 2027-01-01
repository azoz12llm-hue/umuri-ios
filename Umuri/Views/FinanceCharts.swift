import SwiftUI
import Charts

struct FinanceCharts: View {
    @EnvironmentObject var store: Store
    var onDetail: (FinanceDetail) -> Void = { _ in }
    @State private var selectedTrendDate: Date? = nil
    @State private var selectedBarDate: Date? = nil

    private var data: AppData { store.data }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionTitle(title: "تحليل مصاريفك")
            if data.transactions.isEmpty {
                EmptyState(icon: "chart.bar",
                           title: "الرسوم تظهر بعد أول عملياتك",
                           message: "سجل مصاريفك وبتشوف منحنى رصيدك وتوزيع صرفك.")
            } else {
                balanceTrend
                dailyBars
                categoryDonut
                incomeVsExpense
            }
        }
    }

    // MARK: balance trend (30 days, interactive)

    private var trendPoints: [(Date, Double)] {
        let since = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        var points = data.transactions
            .filter { $0.date >= since && $0.source != "كاش" }
            .map { ($0.date, $0.balanceAfter) }
        points.append((Date(), data.balance))
        return points
    }

    private var nearestTrendPoint: (Date, Double)? {
        guard let target = selectedTrendDate else { return nil }
        return trendPoints.min {
            abs($0.0.timeIntervalSince(target)) < abs($1.0.timeIntervalSince(target))
        }
    }

    private var balanceTrend: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("منحنى رصيدك آخر 30 يوم")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.beige)
                Spacer()
                if let point = nearestTrendPoint {
                    Text("\(point.0.formatted(date: .abbreviated, time: .omitted)) · \(Money.fmt(point.1, hide: data.hideAmounts))")
                        .font(.caption.weight(.bold)).monospacedDigit()
                        .foregroundStyle(DS.emerald)
                }
            }
            Chart {
                ForEach(Array(trendPoints.enumerated()), id: \.offset) { pair in
                    AreaMark(x: .value("اليوم", pair.element.0),
                             y: .value("الرصيد", pair.element.1))
                        .foregroundStyle(
                            LinearGradient(colors: [DS.emerald.opacity(0.28), DS.emerald.opacity(0.02)],
                                           startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.linear)
                    LineMark(x: .value("اليوم", pair.element.0),
                             y: .value("الرصيد", pair.element.1))
                        .foregroundStyle(DS.emerald)
                        .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                        .interpolationMethod(.linear)
                }
                if let point = nearestTrendPoint {
                    RuleMark(x: .value("المحدد", point.0))
                        .foregroundStyle(DS.gold.opacity(0.6))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    PointMark(x: .value("المحدد", point.0),
                              y: .value("الرصيد", point.1))
                        .foregroundStyle(DS.gold)
                }
            }
            .frame(height: 175)
            .chartXSelection(value: $selectedTrendDate)
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
            .chartYAxis { AxisMarks(position: .leading) }
        }
        .card()
    }

    // MARK: daily spend vs cap (14 days, interactive)

    private var dailySpend: [(Date, Double)] {
        let cal = Calendar.current
        return (0..<14).reversed().map { offset in
            let day = cal.date(byAdding: .day, value: -offset, to: cal.startOfDay(for: Date())) ?? Date()
            let spent = data.transactions
                .filter { data.isActualSpending($0) && cal.isDate($0.date, inSameDayAs: day) }
                .reduce(0) { $0 - $1.amount }
            return (day, spent)
        }
    }

    private var selectedBarEntry: (Date, Double)? {
        guard let target = selectedBarDate else { return nil }
        let cal = Calendar.current
        return dailySpend.first { cal.isDate($0.0, inSameDayAs: target) }
    }

    private var dailyBars: some View {
        let refCap = data.weekendConfigured ? data.spendTodayHeadline : data.dailyCap
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("صرفك اليومي مقابل سقفك")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.beige)
                Spacer()
                if let bar = selectedBarEntry {
                    Text("\(bar.0.formatted(.dateTime.day().month())) · \(Money.fmt(bar.1, hide: data.hideAmounts))")
                        .font(.caption.weight(.bold)).monospacedDigit()
                        .foregroundStyle(DS.gold)
                }
            }
            Chart {
                ForEach(Array(dailySpend.enumerated()), id: \.offset) { pair in
                    BarMark(x: .value("اليوم", pair.element.0, unit: .day),
                            y: .value("الصرف", pair.element.1))
                        .foregroundStyle(pair.element.1 > max(refCap, 0) ? DS.orange : DS.gold)
                        .cornerRadius(5)
                }
                if refCap > 0 {
                    RuleMark(y: .value("السقف", refCap))
                        .foregroundStyle(DS.emerald)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("السقف \(Money.fmt(refCap, hide: data.hideAmounts))")
                                .font(.caption2).foregroundStyle(DS.emerald)
                        }
                }
            }
            .frame(height: 175)
            .chartXSelection(value: $selectedBarDate)
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 5)) }
        }
        .card()
    }

    // MARK: category donut (actual spending, 8 distinct colors, center total)

    private var categoryTotals: [(String, Double)] {
        var dict: [String: Double] = [:]
        let cal = Calendar.current
        for txn in data.transactions
        where data.isActualSpending(txn)
            && cal.isDate(txn.date, equalTo: Date(), toGranularity: .month) {
            dict[txn.category, default: 0] += -txn.amount
        }
        return dict.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }

    private var categoryDonut: some View {
        let totals = categoryTotals
        let sum = totals.reduce(0) { $0 + $1.1 }
        let safeSum = max(sum, 1)
        let palette = DS.chartPalette
        return VStack(alignment: .leading, spacing: 12) {
            Text("وين تروح فلوسك هالشهر؟")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.beige)
            if totals.isEmpty {
                Text("ما فيه مصاريف مصنفة بعد.").foregroundStyle(DS.muted)
            } else {
                HStack(spacing: 16) {
                    ZStack {
                        Chart {
                            ForEach(Array(totals.enumerated()), id: \.offset) { pair in
                                SectorMark(angle: .value("المبلغ", pair.element.1),
                                           innerRadius: .ratio(0.64),
                                           angularInset: 1.8)
                                    .foregroundStyle(palette[pair.offset % palette.count])
                                    .cornerRadius(4)
                            }
                        }
                        VStack(spacing: 1) {
                            Text("المجموع")
                                .font(.system(size: 9))
                                .foregroundStyle(DS.muted)
                            Text(Money.fmt(sum, hide: data.hideAmounts))
                                .font(.caption2.weight(.bold)).monospacedDigit()
                                .foregroundStyle(DS.beige)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(width: 78)
                    }
                    .frame(width: 145, height: 145)

                    VStack(alignment: .leading, spacing: 7) {
                        ForEach(Array(totals.prefix(6).enumerated()), id: \.offset) { pair in
                            Button { onDetail(.category(pair.element.0)) } label: {
                                HStack(spacing: 7) {
                                    Circle().fill(palette[pair.offset % palette.count])
                                        .frame(width: 9, height: 9)
                                    Text(pair.element.0).font(.caption)
                                        .foregroundStyle(DS.beige).lineLimit(1)
                                    Image(systemName: "chevron.left")
                                        .font(.system(size: 8, weight: .bold))
                                        .foregroundStyle(DS.gold.opacity(0.85))
                                    Spacer()
                                    Text("\(Int(pair.element.1 / safeSum * 100))٪")
                                        .font(.caption.weight(.bold)).monospacedDigit()
                                        .foregroundStyle(DS.muted)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .card()
    }

    // MARK: income vs actual spending vs debt/savings

    private var incomeVsExpense: some View {
        let actual = data.monthActualSpending
        let ratio = data.monthIncome > 0 ? min(actual / data.monthIncome, 1) : 0
        return VStack(alignment: .leading, spacing: 12) {
            Text("هذا الشهر").font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.beige)
            LazyVGrid(columns: [GridItem(.flexible()),
                                GridItem(.flexible())], spacing: 12) {
                tappableStat(.monthIncome, label: "الإيداعات",
                             value: Money.fmt(data.monthIncome, hide: data.hideAmounts),
                             color: DS.emerald)
                tappableStat(.monthExpenses, label: "المصاريف الفعلية",
                             value: Money.fmt(actual, hide: data.hideAmounts),
                             color: DS.orange)
                tappableStat(.monthNet, label: "الصافي",
                             value: Money.fmt(data.monthIncome - data.monthExpenses,
                                              hide: data.hideAmounts),
                             color: data.monthIncome >= data.monthExpenses ? DS.emerald : DS.red)
                tappableStat(.todaySpend, label: "ديون وادخار",
                             value: Money.fmt(data.monthDebtAndSavingsOutflow,
                                              hide: data.hideAmounts),
                             color: DS.gold)
            }
            VStack(alignment: .leading, spacing: 6) {
                TacticalProgressBar(
                    value: ratio,
                    tint: ratio > 0.9 ? DS.red : (ratio > 0.7 ? DS.amber : DS.emerald))
                Text("صرفت \(Int(ratio * 100))٪ من دخلك كمصاريف فعلية هالشهر")
                    .font(.caption).foregroundStyle(DS.muted)
            }
        }
        .card()
    }

    private func tappableStat(_ target: FinanceDetail, label: String,
                              value: String, color: Color = DS.beige) -> some View {
        Button { onDetail(target) } label: {
            StatBlock(label: label, value: value, color: color, tappable: true)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
