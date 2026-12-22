import Foundation

/// 消費分析的事實，依統計數字組成句子。文字在 Localizable.xcstrings，所以會跟著 App 的語言。
/// 示範模式直接顯示；裝置端模型用它當作唯一的資料來源，避免自己計算或編造數字。
struct SpendingFacts: Equatable, Sendable {
    var overview: String
    var value: String
    var advice: String

    init(summary: SpendingSummary) {
        // 1. 消費概況
        overview = String(localized: "ai.mock.overview \(summary.gameCount) \(summary.totalSpent.twd) \(summary.totalValue.twd)")
        if let discount = summary.averageDiscountPercent, summary.totalSaved > 0 {
            overview += String(localized: "ai.mock.saved \(summary.totalSaved.twd) \(discount)")
        }
        if let genre = summary.genres.first {
            overview += String(localized: "ai.mock.genre \(genre.genre) \(genre.count)")
        }

        // 2. 最划算與最不划算
        if let best = summary.bestValue.first {
            value = String(localized: "ai.mock.best \(best.name) \(Self.costText(best.costPerHour))")
            if let worst = summary.worstValue.first {
                value += String(localized: "ai.mock.worst \(worst.name) \(Self.costText(worst.costPerHour))")
            }
        } else {
            value = String(localized: "ai.mock.noPlaytime")
        }

        // 3. 建議
        advice = (summary.averageDiscountPercent ?? 0) >= 40
            ? String(localized: "ai.mock.advice.goodDiscount")
            : String(localized: "ai.mock.advice.waitForSale")
        if let worst = summary.worstValue.first {
            advice += String(localized: "ai.mock.advice.playMore \(worst.name)")
        }
    }

    /// 組成 `AIInsightText` 看得懂的格式：標題一行、內文一行。還沒有內容的段落連標題一起略過，
    /// 所以串流時文字只會往後增加。
    static func report(overview: String, value: String, advice: String) -> String {
        [
            (String(localized: "ai.section.overview"), overview),
            (String(localized: "ai.section.value"), value),
            (String(localized: "ai.section.advice"), advice),
        ]
        .map { title, body in
            // 標題由程式加上，內文裡的 Markdown 星號和換行都拿掉
            (title, body.filter { $0 != "*" }.split(whereSeparator: \.isNewline).joined(separator: " "))
        }
        .filter { !$0.1.isEmpty }
        .map { "**\($0.0)**\n\($0.1)" }
        .joined(separator: "\n\n")
    }

    /// 每小時成本：未滿 10 元顯示一位小數
    static func costText(_ cost: Double) -> String {
        cost < 10
            ? cost.formatted(.currency(code: "TWD").precision(.fractionLength(1)))
            : Int(cost.rounded()).twd
    }
}
