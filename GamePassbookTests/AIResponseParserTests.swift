import Foundation
import Testing
@testable import GamePassbook

struct AIResponseParserTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Taipei")!
        return calendar
    }()

    private var today: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 15))!
    }

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    @Test func parsesGamesWithAllFields() throws {
        let json = #"{ "games": [ { "name": "Hades", "price": 90, "date": "2026-12-16" }, { "name": "Celeste" } ] }"#
        let purchases = try AIResponseParser.purchases(from: json, today: today, calendar: calendar)
        #expect(purchases == [
            ParsedPurchase(name: "Hades", price: 90, date: day(2026, 12, 16)),
            ParsedPurchase(name: "Celeste", price: nil, date: nil),
        ])
    }

    @Test func acceptsEmptyList() throws {
        #expect(try AIResponseParser.purchases(from: #"{"games":[]}"#, today: today, calendar: calendar).isEmpty)
    }

    @Test func stripsMarkdownCodeFence() throws {
        let text = "```json\n{ \"games\": [ { \"name\": \"Hades\", \"price\": 90 } ] }\n```"
        let purchases = try AIResponseParser.purchases(from: text, today: today, calendar: calendar)
        #expect(purchases.map(\.name) == ["Hades"])
    }

    @Test func roundsDecimalPrices() throws {
        let purchases = try AIResponseParser.purchases(from: #"{"games":[{"name":"A","price":89.6}]}"#, today: today, calendar: calendar)
        #expect(purchases.first?.price == 90)
    }

    @Test func dropsInvalidPrices() throws {
        let json = #"{"games":[{"name":"A","price":-5},{"name":"B","price":500000}]}"#
        let purchases = try AIResponseParser.purchases(from: json, today: today, calendar: calendar)
        #expect(purchases.map(\.price) == [nil, nil])
    }

    @Test func dropsInvalidOrFutureDates() throws {
        let json = #"{"games":[{"name":"A","date":"2026-02-30"},{"name":"B","date":"yesterday"},{"name":"C","date":"2027-12-16"},{"name":"D","date":"2026-12-17"}]}"#
        let purchases = try AIResponseParser.purchases(from: json, today: today, calendar: calendar)
        #expect(purchases.map(\.date) == [nil, nil, nil, day(2026, 12, 17)])
    }

    @Test func skipsEmptyNamesAndTrims() throws {
        let json = #"{"games":[{"name":"  "},{"price":100},{"name":"  Hades \n"}]}"#
        let purchases = try AIResponseParser.purchases(from: json, today: today, calendar: calendar)
        #expect(purchases.map(\.name) == ["Hades"])
    }

    @Test func keepsAtMostTenGames() throws {
        let games = (1...15).map { #"{"name":"Game \#($0)"}"# }.joined(separator: ",")
        let purchases = try AIResponseParser.purchases(from: #"{"games":[\#(games)]}"#, today: today, calendar: calendar)
        #expect(purchases.count == AIPrompts.maxPurchases)
    }

    @Test func rejectsMalformedJSON() {
        #expect(throws: ServiceError.invalidResponse) {
            try AIResponseParser.purchases(from: "Sorry, I can't help with that.", today: today, calendar: calendar)
        }
    }

    @Test func parseInstructionIncludesToday() {
        #expect(AIPrompts.parseInstruction(today: today, calendar: calendar).contains("Today is 2026-12-17."))
    }

    @Test func analysisInstructionFollowsLanguage() {
        #expect(AIPrompts.analysisInstruction(language: .traditionalChinese).contains("Traditional Chinese"))
        #expect(AIPrompts.analysisInstruction(language: .english).contains("Write entirely in English."))
    }

    @Test func languageFollowsPreferredLocalization() {
        #expect(AIResponseLanguage.from(preferredLocalization: "zh-Hant") == .traditionalChinese)
        #expect(AIResponseLanguage.from(preferredLocalization: "en") == .english)
        #expect(AIResponseLanguage.from(preferredLocalization: nil) == .traditionalChinese)
    }
}

struct SpendingSummaryTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Taipei")!
        return calendar
    }()

    private func record(_ name: String, original: Int, paid: Int, hours: Double?, genres: [String], month: Int = 12) -> OwnedGameRecord {
        let date = calendar.date(from: DateComponents(year: 2026, month: month, day: 5))!
        return OwnedGameRecord(
            id: UUID(), appID: nil, name: name, headerImageURL: nil, originalPrice: original, genres: genres,
            purchasePrice: paid, purchaseDate: date, playtimeHours: hours, playtimeFromSteam: false,
            note: nil, createdAt: date, updatedAt: date
        )
    }

    @Test func summarizesTotalsAndDiscount() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 17))!
        let summary = SpendingSummary.make(
            from: [
                record("A", original: 400, paid: 100, hours: 10, genres: ["動作"]),
                record("B", original: 600, paid: 400, hours: 2, genres: ["動作", "策略"], month: 11),
            ],
            now: now, calendar: calendar
        )
        #expect(summary.gameCount == 2)
        #expect(summary.totalSpent == 500)
        #expect(summary.totalValue == 1000)
        #expect(summary.totalSaved == 500)
        #expect(summary.averageDiscountPercent == 50)
        #expect(summary.totalHours == 12)
        #expect(summary.monthly.last == .init(month: "2026-12", amount: 100))
        #expect(summary.monthly.contains(.init(month: "2026-11", amount: 400)))
        #expect(summary.bestValue.first?.name == "A")
        #expect(summary.bestValue.first?.costPerHour == 10)
    }

    @Test func genreSharesCountEachGenreAndSortByCount() {
        let shares = SpendingSummary.genreShares([
            record("A", original: 0, paid: 100, hours: nil, genres: ["動作", "獨立製作"]),
            record("B", original: 0, paid: 300, hours: nil, genres: ["動作"]),
            record("C", original: 0, paid: 50, hours: nil, genres: ["策略", "策略"]),
            record("D", original: 0, paid: 70, hours: nil, genres: []),
        ])
        #expect(shares == [
            .init(genre: "動作", count: 2, amount: 400),
            .init(genre: "獨立製作", count: 1, amount: 100),
            .init(genre: "策略", count: 1, amount: 50),
        ])
    }

    @Test func noDiscountWhenEverythingIsFree() {
        let summary = SpendingSummary.make(from: [record("Free", original: 0, paid: 0, hours: 5, genres: [])], calendar: calendar)
        #expect(summary.averageDiscountPercent == nil)
    }

    @Test func summaryEncodesWithoutGameList() throws {
        let summary = SpendingSummary.make(from: [record("Secret Note Game", original: 100, paid: 50, hours: nil, genres: [])], calendar: calendar)
        let message = try AIPrompts.analysisMessage(summary)
        #expect(message.contains("\"totalSpent\":50"))
        // 沒有遊玩時數的遊戲不會出現在每小時成本排行，所以名稱不會被送出去
        #expect(!message.contains("Secret Note Game"))
    }
}
