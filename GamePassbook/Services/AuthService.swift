import Foundation

/// 登入時交給 AuthServicing 的憑證
enum SignInCredential: Sendable {
    /// Sign in with Apple 取得的 identity token、產生 nonce 時用的原始字串，
    /// 以及刪除帳號時撤銷 token 需要的 authorization code
    case apple(idToken: String, rawNonce: String, fullName: PersonNameComponents?, authorizationCode: String?)
    /// Google 登入的畫面由服務自己顯示
    case google
    /// Email 和密碼。createsAccount 為 true 時註冊新帳號
    case email(address: String, password: String, createsAccount: Bool)
}

/// 登入、登出、刪除帳號。Google 登入需要 presenting view controller，所以整個 protocol 在主執行緒。
@MainActor
protocol AuthServicing: AnyObject {
    /// App 啟動時恢復的使用者；沒有登入時為 nil
    var currentUser: AppUser? { get }

    func signIn(with credential: SignInCredential) async throws -> AppUser
    /// 刪除帳號前要求再登入一次（Firebase 規定刪除帳號前要「最近登入過」）
    func reauthenticate(with credential: SignInCredential) async throws
    /// 寄出重設密碼的信。為了不透露哪些信箱註冊過，信箱不存在時也不會回報錯誤
    func sendPasswordReset(to email: String) async throws
    func signOut() throws
    /// 呼叫前要先 reauthenticate
    func deleteAccount() async throws
    func updateDisplayName(_ name: String) async throws
    /// 呼叫 Cloudflare Worker 時放在 Authorization header 的 Firebase ID token
    func idToken() async throws -> String
}
