import Foundation

/// 上傳到排行榜的統計摘要，對應 Firestore `users/{uid}.stats`。
struct UserStats: Codable, Hashable, Sendable {
    var gameCount: Int
    var totalSpent: Int
    var totalValue: Int
    var totalSaved: Int
    var totalHours: Double

    static let zero = UserStats(gameCount: 0, totalSpent: 0, totalValue: 0, totalSaved: 0, totalHours: 0)
}

/// 排行項目
enum LeaderboardMetric: String, CaseIterable, Codable, Sendable, Identifiable {
    case gameCount, totalSpent, totalValue, totalSaved, totalHours

    var id: String { rawValue }

    /// 關閉「公開金額」的玩家只參加不涉及金額的排行
    var involvesAmount: Bool {
        switch self {
        case .gameCount, .totalHours: false
        case .totalSpent, .totalValue, .totalSaved: true
        }
    }

    func value(in stats: UserStats) -> Double {
        switch self {
        case .gameCount: Double(stats.gameCount)
        case .totalSpent: Double(stats.totalSpent)
        case .totalValue: Double(stats.totalValue)
        case .totalSaved: Double(stats.totalSaved)
        case .totalHours: stats.totalHours
        }
    }
}

/// 排行榜上的一位玩家
struct LeaderboardEntry: Hashable, Sendable, Identifiable {
    var uid: String
    var displayName: String
    var showAmounts: Bool
    var stats: UserStats

    var id: String { uid }
}
