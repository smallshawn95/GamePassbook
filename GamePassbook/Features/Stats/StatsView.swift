import SwiftData
import SwiftUI

struct StatsView: View {
    @Query private var games: [OwnedGame]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// 按下「AI 分析」時，當下的統計摘要
    @State private var insightSummary: SpendingSummary?

    var body: some View {
        NavigationStack {
            Group {
                if games.isEmpty {
                    ContentUnavailableView {
                        Label("stats.empty.title", systemImage: "chart.bar.xaxis")
                    } description: {
                        Text("stats.empty.message")
                    }
                } else {
                    content(StatsCalculator.compute(games.map(\.record)))
                }
            }
            .navigationTitle("tab.stats")
            .sheet(item: $insightSummary) { summary in
                AIInsightView(summary: summary)
            }
        }
    }

    private func content(_ stats: LibraryStats) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                summaryGrid(stats)
                AIInsightCard {
                    insightSummary = SpendingSummary.make(from: games.map(\.record))
                }
                SpendingChart(monthly: stats.monthly, yearly: stats.yearly)
                if !stats.genres.isEmpty {
                    GenreChart(slices: stats.genres)
                }
                CostPerHourList(best: stats.bestValue, worst: stats.worstValue)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
    }

    private func summaryGrid(_ stats: LibraryStats) -> some View {
        // 無障礙大字級時改成一欄，避免標題被拆成好幾行
        let columnCount = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columnCount), spacing: 12) {
            StatCard(title: "stats.totalSpent", value: stats.totalSpent.twd, systemImage: "creditcard")
            StatCard(title: "stats.totalValue", value: stats.totalValue.twd, systemImage: "shippingbox")
            StatCard(title: "stats.totalSaved", value: stats.totalSaved.twd, systemImage: "arrow.down.circle", tint: .green)
            StatCard(
                title: "stats.averageDiscount",
                value: stats.averageDiscount?.percentText ?? "—",
                systemImage: "percent",
                tint: .orange
            )
        }
    }
}

/// 統計頁的一個區塊：標題＋圓角背景
struct StatsSection<Content: View>: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
    }
}

#Preview {
    StatsView()
        .environment(AppEnvironment.mock())
        .modelContainer(PreviewData.container)
}

extension SpendingSummary: Identifiable {
    /// 給 `.sheet(item:)` 用；每次按下按鈕都是新的摘要
    var id: Int { hashValue }
}
