import Foundation
import Observation
import OSLog
import SwiftData

/// Steam 連結狀態和遊玩時數同步。
@MainActor
@Observable
final class SteamStore {
    enum LinkState: Equatable {
        case unknown
        case notLinked
        case linked(SteamLink)
    }

    enum ManualSyncResult: Equatable {
        case synced(updatedCount: Int)
        case coolingDown(remaining: TimeInterval)
        case notLinked
    }

    /// 這個 Steam ID 已經被別的帳號連結，附上 Steam ID 給申訴畫面用
    struct AlreadyLinkedError: LocalizedError {
        let steamID: String
        var errorDescription: String? { ServiceError.steamIDAlreadyLinked.errorDescription }
    }

    private(set) var linkState: LinkState = .unknown
    private(set) var isSyncing = false
    /// 最近一次從 Steam 拿到的遊戲清單，「從 Steam 匯入」會用到
    private(set) var ownedGames: [SteamOwnedGame] = []

    @ObservationIgnored private let playtime: any SteamPlaytimeServicing
    @ObservationIgnored private let links: any SteamLinkServicing
    @ObservationIgnored private let logger = Logger(subsystem: "com.smallshawn95.gamepassbook", category: "Steam")

    init(playtime: any SteamPlaytimeServicing, links: any SteamLinkServicing) {
        self.playtime = playtime
        self.links = links
    }

    var link: SteamLink? {
        if case .linked(let link) = linkState { link } else { nil }
    }

    func refresh(uid: String) async {
        do {
            linkState = try await links.currentLink(uid: uid).map(LinkState.linked) ?? .notLinked
        } catch {
            logger.error("Loading Steam link failed: \(error.localizedDescription, privacy: .public)")
            if linkState == .unknown { linkState = .notLinked }
        }
    }

    func reset() {
        linkState = .unknown
        ownedGames = []
    }

    // MARK: - 連結

    /// 解析輸入 → 自訂網址轉成 SteamID64 → 試查一次遊戲（確認資料有公開）→ 登記 → 同步時數。
    /// - Returns: 更新了幾款遊戲的時數
    @discardableResult
    func link(input: String, uid: String, context: ModelContext, session: SessionStore) async throws -> Int {
        let steamID = switch try SteamIDInput.parse(input).get() {
        case .steamID64(let id): id
        case .vanity(let name): try await playtime.resolveVanity(name)
        }

        // Steam 在「遊戲詳細資料」沒有公開時會回傳空清單，Worker 會轉成 403
        let games = try await playtime.ownedGames(steamID: steamID)
        guard !games.isEmpty else { throw ServiceError.steamProfilePrivate }

        do {
            try await links.link(steamID: steamID, uid: uid)
        } catch ServiceError.steamIDAlreadyLinked {
            throw AlreadyLinkedError(steamID: steamID)
        }
        linkState = .linked(SteamLink(steamID: steamID, lastSync: nil))
        return try await apply(games, uid: uid, context: context, session: session)
    }

    func unlink(uid: String) async throws {
        guard let link else { return }
        try await links.unlink(steamID: link.steamID, uid: uid)
        linkState = .notLinked
        ownedGames = []
    }

    // MARK: - 同步

    /// App 回到前景時呼叫：距離上次同步超過 6 小時才更新
    func autoSyncIfNeeded(uid: String, context: ModelContext, session: SessionStore, now: Date = .now) async {
        if linkState == .unknown { await refresh(uid: uid) }
        guard let link, PlaytimeSyncPolicy.shouldAutoSync(lastSync: link.lastSync, now: now) else { return }
        do {
            try await sync(steamID: link.steamID, uid: uid, context: context, session: session)
        } catch {
            logger.error("Playtime auto-sync failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// 收藏庫下拉或設定頁按「立即同步」：兩次之間至少隔 10 分鐘
    func manualSync(uid: String, context: ModelContext, session: SessionStore, now: Date = .now) async throws -> ManualSyncResult {
        if linkState == .unknown { await refresh(uid: uid) }
        guard let link else { return .notLinked }
        if let remaining = PlaytimeSyncPolicy.manualCooldownRemaining(lastSync: link.lastSync, now: now) {
            return .coolingDown(remaining: remaining)
        }
        let count = try await sync(steamID: link.steamID, uid: uid, context: context, session: session)
        return .synced(updatedCount: count)
    }

    /// 「從 Steam 匯入」開啟時呼叫，不受同步間隔限制，但不會改動收藏庫
    func loadOwnedGames() async throws -> [SteamOwnedGame] {
        guard let link else { return [] }
        if ownedGames.isEmpty {
            ownedGames = try await playtime.ownedGames(steamID: link.steamID)
        }
        return ownedGames
    }

    @discardableResult
    private func sync(steamID: String, uid: String, context: ModelContext, session: SessionStore) async throws -> Int {
        guard !isSyncing else { return 0 }
        isSyncing = true
        defer { isSyncing = false }
        let games = try await playtime.ownedGames(steamID: steamID)
        return try await apply(games, uid: uid, context: context, session: session)
    }

    /// 把 Steam 的時數寫進收藏庫，並記錄同步時間
    private func apply(_ games: [SteamOwnedGame], uid: String, context: ModelContext, session: SessionStore) async throws -> Int {
        ownedGames = games
        let library = try context.fetch(FetchDescriptor<OwnedGame>())
        let updates = PlaytimeMerge.updates(library: library.map(\.record), steam: games)
        let gamesByID = Dictionary(library.map { ($0.id, $0) }) { first, _ in first }
        let repository = LibraryRepository(context: context, session: session)
        for update in updates {
            guard let game = gamesByID[update.id] else { continue }
            game.playtimeHours = update.hours
            game.playtimeFromSteam = true
            try repository.update(game)
        }

        let now = Date.now
        try? await links.recordSync(uid: uid, at: now)
        if let link {
            linkState = .linked(SteamLink(steamID: link.steamID, lastSync: now))
        }
        logger.info("Playtime sync: \(games.count) Steam games, updated \(updates.count)")
        return updates.count
    }
}
