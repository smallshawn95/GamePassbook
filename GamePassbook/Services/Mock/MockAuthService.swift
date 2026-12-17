import Foundation

/// 示範模式的登入：按下任何登入按鈕都以假使用者「示範玩家」登入。
/// 登入狀態存在 UserDefaults，重開 App 會維持登入。
@MainActor
final class MockAuthService: AuthServicing {
    private enum Keys {
        static let signedIn = "mock.auth.signedIn"
        static let displayName = "mock.auth.displayName"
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
        return makeUser()
    }

    func signOut() throws {
        defaults.set(false, forKey: Keys.signedIn)
    }

    func deleteAccount() async throws {
        defaults.removeObject(forKey: Keys.signedIn)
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
        return AppUser(uid: Self.mockUID, displayName: name, email: nil, provider: .mock)
    }
}
