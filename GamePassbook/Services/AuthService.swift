import Foundation

/// 登入時交給 AuthServicing 的憑證
enum SignInCredential: Sendable {
    /// Sign in with Apple 取得的 identity token 和產生 nonce 時用的原始字串
    case apple(idToken: String, rawNonce: String, fullName: String?)
    case google
}

/// 登入、登出、刪除帳號。Google 登入需要 presenting view controller，所以整個 protocol 在主執行緒。
@MainActor
protocol AuthServicing: AnyObject {
    /// App 啟動時恢復的使用者；沒有登入時為 nil
    var currentUser: AppUser? { get }

    func signIn(with credential: SignInCredential) async throws -> AppUser
    func signOut() throws
    func deleteAccount() async throws
    func updateDisplayName(_ name: String) async throws
    /// 呼叫 Cloudflare Worker 時放在 Authorization header 的 Firebase ID token
    func idToken() async throws -> String
}
