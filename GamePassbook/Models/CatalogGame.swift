import Foundation

/// 所有人共用的遊戲資料，對應 Firestore `games/{appID}`。
struct CatalogGame: Codable, Hashable, Sendable, Identifiable {
    var appID: Int
    var name: String
    var headerImage: String?
    /// 台幣整數元；免費遊戲為 0
    var originalPrice: Int
    var isFree: Bool
    var genres: [String]
    var developers: [String]
    var releaseDate: String?

    var id: Int { appID }

    var headerImageURL: URL? { headerImage.flatMap(URL.init(string:)) }

    /// 付費遊戲但 Steam 沒有提供價格（還沒發售、鎖區）時，原價存成 0，由使用者自己填
    var hasKnownPrice: Bool { isFree || originalPrice > 0 }
}

/// 搜尋結果的一列。可能來自 Firestore 共用資料，也可能來自 Steam storesearch。
struct CatalogSearchResult: Hashable, Sendable, Identifiable {
    enum Source: Sendable { case catalog, steam }

    var appID: Int
    var name: String
    var imageURL: URL?
    /// storesearch 的價格只是參考，正式價格以 appdetails 為準
    var price: Int?
    var source: Source

    var id: Int { appID }
}
