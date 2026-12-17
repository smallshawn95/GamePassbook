import SwiftUI

/// Steam ID 被其他帳號占用時的申訴。寫入 `reports`（type = steamIDClaim），
/// 在 Firebase 主控台確認後，手動刪除冒用者的 `steamLinks` 和對方的 `steamID`。
struct SteamAppealView: View {
    let steamID: String

    static let minimumLength = 10
    static let maximumLength = 500

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var message = ""
    @State private var isSubmitting = false
    @State private var isSubmitted = false
    @State private var errorMessage: String?

    private var trimmedMessage: String {
        message.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        Form {
            Section("appeal.steamID") {
                Text(verbatim: steamID)
                    .font(.body.monospaced())
            }

            Section {
                TextField("appeal.message.placeholder", text: $message, axis: .vertical)
                    .lineLimit(4...10)
                    .onChange(of: message) { _, newValue in
                        if newValue.count > Self.maximumLength {
                            message = String(newValue.prefix(Self.maximumLength))
                        }
                    }
                    .accessibilityIdentifier("appeal.message")
            } header: {
                Text("appeal.message")
            } footer: {
                Text("appeal.message.footer")
            }

            Section {
                Button {
                    submit()
                } label: {
                    HStack {
                        Text("appeal.submit")
                        if isSubmitting {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(trimmedMessage.count < Self.minimumLength || isSubmitting)
                .accessibilityIdentifier("appeal.submit")
            } footer: {
                Text("appeal.contact")
            }
        }
        .navigationTitle("appeal.title")
        .navigationBarTitleDisplayMode(.inline)
        .alert("appeal.submitted.title", isPresented: $isSubmitted) {
            Button("common.ok") { dismiss() }
                .accessibilityIdentifier("appeal.submitted.ok")
        } message: {
            Text("appeal.submitted.message")
        }
        .alert("common.error", isPresented: $errorMessage.isPresent) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func submit() {
        guard let uid = session.user?.uid else { return }
        let report = Report(kind: .steamIDClaim, message: trimmedMessage, targetUid: nil, steamID: steamID)
        isSubmitting = true
        Task {
            defer { isSubmitting = false }
            do {
                try await environment.reports.submit(report, reporterUid: uid)
                isSubmitted = true
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
