import SwiftUI

/// 設定頁的 Steam 區塊。訪客不能連結（Worker 需要登入憑證）。
struct SteamSettingsSection: View {
    @Environment(SessionStore.self) private var session
    @Environment(SteamStore.self) private var steam

    var body: some View {
        Section {
            if let user = session.user {
                NavigationLink {
                    SteamIDView(uid: user.uid)
                } label: {
                    LabeledContent("steamID.title") {
                        if let link = steam.link {
                            Text(verbatim: "…" + link.steamID.suffix(6))
                                .monospacedDigit()
                        } else {
                            Text("steamID.notLinked")
                        }
                    }
                }
                .accessibilityIdentifier("settings.steam")

                if steam.link != nil {
                    NavigationLink {
                        SteamImportView()
                    } label: {
                        Label("steamImport.title", systemImage: "square.and.arrow.down")
                    }
                    .accessibilityIdentifier("settings.steamImport")
                }
            } else {
                Label("steamID.guest", systemImage: "lock")
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("settings.section.steam")
        } footer: {
            if let lastSync = steam.link?.lastSync {
                Text("steamID.footer.lastSync \(lastSync.formatted(.relative(presentation: .named)))")
            } else {
                Text("steamID.footer")
            }
        }
        .task(id: session.user?.uid) {
            if let uid = session.user?.uid {
                await steam.refresh(uid: uid)
            } else {
                steam.reset()
            }
        }
    }
}
