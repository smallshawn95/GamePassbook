import Foundation
import SwiftData

/// 範例收藏庫，給 SwiftUI Preview 和 Debug 版的 `-seedSampleData YES` 啟動參數使用。
/// 遊戲名稱是專有名詞，不需要翻譯；類型使用 Steam 繁中商店的名稱。
enum SampleData {
    static func games(now: Date = .now, calendar: Calendar = .current) -> [OwnedGame] {
        #if DEBUG
        if let games = gamesFromFile(calendar: calendar) { return games }
        #endif
        func daysAgo(_ days: Int) -> Date { calendar.date(byAdding: .day, value: -days, to: now) ?? now }
        let cdn = "https://cdn.akamai.steamstatic.com/steam/apps"
        func game(_ appID: Int, _ name: String, _ original: Int, _ paid: Int, _ days: Int, _ hours: Double?, _ genres: [String]) -> OwnedGame {
            OwnedGame(
                appID: appID, name: name, headerImageURL: "\(cdn)/\(appID)/header.jpg",
                originalPrice: original, genres: genres, purchasePrice: paid,
                purchaseDate: daysAgo(days), playtimeHours: hours
            )
        }
        return [
            game(1145360, "Hades", 468, 187, 12, 62, ["動作", "獨立製作", "角色扮演"]),
            game(413150, "Stardew Valley", 318, 318, 400, 164, ["模擬", "獨立製作", "角色扮演"]),
            game(1245620, "ELDEN RING", 1490, 894, 150, 135, ["動作", "角色扮演"]),
            game(1091500, "Cyberpunk 2077", 1298, 519, 40, nil, ["角色扮演"]),
            game(367520, "Hollow Knight", 268, 134, 220, 43, ["動作", "獨立製作"]),
            game(504230, "Celeste", 268, 67, 300, 19, ["動作", "獨立製作"]),
            game(646570, "Slay the Spire", 368, 92, 95, 90, ["策略", "獨立製作"]),
            game(1086940, "Baldur's Gate 3", 1188, 950, 70, 105, ["角色扮演", "策略"]),
            game(620, "Portal 2", 268, 27, 520, 15, ["動作", "冒險"]),
            game(105600, "Terraria", 268, 134, 600, 121, ["動作", "冒險", "獨立製作"]),
            game(1794680, "Vampire Survivors", 158, 158, 25, 30, ["動作", "休閒", "獨立製作"]),
            game(2379780, "Balatro", 418, 418, 3, 8, ["策略", "休閒", "獨立製作"]),
        ]
    }

    #if DEBUG
    /// 錄影用：從環境變數 GP_SEED 指定的檔案讀入收藏庫，GP_EXCLUDE 的 appID 先不放入
    private static func gamesFromFile(calendar: Calendar) -> [OwnedGame]? {
        struct Seed: Decodable {
            struct Game: Decodable {
                let appID: Int, name: String, cover: String, original: Int, paid: Int
                let date: String, hours: Double?, genres: [String]
            }
            let games: [Game]
        }
        let environment = ProcessInfo.processInfo.environment
        guard let path = environment["GP_SEED"] else { return nil }
        guard let data = FileManager.default.contents(atPath: path),
              let seed = try? JSONDecoder().decode(Seed.self, from: data) else { fatalError("GP_SEED unreadable") }
        let excluded = Int(environment["GP_EXCLUDE"] ?? "")
        return seed.games.filter { $0.appID != excluded }.map { game in
            let parts = game.date.split(separator: "-").compactMap { Int($0) }
            let day = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) ?? .now
            return OwnedGame(
                appID: game.appID, name: game.name, headerImageURL: game.cover,
                originalPrice: game.original, genres: game.genres, purchasePrice: game.paid,
                purchaseDate: day, playtimeHours: game.hours
            )
        }
    }

    /// 啟動參數 `-seedSampleData YES` 且收藏庫是空的時候，放入範例資料。
    /// UI 測試（同時有 `-uiTestSession`）每次啟動都重設成範例資料，避免上一個測試新增的遊戲影響下一個測試。
    @MainActor
    static func seedIfRequested(into context: ModelContext) {
        let defaults = UserDefaults.standard
        // UI 測試要看空收藏庫時：清空後不放範例資料
        if defaults.bool(forKey: "uiTestEmptyLibrary") {
            try? context.delete(model: OwnedGame.self)
            try? context.save()
            return
        }
        guard defaults.bool(forKey: "seedSampleData") else { return }
        if defaults.string(forKey: "uiTestSession") != nil {
            try? context.delete(model: OwnedGame.self)
        } else {
            let count = (try? context.fetchCount(FetchDescriptor<OwnedGame>())) ?? 0
            guard count == 0 else { return }
        }
        for game in games() { context.insert(game) }
        try? context.save()
    }
    #endif
}
