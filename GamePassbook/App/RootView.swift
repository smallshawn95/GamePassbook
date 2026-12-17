import SwiftData
import SwiftUI

/// 未登入時顯示登入畫面，訪客或已登入時顯示主畫面
struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(SteamStore.self) private var steam
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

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
        // 換帳號時重新讀取 Steam 連結，並視需要同步遊玩時數
        .task(id: session.user?.uid) {
            steam.reset()
            await autoSyncPlaytime()
        }
        // 回到前景：距離上次同步超過 6 小時才自動更新
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await autoSyncPlaytime() }
            }
        }
        #if DEBUG
        .task { SampleData.seedIfRequested(into: modelContext) }
        #endif
    }

    private func autoSyncPlaytime() async {
        guard let uid = session.user?.uid else { return }
        await steam.autoSyncIfNeeded(uid: uid, context: modelContext, session: session)
    }
}

#Preview {
    RootView()
        .environment(AppEnvironment.mock())
        .environment(SessionStore.preview())
        .environment(SteamStore.preview())
        .modelContainer(PreviewData.container)
}
