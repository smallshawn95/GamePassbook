import Foundation

/// 示範模式的遊戲資料：不用 Firestore，查過的遊戲快取在記憶體。
/// Steam 商店 API 是公開的，所以搜尋和 appdetails 在階段 2 會直接呼叫正式 API。
actor LocalGameCatalogService: GameCatalogServicing {
    private var cache: [Int: CatalogGame] = [:]

    func searchCatalog(prefix: String) async throws -> [CatalogSearchResult] {
        let key = prefix.lowercased().trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else { return [] }
        return cache.values
            .filter { $0.name.lowercased().hasPrefix(key) }
            .sorted { $0.name < $1.name }
            .prefix(20)
            .map { CatalogSearchResult(appID: $0.appID, name: $0.name, imageURL: $0.headerImageURL, price: $0.originalPrice, source: .catalog) }
    }

    func searchSteam(term: String) async throws -> [CatalogSearchResult] {
        []
    }

    func game(appID: Int) async throws -> CatalogGame {
        if let cached = cache[appID] { return cached }
        throw ServiceError.notFound
    }
}
