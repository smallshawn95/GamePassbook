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
