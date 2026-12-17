import SwiftUI

struct RootView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        ContentUnavailableView {
            Label("app.name", systemImage: "gamecontroller")
        } description: {
            Text("app.tagline")
        } actions: {
            Text(environment.mode.title)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

extension AppEnvironment.Mode {
    var title: LocalizedStringResource {
        switch self {
        case .mock: "settings.mode.mock"
        case .live: "settings.mode.live"
        }
    }
}

#Preview {
    RootView()
        .environment(AppEnvironment.mock())
}
