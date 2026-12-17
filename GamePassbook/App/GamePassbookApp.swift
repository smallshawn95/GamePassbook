import SwiftData
import SwiftUI

@main
struct GamePassbookApp: App {
    @State private var environment = AppEnvironment.bootstrap()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(environment)
        }
        .modelContainer(for: OwnedGame.self)
    }
}
