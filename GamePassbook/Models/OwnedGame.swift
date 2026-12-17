import Foundation
import SwiftData

/// 收藏庫裡的一筆購買紀錄。
/// 遊戲資料（名稱、封面、原價、類型）在新增時從共用資料複製一份，離線也能顯示和統計。
/// 同一款遊戲可以有多筆紀錄（例如送禮），所以 appID 不是唯一值。
@Model
final class OwnedGame {
    @Attribute(.unique) var id: UUID
    /// 手動輸入的遊戲為 nil
    var appID: Int?
    var name: String
    var headerImageURL: String?
    /// 台幣整數元；免費遊戲為 0
    var originalPrice: Int
    var genres: [String]
    /// 使用者輸入的實際購買金額
    var purchasePrice: Int
    var purchaseDate: Date
    var playtimeHours: Double?
    /// true：時數由 Steam 同步；使用者手動修改後改回 false
    var playtimeFromSteam: Bool
    var note: String?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        appID: Int? = nil,
        name: String,
        headerImageURL: String? = nil,
        originalPrice: Int,
        genres: [String] = [],
        purchasePrice: Int,
        purchaseDate: Date = .now,
        playtimeHours: Double? = nil,
        playtimeFromSteam: Bool = false,
        note: String? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.appID = appID
        self.name = name
        self.headerImageURL = headerImageURL
        self.originalPrice = originalPrice
        self.genres = genres
        self.purchasePrice = purchasePrice
        self.purchaseDate = purchaseDate
        self.playtimeHours = playtimeHours
        self.playtimeFromSteam = playtimeFromSteam
        self.note = note
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

extension OwnedGame {
    /// 省下的金額；買貴了不算負數
    var savedAmount: Int { max(originalPrice - purchasePrice, 0) }

    /// 折扣比例（0.3 代表打七折）；原價為 0 時沒有意義
    var discountRate: Double? {
        guard originalPrice > 0 else { return nil }
        return max(1 - Double(purchasePrice) / Double(originalPrice), 0)
    }

    /// 每小時成本；沒有填時數或時數為 0 時為 nil
    var costPerHour: Double? {
        guard let playtimeHours, playtimeHours > 0 else { return nil }
        return Double(purchasePrice) / playtimeHours
    }

    var headerURL: URL? { headerImageURL.flatMap(URL.init(string:)) }

    /// 轉成可以跨 actor 傳遞、上傳到 Firestore 的值型別
    var record: OwnedGameRecord {
        OwnedGameRecord(
            id: id, appID: appID, name: name, headerImageURL: headerImageURL,
            originalPrice: originalPrice, genres: genres, purchasePrice: purchasePrice,
            purchaseDate: purchaseDate, playtimeHours: playtimeHours,
            playtimeFromSteam: playtimeFromSteam, note: note,
            createdAt: createdAt, updatedAt: updatedAt
        )
    }

    convenience init(record: OwnedGameRecord) {
        self.init(
            id: record.id, appID: record.appID, name: record.name,
            headerImageURL: record.headerImageURL, originalPrice: record.originalPrice,
            genres: record.genres, purchasePrice: record.purchasePrice,
            purchaseDate: record.purchaseDate, playtimeHours: record.playtimeHours,
            playtimeFromSteam: record.playtimeFromSteam, note: record.note,
            createdAt: record.createdAt, updatedAt: record.updatedAt
        )
    }

    /// 用雲端的資料覆蓋本機（id 不變）
    func apply(_ record: OwnedGameRecord) {
        appID = record.appID
        name = record.name
        headerImageURL = record.headerImageURL
        originalPrice = record.originalPrice
        genres = record.genres
        purchasePrice = record.purchasePrice
        purchaseDate = record.purchaseDate
        playtimeHours = record.playtimeHours
        playtimeFromSteam = record.playtimeFromSteam
        note = record.note
        createdAt = record.createdAt
        updatedAt = record.updatedAt
    }
}
