import SwiftData
import SwiftUI

/// 未登入時顯示登入畫面，訪客或已登入時顯示主畫面
struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        Group {
            if session.state == .signedOut {
                LoginView()
                    .transition(.opacity)
            } else {
                MainTabView()
                    .transition(.opacity)
            }
        }
        .animation(.default, value: session.state)
        // 已登入時，每次開啟 App 都和雲端合併一次（拿到其他裝置的修改）
        .task {
            await session.syncLibrary(context: modelContext)
        }
        #if DEBUG
        .task { SampleData.seedIfRequested(into: modelContext) }
        #endif
    }
}

#Preview {
    RootView()
        .environment(AppEnvironment.mock())
        .environment(SessionStore.preview())
        .environment(SteamStore.preview())
        .modelContainer(PreviewData.container)
}
