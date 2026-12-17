import SwiftUI

struct MainTabView: View {
    var body: some View {
        TabView {
            Tab("tab.library", systemImage: "books.vertical") {
                ComingSoonView(title: "tab.library")
            }
            Tab("tab.stats", systemImage: "chart.bar.xaxis") {
                ComingSoonView(title: "tab.stats")
            }
            Tab("tab.leaderboard", systemImage: "trophy") {
                ComingSoonView(title: "tab.leaderboard")
            }
            Tab("tab.settings", systemImage: "gearshape") {
                SettingsView()
            }
        }
    }
}

/// 還沒完成的分頁
private struct ComingSoonView: View {
    let title: LocalizedStringKey

    var body: some View {
        NavigationStack {
            ContentUnavailableView("common.comingSoon", systemImage: "hammer")
                .navigationTitle(title)
        }
    }
}

#Preview {
    MainTabView()
        .environment(AppEnvironment.mock())
        .modelContainer(PreviewData.container)
}
