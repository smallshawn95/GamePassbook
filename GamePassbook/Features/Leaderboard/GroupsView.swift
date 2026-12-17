import SwiftUI

/// 好友群組管理：列出已加入的群組、建立群組、用邀請碼加入、退出。
/// 從排行榜以 sheet 開啟，也可以從設定頁推入。
struct GroupsView: View {
    /// 群組有變動時通知排行榜重新載入
    var onChange: () -> Void = {}

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionStore.self) private var session

    @State private var groups: [LeaderboardGroup] = []
    @State private var isLoading = true
    @State private var loadError: String?
    @State private var isWorking = false
    @State private var errorMessage: String?

    @State private var isCreating = false
    @State private var newGroupName = ""
    @State private var isJoining = false
    @State private var inviteCodeInput = ""
    @State private var groupToLeave: LeaderboardGroup?
    @State private var createdGroup: LeaderboardGroup?

    var body: some View {
        List {
            Section {
                Button {
                    newGroupName = ""
                    isCreating = true
                } label: {
                    Label("groups.create", systemImage: "plus.circle")
                }
                .accessibilityIdentifier("groups.create")

                Button {
                    inviteCodeInput = ""
                    isJoining = true
                } label: {
                    Label("groups.join", systemImage: "ticket")
                }
                .accessibilityIdentifier("groups.join")
            } footer: {
                Text("groups.footer")
            }

            groupsSection
        }
        .navigationTitle("groups.title")
        .task { await load() }
        .refreshable { await load() }
        .disabled(isWorking)
        .overlay {
            if isWorking {
                ProgressView()
                    .padding(24)
                    .background(.regularMaterial, in: .rect(cornerRadius: 16))
            }
        }
        .alert("groups.create", isPresented: $isCreating) {
            TextField("groups.create.placeholder", text: $newGroupName)
            Button("groups.create.confirm") { create() }
                .accessibilityIdentifier("groups.create.confirm")
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("groups.create.message")
        }
        .alert("groups.join", isPresented: $isJoining) {
            TextField("groups.join.placeholder", text: $inviteCodeInput)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            Button("groups.join.confirm") { join() }
                .accessibilityIdentifier("groups.join.confirm")
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("groups.join.message")
        }
        .confirmationDialog(
            "groups.leave.title",
            isPresented: $groupToLeave.isPresent,
            titleVisibility: .visible,
            presenting: groupToLeave
        ) { group in
            Button("groups.leave.confirm", role: .destructive) { leave(group) }
            Button("common.cancel", role: .cancel) {}
        } message: { group in
            Text("groups.leave.message \(group.name)")
        }
        .alert("groups.created.title", isPresented: $createdGroup.isPresent, presenting: createdGroup) { group in
            ShareLink(item: shareMessage(for: group)) {
                Text("groups.share")
            }
            Button("common.ok", role: .cancel) {}
                .accessibilityIdentifier("groups.created.ok")
        } message: { group in
            Text("groups.created.message \(group.inviteCode)")
        }
        .alert("common.error", isPresented: $errorMessage.isPresent) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var groupsSection: some View {
        if isLoading && groups.isEmpty {
            Section {
                ProgressView()
                    .frame(maxWidth: .infinity)
            }
        } else if let loadError, groups.isEmpty {
            Section {
                ContentUnavailableView {
                    Label("groups.error.title", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(loadError)
                } actions: {
                    Button("common.retry") { Task { await load() } }
                }
            }
        } else if groups.isEmpty {
            Section {
                ContentUnavailableView(
                    "groups.empty.title",
                    systemImage: "person.3",
                    description: Text("groups.empty.message")
                )
            }
        } else {
            Section("groups.mine") {
                ForEach(groups) { group in
                    GroupRow(group: group, shareMessage: shareMessage(for: group), isOwner: group.ownerUid == session.user?.uid)
                        .swipeActions {
                            Button("groups.leave", role: .destructive) {
                                groupToLeave = group
                            }
                        }
                        .contextMenu {
                            Button {
                                UIPasteboard.general.string = group.inviteCode
                            } label: {
                                Label("groups.copyCode", systemImage: "doc.on.doc")
                            }
                            Button(role: .destructive) {
                                groupToLeave = group
                            } label: {
                                Label("groups.leave", systemImage: "rectangle.portrait.and.arrow.right")
                            }
                        }
                }
            }
        }
    }

    private func shareMessage(for group: LeaderboardGroup) -> String {
        String(localized: "groups.share.message \(group.name) \(group.inviteCode)")
    }

    // MARK: - 動作

    private func load() async {
        guard let uid = session.user?.uid else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            groups = try await environment.leaderboard.groups(uid: uid)
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func create() {
        guard let name = InviteCode.normalizeGroupName(newGroupName) else {
            errorMessage = String(localized: "groups.error.name")
            return
        }
        perform {
            let group = try await environment.leaderboard.createGroup(name: name, uid: $0)
            createdGroup = group
        }
    }

    private func join() {
        guard let code = InviteCode.normalize(inviteCodeInput) else {
            errorMessage = String(localized: "groups.error.code")
            return
        }
        if groups.contains(where: { $0.inviteCode == code }) {
            errorMessage = String(localized: "groups.error.alreadyJoined")
            return
        }
        perform {
            _ = try await environment.leaderboard.joinGroup(inviteCode: code, uid: $0)
        }
    }

    private func leave(_ group: LeaderboardGroup) {
        perform {
            try await environment.leaderboard.leaveGroup(inviteCode: group.inviteCode, uid: $0)
        }
    }

    /// 執行群組操作，完成後重新載入並通知排行榜
    private func perform(_ operation: @escaping (String) async throws -> Void) {
        guard let uid = session.user?.uid else { return }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await operation(uid)
                await load()
                onChange()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

private struct GroupRow: View {
    let group: LeaderboardGroup
    let shareMessage: String
    let isOwner: Bool

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(group.name)
                        .font(.headline)
                    if isOwner {
                        Image(systemName: "crown.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .accessibilityLabel("groups.owner")
                    }
                }
                Text("groups.members \(group.memberUids.count)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(verbatim: group.inviteCode)
                    .font(.subheadline.monospaced().weight(.semibold))
                    .foregroundStyle(.tint)
                    .accessibilityLabel(Text("groups.code.accessibility \(group.inviteCode)"))
            }
            Spacer()
            ShareLink(item: shareMessage) {
                Image(systemName: "square.and.arrow.up")
                    .font(.title3)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("groups.share")
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    NavigationStack {
        GroupsView()
    }
    .environment(AppEnvironment.mock())
    .environment(SessionStore.preview(guest: false))
    .modelContainer(PreviewData.container)
}
