import Foundation

/// Steam 上擁有的一款遊戲，來自 Worker 的 `/playtime`（GetOwnedGames）。
struct SteamOwnedGame: Codable, Hashable, Sendable, Identifiable {
    var appID: Int
    var name: String
    /// 總遊玩時間（分鐘）
    var playtimeMinutes: Int
    var iconURL: URL?

    var id: Int { appID }
    var playtimeHours: Double { Double(playtimeMinutes) / 60 }
}
