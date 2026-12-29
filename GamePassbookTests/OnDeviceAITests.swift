import Foundation
import Testing
@testable import GamePassbook

struct OnDevicePurchaseFilterTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Taipei")!
        return calendar
    }()

    /// 2026-12-17 是星期四
    private var today: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 15))!
    }

    private func day(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day))!
    }

    private func filter(_ mentions: [GameMention], _ sentence: String) -> [ParsedPurchase] {
        OnDevicePurchaseFilter.purchases(from: mentions, sentence: sentence, today: today, calendar: calendar)
    }

    @Test func removesRepeatedGames() {
        let hades = GameMention(name: "Hades", isBought: true, price: 90, dateText: "昨天")
        #expect(filter(Array(repeating: hades, count: 10), "昨天特賣 90 塊買了 Hades")
            == [ParsedPurchase(name: "Hades", price: 90, date: day(12, 16))])
    }

    @Test func dropsGamesThatWereNotBoughtOrNotInTheSentence() {
        let mentions = [
            GameMention(name: "Hades", isBought: false, dateText: "昨天"),
            GameMention(name: "Portal 2", isBought: true, price: 42),
        ]
        #expect(filter(mentions, "昨天玩了一整天的 Hades").isEmpty)
    }

    @Test func dropsInventedPricesAndTranslatesNicknames() {
        let mentions = [GameMention(name: "艾爾登法環", isBought: true, price: 1000, dateText: "昨天")]
        #expect(filter(mentions, "我買了艾爾登法環") == [ParsedPurchase(name: "ELDEN RING", price: nil, date: nil)])
    }

    @Test func numberInTitleIsNotAPrice() {
        let mentions = [GameMention(name: "Portal 2", isBought: true, price: 2)]
        #expect(filter(mentions, "買了 Portal 2").first?.price == nil)
    }

    @Test func gamesShareTheOnlyDateInTheSentence() {
        let mentions = [
            GameMention(name: "死亡細胞", isBought: true, price: 120, dateText: "上週六"),
            GameMention(name: "蔚藍", isBought: true, price: 67),
        ]
        #expect(filter(mentions, "上週六用 NT$120 買了死亡細胞和蔚藍 67 元") == [
            ParsedPurchase(name: "Dead Cells", price: 120, date: day(12, 12)),
            ParsedPurchase(name: "Celeste", price: 67, date: day(12, 12)),
        ])
    }

    @Test func readsChineseNumeralDates() {
        let mentions = [GameMention(name: "Portal 2", isBought: true, price: 42, dateText: "三天前")]
        #expect(filter(mentions, "三天前買 Portal 2 只要 42 元").first?.date == day(12, 14))
    }

    @Test(arguments: [
        (1490, "用 1,490 元", true), (148, "一百四十八塊", true), (200, "兩百元", true), (90, "９０ 塊", true),
        (0, "免費拿到", true), (0, "昨天買的", false), (100, "昨天買的", false), (14, "148 元", false), (-5, "5 元", false),
    ])
    func priceMustBeWrittenInTheSentence(price: Int, text: String, expected: Bool) {
        #expect(OnDevicePurchaseFilter.isPrice(price, writtenIn: text) == expected)
    }
}

struct SpendingReportTests {
    /// 串流時每次的文字都要是下一次的開頭，畫面才能只加上新增的部分
    @Test func reportOnlyGrowsWhileStreaming() {
        let steps = [
            SpendingFacts.report(overview: "", value: "", advice: ""),
            SpendingFacts.report(overview: "花了", value: "", advice: ""),
            SpendingFacts.report(overview: "花了 *90* 元\n", value: "", advice: ""),
            SpendingFacts.report(overview: "花了 *90* 元\n很棒", value: "Hades", advice: ""),
            SpendingFacts.report(overview: "花了 *90* 元\n很棒", value: "Hades", advice: "等特賣"),
        ]
        #expect(steps[0].isEmpty)
        for (earlier, later) in zip(steps, steps.dropFirst()) {
            #expect(later.hasPrefix(earlier) && later.count > earlier.count)
        }
        #expect(AIInsightText.lines(of: steps[4]).count == 6)
    }
}

struct AdaptiveAIServiceTests {
    private struct StubAI: AIServicing {
        let source: AISource
        var error: ServiceError?

        func parsePurchases(from sentence: String, today: Date) async throws -> [ParsedPurchase] {
            if let error { throw error }
            return [ParsedPurchase(name: "\(source)")]
        }

        func analyzeSpending(_ summary: SpendingSummary, language: AIResponseLanguage) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { continuation in
                if error == nil { continuation.yield("\(source)") }
                continuation.finish(throwing: error)
            }
        }
    }

    private func service(available: Bool = true, error: ServiceError? = nil, fallback: AISource) -> AdaptiveAIService {
        AdaptiveAIService(
            onDevice: StubAI(source: .onDevice, error: error),
            fallback: StubAI(source: fallback),
            isOnDeviceAvailable: { available }
        )
    }

    private func parsedBy(_ service: AdaptiveAIService) async throws -> String? {
        try await service.parsePurchases(from: "x", today: .now).first?.name
    }

    private func analyzedBy(_ service: AdaptiveAIService) async throws -> String {
        try await service.analyzeSpending(.make(from: []), language: .english).reduce(into: "") { $0 += $1 }
    }

    @Test func prefersOnDeviceAndFallsBackWhenUnavailable() async throws {
        #expect(service(fallback: .gemini).source == .onDevice)
        #expect(try await parsedBy(service(fallback: .gemini)) == "onDevice")
        #expect(service(available: false, fallback: .gemini).source == .gemini)
        #expect(try await parsedBy(service(available: false, fallback: .gemini)) == "gemini")
    }

    @Test func demoRulesTakeOverWhenTheModelCannotRun() async throws {
        let parsing = service(error: .aiUnavailable, fallback: .mock)
        #expect(try await parsedBy(parsing) == "mock")
        #expect(parsing.source == .mock)
        #expect(try await analyzedBy(service(error: .aiUnavailable, fallback: .mock)) == "mock")
    }

    /// 裝置端模型出錯時不能悄悄把內容送到雲端：先顯示錯誤，之後才換成 Gemini
    @Test func geminiIsUsedOnlyAfterTheUserRetries() async throws {
        let service = service(error: .aiUnavailable, fallback: .gemini)
        await #expect(throws: ServiceError.aiUnavailable) { try await analyzedBy(service) }
        #expect(service.source == .gemini)
        #expect(try await analyzedBy(service) == "gemini")
    }

    /// 正式模式的完整順序：Apple 模型 → Gemini → 內建規則
    @Test func rulesTakeOverWhenGeminiIsBlocked() async throws {
        let cloud = AdaptiveAIService(
            onDevice: StubAI(source: .gemini, error: .aiUnavailable),
            fallback: StubAI(source: .mock),
            isOnDeviceAvailable: { true }
        )
        let service = AdaptiveAIService(
            onDevice: StubAI(source: .onDevice),
            fallback: cloud,
            isOnDeviceAvailable: { false }
        )
        #expect(service.source == .gemini)
        #expect(try await parsedBy(service) == "mock")
        #expect(service.source == .mock)
    }

    @Test func blockedContentStaysOnDevice() async {
        let service = service(error: .aiBlocked, fallback: .mock)
        await #expect(throws: ServiceError.aiBlocked) { try await parsedBy(service) }
        #expect(service.source == .onDevice)
    }
}
