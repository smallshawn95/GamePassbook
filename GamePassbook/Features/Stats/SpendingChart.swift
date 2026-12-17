import Charts
import SwiftUI

/// 花費長條圖：每月（最近 12 個月）或每年。點一下長條會顯示該月份的金額。
struct SpendingChart: View {
    let monthly: [LibraryStats.MonthlySpending]
    let yearly: [LibraryStats.YearlySpending]

    enum Period: String, CaseIterable, Identifiable {
        case monthly, yearly
        var id: String { rawValue }
        var title: LocalizedStringKey {
            switch self {
            case .monthly: "stats.spending.monthly"
            case .yearly: "stats.spending.yearly"
            }
        }
    }

    @State private var period: Period = .monthly
    @State private var selectedMonth: Date?

    var body: some View {
        StatsSection(title: "stats.spending") {
            Picker("stats.spending.period", selection: $period) {
                ForEach(Period.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)

            switch period {
            case .monthly: monthlyChart
            case .yearly: yearlyChart
            }
        }
    }

    private var selectedItem: LibraryStats.MonthlySpending? {
        guard let selectedMonth else { return nil }
        return monthly.first { Calendar.current.isDate($0.month, equalTo: selectedMonth, toGranularity: .month) }
    }

    private var monthlyChart: some View {
        Chart {
            ForEach(monthly) { item in
                BarMark(
                    x: .value("stats.chart.month", item.month, unit: .month),
                    y: .value("stats.chart.amount", item.amount)
                )
                .cornerRadius(4)
                .foregroundStyle(Color.accentColor.opacity(selectedItem == nil || selectedItem == item ? 1 : 0.35))
                .accessibilityLabel(Text(item.month.formatted(.dateTime.year().month())))
                .accessibilityValue(Text(item.amount.twd))
            }
            if let selectedItem {
                RuleMark(x: .value("stats.chart.month", selectedItem.month, unit: .month))
                    .foregroundStyle(.secondary.opacity(0.3))
                    .zIndex(-1)
                    .annotation(position: .top, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        VStack(spacing: 2) {
                            Text(selectedItem.month.formatted(.dateTime.year().month()))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(selectedItem.amount.twd)
                                .font(.callout.weight(.semibold))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.regularMaterial, in: .rect(cornerRadius: 8))
                    }
            }
        }
        .chartXSelection(value: $selectedMonth)
        .chartXAxis {
            AxisMarks(values: .stride(by: .month, count: 2)) { _ in
                AxisValueLabel(format: .dateTime.month(.abbreviated), centered: true)
            }
        }
        .chartYAxis { currencyAxis }
        .frame(height: 220)
    }

    private var yearlyChart: some View {
        Chart(yearly) { item in
            BarMark(
                x: .value("stats.chart.year", String(item.year)),
                y: .value("stats.chart.amount", item.amount)
            )
            .cornerRadius(4)
            .foregroundStyle(Color.accentColor)
            .annotation(position: .top) {
                Text(item.amount.twd)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel(Text(verbatim: String(item.year)))
            .accessibilityValue(Text(item.amount.twd))
        }
        .chartYAxis { currencyAxis }
        .frame(height: 220)
    }

    private var currencyAxis: some AxisContent {
        AxisMarks(position: .leading) { value in
            AxisGridLine()
            AxisValueLabel {
                if let amount = value.as(Int.self) {
                    Text(amount.twd)
                }
            }
        }
    }
}
