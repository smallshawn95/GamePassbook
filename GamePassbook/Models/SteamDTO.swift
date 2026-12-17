import Foundation

/// Steam 商店 API 的 JSON 結構。只宣告用得到的欄位，其他欄位解碼時會忽略。
enum SteamDTO {
    // MARK: storesearch

    /// GET https://store.steampowered.com/api/storesearch/?term=…&l=tchinese&cc=tw
    struct SearchResponse: Decodable, Sendable {
        var total: Int
        var items: [SearchItem]
    }

    struct SearchItem: Decodable, Sendable {
        var type: String
        var name: String
        var id: Int
        var price: Price?
        var tinyImage: String?

        enum CodingKeys: String, CodingKey {
            case type, name, id, price
            case tinyImage = "tiny_image"
        }
    }

    /// 單位是「分」：40800 代表 NT$408
    struct Price: Decodable, Sendable {
        var currency: String
        var initial: Int
        var final: Int
    }

    // MARK: appdetails

    /// GET https://store.steampowered.com/api/appdetails?appids=…&cc=tw&l=tchinese
    /// 回傳格式是 `{ "<appID>": { "success": true, "data": {…} } }`
    struct AppDetailsEnvelope: Decodable, Sendable {
        var success: Bool
        var data: AppDetails?
    }

    struct AppDetails: Decodable, Sendable {
        var type: String
        var name: String
        var steamAppID: Int
        var isFree: Bool
        var headerImage: String?
        var developers: [String]?
        /// 免費遊戲、還沒發售或鎖區的遊戲沒有這個欄位
        var priceOverview: PriceOverview?
        var genres: [Genre]?
        var releaseDate: ReleaseDate?

        enum CodingKeys: String, CodingKey {
            case type, name, developers, genres
            case steamAppID = "steam_appid"
            case isFree = "is_free"
            case headerImage = "header_image"
            case priceOverview = "price_overview"
            case releaseDate = "release_date"
        }
    }

    /// initial、final 的單位都是「分」
    struct PriceOverview: Decodable, Sendable {
        var currency: String
        var initial: Int
        var final: Int
        var discountPercent: Int?

        enum CodingKeys: String, CodingKey {
            case currency, initial, final
            case discountPercent = "discount_percent"
        }
    }

    struct Genre: Decodable, Sendable {
        var description: String
    }

    struct ReleaseDate: Decodable, Sendable {
        var comingSoon: Bool?
        var date: String?

        enum CodingKeys: String, CodingKey {
            case date
            case comingSoon = "coming_soon"
        }
    }
}

/// 把 Steam 的 JSON 轉成 App 用的型別（純函式，方便測試）
enum SteamStoreParser {
    /// Steam 的價格單位是「分」，換成台幣整數元（四捨五入）
    static func dollars(fromCents cents: Int) -> Int {
        Int((Double(cents) / 100).rounded())
    }

    static func searchResults(from data: Data) throws -> [CatalogSearchResult] {
        let response = try JSONDecoder().decode(SteamDTO.SearchResponse.self, from: data)
        return response.items
            .filter { $0.type == "app" }
            .map { item in
                CatalogSearchResult(
                    appID: item.id,
                    name: item.name,
                    imageURL: item.tinyImage.flatMap(URL.init(string:)),
                    price: item.price.map { dollars(fromCents: $0.final) },
                    source: .steam
                )
            }
    }

    /// appID 查不到（success 為 false 或沒有 data）時丟出 notFound
    static func catalogGame(from data: Data, appID: Int) throws -> CatalogGame {
        let envelopes = try JSONDecoder().decode([String: SteamDTO.AppDetailsEnvelope].self, from: data)
        guard let envelope = envelopes[String(appID)], envelope.success, let details = envelope.data else {
            throw ServiceError.notFound
        }
        return CatalogGame(
            appID: details.steamAppID,
            name: details.name,
            headerImage: details.headerImage,
            originalPrice: details.priceOverview.map { dollars(fromCents: $0.initial) } ?? 0,
            isFree: details.isFree,
            genres: details.genres?.map(\.description) ?? [],
            developers: details.developers ?? [],
            releaseDate: details.releaseDate?.date
        )
    }
}
