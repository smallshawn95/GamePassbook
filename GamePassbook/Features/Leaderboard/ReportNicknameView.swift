import SwiftUI

/// 在排行榜長按其他玩家 →「檢舉暱稱」。
/// App Store 審查指南 1.2：有使用者產生內容（暱稱）的 App 要提供檢舉機制。
struct ReportNicknameView: View {
    let entry: LeaderboardEntry

    enum Reason: String, CaseIterable, Identifiable {
        case offensive, impersonation, spam, other
        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .offensive: "report.reason.offensive"
            case .impersonation: "report.reason.impersonation"
            case .spam: "report.reason.spam"
            case .other: "report.reason.other"
            }
        }
    }

    static let detailsLimit = 300

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var reason: Reason = .offensive
    @State private var details = ""
    @State private var isSubmitting = false
    @State private var isSubmitted = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("report.nickname.target") {
                    Text(entry.displayName)
                        .font(.headline)
                }

                Section("report.reason") {
                    Picker("report.reason", selection: $reason) {
                        ForEach(Reason.allCases) { reason in
                            Text(reason.title).tag(reason)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }

                Section {
                    TextField("report.details.placeholder", text: $details, axis: .vertical)
                        .lineLimit(3...6)
                        .onChange(of: details) { _, newValue in
                            if newValue.count > Self.detailsLimit {
                                details = String(newValue.prefix(Self.detailsLimit))
                            }
                        }
                } header: {
                    Text("report.details")
                } footer: {
                    Text("report.nickname.footer")
                }
            }
            .navigationTitle("report.nickname.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSubmitting {
                        ProgressView()
                    } else {
                        Button("report.submit") { submit() }
                            .accessibilityIdentifier("report.submit")
                    }
                }
            }
            .disabled(isSubmitting)
            .alert("report.submitted.title", isPresented: $isSubmitted) {
                Button("common.ok") { dismiss() }
                    .accessibilityIdentifier("report.submitted.ok")
            } message: {
                Text("report.submitted.message")
            }
            .alert("common.error", isPresented: $errorMessage.isPresent) {
                Button("common.ok", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func submit() {
        guard let uid = session.user?.uid else { return }
        // 主控台裡看得懂的固定格式：原因、被檢舉的暱稱、補充說明
        let note = details.trimmingCharacters(in: .whitespacesAndNewlines)
        let message = "[\(reason.rawValue)] \(entry.displayName)" + (note.isEmpty ? "" : "\n\(note)")
        let report = Report(kind: .nickname, message: message, targetUid: entry.uid, steamID: nil)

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

#Preview {
    ReportNicknameView(entry: LeaderboardEntry(uid: "mock-01", displayName: "PixelHunter", showAmounts: true, stats: .zero))
        .environment(AppEnvironment.mock())
        .environment(SessionStore.preview(guest: false))
}
