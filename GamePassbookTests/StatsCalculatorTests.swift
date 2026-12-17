import Foundation
import Testing
@testable import GamePassbook

struct StatsCalculatorTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Taipei")!
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func record(
        _ name: String,
        original: Int,
        paid: Int,
        hours: Double? = nil,
        genres: [String] = [],
        on purchaseDate: Date? = nil
    ) -> OwnedGameRecord {
        let purchaseDate = purchaseDate ?? date(2026, 12, 1)
        return OwnedGameRecord(
            id: UUID(), appID: nil, name: name, headerImageURL: nil,
            originalPrice: original, genres: genres, purchasePrice: paid,
            purchaseDate: purchaseDate, playtimeHours: hours, playtimeFromSteam: false,
            note: nil, createdAt: purchaseDate, updatedAt: purchaseDate
        )
    }

    // MARK: 總計

    @Test func emptyLibrary() {
        let stats = StatsCalculator.compute([], now: date(2026, 12, 17), calendar: calendar)
        #expect(stats.gameCount == 0)
        #expect(stats.totalSpent == 0)
        #expect(stats.totalValue == 0)
        #expect(stats.totalSaved == 0)
        #expect(stats.averageDiscount == nil)
        #expect(stats.totalHours == 0)
        #expect(stats.bestValue.isEmpty)
        #expect(stats.worstValue.isEmpty)
        #expect(stats.genres.isEmpty)
        #expect(stats.yearly.isEmpty)
        #expect(stats.monthly.count == 12)
        #expect(stats.monthly.allSatisfy { $0.amount == 0 })
    }

    @Test func totals() {
        let games = [
            record("A", original: 500, paid: 200, hours: 10),
            record("B", original: 300, paid: 300),
            record("C", original: 0, paid: 0, hours: 2.5),
        ]
        let stats = StatsCalculator.compute(games, now: date(2026, 12, 17), calendar: calendar)
        #expect(stats.gameCount == 3)
        #expect(stats.totalSpent == 500)
        #expect(stats.totalValue == 800)
        #expect(stats.totalSaved == 300)
        #expect(stats.totalHours == 12.5)
        #expect(stats.userStats == UserStats(gameCount: 3, totalSpent: 500, totalValue: 800, totalSaved: 300, totalHours: 12.5))
    }

    @Test func overpaidGameDoesNotReduceSavings() {
        // 買貴的那款不會變成負的省下金額
        let games = [
            record("Deal", original: 1000, paid: 400),
            record("Overpaid", original: 200, paid: 350),
        ]
        #expect(StatsCalculator.totalSaved(games) == 600)
    }

    // MARK: 平均折扣

    @Test func averageDiscount() {
        #expect(StatsCalculator.averageDiscount(totalSpent: 250, totalValue: 1000) == 0.75)
        #expect(StatsCalculator.averageDiscount(totalSpent: 1000, totalValue: 1000) == 0)
    }

    @Test func averageDiscountHandlesDivisionByZero() {
        // 全部都是免費遊戲時總價值是 0
        #expect(StatsCalculator.averageDiscount(totalSpent: 0, totalValue: 0) == nil)
        #expect(StatsCalculator.averageDiscount(totalSpent: 100, totalValue: 0) == nil)
    }

    @Test func averageDiscountIsNeverNegative() {
        #expect(StatsCalculator.averageDiscount(totalSpent: 1200, totalValue: 1000) == 0)
    }

    // MARK: 每小時成本

    @Test func costPerHourOnlyCountsGamesWithPlaytime() {
        let games = [
            record("Played", original: 300, paid: 300, hours: 30),
            record("NoHours", original: 300, paid: 300),
            record("ZeroHours", original: 300, paid: 300, hours: 0),
        ]
        let ranking = StatsCalculator.costPerHourRanking(games)
        #expect(ranking.best.map(\.name) == ["Played"])
        #expect(ranking.best.first?.costPerHour == 10)
        #expect(ranking.worst.isEmpty)
    }

    @Test func bestAndWorstDoNotOverlap() {
        // 每小時成本 = 價格 ÷ 10 小時：10、20、…、120
        let games = (1...12).map { index in
            record("G\(index)", original: 1000, paid: index * 100, hours: 10)
        }
        let ranking = StatsCalculator.costPerHourRanking(games.shuffled())
        #expect(ranking.best.map(\.name) == ["G1", "G2", "G3", "G4", "G5"])
        #expect(ranking.worst.map(\.name) == ["G12", "G11", "G10", "G9", "G8"])
    }

    @Test func fewGamesFillBestFirst() {
        let games = (1...7).map { record("G\($0)", original: 1000, paid: $0 * 100, hours: 10) }
        let ranking = StatsCalculator.costPerHourRanking(games)
        #expect(ranking.best.count == 5)
        #expect(ranking.worst.map(\.name) == ["G7", "G6"])
    }

    @Test func freeGameCostsNothingPerHour() {
        let ranking = StatsCalculator.costPerHourRanking([record("Free", original: 0, paid: 0, hours: 100)])
        #expect(ranking.best.first?.costPerHour == 0)
    }

    // MARK: 時間

    @Test func monthlySpendingFillsMissingMonthsAndIgnoresOldOnes() {
        let games = [
            record("Dec", original: 0, paid: 100, on: date(2026, 12, 3)),
            record("Dec2", original: 0, paid: 50, on: date(2026, 12, 31)),
            record("Oct", original: 0, paid: 70, on: date(2026, 10, 1)),
            record("TooOld", original: 0, paid: 999, on: date(2025, 11, 30)),
        ]
        let monthly = StatsCalculator.monthlySpending(games, now: date(2026, 12, 17), calendar: calendar, monthsBack: 3)
        #expect(monthly.map(\.amount) == [70, 0, 150])
        #expect(monthly.map { calendar.component(.month, from: $0.month) } == [10, 11, 12])
    }

    @Test func monthlySpendingCrossesYearBoundary() {
        let games = [record("Jan", original: 0, paid: 200, on: date(2027, 1, 5))]
        let monthly = StatsCalculator.monthlySpending(games, now: date(2027, 1, 20), calendar: calendar, monthsBack: 2)
        #expect(monthly.map { calendar.component(.year, from: $0.month) } == [2026, 2027])
        #expect(monthly.map(\.amount) == [0, 200])
    }

    @Test func yearlySpending() {
        let games = [
            record("A", original: 0, paid: 100, on: date(2025, 3, 1)),
            record("B", original: 0, paid: 200, on: date(2026, 5, 1)),
            record("C", original: 0, paid: 300, on: date(2026, 8, 1)),
        ]
        let yearly = StatsCalculator.yearlySpending(games, calendar: calendar)
        #expect(yearly == [
            .init(year: 2025, amount: 100, gameCount: 1),
            .init(year: 2026, amount: 500, gameCount: 2),
        ])
    }

    // MARK: 類型

    @Test func genreDistributionGroupsOthersAndUncategorized() {
        let games = [
            record("1", original: 0, paid: 0, genres: ["Action", "Indie"]),
            record("2", original: 0, paid: 0, genres: ["Action", "RPG"]),
            record("3", original: 0, paid: 0, genres: ["Action", "Strategy"]),
            record("4", original: 0, paid: 0, genres: ["Indie", "Casual"]),
            record("5", original: 0, paid: 0, genres: ["Racing", "Sports"]),
            record("6", original: 0, paid: 0, genres: []),
        ]
        let slices = StatsCalculator.genreDistribution(games)
        #expect(slices.map(\.kind) == [
            .genre("Action"), .genre("Indie"), .genre("Casual"), .genre("RPG"), .genre("Racing"),
            .others, .uncategorized,
        ])
        #expect(slices.map(\.count) == [3, 2, 1, 1, 1, 2, 1])
    }

    @Test func duplicateGenreOnOneGameCountsOnce() {
        let slices = StatsCalculator.genreDistribution([record("1", original: 0, paid: 0, genres: ["Action", "Action", ""])])
        #expect(slices == [.init(kind: .genre("Action"), count: 1)])
    }
}
