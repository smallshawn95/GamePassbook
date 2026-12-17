import Foundation
import SwiftData

/// SwiftUI Preview 用的記憶體資料庫和範例資料
@MainActor
enum PreviewData {
    static let container: ModelContainer = {
        do {
            let container = try ModelContainer(
                for: OwnedGame.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
            for game in sampleGames() {
                container.mainContext.insert(game)
            }
            return container
        } catch {
            fatalError("Preview container: \(error)")
        }
    }()

    static func sampleGames() -> [OwnedGame] {
        let calendar = Calendar.current
        func daysAgo(_ days: Int) -> Date { calendar.date(byAdding: .day, value: -days, to: .now) ?? .now }
        return [
            OwnedGame(appID: 1145360, name: "Hades", originalPrice: 468, genres: ["Action", "Indie", "RPG"],
                      purchasePrice: 187, purchaseDate: daysAgo(12), playtimeHours: 62),
            OwnedGame(appID: 413150, name: "Stardew Valley", originalPrice: 318, genres: ["Simulation", "Indie", "RPG"],
                      purchasePrice: 318, purchaseDate: daysAgo(80), playtimeHours: 164),
            OwnedGame(appID: 1245620, name: "ELDEN RING", originalPrice: 1490, genres: ["Action", "RPG"],
                      purchasePrice: 894, purchaseDate: daysAgo(150), playtimeHours: 135),
            OwnedGame(appID: 1091500, name: "Cyberpunk 2077", originalPrice: 1298, genres: ["RPG"],
                      purchasePrice: 519, purchaseDate: daysAgo(40)),
        ]
    }
}

extension PreviewData {
    static var sampleGame: OwnedGame { sampleGames()[0] }
}
