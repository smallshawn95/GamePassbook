import Foundation
import Testing
@testable import GamePassbook

struct AIQuickAddTests {
    private func result(_ appID: Int, _ name: String) -> CatalogSearchResult {
        CatalogSearchResult(appID: appID, name: name, imageURL: nil, price: nil, source: .catalog)
    }

    private func catalog(original: Int, isFree: Bool = false) -> CatalogGame {
        CatalogGame(
            appID: 1145360, name: "Hades", headerImage: "https://example.com/h.jpg", originalPrice: original,
            isFree: isFree, genres: ["動作"], developers: [], releaseDate: nil
        )
    }

    @Test func normalizeIgnoresCaseSpacesAndPunctuation() {
        #expect(AIQuickAdd.normalize("Baldur's Gate 3") == AIQuickAdd.normalize("baldurs  gate 3"))
        #expect(AIQuickAdd.normalize("ELDEN RING") == "eldenring")
    }

    @Test func prefersExactMatch() {
        let results = [result(1, "Hades II"), result(2, "Hades"), result(3, "Hadestown")]
        #expect(AIQuickAdd.bestMatch(for: "hades", in: results)?.appID == 2)
    }

    @Test func prefersShortestPrefixMatch() {
        let results = [result(1, "Portal 2 - Soundtrack"), result(2, "Portal 2"), result(3, "Aperture Desk Job")]
        #expect(AIQuickAdd.bestMatch(for: "Portal", in: results)?.appID == 2)
    }

    @Test func fallsBackToFirstResult() {
        let results = [result(1, "Celeste Classic"), result(2, "Farewell")]
        #expect(AIQuickAdd.bestMatch(for: "蔚藍", in: results)?.appID == 1)
    }

    @Test func noMatchWithoutResults() {
        #expect(AIQuickAdd.bestMatch(for: "Hades", in: []) == nil)
    }

    @Test func recordUsesCatalogData() {
        let date = Date(timeIntervalSince1970: 1_000)
        let record = AIQuickAdd.record(name: "哈迪斯", catalog: catalog(original: 468), purchasePrice: 90, purchaseDate: date)
        #expect(record.appID == 1145360)
        #expect(record.name == "Hades")
        #expect(record.originalPrice == 468)
        #expect(record.purchasePrice == 90)
        #expect(record.purchaseDate == date)
        #expect(record.genres == ["動作"])
        #expect(record.playtimeHours == nil)
        #expect(!record.playtimeFromSteam)
    }

    @Test func recordWithoutCatalogIsManualEntry() {
        let record = AIQuickAdd.record(name: "Indie Gem", catalog: nil, purchasePrice: 150, purchaseDate: .now)
        #expect(record.appID == nil)
        #expect(record.name == "Indie Gem")
        #expect(record.originalPrice == 150)
    }

    @Test func unknownCatalogPriceFallsBackToPurchasePrice() {
        // 付費遊戲但 Steam 沒給價格時原價是 0，不能讓原價比購買金額低
        let record = AIQuickAdd.record(name: "Hades", catalog: catalog(original: 0), purchasePrice: 300, purchaseDate: .now)
        #expect(record.originalPrice == 300)
    }

    @Test func freeGameKeepsZeroOriginalPrice() {
        let record = AIQuickAdd.record(name: "Hades", catalog: catalog(original: 0, isFree: true), purchasePrice: 0, purchaseDate: .now)
        #expect(record.originalPrice == 0)
    }
}

/// 可以指定每個來源成功或失敗的假遊戲資料服務
private struct StubCatalog: GameCatalogServicing {
    var catalogResults: [CatalogSearchResult]?
    var steamResults: [CatalogSearchResult]?
    var detailsFail = false

    func searchCatalog(prefix: String) async throws -> [CatalogSearchResult] {
        guard let catalogResults else { throw ServiceError.network }
        return catalogResults
    }

    func searchSteam(term: String) async throws -> [CatalogSearchResult] {
        guard let steamResults else { throw ServiceError.network }
        return steamResults
    }

    func game(appID: Int) async throws -> CatalogGame {
        if detailsFail { throw ServiceError.network }
        return CatalogGame(
            appID: appID, name: "Game \(appID)", headerImage: nil, originalPrice: 100,
            isFree: false, genres: [], developers: [], releaseDate: nil
        )
    }
}

struct AIQuickAddResolveTests {
    private func result(_ appID: Int, _ name: String) -> CatalogSearchResult {
        CatalogSearchResult(appID: appID, name: name, imageURL: nil, price: 90, source: .steam)
    }

    private func appID(_ resolution: AIQuickAddModel.Resolution) -> Int? {
        if case .found(let game, _) = resolution { game.appID } else { nil }
    }

    @Test func exactCatalogMatchSkipsSteam() async {
        // Steam 失敗也沒關係，因為共用資料已經完全對上
        let stub = StubCatalog(catalogResults: [result(1, "Hades")], steamResults: nil)
        #expect(appID(await AIQuickAddModel.resolve(name: "Hades", catalog: stub)) == 1)
    }

    @Test func fallsBackToSteam() async {
        let stub = StubCatalog(catalogResults: [], steamResults: [result(2, "Hades")])
        #expect(appID(await AIQuickAddModel.resolve(name: "Hades", catalog: stub)) == 2)
    }

    @Test func notFoundWhenBothSourcesAnswerEmpty() async {
        let stub = StubCatalog(catalogResults: [], steamResults: [])
        guard case .notFound = await AIQuickAddModel.resolve(name: "Nothing", catalog: stub) else {
            Issue.record("應該是找不到")
            return
        }
    }

    @Test func failedWhenOfflineInsteadOfNotFound() async {
        let stub = StubCatalog(catalogResults: nil, steamResults: nil)
        guard case .failed = await AIQuickAddModel.resolve(name: "Hades", catalog: stub) else {
            Issue.record("沒有網路時應該是搜尋失敗，不是找不到")
            return
        }
    }

    @Test func failedWhenSteamFailsAndCatalogIsEmpty() async {
        let stub = StubCatalog(catalogResults: [], steamResults: nil)
        guard case .failed = await AIQuickAddModel.resolve(name: "Hades", catalog: stub) else {
            Issue.record("Steam 失敗時不能判定為找不到")
            return
        }
    }

    @Test func keepsCatalogGuessWhenSteamFails() async {
        let stub = StubCatalog(catalogResults: [result(3, "Hades II")], steamResults: nil)
        #expect(appID(await AIQuickAddModel.resolve(name: "Hades", catalog: stub)) == 3)
    }

    @Test func failedWhenDetailsFail() async {
        let stub = StubCatalog(catalogResults: [result(1, "Hades")], steamResults: [], detailsFail: true)
        guard case .failed = await AIQuickAddModel.resolve(name: "Hades", catalog: stub) else {
            Issue.record("取得詳細資料失敗應該是搜尋失敗")
            return
        }
    }
}
