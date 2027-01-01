import SwiftUI

struct MonthlyReportView: View {
    @EnvironmentObject var store: Store
    @State private var monthOffset = 0   // 0 = current month, -1 = last month, etc.

    private var targetDate: Date {
        Calendar.current.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
    }
    private var monthTitle: String {
        targetDate.formatted(.dateTime.month(.wide).year())
    }
    private var stats: AppData.MonthStats {
        store.data.monthStats(for: targetDate)
    }
    private var net: Double {
        stats.income - stats.actualSpending - stats.debtPaid
    }
    private var savingsRate: Double {
        guard stats.income > 0 else { return 0 }
        return max((stats.income - stats.actualSpending) / stats.income, 0)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                monthSwitcher
                heroSummary
                bentoBreakdown
                topCategoriesCard
                ShareLink(item: shareText) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.and.arrow.up")
                        Text("مشاركة أو حفظ ملخص \(monthTitle)")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: DS.controlRadius)
                        .fill(DS.goldGradient))
                    .foregroundStyle(DS.onGold)
                }
            }
            .padding(16)
        }
        .screenBG()
        .navigationTitle("التقرير الشهري")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var monthSwitcher: some View {
        HStack {
            Button {
                Haptics.tap()
                if monthOffset > -6 { monthOffset -= 1 }
            } label: {
                Image(systemName: "chevron.right")
                    .foregroundStyle(monthOffset > -6 ? DS.gold : DS.muted.opacity(0.4))
                    .padding(10)
                    .background(Circle().fill(DS.surface2))
            }
            .disabled(monthOffset <= -6)

            Spacer()
            Text(monthTitle)
                .font(.headline)
                .foregroundStyle(DS.beige)
            Spacer()

            Button {
                Haptics.tap()
                if monthOffset < 0 { monthOffset += 1 }
            } label: {
                Image(systemName: "chevron.left")
                    .foregroundStyle(monthOffset < 0 ? DS.gold : DS.muted.opacity(0.4))
                    .padding(10)
                    .background(Circle().fill(DS.surface2))
            }
            .disabled(monthOffset >= 0)
        }
        .card(padding: 12)
    }

    private var heroSummary: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("صافي \(monthTitle)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(DS.onHeroMuted)
                Text(Money.fmt(net, hide: store.data.hideAmounts))
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(net >= 0 ? DS.onHeroEmerald : DS.riskColorOnHero(.emergency))
                Text("دخل \(Money.fmt(stats.income, hide: store.data.hideAmounts)) · مصاريف \(Money.fmt(stats.actualSpending, hide: store.data.hideAmounts))")
                    .font(.caption)
                    .foregroundStyle(DS.onHeroMuted)
            }
            Spacer()
            PrecisionGaugeRing(progress: savingsRate, tint: DS.onHeroGold, size: 76) {
                VStack(spacing: 0) {
                    Text("\(Int(savingsRate * 100))٪")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(DS.onHero)
                    Text("فائض")
                        .font(.caption2)
                        .foregroundStyle(DS.onHeroMuted)
                }
            }
        }
        .heroCard()
    }

    private var bentoBreakdown: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            BentoTile(icon: "arrow.down.circle.fill",
                      label: "إجمالي الدخل",
                      value: Money.fmt(stats.income, hide: store.data.hideAmounts),
                      accent: DS.emerald,
                      valueColor: DS.emerald,
                      tappable: false)
            BentoTile(icon: "cart.fill",
                      label: "المصاريف الفعلية",
                      value: Money.fmt(stats.actualSpending, hide: store.data.hideAmounts),
                      accent: DS.orange,
                      valueColor: DS.orange,
                      tappable: false)
            BentoTile(icon: "creditcard.fill",
                      label: "سداد الديون",
                      value: Money.fmt(stats.debtPaid, hide: store.data.hideAmounts),
                      accent: DS.gold,
                      tappable: false)
            BentoTile(icon: "target",
                      label: "الادخار والمخصص",
                      value: Money.fmt(stats.savedAmount, hide: store.data.hideAmounts),
                      accent: DS.emerald,
                      tappable: false)
        }
    }

    private var topCategoriesCard: some View {
        let maxCat = max(stats.topCategories.first?.1 ?? 1, 1)
        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "أعلى الفئات صرفاً")
            if stats.topCategories.isEmpty {
                Text("ما فيه مصاريف مسجلة في \(monthTitle).")
                    .font(.subheadline)
                    .foregroundStyle(DS.muted)
            } else {
                ForEach(Array(stats.topCategories.prefix(5).enumerated()), id: \.offset) { pair in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Image(systemName: AppCategories.icon(for: pair.element.0))
                                .font(.caption)
                                .foregroundStyle(DS.gold)
                            Text(pair.element.0)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(DS.beige)
                            Spacer()
                            Text(Money.fmt(pair.element.1, hide: store.data.hideAmounts))
                                .font(.subheadline.weight(.bold)).monospacedDigit()
                                .foregroundStyle(DS.beige)
                        }
                        TacticalProgressBar(
                            value: pair.element.1 / maxCat,
                            tint: DS.chartPalette[pair.offset % DS.chartPalette.count],
                            height: 7)
                    }
                }
            }
        }
        .card()
    }

    private var shareText: String {
        var lines = [
            "ملخص أموري — \(monthTitle)",
            "• الدخل: \(Money.fmt(stats.income))",
            "• المصاريف الفعلية: \(Money.fmt(stats.actualSpending))",
            "• سداد الديون: \(Money.fmt(stats.debtPaid))",
            "• الادخار: \(Money.fmt(stats.savedAmount))",
            "• الصافي: \(Money.fmt(net))"
        ]
        if !stats.topCategories.isEmpty {
            lines.append("أعلى الفئات:")
            for (cat, amt) in stats.topCategories.prefix(3) {
                lines.append("  - \(cat): \(Money.fmt(amt))")
            }
        }
        return lines.joined(separator: "\n")
    }
}
