import Foundation

/// 透過 Cloudflare Worker 查詢 Steam 遊玩時數。
protocol SteamPlaytimeServicing: Sendable {
    /// 把 steamcommunity.com/id/自訂名稱 的自訂名稱轉成 17 碼 SteamID64
    func resolveVanity(_ vanity: String) async throws -> String
    /// 使用者在 Steam 上擁有的所有遊戲和總遊玩時數
    func ownedGames(steamID: String) async throws -> [SteamOwnedGame]
}
