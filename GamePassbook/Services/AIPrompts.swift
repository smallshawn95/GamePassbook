import Foundation

/// 送給 Gemini 和 Apple 裝置端模型的提示詞（純函式，正式版和測試共用）
enum AIPrompts {
    /// 一句話新增最多解析幾款遊戲
    static let maxPurchases = 10

    static func parseInstruction(today: Date, calendar: Calendar = .current) -> String {
        """
        You extract video game purchases from one sentence written by a player in Taiwan.
        Today is \(isoDay(today, calendar: calendar)).
        Return JSON that matches the response schema. For each game the user bought:
        - name: the game's official title as listed on Steam. Translate a Chinese nickname to the \
        official title only when you are sure (for example 「哈迪斯」 is "Hades", 「艾爾登法環」 is \
        "ELDEN RING"); otherwise keep the user's wording.
        - price: the amount paid in New Taiwan dollars as a whole number. Words such as 塊, 元 and \
        NT$ mean New Taiwan dollars. Leave price out when it is missing or in another currency.
        - date: the purchase date as yyyy-MM-dd, worked out from today (昨天 is yesterday, 前天 is \
        two days ago, 上週六 is last Saturday). Leave date out when the sentence gives no date.
        Ignore anything that is not a purchase, such as games the user only played or wants to buy.
        Return an empty games array when nothing was bought. Return at most \(maxPurchases) games.
        """
    }

    static func analysisInstruction(language: AIResponseLanguage) -> String {
        """
        You are a friendly, practical spending coach for a PC gamer who buys games on Steam.
        The user message is a JSON summary of their game library. Amounts are New Taiwan dollars \
        (write them as NT$1,234). costPerHour is purchase price divided by hours played.
        Write entirely in \(language.promptName).
        Use exactly three short sections. Start each section with a bold title on its own line, \
        written as **title**, followed by two or three sentences:
        1. an overview of how much they spend and save,
        2. their best and worst value games by cost per hour,
        3. one or two concrete suggestions.
        Keep it under 220 words. Use only the numbers in the JSON and never invent games or figures. \
        Do not use tables, headings that start with #, or bullet lists.
        """
    }

    /// 消費分析的使用者訊息：摘要的 JSON
    static func analysisMessage(_ summary: SpendingSummary) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return String(decoding: try encoder.encode(summary), as: UTF8.self)
    }

    // MARK: - Apple 裝置端模型

    /// 裝置端模型比較小：給範例比給規則有效，而且只請它照抄，不請它換算日期或翻譯名稱
    static let onDeviceParseInstruction = """
        List the video games mentioned in the user's sentence. The user lives in Taiwan and writes \
        Chinese or English. 塊, 元 and NT$ are prices.
        List each game only once. Copy words from the sentence and never guess a price or a date.

        Examples:
        "昨天特賣 90 塊買了 Hades" -> one game: name Hades, status bought, price 90, dateText 昨天
        "買了蔚藍和空洞騎士 99 元" -> two games: 蔚藍 (bought, price null, dateText null) and \
        空洞騎士 (bought, price 99, dateText null)
        "好想買 Portal 2" -> one game: Portal 2, status wantsToBuy, price null, dateText null
        "今天好累" -> no games
        """

    static func onDeviceAnalysisInstruction(language: AIResponseLanguage) -> String {
        """
        You are a friendly spending coach. Rewrite the user's facts as a short, warm report that \
        speaks directly to the reader.
        Write entirely in \(language.promptName).
        Copy every number and game title exactly from the facts. Mention only games in the facts \
        and add no new facts. Write plain sentences without titles, lists or Markdown.
        """
    }

    static func onDeviceAnalysisMessage(_ facts: SpendingFacts) -> String {
        """
        Overview facts: \(facts.overview)
        Value facts: \(facts.value)
        Suggestions: \(facts.advice)
        """
    }

    static func isoDay(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}

/// 解析 Gemini 依 responseSchema 回傳的 JSON（純函式，方便測試）。
/// 格式：`{ "games": [{ "name": "Hades", "price": 90, "date": "2026-12-16" }] }`
enum AIResponseParser {
    private struct Response: Decodable {
        struct Game: Decodable {
            var name: String?
            var price: Double?
            var date: String?
        }

        var games: [Game]
    }

    static func purchases(from text: String, today: Date, calendar: Calendar = .current) throws -> [ParsedPurchase] {
        let json = stripCodeFence(text)
        guard let response = try? JSONDecoder().decode(Response.self, from: Data(json.utf8)) else {
            throw ServiceError.invalidResponse
        }
        let latest = calendar.startOfDay(for: today)

        return response.games.prefix(AIPrompts.maxPurchases).compactMap { game in
            let name = String((game.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(GameDraft.maxNameLength))
            guard !name.isEmpty else { return nil }

            // 不合理的金額當成沒提到，讓使用者自己填
            let price = game.price
                .map { Int($0.rounded()) }
                .flatMap { GameDraft.priceRange.contains($0) ? $0 : nil }

            // 未來的日期不合理（模型偶爾會算錯年份），當成沒提到
            let date = game.date
                .flatMap { day(from: $0, calendar: calendar) }
                .flatMap { $0 <= latest ? $0 : nil }

            return ParsedPurchase(name: name, price: price, date: date)
        }
    }

    /// 解析 yyyy-MM-dd；格式不對或日期不存在（例如 2 月 30 日）回傳 nil
    static func day(from text: String, calendar: Calendar) -> Date? {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
        guard components.isValidDate(in: calendar) else { return nil }
        return calendar.date(from: components)
    }

    /// 有時模型會把 JSON 包在 ```json ... ``` 裡
    static func stripCodeFence(_ text: String) -> String {
        var trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("```") else { return trimmed }
        if let firstNewline = trimmed.firstIndex(of: "\n") {
            trimmed = String(trimmed[trimmed.index(after: firstNewline)...])
        }
        if trimmed.hasSuffix("```") {
            trimmed = String(trimmed.dropLast(3))
        }
        return trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension SpendingSummary {
    static let genreLimit = 5

    /// 從收藏庫算出要送給 AI 的摘要
    static func make(
        from games: [OwnedGameRecord],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> SpendingSummary {
        let stats = StatsCalculator.compute(games, now: now, calendar: calendar)

        func costPerHour(_ entry: LibraryStats.CostPerHour) -> CostPerHour {
            CostPerHour(
                name: entry.name,
                purchasePrice: entry.purchasePrice,
                hours: (entry.hours * 10).rounded() / 10,
                costPerHour: (entry.costPerHour * 10).rounded() / 10
            )
        }

        return SpendingSummary(
            gameCount: stats.gameCount,
            totalSpent: stats.totalSpent,
            totalValue: stats.totalValue,
            totalSaved: stats.totalSaved,
            averageDiscountPercent: stats.averageDiscount.map { Int(($0 * 100).rounded()) },
            totalHours: (stats.totalHours * 10).rounded() / 10,
            genres: genreShares(games),
            monthly: stats.monthly.map { month in
                MonthlySpending(month: String(AIPrompts.isoDay(month.month, calendar: calendar).prefix(7)), amount: month.amount)
            },
            bestValue: stats.bestValue.map(costPerHour),
            worstValue: stats.worstValue.map(costPerHour)
        )
    }

    /// 每個類型的款數和花費；一款遊戲有多個類型時每個類型都算。依款數排序取前 5 名。
    static func genreShares(_ games: [OwnedGameRecord]) -> [GenreShare] {
        var shares: [String: GenreShare] = [:]
        for game in games {
            for genre in Set(game.genres) where !genre.isEmpty {
                shares[genre, default: GenreShare(genre: genre, count: 0, amount: 0)].count += 1
                shares[genre, default: GenreShare(genre: genre, count: 0, amount: 0)].amount += game.purchasePrice
            }
        }
        return shares.values
            .sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                if lhs.amount != rhs.amount { return lhs.amount > rhs.amount }
                return lhs.genre < rhs.genre
            }
            .prefix(genreLimit)
            .map { $0 }
    }
}
