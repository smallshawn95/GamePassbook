import Foundation

/// 一句話新增的純函式部分（方便測試）
enum AIQuickAdd {
    /// 名稱比對時忽略大小寫、空白和標點（"Baldur's Gate 3" 和 "baldurs gate 3" 視為相同）
    static func normalize(_ name: String) -> String {
        name.lowercased().filter { $0.isLetter || $0.isNumber }
    }

    /// 從搜尋結果挑出最符合的一筆：
    /// 1. 名稱完全相同 2. 以 AI 給的名稱開頭的最短名稱（"Hades" 先選 "Hades" 而不是 "Hades II"）3. 第一筆
    static func bestMatch(for name: String, in results: [CatalogSearchResult]) -> CatalogSearchResult? {
        let target = normalize(name)
        guard !target.isEmpty else { return results.first }
        if let exact = results.first(where: { normalize($0.name) == target }) {
            return exact
        }
        let prefixed = results.filter { normalize($0.name).hasPrefix(target) }
        if let shortest = prefixed.min(by: { normalize($0.name).count < normalize($1.name).count }) {
            return shortest
        }
        return results.first
    }

    /// 組出要存檔的紀錄。找得到共用資料就用它的名稱、封面、原價和類型；找不到就當手動輸入，原價等於購買金額。
    static func record(
        name: String,
        catalog: CatalogGame?,
        purchasePrice: Int,
        purchaseDate: Date,
        now: Date = .now
    ) -> OwnedGameRecord {
        let originalPrice: Int = if let catalog, catalog.hasKnownPrice {
            max(catalog.originalPrice, purchasePrice)
        } else {
            purchasePrice
        }
        return OwnedGameRecord(
            id: UUID(),
            appID: catalog?.appID,
            name: String((catalog?.name ?? name).prefix(GameDraft.maxNameLength)),
            headerImageURL: catalog?.headerImage,
            originalPrice: originalPrice,
            genres: catalog?.genres ?? [],
            purchasePrice: purchasePrice,
            purchaseDate: purchaseDate,
            playtimeHours: nil,
            playtimeFromSteam: false,
            note: nil,
            createdAt: now,
            updatedAt: now
        )
    }
}
