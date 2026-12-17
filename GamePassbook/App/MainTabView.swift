import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            Tab("tab.library", systemImage: "books.vertical") {
                LibraryView()
            }
            Tab("tab.stats", systemImage: "chart.bar.xaxis") {
                StatsView()
            }
            Tab("tab.leaderboard", systemImage: "trophy") {
                LeaderboardView()
            }
            Tab("tab.settings", systemImage: "gearshape") {
                SettingsView()
            }
        }
    }
}

#Preview {
    MainTabView()
        .environment(AppEnvironment.mock())
        .environment(SessionStore.preview())
        .environment(SteamStore.preview())
        .modelContainer(PreviewData.container)
}
