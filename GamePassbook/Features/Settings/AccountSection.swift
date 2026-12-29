import SwiftUI

/// 設定頁最上方的帳號區塊：已登入顯示帳號和同步狀態、登出；訪客顯示登入按鈕。
struct AccountSection: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionStore.self) private var session
    @Environment(\.modelContext) private var modelContext

    @State private var isConfirmingSignOut = false
    @State private var isShowingLogin = false
    @State private var errorMessage: String?

    var body: some View {
        // sheet、對話框掛在 Section 上不會顯示，所以掛在各自的按鈕上
        Section("settings.section.account") {
            if let user = session.user {
                signedIn(user)
            } else {
                guest
            }
        }
    }

    @ViewBuilder
    private func signedIn(_ user: AppUser) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "person.crop.circle.fill")
                .font(.system(size: 40))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(user.displayName)
                    .font(.headline)
                Text(user.provider.signedInDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let email = user.email {
                    Text(email)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)

        syncStatus

        Button("settings.signOut", role: .destructive) {
            isConfirmingSignOut = true
        }
        .accessibilityIdentifier("settings.signOut")
        .confirmationDialog("settings.signOut.title", isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
            Button("settings.signOut.keepData") { signOut(keepLocalData: true) }
            Button("settings.signOut.clearData", role: .destructive) { signOut(keepLocalData: false) }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("settings.signOut.message")
        }
        .alert("common.error", isPresented: $errorMessage.isPresent) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var syncStatus: some View {
        if session.isSyncing {
            HStack {
                ProgressView()
                Text("settings.sync.inProgress")
                    .padding(.leading, 8)
            }
        } else if session.lastSyncFailed {
            HStack {
                Label("settings.sync.failed", systemImage: "exclamationmark.icloud")
                    .foregroundStyle(.orange)
                Spacer()
                Button("common.retry") {
                    Task { await session.syncLibrary(context: modelContext) }
                }
            }
        } else if environment.mode == .mock {
            Label("settings.sync.mock", systemImage: "icloud.slash")
                .foregroundStyle(.secondary)
        } else {
            Label("settings.sync.done", systemImage: "checkmark.icloud")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var guest: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label("settings.guest", systemImage: "person.crop.circle.badge.questionmark")
                .font(.headline)
            Text("settings.guest.message")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)

        Button("settings.guest.signIn") {
            isShowingLogin = true
        }
        .accessibilityIdentifier("settings.signIn")
        .sheet(isPresented: $isShowingLogin) {
            LoginView(allowsGuest: false)
        }
    }

    private func signOut(keepLocalData: Bool) {
        do {
            try session.signOut(keepLocalData: keepLocalData, context: modelContext)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

extension AppUser.Provider {
    var signedInDescription: LocalizedStringKey {
        switch self {
        case .apple: "settings.account.apple"
        case .google: "settings.account.google"
        case .email: "settings.account.email"
        case .mock: "settings.account.mock"
        }
    }
}
