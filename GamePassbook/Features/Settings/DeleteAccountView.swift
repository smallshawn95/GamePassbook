import SwiftUI

/// 設定頁的「刪除帳號」區塊，只有登入時顯示
struct DeleteAccountSection: View {
    @State private var isShowingDeletion = false

    var body: some View {
        Section {
            Button("settings.deleteAccount", role: .destructive) {
                isShowingDeletion = true
            }
            .accessibilityIdentifier("settings.deleteAccount")
            .sheet(isPresented: $isShowingDeletion) {
                DeleteAccountView()
            }
        } footer: {
            Text("settings.deleteAccount.footer")
        }
    }
}

/// 說明會刪除哪些資料，再要求重新登入一次確認是本人，然後刪除帳號。
struct DeleteAccountView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var isDeleting = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(.red)
                            .accessibilityHidden(true)
                        Text("deleteAccount.headline")
                            .font(.title3.bold())
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .listRowBackground(Color.clear)

                Section {
                    Label("deleteAccount.item.library", systemImage: "icloud")
                    Label("deleteAccount.item.leaderboard", systemImage: "trophy")
                    Label("deleteAccount.item.groups", systemImage: "person.3")
                    Label("deleteAccount.item.local", systemImage: "iphone")
                    Label("deleteAccount.item.account", systemImage: "person.crop.circle.badge.xmark")
                } header: {
                    Text("deleteAccount.willDelete")
                } footer: {
                    // 放在 footer 而不是清單列裡，按鈕的圓角才不會被區塊的圓角裁掉
                    VStack(spacing: 12) {
                        Text("deleteAccount.confirm.header")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        SignInButtons(providers: providers, reauthenticatingEmail: session.user?.email ?? "", onCredential: delete) { error in
                            errorMessage = error.localizedDescription
                        }
                        Text("deleteAccount.confirm.footer")
                    }
                    .padding(.top, 16)
                }
            }
            .navigationTitle("settings.deleteAccount")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
            }
            .disabled(isDeleting)
            .overlay {
                if isDeleting {
                    ProgressView("deleteAccount.inProgress")
                        .padding(24)
                        .background(.regularMaterial, in: .rect(cornerRadius: 16))
                }
            }
            .alert("deleteAccount.error.title", isPresented: $errorMessage.isPresent) {
                Button("common.ok", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .interactiveDismissDisabled(isDeleting)
    }

    /// 只顯示目前帳號的登入方式；示範帳號全部顯示
    private var providers: [AppUser.Provider] {
        switch session.user?.provider {
        case .apple: [.apple]
        case .google: [.google]
        case .email: [.email]
        case .mock, nil: [.apple, .google, .email]
        }
    }

    private func delete(_ credential: SignInCredential) {
        isDeleting = true
        Task {
            defer { isDeleting = false }
            do {
                try await session.deleteAccount(reauthenticatingWith: credential, context: modelContext)
                // 刪除後 RootView 會切回登入畫面，這個 sheet 跟著消失
            } catch is CancellationError {
                // 使用者取消重新登入
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

#Preview {
    DeleteAccountView()
        .environment(AppEnvironment.mock())
        .environment(SessionStore.preview(guest: false))
        .modelContainer(PreviewData.container)
}
