import FirebaseAppCheck
import FirebaseCore

/// App Check：確認呼叫 Gemini 和 Firestore 的是我們自己的 App，避免 API 被別人盜用。
/// - 模擬器和 Debug 版：Debug provider。第一次執行時 Xcode 主控台會印出 debug token，
///   要貼到 Firebase 主控台 → App Check → Apps → Manage debug tokens（見 docs/SETUP.md）
/// - 實機 Release 版：App Attest
final class GamePassbookAppCheckProviderFactory: NSObject, AppCheckProviderFactory {
    func createProvider(with app: FirebaseApp) -> (any AppCheckProvider)? {
        #if targetEnvironment(simulator) || DEBUG
        AppCheckDebugProvider(app: app)
        #else
        AppAttestProvider(app: app)
        #endif
    }
}

enum AppCheckSetup {
    /// 一定要在 `FirebaseApp.configure()` 之前呼叫
    static func install() {
        AppCheck.setAppCheckProviderFactory(GamePassbookAppCheckProviderFactory())
    }
}
