import Foundation

/// 遊戲資料來源。正式版先查 Firestore 共用資料，沒有才呼叫 Steam 商店 API 再寫回去。
protocol GameCatalogServicing: Sendable {
    /// 在共用資料裡用名稱前綴搜尋，最多 20 筆
    func searchCatalog(prefix: String) async throws -> [CatalogSearchResult]
    /// 呼叫 Steam storesearch
    func searchSteam(term: String) async throws -> [CatalogSearchResult]
    /// 取得一款遊戲的完整資料（名稱、封面、原價、類型）
    func game(appID: Int) async throws -> CatalogGame
}
