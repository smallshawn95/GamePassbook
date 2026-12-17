import Foundation
import Testing
@testable import GamePassbook

struct LibraryMergeTests {
    private let base = Date(timeIntervalSince1970: 1_700_000_000)

    private func record(
        id: UUID = UUID(),
        appID: Int? = nil,
        name: String = "Game",
        price: Int = 100,
        createdOffset: TimeInterval = 0,
        updatedOffset: TimeInterval = 0
    ) -> OwnedGameRecord {
        OwnedGameRecord(
            id: id, appID: appID, name: name, headerImageURL: nil, originalPrice: 200, genres: [],
            purchasePrice: price, purchaseDate: base, playtimeHours: nil, playtimeFromSteam: false, note: nil,
            createdAt: base.addingTimeInterval(createdOffset), updatedAt: base.addingTimeInterval(updatedOffset)
        )
    }

    @Test func bothEmptyGivesEmptyPlan() {
        #expect(LibraryMerge.plan(local: [], remote: []).isEmpty)
    }

    @Test func localOnlyRecordsAreUploaded() {
        let local = record(name: "Guest game")
        let plan = LibraryMerge.plan(local: [local], remote: [])
        #expect(plan.remoteUpserts == [local])
        #expect(plan.localUpserts.isEmpty)
        #expect(plan.localDeletes.isEmpty)
    }

    @Test func remoteOnlyRecordsAreRestoredLocally() {
        let remote = [record(name: "A", createdOffset: 10), record(name: "B", createdOffset: 0)]
        let plan = LibraryMerge.plan(local: [], remote: remote)
        // 依建立時間排序，結果固定
        #expect(plan.localUpserts.map(\.name) == ["B", "A"])
        #expect(plan.remoteUpserts.isEmpty)
    }

    @Test func sameIDKeepsNewerRemote() {
        let id = UUID()
        let local = record(id: id, price: 100, updatedOffset: 0)
        let remote = record(id: id, price: 80, updatedOffset: 60)
        let plan = LibraryMerge.plan(local: [local], remote: [remote])
        #expect(plan.localUpserts == [remote])
        #expect(plan.remoteUpserts.isEmpty)
    }

    @Test func sameIDKeepsNewerLocal() {
        let id = UUID()
        let local = record(id: id, price: 100, updatedOffset: 60)
        let remote = record(id: id, price: 80, updatedOffset: 0)
        let plan = LibraryMerge.plan(local: [local], remote: [remote])
        #expect(plan.remoteUpserts == [local])
        #expect(plan.localUpserts.isEmpty)
    }

    @Test func identicalTimestampsNeedNoChanges() {
        let id = UUID()
        let plan = LibraryMerge.plan(local: [record(id: id)], remote: [record(id: id)])
        #expect(plan.isEmpty)
    }

    @Test func sameSteamGameWithNewerRemoteReplacesLocalCopy() {
        let local = record(appID: 1145360, price: 300, updatedOffset: 0)
        let remote = record(appID: 1145360, price: 163, updatedOffset: 60)
        let plan = LibraryMerge.plan(local: [local], remote: [remote])
        #expect(plan.localDeletes == [local.id])
        #expect(plan.localUpserts == [remote])
        #expect(plan.remoteUpserts.isEmpty)
    }

    @Test func sameSteamGameWithNewerLocalKeepsRemoteID() throws {
        let local = record(appID: 1145360, price: 300, createdOffset: 5, updatedOffset: 60)
        let remote = record(appID: 1145360, price: 163, createdOffset: 0, updatedOffset: 0)
        let plan = LibraryMerge.plan(local: [local], remote: [remote])

        #expect(plan.localDeletes == [local.id])
        let merged = try #require(plan.localUpserts.first)
        #expect(merged.id == remote.id)
        #expect(merged.purchasePrice == 300)
        #expect(merged.createdAt == remote.createdAt)
        #expect(plan.remoteUpserts == [merged])
    }

    @Test func manualEntriesWithoutAppIDAreNeverMatched() {
        let local = record(appID: nil, name: "Manual")
        let remote = record(appID: nil, name: "Manual")
        let plan = LibraryMerge.plan(local: [local], remote: [remote])
        #expect(plan.localDeletes.isEmpty)
        #expect(plan.remoteUpserts == [local])
        #expect(plan.localUpserts == [remote])
    }

    @Test func mixedLibraryProducesEveryKindOfChange() {
        let shared = UUID()
        let localOnly = record(name: "Local only")
        let remoteOnly = record(name: "Remote only")
        let localNewer = record(id: shared, updatedOffset: 10)
        let remoteOlder = record(id: shared, updatedOffset: 0)

        let plan = LibraryMerge.plan(local: [localOnly, localNewer], remote: [remoteOnly, remoteOlder])
        #expect(Set(plan.remoteUpserts) == [localOnly, localNewer])
        #expect(plan.localUpserts == [remoteOnly])
        #expect(plan.localDeletes.isEmpty)
    }
}
