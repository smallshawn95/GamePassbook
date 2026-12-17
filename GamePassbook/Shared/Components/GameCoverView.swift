import SwiftUI

/// 遊戲封面。Steam header 圖片比例是 460 × 215。
struct GameCoverView: View {
    let url: URL?
    var cornerRadius: CGFloat = 6

    static let aspectRatio: CGFloat = 460.0 / 215.0

    var body: some View {
        placeholder
            .aspectRatio(Self.aspectRatio, contentMode: .fit)
            .clipShape(.rect(cornerRadius: cornerRadius))
            .accessibilityHidden(true)
    }

    private var placeholder: some View {
        Rectangle()
            .fill(.tint.opacity(0.15))
            .overlay {
                Image(systemName: "gamecontroller.fill")
                    .foregroundStyle(.tint)
            }
    }
}

#Preview {
    GameCoverView(url: nil)
        .frame(width: 200)
}
