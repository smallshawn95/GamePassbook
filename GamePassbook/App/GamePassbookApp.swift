import GoogleSignIn
import SwiftData
import SwiftUI

@main
struct GamePassbookApp: App {
    @State private var environment: AppEnvironment
    @State private var session: SessionStore

    init() {
        let environment = AppEnvironment.bootstrap()
        _environment = State(initialValue: environment)
        _session = State(initialValue: SessionStore(
            auth: environment.auth,
            sync: environment.librarySync,
            leaderboard: environment.leaderboard,
            steamLinks: environment.steamLinks
        ))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(environment)
                .environment(session)
                // Google 登入完成後從瀏覽器回到 App
                .onOpenURL { url in
                    GIDSignIn.sharedInstance.handle(url)
                }
        }
        .modelContainer(for: OwnedGame.self)
    }
}
