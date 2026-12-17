import Kingfisher
import SwiftUI

/// 遊戲封面，用 Kingfisher 下載和快取。Steam header 圖片比例是 460 × 215。
struct GameCoverView: View {
    let url: URL?
    var cornerRadius: CGFloat = 6

    static let aspectRatio: CGFloat = 460.0 / 215.0

    var body: some View {
        Color.clear
            .aspectRatio(Self.aspectRatio, contentMode: .fit)
            .overlay {
                if let url {
                    KFImage(url)
                        .placeholder { placeholder }
                        .onFailureView { placeholder }
                        .cacheOriginalImage()
                        .fade(duration: 0.2)
                        .resizable()
                        .scaledToFill()
                } else {
                    placeholder
                }
            }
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
    VStack {
        GameCoverView(url: URL(string: "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/1145360/header.jpg"))
        GameCoverView(url: nil)
    }
    .frame(width: 240)
}
