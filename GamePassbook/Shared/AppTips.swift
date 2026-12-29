import Foundation
import SwiftUI
import TipKit

// 規格第 6 節的五個 Tip。顯示條件用 TipKit 的 @Parameter 和 #Rule 描述，
// 由各畫面在狀態改變時更新參數，TipKit 自己決定什麼時候出現、出現過就不再顯示。

/// 收藏庫是空的時候，指向空狀態的「新增遊戲」按鈕
struct AddGameTip: Tip {
    @Parameter static var libraryIsEmpty: Bool = false

    var title: Text { Text("tip.addGame.title") }
    var message: Text? { Text("tip.addGame.message") }
    var image: Image? { Image(systemName: "plus.circle") }

    var rules: [Rule] {
        #Rule(Self.$libraryIsEmpty) { $0 == true }
    }
}

/// 第一次打開新增畫面，介紹「用一句話新增」
struct AIAddTip: Tip {
    var title: Text { Text("tip.aiAdd.title") }
    var message: Text? { Text("tip.aiAdd.message") }
    var image: Image? { Image(systemName: "sparkles") }
}

/// 共用資料搜尋不到時，介紹「在 Steam 搜尋更多」
struct SteamSearchTip: Tip {
    @Parameter static var catalogHadNoResults: Bool = false

    var title: Text { Text("tip.steamSearch.title") }
    var message: Text? { Text("tip.steamSearch.message") }
    var image: Image? { Image(systemName: "magnifyingglass.circle") }

    var rules: [Rule] {
        #Rule(Self.$catalogHadNoResults) { $0 == true }
    }
}

/// 第一次進入排行榜，說明可以隱藏金額
struct LeaderboardPrivacyTip: Tip {
    var title: Text { Text("tip.leaderboardPrivacy.title") }
    var message: Text? { Text("tip.leaderboardPrivacy.message") }
    var image: Image? { Image(systemName: "eye.slash") }
}

/// 已登入、還沒連結 Steam，而且有填時數的遊戲少於 3 款時，提示可以設定 Steam ID 自動同步
struct SteamIDTip: Tip {
    @Parameter static var canLinkSteam: Bool = false
    @Parameter static var gamesWithPlaytime: Int = 0

    static let playtimeThreshold = 3

    var title: Text { Text("tip.steamID.title") }
    var message: Text? { Text("tip.steamID.message") }
    var image: Image? { Image(systemName: "clock.arrow.circlepath") }

    var rules: [Rule] {
        #Rule(Self.$canLinkSteam) { $0 == true }
        #Rule(Self.$gamesWithPlaytime) { $0 < 3 }
    }
}

enum AppTips {
    /// App 啟動時呼叫一次
    static func configure() {
        #if DEBUG
        let defaults = UserDefaults.standard
        switch defaults.string(forKey: "uiTestTips") {
        case "show":
            // UI 測試截圖用：清掉紀錄並忽略條件，所有 Tip 都顯示
            try? Tips.resetDatastore()
            Tips.showAllTipsForTesting()
        case "addGame":
            // 只看「＋」上的泡泡（同一時間只會顯示一個 Tip）
            try? Tips.resetDatastore()
            Tips.showTipsForTesting([AddGameTip.self])
        case "hide":
            Tips.hideAllTipsForTesting()
        default:
            break
        }
        if defaults.string(forKey: "uiTestTips") == nil, defaults.string(forKey: "uiTestSession") != nil {
            // 其他 UI 測試不顯示 Tip，避免泡泡擋住要點的按鈕
            Tips.hideAllTipsForTesting()
        }
        #endif
        try? Tips.configure([.displayFrequency(.immediate)])
    }
}

/// 清單裡的 inline Tip：Tip 不顯示時整列都不放，避免 List 留下空白列。
/// 用法：`.tipAvailability(tip, isAvailable: $isShowingTip)`，再用 `if isShowingTip { Section { TipView(tip) } }`
struct TipAvailabilityModifier<T: Tip>: ViewModifier {
    let tip: T
    @Binding var isAvailable: Bool

    func body(content: Content) -> some View {
        content.task {
            for await status in tip.statusUpdates {
                if case .available = status {
                    isAvailable = true
                } else {
                    isAvailable = false
                }
            }
        }
    }
}

extension View {
    func tipAvailability<T: Tip>(_ tip: T, isAvailable: Binding<Bool>) -> some View {
        modifier(TipAvailabilityModifier(tip: tip, isAvailable: isAvailable))
    }
}

/// 放在 List 裡的 inline Tip：TipView 自己有圓角背景，所以拿掉清單列的背景和內距，避免卡片包卡片
struct TipSection<T: Tip>: View {
    let tip: T

    var body: some View {
        Section {
            TipView(tip)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
        }
    }
}
