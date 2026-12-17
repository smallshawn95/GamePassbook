import SwiftUI

/// 每小時成本排行：最划算和最不划算各 5 款。只計算有填遊玩時數的遊戲。
struct CostPerHourList: View {
    let best: [LibraryStats.CostPerHour]
    let worst: [LibraryStats.CostPerHour]

    var body: some View {
        StatsSection(title: "stats.costPerHour", subtitle: "stats.costPerHour.subtitle") {
            if best.isEmpty {
                Label("stats.costPerHour.empty", systemImage: "clock.badge.questionmark")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                group(title: "stats.costPerHour.best", systemImage: "hand.thumbsup", tint: .green, entries: best)
                if !worst.isEmpty {
                    Divider()
                    group(title: "stats.costPerHour.worst", systemImage: "hand.thumbsdown", tint: .orange, entries: worst)
                }
            }
        }
    }

    private func group(
        title: LocalizedStringKey,
        systemImage: String,
        tint: Color,
        entries: [LibraryStats.CostPerHour]
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: systemImage)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.semibold))

            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(verbatim: "\(index + 1)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 16)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.name)
                            .lineLimit(1)
                        Text("stats.costPerHour.detail \(entry.purchasePrice.twd) \(entry.hours.hoursText)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    costText(entry.costPerHour)
                        .font(.body.weight(.semibold))
                        .monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func costText(_ cost: Double) -> Text {
        if cost > 0 && cost < 1 {
            Text("stats.costPerHour.lessThanOne")
        } else {
            Text("stats.costPerHour.value \(cost.twd)")
        }
    }
}

#Preview {
    let stats = StatsCalculator.compute(SampleData.games().map(\.record))
    ScrollView {
        CostPerHourList(best: stats.bestValue, worst: stats.worstValue)
            .padding()
    }
    .background(Color(.systemGroupedBackground))
}
