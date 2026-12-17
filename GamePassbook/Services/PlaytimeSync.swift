import Foundation

/// 什麼時候可以呼叫 Steam（純函式，方便測試）。
/// Steam Web API 每個 key 每天上限 10 萬次，一次呼叫就能拿到所有遊戲，所以每人每天最多約 4 到 6 次。
enum PlaytimeSyncPolicy {
    /// App 回到前景時，距離上次同步超過 6 小時才自動更新
    static let autoSyncInterval: TimeInterval = 6 * 60 * 60
    /// 手動下拉更新，兩次之間至少隔 10 分鐘
    static let manualCooldown: TimeInterval = 10 * 60

    static func shouldAutoSync(lastSync: Date?, now: Date) -> Bool {
        guard let lastSync else { return true }
        // 手機時間被調回過去時，上次同步時間會在「未來」，這時也視為需要更新
        if lastSync > now { return true }
        return now.timeIntervalSince(lastSync) >= autoSyncInterval
    }

    /// 還要等多久才能手動更新；可以更新時回傳 nil
    static func manualCooldownRemaining(lastSync: Date?, now: Date) -> TimeInterval? {
        guard let lastSync, lastSync <= now else { return nil }
        let remaining = manualCooldown - now.timeIntervalSince(lastSync)
        return remaining > 0 ? remaining : nil
    }
}

/// 把 Steam 的遊玩時數套用到收藏庫（純函式，方便測試）
enum PlaytimeMerge {
    struct Update: Equatable {
        var id: UUID
        var hours: Double
    }

    /// 一次最多匯入的遊戲數量，避免撞到商店 API 的頻率限制
    static let importLimit = 20

    /// 分鐘換成小時，四捨五入到小數點後一位
    static func hours(fromMinutes minutes: Int) -> Double {
        (Double(minutes) / 60 * 10).rounded() / 10
    }

    /// 依 appID 對應。只有「時數來自 Steam」或「時數是空的」才覆蓋；使用者手動填過的時數保留不動。
    static func updates(library: [OwnedGameRecord], steam: [SteamOwnedGame]) -> [Update] {
        let minutesByAppID = Dictionary(steam.map { ($0.appID, $0.playtimeMinutes) }) { first, _ in first }
        return library.compactMap { record in
            guard let appID = record.appID, let minutes = minutesByAppID[appID] else { return nil }
            guard record.playtimeFromSteam || record.playtimeHours == nil else { return nil }
            let newHours = hours(fromMinutes: minutes)
            // 已經是 Steam 的同一個數字就不用更新（也不會改動 updatedAt）
            if record.playtimeFromSteam && record.playtimeHours == newHours { return nil }
            return Update(id: record.id, hours: newHours)
        }
    }

    /// Steam 上有、收藏庫還沒有的遊戲，玩最久的排前面
    static func importCandidates(library: [OwnedGameRecord], steam: [SteamOwnedGame]) -> [SteamOwnedGame] {
        let owned = Set(library.compactMap(\.appID))
        return steam
            .filter { !owned.contains($0.appID) }
            .sorted {
                $0.playtimeMinutes != $1.playtimeMinutes
                    ? $0.playtimeMinutes > $1.playtimeMinutes
                    : $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
    }

    /// 把一款 Steam 遊戲轉成收藏庫紀錄。共用資料查得到就用它的名稱、封面、原價和類型；
    /// 查不到（例如已下架）就用 Steam 清單上的名稱，原價先填購買金額。
    static func importedRecord(
        steam: SteamOwnedGame,
        catalog: CatalogGame?,
        purchasePrice: Int,
        purchaseDate: Date,
        now: Date = .now
    ) -> OwnedGameRecord {
        OwnedGameRecord(
            id: UUID(),
            appID: steam.appID,
            name: catalog?.name ?? steam.name,
            headerImageURL: catalog?.headerImage,
            originalPrice: catalog.map { max($0.originalPrice, purchasePrice) } ?? purchasePrice,
            genres: catalog?.genres ?? [],
            purchasePrice: purchasePrice,
            purchaseDate: purchaseDate,
            playtimeHours: hours(fromMinutes: steam.playtimeMinutes),
            playtimeFromSteam: true,
            note: nil,
            createdAt: now,
            updatedAt: now
        )
    }
}
