import SwiftUI

/// 設定 Steam ID：輸入三種格式之一，連結前先試查一次。
/// 資料沒公開時顯示設定步驟；已被其他帳號使用時提供申訴。
struct SteamIDView: View {
    let uid: String

    @Environment(SteamStore.self) private var steam
    @Environment(SessionStore.self) private var session
    @Environment(\.modelContext) private var modelContext

    private enum Failure: Equatable {
        case profilePrivate
        case alreadyLinked(steamID: String)
        case message(String)
    }

    @State private var input = ""
    @State private var isWorking = false
    @State private var failure: Failure?
    @State private var successMessage: String?
    @State private var isConfirmingUnlink = false
    @State private var appealSteamID: String?

    var body: some View {
        Form {
            if let link = steam.link {
                linkedSection(link)
            }

            Section {
                TextField("steamID.placeholder", text: $input)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .onSubmit(linkAccount)
                    .accessibilityIdentifier("steamID.field")

                Button {
                    linkAccount()
                } label: {
                    HStack {
                        Text(steam.link == nil ? "steamID.link" : "steamID.change")
                        if isWorking {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(input.trimmingCharacters(in: .whitespaces).isEmpty || isWorking)
                .accessibilityIdentifier("steamID.linkButton")
            } header: {
                Text(steam.link == nil ? "steamID.section.link" : "steamID.section.change")
            } footer: {
                Text("steamID.formats")
            }

            if let successMessage {
                Section {
                    Label(successMessage, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }

            if let failure {
                failureSection(failure)
            }
        }
        .navigationTitle("steamID.title")
        .navigationBarTitleDisplayMode(.inline)
        .task { await steam.refresh(uid: uid) }
        .confirmationDialog("steamID.unlink.title", isPresented: $isConfirmingUnlink, titleVisibility: .visible) {
            Button("steamID.unlink", role: .destructive) { unlink() }
            Button("common.cancel", role: .cancel) {}
        } message: {
            Text("steamID.unlink.message")
        }
        .navigationDestination(item: $appealSteamID) { steamID in
            SteamAppealView(steamID: steamID)
        }
    }

    // MARK: - 區塊

    private func linkedSection(_ link: SteamLink) -> some View {
        Section("steamID.section.linked") {
            LabeledContent("steamID.current") {
                Text(verbatim: link.steamID)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
            }
            LabeledContent("steamID.lastSync") {
                if let lastSync = link.lastSync {
                    Text(lastSync, format: .relative(presentation: .named))
                } else {
                    Text("steamID.lastSync.never")
                }
            }
            Button("steamID.unlink", role: .destructive) {
                isConfirmingUnlink = true
            }
            .accessibilityIdentifier("steamID.unlink")
        }
    }

    @ViewBuilder
    private func failureSection(_ failure: Failure) -> some View {
        switch failure {
        case .profilePrivate:
            Section {
                Label("steamID.private.title", systemImage: "eye.slash")
                    .font(.headline)
                    .foregroundStyle(.orange)
                Text("steamID.private.message")
                VStack(alignment: .leading, spacing: 8) {
                    Text("steamID.private.step1")
                    Text("steamID.private.step2")
                    Text("steamID.private.step3")
                    Text("steamID.private.step4")
                }
                .font(.subheadline)
                Link(destination: URL(string: "https://steamcommunity.com/my/edit/settings")!) {
                    Label("steamID.private.openSettings", systemImage: "arrow.up.right.square")
                }
            } footer: {
                Text("steamID.private.footer")
            }

        case .alreadyLinked(let steamID):
            Section {
                Label("steamID.taken.title", systemImage: "person.crop.circle.badge.exclamationmark")
                    .font(.headline)
                    .foregroundStyle(.red)
                Text("steamID.taken.message")
                Button("steamID.taken.appeal") {
                    appealSteamID = steamID
                }
                .accessibilityIdentifier("steamID.appeal")
            }

        case .message(let message):
            Section {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
            }
        }
    }

    // MARK: - 動作

    private func linkAccount() {
        // 鍵盤的「前往」也會呼叫這裡，所以和按鈕一樣檢查
        guard !isWorking, !input.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        isWorking = true
        failure = nil
        successMessage = nil
        Task {
            defer { isWorking = false }
            do {
                let updated = try await steam.link(input: input, uid: uid, context: modelContext, session: session)
                input = ""
                successMessage = String(localized: "steamID.linked.message \(updated)")
            } catch let error as SteamStore.AlreadyLinkedError {
                failure = .alreadyLinked(steamID: error.steamID)
            } catch ServiceError.steamProfilePrivate {
                failure = .profilePrivate
            } catch ServiceError.notFound {
                failure = .message(String(localized: "steamID.error.vanityNotFound"))
            } catch {
                failure = .message(error.localizedDescription)
            }
        }
    }

    private func unlink() {
        Task {
            do {
                try await steam.unlink(uid: uid)
                successMessage = nil
            } catch {
                failure = .message(error.localizedDescription)
            }
        }
    }
}

#Preview {
    NavigationStack {
        SteamIDView(uid: MockAuthService.mockUID)
    }
    .environment(AppEnvironment.mock())
    .environment(SessionStore.preview(guest: false))
    .environment(SteamStore.preview())
    .modelContainer(PreviewData.container)
}
