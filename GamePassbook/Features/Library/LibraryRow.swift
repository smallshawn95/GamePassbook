import SwiftUI

struct LibraryRow: View {
    let game: OwnedGame

    var body: some View {
        HStack(spacing: 12) {
            GameCoverView(url: game.headerURL)
                .frame(width: 92)

            VStack(alignment: .leading, spacing: 4) {
                Text(game.name)
                    .font(.headline)
                    .lineLimit(2)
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

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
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
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    List {
        LibraryRow(game: PreviewData.sampleGame)
    }
    .modelContainer(PreviewData.container)
}
