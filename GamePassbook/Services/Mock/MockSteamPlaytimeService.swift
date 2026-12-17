import Foundation

/// 示範模式的 Steam 遊玩時數：輸入任何 Steam ID 都回傳同一組遊戲和時數。
/// 兩個特殊值用來示範錯誤畫面：`privateSteamID` 回報資料未公開，自訂名稱 `nobody` 回報找不到。
struct MockSteamPlaytimeService: SteamPlaytimeServicing {
    static let mockSteamID = "76561198000000000"
    static let privateSteamID = "76561198000000002"

    static let games: [SteamOwnedGame] = [
        SteamOwnedGame(appID: 1145360, name: "Hades", playtimeMinutes: 3_720, iconURL: nil),
        SteamOwnedGame(appID: 413150, name: "Stardew Valley", playtimeMinutes: 9_840, iconURL: nil),
        SteamOwnedGame(appID: 367520, name: "Hollow Knight", playtimeMinutes: 2_580, iconURL: nil),
        SteamOwnedGame(appID: 504230, name: "Celeste", playtimeMinutes: 1_140, iconURL: nil),
        SteamOwnedGame(appID: 105600, name: "Terraria", playtimeMinutes: 7_260, iconURL: nil),
        SteamOwnedGame(appID: 620, name: "Portal 2", playtimeMinutes: 900, iconURL: nil),
        SteamOwnedGame(appID: 646570, name: "Slay the Spire", playtimeMinutes: 5_400, iconURL: nil),
        SteamOwnedGame(appID: 1245620, name: "ELDEN RING", playtimeMinutes: 8_100, iconURL: nil),
        SteamOwnedGame(appID: 1086940, name: "Baldur's Gate 3", playtimeMinutes: 6_300, iconURL: nil),
        SteamOwnedGame(appID: 1091500, name: "Cyberpunk 2077", playtimeMinutes: 0, iconURL: nil),
    ]

    func resolveVanity(_ vanity: String) async throws -> String {
        try await Task.sleep(for: .milliseconds(300))
        if vanity.lowercased() == "nobody" { throw ServiceError.notFound }
        return Self.mockSteamID
    }

    func ownedGames(steamID: String) async throws -> [SteamOwnedGame] {
        try await Task.sleep(for: .milliseconds(600))
        if steamID == Self.privateSteamID { throw ServiceError.steamProfilePrivate }
        return Self.games
    }
}
