import Foundation

/// 各服務共用的錯誤。訊息會直接顯示給使用者，所以都放在 Localizable.xcstrings。
enum ServiceError: Error, Equatable, Sendable, LocalizedError {
    case network
    case notFound
    case notSignedIn
    case invalidResponse
    case invalidInput
    case rateLimited
    case steamProfilePrivate
    case steamIDAlreadyLinked
    case groupNotFound
    /// AI 拒絕處理這段內容（安全過濾）
    case aiBlocked
    /// AI 服務暫時無法使用
    case aiUnavailable

    var errorDescription: String? {
        switch self {
        case .network: String(localized: "error.network")
        case .notFound: String(localized: "error.notFound")
        case .notSignedIn: String(localized: "error.notSignedIn")
        case .invalidResponse: String(localized: "error.invalidResponse")
        case .invalidInput: String(localized: "error.invalidInput")
        case .rateLimited: String(localized: "error.rateLimited")
        case .steamProfilePrivate: String(localized: "error.steamProfilePrivate")
        case .steamIDAlreadyLinked: String(localized: "error.steamIDAlreadyLinked")
        case .groupNotFound: String(localized: "error.groupNotFound")
        case .aiBlocked: String(localized: "error.aiBlocked")
        case .aiUnavailable: String(localized: "error.aiUnavailable")
        }
    }
}
