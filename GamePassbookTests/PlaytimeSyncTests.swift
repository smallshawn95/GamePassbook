import Foundation
import Testing
@testable import GamePassbook

struct PlaytimeSyncPolicyTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func autoSyncsWhenNeverSynced() {
        #expect(PlaytimeSyncPolicy.shouldAutoSync(lastSync: nil, now: now))
    }

    @Test func autoSyncWaitsSixHours() {
        #expect(!PlaytimeSyncPolicy.shouldAutoSync(lastSync: now.addingTimeInterval(-5 * 3600), now: now))
        #expect(!PlaytimeSyncPolicy.shouldAutoSync(lastSync: now.addingTimeInterval(-(6 * 3600 - 1)), now: now))
        #expect(PlaytimeSyncPolicy.shouldAutoSync(lastSync: now.addingTimeInterval(-6 * 3600), now: now))
        #expect(PlaytimeSyncPolicy.shouldAutoSync(lastSync: now.addingTimeInterval(-30 * 3600), now: now))
    }

    @Test func autoSyncsWhenClockMovedBackwards() {
        #expect(PlaytimeSyncPolicy.shouldAutoSync(lastSync: now.addingTimeInterval(3600), now: now))
    }

    @Test func manualSyncAllowedWhenNeverSynced() {
        #expect(PlaytimeSyncPolicy.manualCooldownRemaining(lastSync: nil, now: now) == nil)
    }

    @Test func manualSyncHasTenMinuteCooldown() {
        // Date 運算有極小的浮點誤差，所以比較時允許 1 毫秒的差距
        let remaining = PlaytimeSyncPolicy.manualCooldownRemaining(lastSync: now.addingTimeInterval(-4 * 60), now: now)
        #expect(abs((remaining ?? 0) - 6 * 60) < 0.001)
        #expect(PlaytimeSyncPolicy.manualCooldownRemaining(lastSync: now.addingTimeInterval(-10 * 60), now: now) == nil)
        #expect(PlaytimeSyncPolicy.manualCooldownRemaining(lastSync: now.addingTimeInterval(-60 * 60), now: now) == nil)
    }

    @Test func manualSyncAllowedWhenLastSyncIsInTheFuture() {
        #expect(PlaytimeSyncPolicy.manualCooldownRemaining(lastSync: now.addingTimeInterval(120), now: now) == nil)
    }
}

struct PlaytimeMergeTests {
    private func record(appID: Int?, hours: Double?, fromSteam: Bool, name: String = "Game") -> OwnedGameRecord {
        let date = Date(timeIntervalSince1970: 0)
        return OwnedGameRecord(
            id: UUID(), appID: appID, name: name, headerImageURL: nil, originalPrice: 100, genres: [],
            purchasePrice: 50, purchaseDate: date, playtimeHours: hours, playtimeFromSteam: fromSteam,
            note: nil, createdAt: date, updatedAt: date
        )
    }

    private func steam(_ appID: Int, minutes: Int, name: String = "Game") -> SteamOwnedGame {
        SteamOwnedGame(appID: appID, name: name, playtimeMinutes: minutes, iconURL: nil)
    }

    @Test func convertsMinutesToRoundedHours() {
        #expect(PlaytimeMerge.hours(fromMinutes: 3_720) == 62)
        #expect(PlaytimeMerge.hours(fromMinutes: 95) == 1.6)
        #expect(PlaytimeMerge.hours(fromMinutes: 0) == 0)
    }

    @Test func fillsEmptyPlaytime() {
        let game = record(appID: 10, hours: nil, fromSteam: false)
        #expect(PlaytimeMerge.updates(library: [game], steam: [steam(10, minutes: 120)]) == [.init(id: game.id, hours: 2)])
    }

    @Test func overwritesPlaytimeThatCameFromSteam() {
        let game = record(appID: 10, hours: 2, fromSteam: true)
        #expect(PlaytimeMerge.updates(library: [game], steam: [steam(10, minutes: 300)]) == [.init(id: game.id, hours: 5)])
    }

    @Test func keepsPlaytimeTheUserEnteredByHand() {
        let game = record(appID: 10, hours: 40, fromSteam: false)
        #expect(PlaytimeMerge.updates(library: [game], steam: [steam(10, minutes: 300)]).isEmpty)
    }

    @Test func skipsWhenSteamValueIsUnchanged() {
        let game = record(appID: 10, hours: 5, fromSteam: true)
        #expect(PlaytimeMerge.updates(library: [game], steam: [steam(10, minutes: 300)]).isEmpty)
    }

    @Test func ignoresGamesWithoutAppIDOrNotOnSteam() {
        let manual = record(appID: nil, hours: nil, fromSteam: false)
        let other = record(appID: 99, hours: nil, fromSteam: false)
        #expect(PlaytimeMerge.updates(library: [manual, other], steam: [steam(10, minutes: 60)]).isEmpty)
    }

    @Test func importCandidatesExcludeOwnedGamesAndSortByPlaytime() {
        let library = [record(appID: 1, hours: nil, fromSteam: false)]
        let candidates = PlaytimeMerge.importCandidates(
            library: library,
            steam: [steam(1, minutes: 999, name: "Owned"), steam(2, minutes: 10, name: "B"), steam(3, minutes: 500, name: "C"), steam(4, minutes: 10, name: "A")]
        )
        #expect(candidates.map(\.appID) == [3, 4, 2])
    }

    @Test func importedRecordUsesCatalogData() {
        let catalog = CatalogGame(
            appID: 1145360, name: "Hades", headerImage: "https://example.com/h.jpg", originalPrice: 468,
            isFree: false, genres: ["Action"], developers: [], releaseDate: nil
        )
        let date = Date(timeIntervalSince1970: 1_000)
        let record = PlaytimeMerge.importedRecord(
            steam: steam(1145360, minutes: 3720, name: "Hades (Steam)"),
            catalog: catalog, purchasePrice: 187, purchaseDate: date
        )
        #expect(record.name == "Hades")
        #expect(record.headerImageURL == "https://example.com/h.jpg")
        #expect(record.originalPrice == 468)
        #expect(record.purchasePrice == 187)
        #expect(record.genres == ["Action"])
        #expect(record.purchaseDate == date)
        #expect(record.playtimeHours == 62)
        #expect(record.playtimeFromSteam)
    }

    @Test func importedRecordFallsBackToSteamName() {
        let record = PlaytimeMerge.importedRecord(
            steam: steam(42, minutes: 30, name: "Delisted Game"),
            catalog: nil, purchasePrice: 120, purchaseDate: .now
        )
        #expect(record.name == "Delisted Game")
        #expect(record.originalPrice == 120)
        #expect(record.headerImageURL == nil)
        #expect(record.playtimeHours == 0.5)
    }

    @Test func importedRecordNeverHasOriginalPriceBelowPurchasePrice() {
        // 共用資料的原價可能是 0（後來改成免費），購買金額較高時原價至少等於購買金額
        let catalog = CatalogGame(
            appID: 1, name: "Now Free", headerImage: nil, originalPrice: 0,
            isFree: true, genres: [], developers: [], releaseDate: nil
        )
        let record = PlaytimeMerge.importedRecord(steam: steam(1, minutes: 0), catalog: catalog, purchasePrice: 300, purchaseDate: .now)
        #expect(record.originalPrice == 300)
    }
}
