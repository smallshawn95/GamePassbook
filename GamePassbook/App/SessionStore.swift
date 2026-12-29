import Foundation
import Observation
import OSLog
import SwiftData

/// 目前的登入狀態：未登入（顯示登入畫面）、訪客、已登入。
/// 訪客狀態記在 UserDefaults，已登入狀態由 AuthServicing 恢復。
@MainActor
@Observable
final class SessionStore {
    enum State: Equatable {
        case signedOut
        case guest
        case signedIn(AppUser)
    }

    private(set) var state: State
    /// 正在和雲端合併收藏庫
    private(set) var isSyncing = false
    /// 最近一次合併失敗（例如沒有網路），設定頁會顯示重試按鈕
    private(set) var lastSyncFailed = false
    /// 是否在排行榜公開金額。預設不公開：花費屬於個人隱私，由使用者自己決定要不要公開
    private(set) var showAmounts: Bool

    @ObservationIgnored private let auth: any AuthServicing
    @ObservationIgnored private let sync: any LibrarySyncing
    @ObservationIgnored private let leaderboard: any LeaderboardServicing
    @ObservationIgnored private let steamLinks: any SteamLinkServicing
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let logger = Logger(subsystem: "com.smallshawn95.gamepassbook", category: "Session")
    @ObservationIgnored private var statsUploadTask: Task<Void, Never>?

    private static let guestKey = "session.guest"
    private static let showAmountsKey = "leaderboard.showAmounts"

    init(
        auth: any AuthServicing,
        sync: any LibrarySyncing,
        leaderboard: any LeaderboardServicing,
        steamLinks: any SteamLinkServicing,
        defaults: UserDefaults = .standard
    ) {
        self.auth = auth
        self.sync = sync
        self.leaderboard = leaderboard
        self.steamLinks = steamLinks
        self.defaults = defaults
        showAmounts = defaults.bool(forKey: Self.showAmountsKey)

        if let user = auth.currentUser {
            state = .signedIn(user)
        } else if defaults.bool(forKey: Self.guestKey) {
            state = .guest
        } else {
            state = .signedOut
        }

        #if DEBUG
        applyUITestOverride()
        #endif
    }

    var user: AppUser? {
        if case .signedIn(let user) = state { user } else { nil }
    }

    var isGuest: Bool { state == .guest }

    // MARK: - 登入、訪客、登出

    func continueAsGuest() {
        defaults.set(true, forKey: Self.guestKey)
        state = .guest
    }

    func signIn(with credential: SignInCredential, context: ModelContext) async throws {
        let user = try await auth.signIn(with: credential)
        defaults.removeObject(forKey: Self.guestKey)
        state = .signedIn(user)
        await syncLibrary(context: context)
    }

    /// - Parameter keepLocalData: false 時清空這支手機上的收藏庫（雲端備份不受影響）
    func signOut(keepLocalData: Bool, context: ModelContext) throws {
        try auth.signOut()
        statsUploadTask?.cancel()
        if !keepLocalData {
            try deleteLocalLibrary(context: context)
        }
        defaults.removeObject(forKey: Self.guestKey)
        state = .signedOut
    }

    /// 刪除帳號（App Store 審查指南 5.1.1(v) 要求 App 內可以刪除帳號）。
    /// 順序：重新驗證 → 刪除雲端收藏庫 → 釋放 Steam ID → 刪除排行榜公開資料並退出群組 → 刪除登入帳號 → 清空本機。
    /// 雲端資料要在刪除登入帳號之前刪，因為 Firestore 規則要求登入狀態才能刪除自己的資料。
    /// 中途失敗時仍維持登入，使用者可以再試一次。
    func deleteAccount(reauthenticatingWith credential: SignInCredential, context: ModelContext) async throws {
        guard let uid = user?.uid else { throw ServiceError.notSignedIn }
        try await auth.reauthenticate(with: credential)
        try await sync.deleteAll(uid: uid)
        // 釋放 Steam ID，讓這個 Steam 帳號之後可以被重新連結
        if let link = try await steamLinks.currentLink(uid: uid) {
            try await steamLinks.unlink(steamID: link.steamID, uid: uid)
        }
        try await leaderboard.removeProfile(uid: uid)
        try await auth.deleteAccount()
        statsUploadTask?.cancel()
        try deleteLocalLibrary(context: context)
        defaults.removeObject(forKey: Self.guestKey)
        defaults.removeObject(forKey: Self.showAmountsKey)
        showAmounts = false
        state = .signedOut
        logger.info("Account deleted")
    }

    // MARK: - 收藏庫同步

    /// 下載雲端收藏庫並和本機合併，再把本機較新的紀錄上傳。登入時和 App 啟動時呼叫。
    /// 失敗不影響使用（資料仍在本機），只標記 lastSyncFailed。
    func syncLibrary(context: ModelContext) async {
        guard let uid = user?.uid, !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }

        do {
            let remote = try await sync.fetchAll(uid: uid)
            // 等待下載時本機可能有新增，所以下載完才讀本機資料
            let localGames = try context.fetch(FetchDescriptor<OwnedGame>())
            let plan = LibraryMerge.plan(local: localGames.map(\.record), remote: remote)
            try apply(plan, to: localGames, context: context)
            for record in plan.remoteUpserts {
                try await sync.upsert(record, uid: uid)
            }
            lastSyncFailed = false
            logger.info("Library merged: downloaded \(plan.localUpserts.count), uploaded \(plan.remoteUpserts.count)")
        } catch {
            lastSyncFailed = true
            logger.error("Library merge failed: \(error.localizedDescription, privacy: .public)")
        }
        uploadProfileNow(context: context)
    }

    private func apply(_ plan: LibraryMerge.Plan, to games: [OwnedGame], context: ModelContext) throws {
        guard !plan.localDeletes.isEmpty || !plan.localUpserts.isEmpty else { return }
        var gamesByID = Dictionary(games.map { ($0.id, $0) }) { first, _ in first }
        for id in plan.localDeletes {
            if let game = gamesByID.removeValue(forKey: id) {
                context.delete(game)
            }
        }
        for record in plan.localUpserts {
            if let game = gamesByID[record.id] {
                game.apply(record)
            } else {
                context.insert(OwnedGame(record: record))
            }
        }
        try context.save()
    }

    // MARK: - 排行榜資料

    func setShowAmounts(_ value: Bool, context: ModelContext) {
        showAmounts = value
        defaults.set(value, forKey: Self.showAmountsKey)
        uploadProfileNow(context: context)
    }

    func updateDisplayName(_ raw: String, context: ModelContext) async throws {
        let name = try NicknameValidator.validate(raw).get()
        try await auth.updateDisplayName(name)
        if case .signedIn(var user) = state {
            user.displayName = name
            state = .signedIn(user)
        }
        uploadProfileNow(context: context)
    }

    /// 收藏庫變動後呼叫。延遲 3 秒再上傳，連續修改時只會上傳最後一次。
    func scheduleStatsUpload(context: ModelContext) {
        guard user != nil else { return }
        statsUploadTask?.cancel()
        statsUploadTask = Task {
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            uploadProfileNow(context: context)
        }
    }

    /// 計算目前的統計並上傳到 `users/{uid}`
    func uploadProfileNow(context: ModelContext) {
        guard let user else { return }
        let records = (try? context.fetch(FetchDescriptor<OwnedGame>()))?.map(\.record) ?? []
        let stats = StatsCalculator.compute(records).userStats
        let leaderboard = leaderboard, logger = logger, showAmounts = showAmounts
        Task {
            do {
                try await leaderboard.uploadProfile(uid: user.uid, displayName: user.displayName, showAmounts: showAmounts, stats: stats)
            } catch {
                logger.error("Leaderboard upload failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    // MARK: - 收藏庫變動時上傳

    /// LibraryRepository 存檔後呼叫。訪客不上傳。
    /// 不等待結果：Firestore SDK 會把離線時的寫入排隊，恢復連線後自動送出。
    func recordSaved(_ record: OwnedGameRecord) {
        guard let uid = user?.uid else { return }
        let sync = sync, logger = logger
        Task {
            do {
                try await sync.upsert(record, uid: uid)
            } catch {
                logger.error("Library upload failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func recordDeleted(id: UUID) {
        guard let uid = user?.uid else { return }
        let sync = sync, logger = logger
        Task {
            do {
                try await sync.delete(id: id, uid: uid)
            } catch {
                logger.error("Cloud library delete failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    // MARK: - 私有

    private func deleteLocalLibrary(context: ModelContext) throws {
        try context.delete(model: OwnedGame.self)
        try context.save()
    }

    #if DEBUG
    /// UI 測試用：啟動參數 `-uiTestSession guest|signedOut` 直接指定登入狀態
    private func applyUITestOverride() {
        // 每次 UI 測試都從「沒有連結 Steam」開始，避免上一個測試留下的狀態
        if defaults.string(forKey: "uiTestSession") != nil {
            MockSteamLinkService.resetStoredLink(in: defaults)
        }
        switch defaults.string(forKey: "uiTestSession") {
        case "guest":
            try? auth.signOut()
            state = .guest
        case "signedOut":
            try? auth.signOut()
            defaults.removeObject(forKey: Self.guestKey)
            state = .signedOut
        default:
            break
        }
    }
    #endif
}
