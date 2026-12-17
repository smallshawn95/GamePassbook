import Foundation
import Testing
@testable import GamePassbook

struct MockPurchaseParserTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Taipei")!
        return calendar
    }()

    /// 2026-12-17 是星期四
    private var today: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 20))!
    }

    private func day(_ month: Int, _ day: Int, year: Int = 2026) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func parse(_ sentence: String) -> [ParsedPurchase] {
        MockPurchaseParser.parse(sentence, today: today, calendar: calendar)
    }

    @Test func parsesTheExampleSentence() {
        #expect(parse("昨天特賣 90 塊買了 Hades") == [ParsedPurchase(name: "Hades", price: 90, date: day(12, 16))])
    }

    @Test func parsesSeveralGamesWithSharedDate() {
        let purchases = parse("前天買了 Celeste 67 元、Hollow Knight 134 元")
        #expect(purchases == [
            ParsedPurchase(name: "Celeste", price: 67, date: day(12, 15)),
            ParsedPurchase(name: "Hollow Knight", price: 134, date: day(12, 15)),
        ])
    }

    @Test func mapsChineseNicknames() {
        let purchases = parse("上週六用 NT$120 買了哈迪斯和死亡細胞")
        #expect(purchases == [
            ParsedPurchase(name: "Hades", price: 120, date: day(12, 12)),
            ParsedPurchase(name: "Dead Cells", price: nil, date: day(12, 12)),
        ])
    }

    @Test(arguments: [
        ("今天", 17), ("大前天", 14), ("3 天前", 14), ("上週", 10), ("上禮拜天", 13), ("上星期一", 7),
    ])
    func parsesRelativeDates(word: String, expectedDay: Int) {
        #expect(parse("\(word)買了 Hades").first?.date == day(12, expectedDay))
    }

    @Test func parsesCalendarDates() {
        #expect(parse("12/3 買了 Hades").first?.date == day(12, 3))
        #expect(parse("11月25日 買了 Hades").first?.date == day(11, 25))
        #expect(parse("2026-10-01 買了 Hades").first?.date == day(10, 1))
        // 今年的 12/25 還沒到，所以是去年
        #expect(parse("12/25 買了 Hades").first?.date == day(12, 25, year: 2025))
    }

    @Test func parsesEnglishSentences() {
        #expect(parse("Bought Hades for $90 yesterday") == [ParsedPurchase(name: "Hades", price: 90, date: day(12, 16))])
        #expect(parse("got Celeste for 67 and Portal 2 for 27 today") == [
            ParsedPurchase(name: "Celeste", price: 67, date: day(12, 17)),
            ParsedPurchase(name: "Portal 2", price: 27, date: day(12, 17)),
        ])
    }

    @Test func keepsNamesWithoutPriceOrDate() {
        #expect(parse("Balatro") == [ParsedPurchase(name: "Balatro", price: nil, date: nil)])
    }

    @Test func keepsFillerCharactersInsideNames() {
        #expect(parse("買了以撒的結合 100 元").first?.name == "以撒的結合")
    }

    @Test func doesNotStripWordsInsideEnglishNames() {
        #expect(parse("Fortnite").first?.name == "Fortnite")
    }

    @Test func ignoresEmptyInput() {
        #expect(parse("   ").isEmpty)
        #expect(parse("昨天 90 塊").isEmpty)
    }
}

struct MockSpendingAnalysisTests {
    private func summary(best: Bool) -> SpendingSummary {
        SpendingSummary(
            gameCount: 3, totalSpent: 500, totalValue: 1000, totalSaved: 500, averageDiscountPercent: 50,
            totalHours: 40, genres: [.init(genre: "動作", count: 2, amount: 400)], monthly: [],
            bestValue: best ? [.init(name: "Hades", purchasePrice: 90, hours: 60, costPerHour: 1.5)] : [],
            worstValue: best ? [.init(name: "Cyberpunk 2077", purchasePrice: 519, hours: 2, costPerHour: 259.5)] : []
        )
    }

    @Test func analysisMentionsBestAndWorstGames() {
        let text = MockSpendingAnalysis.text(for: summary(best: true))
        #expect(text.contains("Hades"))
        #expect(text.contains("Cyberpunk 2077"))
        #expect(text.hasPrefix("**"))
    }

    @Test func analysisWithoutPlaytimeAsksForHours() {
        let text = MockSpendingAnalysis.text(for: summary(best: false))
        #expect(text == text.replacingOccurrences(of: "Hades", with: ""))
    }

    @Test func chunksRebuildTheOriginalText() {
        let text = "**概況**\n你收藏了 3 款遊戲。"
        let chunks = MockSpendingAnalysis.chunks(of: text)
        #expect(chunks.joined() == text)
        #expect(chunks.allSatisfy { $0.count <= 4 })
    }

    @Test func streamDeliversTheWholeText() async throws {
        let service = MockAIService(delay: .zero)
        var received = ""
        for try await chunk in service.analyzeSpending(summary(best: true), language: .traditionalChinese) {
            received += chunk
        }
        #expect(received == MockSpendingAnalysis.text(for: summary(best: true)))
    }
}
