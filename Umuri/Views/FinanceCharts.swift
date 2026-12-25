import SwiftUI
import Charts

struct FinanceCharts: View {
    @EnvironmentObject var store: Store
    /// Opens the interactive detail sheet for a tapped number.
    var onDetail: (FinanceDetail) -> Void = { _ in }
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

    // MARK: balance trend (30 days)

    private var trendPoints: [(Date, Double)] {
        let since = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        var points = data.transactions
            .filter { $0.date >= since }
            .map { ($0.date, $0.balanceAfter) }
        points.append((Date(), data.balance))
        return points
    }

    private var balanceTrend: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("منحنى رصيدك آخر 30 يوم").font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.beige)
            Chart {
                ForEach(Array(trendPoints.enumerated()), id: \.offset) { pair in
                    AreaMark(x: .value("اليوم", pair.element.0),
                             y: .value("الرصيد", pair.element.1))
                        .foregroundStyle(DS.emerald.opacity(0.25))
                    LineMark(x: .value("اليوم", pair.element.0),
                             y: .value("الرصيد", pair.element.1))
                        .foregroundStyle(DS.emerald)
                        .interpolationMethod(.catmullRom)
                }
            }
            .frame(height: 170)
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
            .chartYAxis { AxisMarks(position: .leading) }
        }
        .card()
    }

    // MARK: daily spend vs cap (14 days)

    private var dailySpend: [(Date, Double)] {
        let cal = Calendar.current
        return (0..<14).reversed().map { offset in
            let day = cal.date(byAdding: .day, value: -offset, to: cal.startOfDay(for: Date())) ?? Date()
            let spent = data.transactions
                .filter { $0.amount < 0 && cal.isDate($0.date, inSameDayAs: day) }
                .reduce(0) { $0 - $1.amount }
            return (day, spent)
        }
    }

    private var dailyBars: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("صرفك اليومي مقابل سقفك").font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.beige)
            Chart {
                ForEach(Array(dailySpend.enumerated()), id: \.offset) { pair in
                    BarMark(x: .value("اليوم", pair.element.0, unit: .day),
                            y: .value("الصرف", pair.element.1))
                        .foregroundStyle(pair.element.1 > max(data.dailyCap, 0)
                                         ? DS.orange : DS.gold)
                        .cornerRadius(4)
                }
                if data.dailyCap > 0 {
                    RuleMark(y: .value("السقف", data.dailyCap))
                        .foregroundStyle(DS.emerald)
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("السقف \(Money.fmt(data.dailyCap))")
                                .font(.caption2).foregroundStyle(DS.emerald)
                        }
                }
            }
            .frame(height: 170)
            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 5)) }
        }
        .card()
    }

    // MARK: category donut

    private var categoryTotals: [(String, Double)] {
        var dict: [String: Double] = [:]
        let cal = Calendar.current
        for txn in data.transactions
        where txn.amount < 0
            && cal.isDate(txn.date, equalTo: Date(), toGranularity: .month)
            && txn.category != "ديون وأقساط" && txn.category != "تسوية"
            && txn.source != "دين" && txn.source != "تعديل" {
            dict[txn.category, default: 0] += -txn.amount
        }
        return dict.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }

    private var categoryDonut: some View {
        let totals = categoryTotals
        let sum = max(totals.reduce(0) { $0 + $1.1 }, 1)
        let palette: [Color] = [DS.gold, DS.emerald, DS.amber, DS.orange,
                                Color(red: 0.55, green: 0.75, blue: 0.65),
                                Color(red: 0.85, green: 0.75, blue: 0.55),
                                DS.muted]
        return VStack(alignment: .leading, spacing: 12) {
            Text("وين تروح فلوسك هالشهر؟").font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.beige)
            if totals.isEmpty {
                Text("ما فيه مصاريف مصنفة بعد.").foregroundStyle(DS.muted)
            } else {
                HStack(spacing: 16) {
                    Chart {
                        ForEach(Array(totals.enumerated()), id: \.offset) { pair in
                            SectorMark(angle: .value("المبلغ", pair.element.1),
                                       innerRadius: .ratio(0.62),
                                       angularInset: 1.5)
                                .foregroundStyle(palette[pair.offset % palette.count])
                                .cornerRadius(4)
                        }
                    }
                    .frame(width: 140, height: 140)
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
                                    Text("\(Int(pair.element.1 / sum * 100))٪")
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

    // MARK: income vs expense

    private var incomeVsExpense: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("هذا الشهر").font(.subheadline.weight(.semibold))
                .foregroundStyle(DS.beige)
            LazyVGrid(columns: [GridItem(.flexible()),
                                GridItem(.flexible())], spacing: 12) {
                tappableStat(.monthIncome, label: "الإيداعات",
                             value: Money.fmt(data.monthIncome, hide: data.hideAmounts),
                             color: DS.emerald)
                tappableStat(.monthExpenses, label: "المصاريف",
                             value: Money.fmt(data.monthExpenses, hide: data.hideAmounts),
                             color: DS.orange)
                tappableStat(.monthNet, label: "الصافي",
                             value: Money.fmt(data.monthIncome - data.monthExpenses,
                                              hide: data.hideAmounts),
                             color: data.monthIncome >= data.monthExpenses ? DS.emerald : DS.red)
                tappableStat(.todaySpend, label: "مصاريف اليوم",
                             value: Money.fmt(data.todayExpenses,
                                              hide: data.hideAmounts),
                             color: DS.amber)
            }
            let ratio = data.monthIncome > 0
                ? min(data.monthExpenses / data.monthIncome, 1) : 0
            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: ratio)
                    .tint(ratio > 0.9 ? DS.red : ratio > 0.7 ? DS.amber : DS.emerald)
                Text("صرفت \(Int(ratio * 100))٪ من دخلك هذا الشهر")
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
