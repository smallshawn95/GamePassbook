import AuthenticationServices
import GoogleSignInSwift
import SwiftUI

/// Apple 和 Google 登入按鈕，登入畫面和刪除帳號前的重新驗證共用。
/// 示範模式的 Apple 按鈕不會連到 Apple（模擬器沒有登入 Apple ID 也能用）。
struct SignInButtons: View {
    var providers: [AppUser.Provider] = [.apple, .google]
    let onCredential: (SignInCredential) -> Void
    let onError: (any Error) -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.colorScheme) private var colorScheme
    @State private var currentNonce: String?

    var body: some View {
        VStack(spacing: 12) {
            if providers.contains(.apple) {
                appleButton
            }
            if providers.contains(.google) {
                // 深色版是藍底，和 Apple 的黑白按鈕放在一起不協調，所以固定用淺色版
                GoogleSignInButton(
                    scheme: .light,
                    style: .wide,
                    state: .normal
                ) {
                    onCredential(.google)
                }
                .accessibilityIdentifier("login.google")
            }
        }
    }

    @ViewBuilder
    private var appleButton: some View {
        if environment.mode == .live {
            SignInWithAppleButton(.signIn) { request in
                let nonce = AppleSignInNonce.make()
                currentNonce = nonce
                request.requestedScopes = [.fullName, .email]
                request.nonce = AppleSignInNonce.sha256(nonce)
            } onCompletion: { result in
                handleApple(result)
            }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .frame(height: 44)
            .accessibilityIdentifier("login.apple")
        } else {
            Button {
                onCredential(.apple(idToken: "mock", rawNonce: "mock", fullName: nil, authorizationCode: nil))
            } label: {
                Label("login.apple", systemImage: "apple.logo")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .foregroundStyle(colorScheme == .dark ? .black : .white)
            .background(colorScheme == .dark ? .white : .black, in: .rect(cornerRadius: 8))
            .accessibilityIdentifier("login.apple")
        }
    }

    private func handleApple(_ result: Result<ASAuthorization, any Error>) {
        switch result {
        case .success(let authorization):
            guard
                let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                let tokenData = credential.identityToken,
                let idToken = String(data: tokenData, encoding: .utf8),
                let nonce = currentNonce
            else {
                onError(ServiceError.invalidResponse)
                return
            }
            let code = credential.authorizationCode.flatMap { String(data: $0, encoding: .utf8) }
            onCredential(.apple(idToken: idToken, rawNonce: nonce, fullName: credential.fullName, authorizationCode: code))
        case .failure(let error):
            // 使用者自己取消不算錯誤
            if (error as? ASAuthorizationError)?.code == .canceled { return }
            onError(error)
        }
    }
}
