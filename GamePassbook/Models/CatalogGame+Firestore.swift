import Foundation

/// CatalogGame 和 Firestore `games/{appID}` 文件之間的轉換。
/// 用字典而不是 Codable，避免依賴 Firestore 的 property wrapper，也方便單元測試。
extension CatalogGame {
    static let collection = "games"

    /// 要寫入的欄位；createdAt（server timestamp）和 createdBy 由服務補上
    var firestoreFields: [String: Any] {
        var fields: [String: Any] = [
            "name": name,
            "nameLower": name.lowercased(),
            "originalPrice": originalPrice,
            "isFree": isFree,
            "genres": genres,
            "developers": developers,
        ]
        if let headerImage { fields["headerImage"] = headerImage }
        if let releaseDate { fields["releaseDate"] = releaseDate }
        return fields
    }

    /// 欄位缺少或型別不對時回傳 nil（文件可能是舊版或被手動改過）
    init?(appID: Int, firestoreData data: [String: Any]) {
        guard let name = data["name"] as? String,
              let price = (data["originalPrice"] as? NSNumber)?.intValue
        else { return nil }
        self.init(
            appID: appID,
            name: name,
            headerImage: data["headerImage"] as? String,
            originalPrice: price,
            isFree: data["isFree"] as? Bool ?? (price == 0),
            genres: data["genres"] as? [String] ?? [],
            developers: data["developers"] as? [String] ?? [],
            releaseDate: data["releaseDate"] as? String
        )
    }
}
