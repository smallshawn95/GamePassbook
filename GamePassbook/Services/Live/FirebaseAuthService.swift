import FirebaseAuth
import FirebaseCore
import GoogleSignIn
import OSLog
import UIKit

/// 正式模式的登入：Firebase Authentication 搭配 Google、Email 和 Sign in with Apple。
///
/// 需要的設定（docs/SETUP.md 有完整步驟）：
/// - Firebase Console 啟用 Google 和 Email／密碼（以及 Apple）登入方式
/// - Xcode 的 Signing & Capabilities 選好開發團隊（Sign in with Apple 需要）
/// - Base.xcconfig 或 Secrets.xcconfig 填 GOOGLE_REVERSED_CLIENT_ID（GoogleService-Info.plist 裡的 REVERSED_CLIENT_ID）
@MainActor
final class FirebaseAuthService: AuthServicing {
    private let logger = Logger(subsystem: "com.smallshawn95.gamepassbook", category: "Auth")

    /// 最近一次 Apple 登入拿到的 authorization code。刪除帳號時用來撤銷 Apple 的 token。
    /// 只存在記憶體：刪除帳號前一定會重新驗證，那時會拿到新的 code。
    private var lastAppleAuthorizationCode: String?

    private var auth: Auth { Auth.auth() }

    var currentUser: AppUser? {
        auth.currentUser.map(Self.makeUser)
    }

    func signIn(with credential: SignInCredential) async throws -> AppUser {
        let result: AuthDataResult
        if case let .email(address, password, createsAccount: true) = credential {
            result = try await mapErrors { try await self.auth.createUser(withEmail: address, password: password) }
        } else {
            let firebaseCredential = try await makeCredential(credential)
            result = try await mapErrors { try await self.auth.signIn(with: firebaseCredential) }
        }

        // displayName 會當成排行榜暱稱公開給所有人看，所以新帳號不沿用 Google 帳號名稱或
        // Apple 提供的姓名（可能是真實姓名），改用「玩家 1234」，使用者可以在設定頁修改。
        // 更新失敗時（例如網路中斷）只記錄下來，不擋登入。
        if result.additionalUserInfo?.isNewUser == true {
            do {
                try await updateDisplayName(NicknameValidator.defaultNickname())
            } catch {
                logger.error("Setting default nickname failed: \(error.localizedDescription, privacy: .public)")
            }
        }
        return Self.makeUser(auth.currentUser ?? result.user)
    }

    func reauthenticate(with credential: SignInCredential) async throws {
        guard let user = auth.currentUser else { throw ServiceError.notSignedIn }
        let firebaseCredential = try await makeCredential(credential)
        try await mapErrors {
            try await self.perform { done in user.reauthenticate(with: firebaseCredential) { _, error in done(error) } }
        }
    }

    func sendPasswordReset(to email: String) async throws {
        auth.useAppLanguage()
        do {
            try await mapErrors {
                try await self.perform { done in self.auth.sendPasswordReset(withEmail: email, completion: done) }
            }
        } catch ServiceError.wrongEmailOrPassword, ServiceError.notSignedIn {
            // 信箱沒有註冊過：不告訴對方，避免被用來查詢誰有帳號
        }
    }

    func signOut() throws {
        try auth.signOut()
        GIDSignIn.sharedInstance.signOut()
        lastAppleAuthorizationCode = nil
    }

    func deleteAccount() async throws {
        guard let user = auth.currentUser else { throw ServiceError.notSignedIn }
        let provider = Self.provider(of: user)

        // App Store 審查指南 5.1.1(v)：用 Sign in with Apple 的帳號刪除時要撤銷 token。
        // 撤銷失敗不阻止刪除帳號，只記錄下來（使用者仍可到 Apple ID 設定手動停用）。
        if provider == .apple, let code = lastAppleAuthorizationCode {
            do {
                try await auth.revokeToken(withAuthorizationCode: code)
            } catch {
                logger.error("Revoking Apple token failed: \(error.localizedDescription, privacy: .public)")
            }
        }

        try await mapErrors {
            try await self.perform { done in user.delete(completion: done) }
        }

        if provider == .google {
            // 撤銷 App 對 Google 帳號的授權，下次登入會重新詢問
            try? await GIDSignIn.sharedInstance.disconnect()
        }
        lastAppleAuthorizationCode = nil
    }

    func updateDisplayName(_ name: String) async throws {
        guard let user = auth.currentUser else { throw ServiceError.notSignedIn }
        let request = user.createProfileChangeRequest()
        request.displayName = name
        try await mapErrors {
            try await self.perform { done in request.commitChanges(completion: done) }
        }
    }

    func idToken() async throws -> String {
        guard let user = auth.currentUser else { throw ServiceError.notSignedIn }
        return try await mapErrors {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, any Error>) in
                user.getIDToken { token, error in
                    if let token {
                        continuation.resume(returning: token)
                    } else {
                        continuation.resume(throwing: error ?? ServiceError.invalidResponse)
                    }
                }
            }
        }
    }

    // MARK: - 憑證

    private func makeCredential(_ credential: SignInCredential) async throws -> AuthCredential {
        switch credential {
        case let .apple(idToken, rawNonce, fullName, authorizationCode):
            if let authorizationCode {
                lastAppleAuthorizationCode = authorizationCode
            }
            return OAuthProvider.appleCredential(withIDToken: idToken, rawNonce: rawNonce, fullName: fullName)
        case .google:
            return try await googleCredential()
        case let .email(address, password, _):
            return EmailAuthProvider.credential(withEmail: address, password: password)
        }
    }

    private func googleCredential() async throws -> AuthCredential {
        // Google 登入的 client ID 來自 GoogleService-Info.plist（Firebase 啟用 Google 登入後才會有）
        guard let clientID = FirebaseApp.app()?.options.clientID else {
            throw ServiceError.invalidResponse
        }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)

        guard let presenter = Self.topViewController() else {
            throw ServiceError.invalidResponse
        }

        let result: GIDSignInResult
        do {
            result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
        } catch let error as GIDSignInError where error.code == .canceled {
            throw CancellationError()
        }

        guard let idToken = result.user.idToken?.tokenString else {
            throw ServiceError.invalidResponse
        }
        return GoogleAuthProvider.credential(
            withIDToken: idToken,
            accessToken: result.user.accessToken.tokenString
        )
    }

    // MARK: - 工具

    /// FirebaseAuth 的 User 不是 Sendable，在 Swift 6 從主執行緒呼叫它的 async 方法會被編譯器擋下，
    /// 所以改用 completion handler 版本，再包成 async。
    private func perform(_ start: (@escaping @Sendable ((any Error)?) -> Void) -> Void) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            start { error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    /// 把 Firebase 常見錯誤換成 App 自己的錯誤訊息，其他錯誤保留 Firebase 的說明
    private func mapErrors<T>(_ operation: () async throws -> T) async throws -> T {
        do {
            return try await operation()
        } catch let error as NSError where error.domain == AuthErrorDomain {
            switch AuthErrorCode(rawValue: error.code) {
            case .networkError: throw ServiceError.network
            case .wrongPassword, .invalidCredential: throw ServiceError.wrongEmailOrPassword
            case .emailAlreadyInUse: throw ServiceError.emailAlreadyInUse
            case .weakPassword: throw ServiceError.weakPassword
            case .invalidEmail: throw ServiceError.invalidEmail
            case .tooManyRequests: throw ServiceError.rateLimited
            case .userNotFound, .userTokenExpired, .invalidUserToken: throw ServiceError.notSignedIn
            default: throw error
            }
        }
    }

    private static func makeUser(_ user: User) -> AppUser {
        let name = user.displayName.flatMap { $0.isEmpty ? nil : $0 } ?? String(localized: "auth.defaultDisplayName")
        return AppUser(uid: user.uid, displayName: name, email: user.email, provider: provider(of: user))
    }

    private static func provider(of user: User) -> AppUser.Provider {
        let ids = Set(user.providerData.map(\.providerID))
        if ids.contains("apple.com") { return .apple }
        // 同一個信箱可能同時有 Google 和密碼，優先顯示 Google
        if ids.contains("google.com") { return .google }
        return .email
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.keyWindow?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
