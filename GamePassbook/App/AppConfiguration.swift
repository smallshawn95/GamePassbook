import Foundation

/// 從 App Bundle 讀出的設定，用來決定要用正式實作還是 Mock。
struct AppConfiguration: Equatable, Sendable {
    /// Bundle 裡有 GoogleService-Info.plist
    var hasFirebaseConfig: Bool
    /// Info.plist 的 WORKER_BASE_URL；空字串或格式錯誤時為 nil
    var workerBaseURL: URL?
    /// Info.plist 的 PRIVACY_POLICY_URL；沒設定時設定頁不顯示隱私權政策連結
    var privacyPolicyURL: URL?
    /// Info.plist 的 APPLE_SIGN_IN_ENABLED。正式的 Apple 登入需要付費的 Apple Developer Program，
    /// 設定完成前是 false，正式模式就不顯示 Apple 登入按鈕
    var isAppleSignInEnabled: Bool

    static let empty = AppConfiguration(hasFirebaseConfig: false, workerBaseURL: nil)

    init(hasFirebaseConfig: Bool, workerBaseURL: URL?, privacyPolicyURL: URL? = nil, isAppleSignInEnabled: Bool = false) {
        self.hasFirebaseConfig = hasFirebaseConfig
        self.workerBaseURL = workerBaseURL
        self.privacyPolicyURL = privacyPolicyURL
        self.isAppleSignInEnabled = isAppleSignInEnabled
    }

    init(bundle: Bundle) {
        hasFirebaseConfig = bundle.url(forResource: "GoogleService-Info", withExtension: "plist") != nil
        workerBaseURL = Self.parseURL(bundle.object(forInfoDictionaryKey: "WORKER_BASE_URL") as? String)
        privacyPolicyURL = Self.parseURL(bundle.object(forInfoDictionaryKey: "PRIVACY_POLICY_URL") as? String)
        isAppleSignInEnabled = bundle.object(forInfoDictionaryKey: "APPLE_SIGN_IN_ENABLED") as? String == "YES"
    }

    /// 解析 xcconfig 填的網址。沒設定時 Info.plist 會是空字串；沒加 https:// 時自動補上
    static func parseURL(_ raw: String?) -> URL? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        // "$(WORKER_BASE_URL)" 代表變數沒有被展開
        guard !trimmed.isEmpty, !trimmed.contains("$(") else { return nil }
        let withScheme = trimmed.contains("://") ? trimmed : "https://" + trimmed
        guard let url = URL(string: withScheme),
              let scheme = url.scheme, ["http", "https"].contains(scheme),
              let host = url.host(), !host.isEmpty
        else { return nil }
        return url
    }
}
