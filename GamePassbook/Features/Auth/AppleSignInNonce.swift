import CryptoKit
import Foundation

/// Sign in with Apple 搭配 Firebase 需要的 nonce：
/// 請求時送出 SHA-256 雜湊，登入 Firebase 時送原始字串，防止 token 被重送攻擊。
enum AppleSignInNonce {
    private static let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")

    static func make(length: Int = 32) -> String {
        // Apple 平台的 SystemRandomNumberGenerator 是密碼學安全的亂數來源
        var generator = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in charset.randomElement(using: &generator)! })
    }

    static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }
}
