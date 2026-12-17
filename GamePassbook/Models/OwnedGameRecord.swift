import Foundation

/// 收藏庫一筆紀錄的值型別版本，用來跨 actor 傳遞和上傳到 Firestore
/// `users/{uid}/library/{id}`。SwiftData 的 @Model 不是 Sendable，所以同步時一律轉成這個型別。
struct OwnedGameRecord: Codable, Hashable, Sendable, Identifiable {
    var id: UUID
    var appID: Int?
    var name: String
    var headerImageURL: String?
    var originalPrice: Int
    var genres: [String]
    var purchasePrice: Int
    var purchaseDate: Date
    var playtimeHours: Double?
    var playtimeFromSteam: Bool
    var note: String?
    var createdAt: Date
    var updatedAt: Date
}
