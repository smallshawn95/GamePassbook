import Foundation

/// AI 從一句話裡解析出來的一筆購買
struct ParsedPurchase: Codable, Hashable, Sendable {
    var name: String
    /// 台幣整數元；句子沒提到價格時為 nil
    var price: Int?
    var date: Date?
}

/// 送給 AI 做消費分析的摘要（不送完整清單）
struct SpendingSummary: Codable, Hashable, Sendable {
    struct MonthlySpending: Codable, Hashable, Sendable {
        var month: String   // yyyy-MM
        var amount: Int
    }

    struct GenreShare: Codable, Hashable, Sendable {
        var genre: String
        var count: Int
        var amount: Int
    }

    struct CostPerHour: Codable, Hashable, Sendable {
        var name: String
        var costPerHour: Double
    }

    var gameCount: Int
    var totalSpent: Int
    var totalValue: Int
    var totalSaved: Int
    var averageDiscount: Double
    var genres: [GenreShare]
    var monthly: [MonthlySpending]
    var bestValue: [CostPerHour]
    var worstValue: [CostPerHour]
}
