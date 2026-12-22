import Foundation

/// 示範模式用規則和正規表示式解析「昨天特賣 90 塊買了 Hades」這類句子（純函式，方便測試）。
/// 只處理常見寫法；正式版交給 Gemini。日期推算和暱稱對照也給 `OnDevicePurchaseFilter` 使用。
enum MockPurchaseParser {
    /// 常見的中文暱稱對應到 Steam 上的名稱
    static let nicknames: [String: String] = [
        "哈迪斯": "Hades",
        "黑帝斯": "Hades",
        "艾爾登法環": "ELDEN RING",
        "老頭環": "ELDEN RING",
        "星露谷物語": "Stardew Valley",
        "星露谷": "Stardew Valley",
        "空洞騎士": "Hollow Knight",
        "蔚藍": "Celeste",
        "泰拉瑞亞": "Terraria",
        "傳送門2": "Portal 2",
        "殺戮尖塔": "Slay the Spire",
        "博德之門3": "Baldur's Gate 3",
        "柏德之門3": "Baldur's Gate 3",
        "電馭叛客2077": "Cyberpunk 2077",
        "吸血鬼倖存者": "Vampire Survivors",
        "小丑牌": "Balatro",
        "死亡細胞": "Dead Cells",
        "星际拓荒": "Outer Wilds",
        "星際拓荒": "Outer Wilds",
        "邪惡冥刻": "Inscryption",
        "極樂迪斯可": "Disco Elysium",
        "深海迷航": "Subnautica",
    ]

    /// 分隔多款遊戲的字詞
    private static let separators = ["，", ",", "、", "；", ";", "還有", "以及", "跟", "和", " and ", " & "]

    /// 和遊戲名稱無關、要拿掉的字詞（長的放前面，避免先拿掉短的造成殘字）
    private static let fillers = [
        "在 Steam 上", "在Steam上", "在 Steam", "在Steam", "Steam 上", "Steam上",
        "on sale", "purchased", "bought", "got", "for", "buy",
        "特賣會", "特賣", "特價", "打折", "半價", "折扣", "優惠", "限時",
        "入手了", "入手", "買了", "購買", "花了", "只要", "總共", "一共", "終於", "剛剛", "價格",
    ]

    /// 單一個字的贅字只從每段文字的頭尾拿掉，避免破壞遊戲名稱（例如「以撒的結合」）
    private static let edgeFillers: Set<Character> = ["我", "用", "在", "了", "才", "剛", "買", "花"]
    /// 「以」「的」常出現在遊戲名稱的頭尾，只有單獨成為一段時才拿掉
    private static let standaloneFillers: Set<Character> = edgeFillers.union(["以", "的"])

    static func parse(_ sentence: String, today: Date, calendar: Calendar = .current) -> [ParsedPurchase] {
        let text = sentence.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return [] }

        // 整句只有一個日期時，套用到每一款遊戲
        let sharedDate = extractDate(from: text, today: today, calendar: calendar)?.date

        return split(text).compactMap { segment in
            var remaining = segment
            var date = sharedDate
            if let match = extractDate(from: remaining, today: today, calendar: calendar) {
                date = match.date
                remaining.removeSubrange(match.range)
            }
            var price: Int?
            if let match = extractPrice(from: remaining) {
                price = match.price
                remaining.removeSubrange(match.range)
            }
            let name = cleanName(remaining)
            guard !name.isEmpty else { return nil }
            return ParsedPurchase(name: nicknames[name] ?? name, price: price, date: date)
        }
        .prefix(AIPrompts.maxPurchases)
        .map { $0 }
    }

    // MARK: - 分段

    static func split(_ text: String) -> [String] {
        var segments = [text]
        for separator in separators {
            segments = segments.flatMap { $0.components(separatedBy: separator) }
        }
        return segments
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    // MARK: - 價格

    private static let pricePatterns: [String] = [
        #"(?:NT\$|NTD|TWD|\$)\s*(\d[\d,]*)"#,
        #"(\d[\d,]*)\s*(?:塊錢|塊|元|NTD|TWD|dollars?)"#,
        #"(?i)\bfor\s+(\d[\d,]*)"#,
    ]

    static func extractPrice(from text: String) -> (price: Int, range: Range<String.Index>)? {
        for pattern in pricePatterns {
            guard
                let regex = try? NSRegularExpression(pattern: pattern),
                let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
                let whole = Range(match.range, in: text),
                let digits = Range(match.range(at: 1), in: text),
                let price = Int(text[digits].replacingOccurrences(of: ",", with: "")),
                GameDraft.priceRange.contains(price)
            else { continue }
            return (price, whole)
        }
        return nil
    }

    // MARK: - 日期

    static func extractDate(
        from text: String, today: Date, calendar: Calendar
    ) -> (date: Date, range: Range<String.Index>)? {
        let start = calendar.startOfDay(for: today)

        func daysAgo(_ days: Int) -> Date? {
            calendar.date(byAdding: .day, value: -days, to: start)
        }

        // 固定字詞
        let relative: [(String, Int)] = [
            ("大前天", 3), ("前天", 2), ("昨天", 1), ("昨晚", 1), ("今天", 0), ("今晚", 0), ("剛剛", 0),
            ("the day before yesterday", 2), ("yesterday", 1), ("today", 0),
        ]
        for (word, days) in relative {
            if let range = text.range(of: word, options: .caseInsensitive), let date = daysAgo(days) {
                return (date, range)
            }
        }

        // N 天前、N days ago
        if let (numbers, range) = firstMatch(#"(\d{1,3})\s*(?:天前|days? ago)"#, in: text),
           let days = Int(numbers[0]), let date = daysAgo(days) {
            return (date, range)
        }

        // 三天前、兩天前
        if let (numbers, range) = firstMatch(#"([一二兩三四五六七八九十])\s*天前"#, in: text),
           let days = ["一": 1, "二": 2, "兩": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9, "十": 10][numbers[0]],
           let date = daysAgo(days) {
            return (date, range)
        }

        // 上週六、上禮拜天、上星期一；只有「上週」就是 7 天前
        if let (numbers, range) = firstMatch(#"上(?:週|周|禮拜|星期)([一二三四五六日天])?"#, in: text) {
            if numbers[0].isEmpty {
                if let date = daysAgo(7) { return (date, range) }
            } else if let date = lastWeek(weekday: numbers[0], from: start, calendar: calendar) {
                return (date, range)
            }
        }

        // 2026-12-16、2026/12/16、2026年12月16日
        if let (numbers, range) = firstMatch(#"(\d{4})\s*[-/年]\s*(\d{1,2})\s*[-/月]\s*(\d{1,2})\s*[日號]?"#, in: text),
           let date = day(year: Int(numbers[0]), month: Int(numbers[1]), day: Int(numbers[2]), calendar: calendar),
           date <= start {
            return (date, range)
        }

        // 12/16、12月16日：今年的日期在未來時改成去年
        if let (numbers, range) = firstMatch(#"(\d{1,2})\s*[/月]\s*(\d{1,2})\s*[日號]?"#, in: text) {
            let year = calendar.component(.year, from: start)
            let month = Int(numbers[0]), dayOfMonth = Int(numbers[1])
            if let date = day(year: year, month: month, day: dayOfMonth, calendar: calendar) {
                if date <= start { return (date, range) }
                if let lastYear = day(year: year - 1, month: month, day: dayOfMonth, calendar: calendar) {
                    return (lastYear, range)
                }
            }
        }
        return nil
    }

    /// 上一週的星期幾（週一為一週的開始）
    private static func lastWeek(weekday: String, from start: Date, calendar: Calendar) -> Date? {
        // 1 = 週一 … 7 = 週日
        let target = ["一": 1, "二": 2, "三": 3, "四": 4, "五": 5, "六": 6, "日": 7, "天": 7][weekday]
        guard let target else { return nil }
        let todayWeekday = (calendar.component(.weekday, from: start) + 5) % 7 + 1
        // 先回到本週一，再往前 7 天就是上週一
        guard let thisMonday = calendar.date(byAdding: .day, value: -(todayWeekday - 1), to: start) else { return nil }
        return calendar.date(byAdding: .day, value: target - 1 - 7, to: thisMonday)
    }

    private static func day(year: Int?, month: Int?, day: Int?, calendar: Calendar) -> Date? {
        let components = DateComponents(year: year, month: month, day: day)
        guard components.isValidDate(in: calendar) else { return nil }
        return calendar.date(from: components)
    }

    /// 回傳每個擷取群組的文字（沒有配對到的群組是空字串）和整段的範圍
    private static func firstMatch(_ pattern: String, in text: String) -> ([String], Range<String.Index>)? {
        guard
            let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
            let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
            let whole = Range(match.range, in: text)
        else { return nil }
        let groups = (1..<match.numberOfRanges).map { index in
            Range(match.range(at: index), in: text).map { String(text[$0]) } ?? ""
        }
        return (groups, whole)
    }

    // MARK: - 名稱

    static func cleanName(_ text: String) -> String {
        var name = text
        for filler in fillers {
            if filler.allSatisfy(\.isASCII) {
                // 英文字詞要整個字配對，避免把 "Fortnite" 裡的 "for" 拿掉
                let pattern = "(?i)\\b" + NSRegularExpression.escapedPattern(for: filler) + "\\b"
                name = name.replacingOccurrences(of: pattern, with: " ", options: .regularExpression)
            } else {
                name = name.replacingOccurrences(of: filler, with: " ")
            }
        }
        let trimSet = CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters).union(.symbols)
        return name
            .components(separatedBy: .whitespaces)
            .filter { token in !token.allSatisfy(standaloneFillers.contains) }
            .map { token in
                var token = Substring(token)
                while let first = token.first, edgeFillers.contains(first) { token = token.dropFirst() }
                while let last = token.last, edgeFillers.contains(last) { token = token.dropLast() }
                return String(token)
            }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .trimmingCharacters(in: trimSet)
    }
}
