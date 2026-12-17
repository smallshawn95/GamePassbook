import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        NavigationStack {
            List {
                AccountSection()

                Section("settings.section.about") {
                    LabeledContent("settings.version", value: Bundle.main.versionDescription)
                }

                // 放在最下方，方便確認目前用的是 Mock 還是正式服務
                Section {
                    LabeledContent("settings.mode") {
                        Text(environment.mode.title)
                    }
                } footer: {
                    Text(environment.mode == .mock ? "settings.mode.mock.footer" : "settings.mode.live.footer")
                }
            }
            .navigationTitle("tab.settings")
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

private extension Bundle {
    var versionDescription: String {
        let version = object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(version) (\(build))"
    }
}

#Preview {
    SettingsView()
        .environment(AppEnvironment.mock())
        .environment(SessionStore.preview())
}
