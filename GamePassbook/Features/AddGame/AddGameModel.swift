import Foundation
import Observation

/// 新增遊戲的搜尋流程：
/// 1. 輸入關鍵字後先查共用資料（Firestore；示範模式是記憶體快取）
/// 2. 按「在 Steam 搜尋更多」才呼叫 storesearch
/// 3. 選定遊戲後取得完整資料（共用資料沒有才呼叫 appdetails），再進入購買表單
@MainActor
@Observable
final class AddGameModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    struct Selection: Identifiable, Hashable {
        let game: CatalogGame
        /// storesearch 給的目前售價，帶入購買金額當預設值
        let suggestedPrice: Int?
        var id: Int { game.appID }
    }

    private let catalog: any GameCatalogServicing

    var query = ""
    private(set) var catalogResults: [CatalogSearchResult] = []
    private(set) var catalogPhase: Phase = .idle
    private(set) var steamResults: [CatalogSearchResult] = []
    /// idle 代表還沒按「在 Steam 搜尋更多」
    private(set) var steamPhase: Phase = .idle
    private(set) var loadingAppID: Int?
    var selection: Selection?
    var errorMessage: String?

    init(catalog: any GameCatalogServicing) {
        self.catalog = catalog
    }

    var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// 由畫面的 `.task(id: query)` 呼叫；輸入改變時前一次的 task 會被取消，等於自動 debounce
    func queryChanged() async {
        steamResults = []
        steamPhase = .idle
        let term = trimmedQuery
        guard !term.isEmpty else {
            catalogResults = []
            catalogPhase = .idle
            return
        }
        do {
            try await Task.sleep(for: .milliseconds(300))
            catalogPhase = .loading
            let results = try await catalog.searchCatalog(prefix: term)
            try Task.checkCancellation()
            catalogResults = results
            catalogPhase = .loaded
        } catch is CancellationError {
            // 使用者還在打字
        } catch {
            catalogResults = []
            catalogPhase = .failed(error.localizedDescription)
        }
    }

    func searchSteam() async {
        let term = trimmedQuery
        guard !term.isEmpty else { return }
        steamPhase = .loading
        do {
            let results = try await catalog.searchSteam(term: term)
            guard term == trimmedQuery else { return }
            // 共用資料已經列出的就不重複顯示
            let known = Set(catalogResults.map(\.appID))
            steamResults = results.filter { !known.contains($0.appID) }
            steamPhase = .loaded
        } catch is CancellationError {
            steamPhase = .idle
        } catch {
            steamPhase = .failed(error.localizedDescription)
        }
    }

    func select(_ result: CatalogSearchResult) async {
        guard loadingAppID == nil else { return }
        loadingAppID = result.appID
        defer { loadingAppID = nil }
        do {
            let game = try await catalog.game(appID: result.appID)
            selection = Selection(game: game, suggestedPrice: result.price)
        } catch is CancellationError {
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
