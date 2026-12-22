import FirebaseCore
import Foundation
import Observation

/// App 用到的所有服務。啟動時依照 Bundle 裡的設定檔決定用正式實作還是 Mock，
/// 再用 `.environment(_:)` 傳給所有畫面。
@MainActor
@Observable
final class AppEnvironment {
    enum Mode: Sendable {
        /// 沒有 GoogleService-Info.plist，全部使用 Mock
        case mock
        /// 使用 Firebase 正式實作
        case live
    }

    let mode: Mode
    let configuration: AppConfiguration

    let auth: any AuthServicing
    let catalog: any GameCatalogServicing
    let librarySync: any LibrarySyncing
    let leaderboard: any LeaderboardServicing
    let steamPlaytime: any SteamPlaytimeServicing
    let steamLinks: any SteamLinkServicing
    let ai: any AIServicing
    let reports: any ReportServicing

    init(
        mode: Mode,
        configuration: AppConfiguration,
        auth: any AuthServicing,
        catalog: any GameCatalogServicing,
        librarySync: any LibrarySyncing,
        leaderboard: any LeaderboardServicing,
        steamPlaytime: any SteamPlaytimeServicing,
        steamLinks: any SteamLinkServicing,
        ai: any AIServicing,
        reports: any ReportServicing
    ) {
        self.mode = mode
        self.configuration = configuration
        self.auth = auth
        self.catalog = catalog
        self.librarySync = librarySync
        self.leaderboard = leaderboard
        self.steamPlaytime = steamPlaytime
        self.steamLinks = steamLinks
        self.ai = ai
        self.reports = reports
    }

    /// App 啟動時呼叫一次
    static func bootstrap(bundle: Bundle = .main) -> AppEnvironment {
        let configuration = AppConfiguration(bundle: bundle)

        // 沒有 GoogleService-Info.plist 時絕對不能呼叫 configure()，否則會閃退
        guard configuration.hasFirebaseConfig else {
            return mock(configuration: configuration, ai: AdaptiveAIService.make(fallback: MockAIService()))
        }
        if FirebaseApp.app() == nil {
            AppCheckSetup.install()
            FirebaseApp.configure()
        }

        let mock = mock(configuration: configuration)
        let auth = FirebaseAuthService()

        // 沒有設定 Worker 網址時，遊玩時數仍使用示範資料（Steam 連結本身照樣寫入 Firestore）
        let steamPlaytime: any SteamPlaytimeServicing = if let workerURL = configuration.workerBaseURL {
            WorkerSteamPlaytimeService(baseURL: workerURL, idToken: { try await auth.idToken() })
        } else {
            mock.steamPlaytime
        }

        return AppEnvironment(
            mode: .live,
            configuration: configuration,
            auth: auth,
            catalog: FirestoreGameCatalogService(),
            librarySync: FirestoreLibrarySync(),
            leaderboard: FirestoreLeaderboardService(),
            steamPlaytime: steamPlaytime,
            steamLinks: FirestoreSteamLinkService(),
            ai: AdaptiveAIService.make(fallback: FirebaseAIService()),
            reports: FirestoreReportService()
        )
    }

    /// 全部使用 Mock，給示範模式、Preview 和測試用
    static func mock(
        configuration: AppConfiguration = .empty,
        ai: any AIServicing = MockAIService()
    ) -> AppEnvironment {
        AppEnvironment(
            mode: .mock,
            configuration: configuration,
            auth: MockAuthService(),
            catalog: LocalGameCatalogService(),
            librarySync: NoopLibrarySync(),
            leaderboard: MockLeaderboardService(),
            steamPlaytime: MockSteamPlaytimeService(),
            steamLinks: MockSteamLinkService(),
            ai: ai,
            reports: MockReportService()
        )
    }
}
