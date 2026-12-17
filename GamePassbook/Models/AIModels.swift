import Foundation

/// AI 從一句話裡解析出來的一筆購買
struct ParsedPurchase: Codable, Hashable, Sendable {
    var name: String
    /// 台幣整數元；句子沒提到價格時為 nil
    var price: Int?
    /// 句子沒提到日期時為 nil（畫面上當成今天）
    var date: Date?
}

/// AI 回覆用的語言，跟著 App 目前的語言
enum AIResponseLanguage: String, Sendable {
    case traditionalChinese = "zh-Hant"
    case english = "en"

    /// App 實際使用的語言（使用者可以在系統設定裡單獨指定這個 App 的語言）
    static var current: AIResponseLanguage {
        from(preferredLocalization: Bundle.main.preferredLocalizations.first)
    }

    static func from(preferredLocalization: String?) -> AIResponseLanguage {
        guard let preferredLocalization else { return .traditionalChinese }
        return preferredLocalization.hasPrefix("zh") ? .traditionalChinese : .english
    }

    /// 放進提示詞裡的語言描述
    var promptName: String {
        switch self {
        case .traditionalChinese: "Traditional Chinese as used in Taiwan (繁體中文)"
        case .english: "English"
        }
    }
}

/// 送給 AI 做消費分析的摘要（只有統計數字，不送完整清單）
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
        var purchasePrice: Int
        var hours: Double
        var costPerHour: Double
    }

    var gameCount: Int
    var totalSpent: Int
    var totalValue: Int
    var totalSaved: Int
    /// 平均折扣（百分比整數）；收藏庫全是免費遊戲時為 nil
    var averageDiscountPercent: Int?
    var totalHours: Double
    var genres: [GenreShare]
    var monthly: [MonthlySpending]
    var bestValue: [CostPerHour]
    var worstValue: [CostPerHour]
}
