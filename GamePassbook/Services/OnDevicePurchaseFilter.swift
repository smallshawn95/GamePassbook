import Foundation

/// 裝置端模型從句子裡讀到的一款遊戲（還沒核對）
struct GameMention: Hashable, Sendable {
    var name: String
    /// 句子說的是「買了」；只是玩過或想買時為 false
    var isBought: Bool
    var price: Int?
    /// 句子裡描述購買時間的字詞，例如「昨天」
    var dateText: String?
}

/// 核對裝置端模型的結果（純函式，方便測試）。
/// 裝置端模型比較小，偶爾會重複同一款遊戲，或填上句子裡沒有的價格，
/// 所以只留下句子裡真的找得到的內容；日期由程式推算，不讓模型計算。
enum OnDevicePurchaseFilter {
    static func purchases(
        from mentions: [GameMention],
        sentence: String,
        today: Date,
        calendar: Calendar = .current
    ) -> [ParsedPurchase] {
        let haystack = normalize(sentence)
        // 先拿掉遊戲名稱再找價格，避免把「Portal 2」的 2 當成價格
        let priceText = mentions.map(\.name).filter { !$0.isEmpty }.reduce(sentence) { text, name in
            text.replacingOccurrences(of: name, with: " ", options: .caseInsensitive)
        }
        let sharedDate = MockPurchaseParser.extractDate(from: sentence, today: today, calendar: calendar)?.date

        var seen: Set<String> = []
        var result: [ParsedPurchase] = []
        for mention in mentions where mention.isBought {
            let name = mention.name.trimmingCharacters(in: trimSet)
            let key = normalize(name)
            guard !key.isEmpty, haystack.contains(key), seen.insert(key).inserted else { continue }

            let date = mention.dateText
                .flatMap { haystack.contains(normalize($0)) ? $0 : nil }
                .flatMap { MockPurchaseParser.extractDate(from: $0, today: today, calendar: calendar)?.date }

            result.append(ParsedPurchase(
                name: String((MockPurchaseParser.nicknames[name] ?? name).prefix(GameDraft.maxNameLength)),
                price: mention.price.flatMap { isPrice($0, writtenIn: priceText) ? $0 : nil },
                date: date ?? sharedDate
            ))
        }
        return Array(result.prefix(AIPrompts.maxPurchases))
    }

    /// 句子裡真的寫了這個金額：阿拉伯數字（含千分位）或中文數字
    static func isPrice(_ price: Int, writtenIn text: String) -> Bool {
        guard GameDraft.priceRange.contains(price) else { return false }
        if price == 0, text.contains("免費") || text.localizedCaseInsensitiveContains("free") { return true }

        let halfWidth = text.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? text
        let numbers = halfWidth.matches(of: /\d[\d,]*/).compactMap { Int($0.output.replacing(",", with: "")) }
        if numbers.contains(price) { return true }

        guard price > 0 else { return false }
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "zh_Hant_TW")
        formatter.numberStyle = .spellOut
        guard let spelled = formatter.string(from: NSNumber(value: price)) else { return false }
        return text.replacing("兩", with: "二").contains(spelled)
    }

    private static let trimSet = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "「」『』《》\"“”，。、"))

    private static func normalize(_ text: String) -> String {
        text.lowercased().filter { !$0.isWhitespace }
    }
}
