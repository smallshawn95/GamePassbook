import Foundation

/// 從 App Bundle 讀出的設定，用來決定要用正式實作還是 Mock。
struct AppConfiguration: Equatable, Sendable {
    /// Bundle 裡有 GoogleService-Info.plist
    var hasFirebaseConfig: Bool
    /// Info.plist 的 WORKER_BASE_URL；空字串或格式錯誤時為 nil
    var workerBaseURL: URL?

    static let empty = AppConfiguration(hasFirebaseConfig: false, workerBaseURL: nil)

    init(hasFirebaseConfig: Bool, workerBaseURL: URL?) {
        self.hasFirebaseConfig = hasFirebaseConfig
        self.workerBaseURL = workerBaseURL
    }

    init(bundle: Bundle) {
        hasFirebaseConfig = bundle.url(forResource: "GoogleService-Info", withExtension: "plist") != nil
        workerBaseURL = Self.parseWorkerURL(bundle.object(forInfoDictionaryKey: "WORKER_BASE_URL") as? String)
    }

    /// xcconfig 沒設定時 Info.plist 會是空字串；沒加 https:// 時自動補上
    static func parseWorkerURL(_ raw: String?) -> URL? {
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
