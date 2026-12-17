import SwiftData
import SwiftUI

@main
struct GamePassbookApp: App {
    @State private var environment: AppEnvironment
    @State private var session: SessionStore

    init() {
        let environment = AppEnvironment.bootstrap()
        _environment = State(initialValue: environment)
        _session = State(initialValue: SessionStore(auth: environment.auth, sync: environment.librarySync))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(environment)
                .environment(session)
        }
        .modelContainer(for: OwnedGame.self)
    }
}
