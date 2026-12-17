import Foundation
import SwiftData

/// SwiftUI Preview 用的記憶體資料庫
@MainActor
enum PreviewData {
    static let container: ModelContainer = {
        do {
            let container = try ModelContainer(
                for: OwnedGame.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
            for game in SampleData.games() {
                container.mainContext.insert(game)
            }
            return container
        } catch {
            fatalError("Preview container: \(error)")
        }
    }()

    static var sampleGame: OwnedGame { SampleData.games()[0] }
}

extension SessionStore {
    /// Preview 用：使用 Mock 服務，資料存在獨立的 UserDefaults
    static func preview(guest: Bool = true) -> SessionStore {
        let defaults = UserDefaults(suiteName: "preview.session") ?? .standard
        defaults.set(guest, forKey: "session.guest")
        return SessionStore(
            auth: MockAuthService(defaults: defaults),
            sync: NoopLibrarySync(),
            leaderboard: MockLeaderboardService(),
            steamLinks: MockSteamLinkService(suiteName: "preview.session"),
            defaults: defaults
        )
    }
}

extension SteamStore {
    static func preview() -> SteamStore {
        SteamStore(playtime: MockSteamPlaytimeService(), links: MockSteamLinkService(suiteName: "preview.session"))
    }
}
