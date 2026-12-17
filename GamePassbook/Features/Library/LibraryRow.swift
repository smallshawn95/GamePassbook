import SwiftUI

struct LibraryRow: View {
    let game: OwnedGame

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                // 無障礙大字級：橫排放不下，改成封面在上、文字往下排
                VStack(alignment: .leading, spacing: 8) {
                    GameCoverView(url: game.headerURL)
                        .frame(maxWidth: 220)
                    name
                    details
                    prices(alignment: .leading)
                }
            } else {
                HStack(spacing: 12) {
                    GameCoverView(url: game.headerURL)
                        .frame(width: 92)

                    VStack(alignment: .leading, spacing: 4) {
                        name
                        details
                    }

                    Spacer(minLength: 8)

                    prices(alignment: .trailing)
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private var name: some View {
        Text(game.name)
            .font(.headline)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
    }

    /// 購買日期和遊玩時數
    private var details: some View {
        // 放不下同一行時（名稱較長、英文日期、大字級）改成上下兩行，避免日期被截斷
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                Text(game.purchaseDate.numericDate)
                if let hours = game.playtimeHours {
                    Text(verbatim: "·")
                        .accessibilityHidden(true)
                    Text("common.hours \(hours.hoursText)")
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(game.purchaseDate.numericDate)
                if let hours = game.playtimeHours {
                    Text("common.hours \(hours.hoursText)")
                }
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    /// 購買金額；有折扣時下面加上劃掉的原價
    private func prices(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            Text(game.purchasePrice.twd)
                .font(.body.weight(.semibold))
                .monospacedDigit()
            if game.savedAmount > 0 {
                Text(game.originalPrice.twd)
                    .font(.caption)
                    .strikethrough()
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text("library.row.originalPrice \(game.originalPrice.twd)"))
            }
        }
    }
}

#Preview {
    List {
        LibraryRow(game: PreviewData.sampleGame)
    }
    .modelContainer(PreviewData.container)
}

#Preview("無障礙大字級") {
    List {
        LibraryRow(game: PreviewData.sampleGame)
    }
    .environment(\.dynamicTypeSize, .accessibility3)
    .modelContainer(PreviewData.container)
}
