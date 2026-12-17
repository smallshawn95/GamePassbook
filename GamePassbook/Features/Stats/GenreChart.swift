import Charts
import SwiftUI

/// 類型分布的環形圖。顏色依固定順序分配（第 1 名一定是同一個顏色），
/// 「其他」和「未分類」用灰色。圖下方的清單同時是圖例和數字表，不只靠顏色辨識。
struct GenreChart: View {
    let slices: [LibraryStats.GenreSlice]

    private static let palette: [Color] = [
        Color("ChartSeries1"), Color("ChartSeries2"), Color("ChartSeries3"),
        Color("ChartSeries4"), Color("ChartSeries5"),
    ]

    private var total: Int { slices.reduce(0) { $0 + $1.count } }

    var body: some View {
        StatsSection(title: "stats.genres", subtitle: "stats.genres.subtitle") {
            Chart(Array(slices.enumerated()), id: \.element.id) { index, slice in
                SectorMark(
                    angle: .value("stats.chart.count", slice.count),
                    innerRadius: .ratio(0.6),
                    angularInset: 1.5
                )
                .cornerRadius(4)
                .foregroundStyle(color(for: slice, at: index))
                .accessibilityLabel(Text(slice.title))
                .accessibilityValue(Text("stats.genres.count \(slice.count)"))
            }
            .chartLegend(.hidden)
            .frame(height: 200)

            VStack(spacing: 8) {
                ForEach(Array(slices.enumerated()), id: \.element.id) { index, slice in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(color(for: slice, at: index))
                            .frame(width: 10, height: 10)
                            .accessibilityHidden(true)
                        Text(slice.title)
                        Spacer()
                        Text("stats.genres.count \(slice.count)")
                            .monospacedDigit()
                        Text((Double(slice.count) / Double(max(total, 1))).percentText)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 44, alignment: .trailing)
                    }
                    .font(.subheadline)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func color(for slice: LibraryStats.GenreSlice, at index: Int) -> Color {
        switch slice.kind {
        case .genre: Self.palette[index % Self.palette.count]
        case .others: Color("ChartOther")
        case .uncategorized: Color("ChartUncategorized")
        }
    }
}

extension LibraryStats.GenreSlice {
    var title: String {
        switch kind {
        case .genre(let name): name
        case .others: String(localized: "stats.genres.others")
        case .uncategorized: String(localized: "stats.genres.uncategorized")
        }
    }
}
