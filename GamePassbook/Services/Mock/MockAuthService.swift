import Foundation

/// 示範模式的登入：按下任何登入按鈕都以假使用者「示範玩家」登入，不會連到 Apple、Google 或 Firebase。
/// 登入狀態存在 UserDefaults，重開 App 會維持登入。
@MainActor
final class MockAuthService: AuthServicing {
    private enum Keys {
        static let signedIn = "mock.auth.signedIn"
        static let displayName = "mock.auth.displayName"
        static let provider = "mock.auth.provider"
    }

    nonisolated static let mockUID = "mock-user"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var currentUser: AppUser? {
        guard defaults.bool(forKey: Keys.signedIn) else { return nil }
        return makeUser()
    }

    func signIn(with credential: SignInCredential) async throws -> AppUser {
        try await Task.sleep(for: .milliseconds(400))
        defaults.set(true, forKey: Keys.signedIn)
        switch credential {
        case .apple: defaults.set(AppUser.Provider.apple.rawValue, forKey: Keys.provider)
        case .google: defaults.set(AppUser.Provider.google.rawValue, forKey: Keys.provider)
        case .email: defaults.set(AppUser.Provider.email.rawValue, forKey: Keys.provider)
        }
        return makeUser()
    }

    func reauthenticate(with credential: SignInCredential) async throws {
        guard currentUser != nil else { throw ServiceError.notSignedIn }
        try await Task.sleep(for: .milliseconds(300))
    }

    func sendPasswordReset(to email: String) async throws {
        try await Task.sleep(for: .milliseconds(300))
    }

    func signOut() throws {
        defaults.set(false, forKey: Keys.signedIn)
    }

    func deleteAccount() async throws {
        defaults.removeObject(forKey: Keys.signedIn)
        defaults.removeObject(forKey: Keys.provider)
        defaults.removeObject(forKey: Keys.displayName)
    }

    func updateDisplayName(_ name: String) async throws {
        defaults.set(name, forKey: Keys.displayName)
    }

    func idToken() async throws -> String {
        guard currentUser != nil else { throw ServiceError.notSignedIn }
        return "mock-id-token"
    }

    private func makeUser() -> AppUser {
        let name = defaults.string(forKey: Keys.displayName) ?? String(localized: "mock.user.displayName")
        // 記住按的是哪個登入按鈕，設定頁和重新驗證畫面才會顯示對應的按鈕
        let provider = defaults.string(forKey: Keys.provider).flatMap(AppUser.Provider.init(rawValue:)) ?? .mock
        return AppUser(uid: Self.mockUID, displayName: name, email: nil, provider: provider)
    }
}
