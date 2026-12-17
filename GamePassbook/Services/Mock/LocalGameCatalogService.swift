import Foundation

/// 示範模式的遊戲資料：不用 Firestore，直接呼叫 Steam 商店的公開 API，
/// 查過的遊戲快取在記憶體，模擬「共用資料」的效果。
actor LocalGameCatalogService: GameCatalogServicing {
    private let store: SteamStoreService
    private var cache: [Int: CatalogGame] = [:]

    init(store: SteamStoreService = SteamStoreService()) {
        self.store = store
    }

    func searchCatalog(prefix: String) async throws -> [CatalogSearchResult] {
        let key = prefix.lowercased().trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else { return [] }
        return cache.values
            .filter { $0.name.lowercased().hasPrefix(key) }
            .sorted { $0.name < $1.name }
            .prefix(20)
            .map { CatalogSearchResult(appID: $0.appID, name: $0.name, imageURL: $0.headerImageURL, price: nil, source: .catalog) }
    }

    func searchSteam(term: String) async throws -> [CatalogSearchResult] {
        try await store.search(term: term)
    }

    func game(appID: Int) async throws -> CatalogGame {
        if let cached = cache[appID] { return cached }
        let game = try await store.appDetails(appID: appID)
        cache[appID] = game
        return game
    }
}
