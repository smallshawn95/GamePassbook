import Foundation

/// 統計結果。全部由 StatsCalculator 從收藏庫算出來，不存任何狀態。
struct LibraryStats: Equatable, Sendable {
    struct MonthlySpending: Equatable, Sendable, Identifiable {
        /// 該月 1 日 00:00
        var month: Date
        var amount: Int
        var id: Date { month }
    }

    struct YearlySpending: Equatable, Sendable, Identifiable {
        var year: Int
        var amount: Int
        var gameCount: Int
        var id: Int { year }
    }

    struct GenreSlice: Equatable, Sendable, Identifiable {
        enum Kind: Hashable, Sendable {
            case genre(String)
            /// 排名在後面的類型合併成「其他」
            case others
            /// 沒有填類型的遊戲
            case uncategorized
        }

        var kind: Kind
        /// 屬於這個類型的遊戲款數（一款遊戲有多個類型時，每個類型都算一次）
        var count: Int
        var id: Kind { kind }
    }

    struct CostPerHour: Equatable, Sendable, Identifiable {
        var gameID: UUID
        var name: String
        var purchasePrice: Int
        var hours: Double
        var costPerHour: Double
        var id: UUID { gameID }
    }

    var gameCount: Int
    var totalSpent: Int
    var totalValue: Int
    var totalSaved: Int
    /// 1 − 總花費 ÷ 總價值；總價值為 0 時為 nil
    var averageDiscount: Double?
    var totalHours: Double
    var monthly: [MonthlySpending]
    var yearly: [YearlySpending]
    var genres: [GenreSlice]
    /// 每小時成本最低的 5 款
    var bestValue: [CostPerHour]
    /// 每小時成本最高的 5 款（不和 bestValue 重複）
    var worstValue: [CostPerHour]

    var userStats: UserStats {
        UserStats(gameCount: gameCount, totalSpent: totalSpent, totalValue: totalValue,
                  totalSaved: totalSaved, totalHours: totalHours)
    }
}

/// 從收藏庫算出各項統計。全部是純函式，方便寫單元測試。
enum StatsCalculator {
    static let rankingLimit = 5
    static let genreLimit = 5

    static func compute(
        _ games: [OwnedGameRecord],
        now: Date = .now,
        calendar: Calendar = .current,
        monthsBack: Int = 12
    ) -> LibraryStats {
        let spent = totalSpent(games)
        let value = totalValue(games)
        let ranking = costPerHourRanking(games)
        return LibraryStats(
            gameCount: games.count,
            totalSpent: spent,
            totalValue: value,
            totalSaved: totalSaved(games),
            averageDiscount: averageDiscount(totalSpent: spent, totalValue: value),
            totalHours: totalHours(games),
            monthly: monthlySpending(games, now: now, calendar: calendar, monthsBack: monthsBack),
            yearly: yearlySpending(games, calendar: calendar),
            genres: genreDistribution(games),
            bestValue: ranking.best,
            worstValue: ranking.worst
        )
    }

    // MARK: 總計

    static func totalSpent(_ games: [OwnedGameRecord]) -> Int {
        games.reduce(0) { $0 + $1.purchasePrice }
    }

    static func totalValue(_ games: [OwnedGameRecord]) -> Int {
        games.reduce(0) { $0 + $1.originalPrice }
    }

    /// Σ max(原價 − 購買價, 0)：買貴的不會抵銷其他遊戲省下的錢
    static func totalSaved(_ games: [OwnedGameRecord]) -> Int {
        games.reduce(0) { $0 + max($1.originalPrice - $1.purchasePrice, 0) }
    }

    static func totalHours(_ games: [OwnedGameRecord]) -> Double {
        games.reduce(0) { $0 + max($1.playtimeHours ?? 0, 0) }
    }

    /// 1 − 總花費 ÷ 總價值。總價值為 0（全是免費遊戲或空的收藏庫）時沒有意義，回傳 nil；
    /// 整體買得比原價貴時不顯示負的折扣，回傳 0。
    static func averageDiscount(totalSpent: Int, totalValue: Int) -> Double? {
        guard totalValue > 0 else { return nil }
        return max(1 - Double(totalSpent) / Double(totalValue), 0)
    }

    // MARK: 每小時成本

    /// 只計算有填時數（而且大於 0）的遊戲。
    /// best：成本最低的前 5 款；worst：剩下的遊戲裡成本最高的前 5 款，所以兩邊不會出現同一款。
    static func costPerHourRanking(_ games: [OwnedGameRecord]) -> (best: [LibraryStats.CostPerHour], worst: [LibraryStats.CostPerHour]) {
        let entries = games.compactMap { game -> LibraryStats.CostPerHour? in
            guard let hours = game.playtimeHours, hours > 0 else { return nil }
            return LibraryStats.CostPerHour(
                gameID: game.id, name: game.name, purchasePrice: game.purchasePrice,
                hours: hours, costPerHour: Double(game.purchasePrice) / hours
            )
        }
        let ascending = entries.sorted {
            $0.costPerHour != $1.costPerHour ? $0.costPerHour < $1.costPerHour : $0.name < $1.name
        }
        let best = Array(ascending.prefix(rankingLimit))
        let worst = Array(ascending.dropFirst(best.count).reversed().prefix(rankingLimit))
        return (best, worst)
    }

    // MARK: 時間

    /// 最近 monthsBack 個月（含本月）每月的花費，沒有花費的月份補 0，舊到新排列
    static func monthlySpending(
        _ games: [OwnedGameRecord],
        now: Date,
        calendar: Calendar,
        monthsBack: Int
    ) -> [LibraryStats.MonthlySpending] {
        guard monthsBack > 0, let thisMonth = calendar.dateInterval(of: .month, for: now)?.start else { return [] }
        var totals: [Date: Int] = [:]
        for game in games {
            guard let month = calendar.dateInterval(of: .month, for: game.purchaseDate)?.start else { continue }
            totals[month, default: 0] += game.purchasePrice
        }
        return (0..<monthsBack).reversed().compactMap { offset in
            guard let month = calendar.date(byAdding: .month, value: -offset, to: thisMonth) else { return nil }
            return LibraryStats.MonthlySpending(month: month, amount: totals[month] ?? 0)
        }
    }

    /// 每年的花費和款數，只列出有紀錄的年份，舊到新排列
    static func yearlySpending(_ games: [OwnedGameRecord], calendar: Calendar) -> [LibraryStats.YearlySpending] {
        var totals: [Int: (amount: Int, count: Int)] = [:]
        for game in games {
            let year = calendar.component(.year, from: game.purchaseDate)
            totals[year, default: (0, 0)].amount += game.purchasePrice
            totals[year, default: (0, 0)].count += 1
        }
        return totals.keys.sorted().map { year in
            LibraryStats.YearlySpending(year: year, amount: totals[year]!.amount, gameCount: totals[year]!.count)
        }
    }

    // MARK: 類型

    /// 依款數排序，前 5 名以外合併成「其他」，沒有類型的遊戲另外算「未分類」並放在最後
    static func genreDistribution(_ games: [OwnedGameRecord]) -> [LibraryStats.GenreSlice] {
        var counts: [String: Int] = [:]
        var uncategorized = 0
        for game in games {
            let genres = Set(game.genres.filter { !$0.isEmpty })
            if genres.isEmpty { uncategorized += 1 }
            for genre in genres { counts[genre, default: 0] += 1 }
        }
        let sorted = counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
        var slices = sorted.prefix(genreLimit).map {
            LibraryStats.GenreSlice(kind: .genre($0.key), count: $0.value)
        }
        let othersCount = sorted.dropFirst(genreLimit).reduce(0) { $0 + $1.value }
        if othersCount > 0 { slices.append(.init(kind: .others, count: othersCount)) }
        if uncategorized > 0 { slices.append(.init(kind: .uncategorized, count: uncategorized)) }
        return slices
    }
}
