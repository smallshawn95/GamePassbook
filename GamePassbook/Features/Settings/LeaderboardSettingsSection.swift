import SwiftUI

/// 設定頁的排行榜區塊：暱稱、公開金額、好友群組。只有登入時顯示。
struct LeaderboardSettingsSection: View {
    let user: AppUser

    @Environment(SessionStore.self) private var session
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        Section {
            NavigationLink {
                NicknameView(currentName: user.displayName)
            } label: {
                LabeledContent("settings.nickname", value: user.displayName)
            }
            .accessibilityIdentifier("settings.nickname")

            Toggle("settings.showAmounts", isOn: Binding(
                get: { session.showAmounts },
                set: { session.setShowAmounts($0, context: modelContext) }
            ))
            .accessibilityIdentifier("settings.showAmounts")

            NavigationLink {
                GroupsView()
            } label: {
                Label("groups.title", systemImage: "person.3")
            }
        } header: {
            Text("settings.section.leaderboard")
        } footer: {
            Text("settings.showAmounts.footer")
        }
    }
}

/// 修改排行榜暱稱
struct NicknameView: View {
    let currentName: String

    @Environment(SessionStore.self) private var session
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var validation: Result<String, NicknameValidator.Problem> {
        NicknameValidator.validate(name)
    }

    private var canSave: Bool {
        guard case .success(let valid) = validation else { return false }
        return valid != currentName && !isSaving
    }

    var body: some View {
        Form {
            Section {
                TextField("settings.nickname", text: $name)
                    .textInputAutocapitalization(.never)
                    .submitLabel(.done)
                    .onSubmit { if canSave { save() } }
                    .accessibilityIdentifier("nickname.field")
            } footer: {
                if case .failure(let problem) = validation, !name.isEmpty {
                    Label(problem.localizedDescription, systemImage: "exclamationmark.circle")
                        .foregroundStyle(.red)
                } else {
                    Text("nickname.footer")
                }
            }
        }
        .navigationTitle("settings.nickname")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if isSaving {
                    ProgressView()
                } else {
                    Button("common.save") { save() }
                        .disabled(!canSave)
                }
            }
        }
        .onAppear { name = currentName }
        .alert("common.error", isPresented: $errorMessage.isPresent) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func save() {
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                try await session.updateDisplayName(name, context: modelContext)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
