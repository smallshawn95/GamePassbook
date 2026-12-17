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
        #if DEBUG
        .task { SampleData.seedIfRequested(into: modelContext) }
        #endif
    }
}

#Preview {
    RootView()
        .environment(AppEnvironment.mock())
        .environment(SessionStore.preview())
        .modelContainer(PreviewData.container)
}
