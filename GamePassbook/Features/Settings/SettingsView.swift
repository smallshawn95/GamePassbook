import SwiftUI

struct SettingsView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionStore.self) private var session

    var body: some View {
        NavigationStack {
            List {
                AccountSection()

                if let user = session.user {
                    LeaderboardSettingsSection(user: user)
                }

                SteamSettingsSection()

                LanguageSection()

                Section("settings.section.about") {
                    LabeledContent("settings.version", value: Bundle.main.versionDescription)
                    // 網址來自 Secrets.xcconfig 的 PRIVACY_POLICY_URL（見 docs/SETUP.md）
                    if let url = environment.configuration.privacyPolicyURL {
                        Link(destination: url) {
                            Label("settings.privacyPolicy", systemImage: "hand.raised")
                        }
                    }
                }

                if session.user != nil {
                    DeleteAccountSection()
                }

                // 放在最下方，方便確認目前用的是 Mock 還是正式服務
                Section {
                    LabeledContent("settings.mode") {
                        Text(environment.mode.title)
                    }
                    LabeledContent("settings.ai") {
                        Text(environment.ai.source.title)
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

/// 各個畫面用來說明 AI 由誰提供、資料會送到哪裡
extension AISource {
    var title: LocalizedStringResource {
        switch self {
        case .onDevice: "settings.ai.onDevice"
        case .gemini: "settings.ai.gemini"
        case .mock: "settings.ai.mock"
        }
    }

    var quickAddFooter: LocalizedStringResource {
        switch self {
        case .onDevice: "aiAdd.footer.onDevice"
        case .gemini: "aiAdd.footer"
        case .mock: "aiAdd.footer.mock"
        }
    }

    var insightFooter: LocalizedStringResource {
        switch self {
        case .onDevice: "aiInsight.footer.onDevice"
        case .gemini: "aiInsight.footer"
        case .mock: "aiInsight.footer.mock"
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
        .environment(SteamStore.preview())
}
