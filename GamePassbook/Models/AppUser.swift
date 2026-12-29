import Foundation

/// 已登入的使用者。訪客模式不會有 AppUser。
struct AppUser: Hashable, Sendable, Identifiable {
    enum Provider: String, Sendable {
        case apple, google, email, mock
    }

    var uid: String
    var displayName: String
    var email: String?
    var provider: Provider

    var id: String { uid }
}
