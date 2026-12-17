import SwiftUI

/// 第一次開啟或登出後的登入畫面。訪客從設定頁登入時以 sheet 顯示（allowsGuest = false）。
struct LoginView: View {
    var allowsGuest = true

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionStore.self) private var session
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 32) {
                    Spacer(minLength: 24)
                    header
                    features
                    Spacer(minLength: 16)
                    actions
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                .frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .disabled(isWorking)
        .overlay {
            if isWorking {
                ProgressView("login.signingIn")
                    .padding(24)
                    .background(.regularMaterial, in: .rect(cornerRadius: 16))
            }
        }
        .overlay(alignment: .topTrailing) {
            if !allowsGuest {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("common.close")
                .padding()
            }
        }
        .alert("login.error.title", isPresented: $errorMessage.isPresent) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 44))
                .foregroundStyle(.white)
                .frame(width: 88, height: 88)
                .background(Color.accentColor.gradient, in: .rect(cornerRadius: 22))
                .accessibilityHidden(true)
            Text("app.name")
                .font(.largeTitle.bold())
            Text("login.tagline")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var features: some View {
        VStack(alignment: .leading, spacing: 20) {
            FeatureRow(systemImage: "list.bullet.rectangle", title: "login.feature.track", message: "login.feature.track.message")
            FeatureRow(systemImage: "chart.pie", title: "login.feature.stats", message: "login.feature.stats.message")
            FeatureRow(systemImage: "trophy", title: "login.feature.leaderboard", message: "login.feature.leaderboard.message")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var actions: some View {
        VStack(spacing: 12) {
            SignInButtons(onCredential: signIn) { error in
                errorMessage = error.localizedDescription
            }

            if allowsGuest {
                Button("login.guest") {
                    session.continueAsGuest()
                }
                .font(.body.weight(.semibold))
                .frame(minHeight: 44)
                .accessibilityIdentifier("login.guest")
            }

            Text(allowsGuest ? "login.footer.guest" : "login.footer.backup")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if environment.mode == .mock {
                Label("login.mockHint", systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func signIn(_ credential: SignInCredential) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await session.signIn(with: credential, context: modelContext)
                if !allowsGuest { dismiss() }
            } catch is CancellationError {
                // 使用者在 Google 登入畫面按了取消
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

private struct FeatureRow: View {
    let systemImage: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    LoginView()
        .environment(AppEnvironment.mock())
        .environment(SessionStore.preview())
        .modelContainer(PreviewData.container)
}
