import SwiftUI

/// 摘要數字卡片：標題在上、數值在下
struct StatCard: View {
    let title: LocalizedStringKey
    let value: String
    var systemImage: String?
    var tint: Color = .accentColor

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .foregroundStyle(tint)
                        .accessibilityHidden(true)
                }
                Text(title)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text(value)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    HStack {
        StatCard(title: "library.summary.count", value: "12", systemImage: "square.stack")
        StatCard(title: "library.summary.spent", value: 4321.twd, systemImage: "dollarsign.circle")
    }
    .padding()
}
