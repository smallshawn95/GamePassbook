import Foundation

/// 目前由誰提供 AI，用來在畫面上說明資料會送到哪裡
enum AISource: Sendable {
    /// Apple Intelligence 裝置端模型，資料不離開手機
    case onDevice
    /// Firebase AI Logic 的 Gemini
    case gemini
    /// 示範模式的內建規則和模板
    case mock
}

/// 一句話新增、消費分析。實作有 Apple 裝置端模型、Gemini 和 Mock。
protocol AIServicing: Sendable {
    var source: AISource { get }
    /// 從「昨天特賣 90 塊買了 Hades」這類句子解析出購買紀錄
    func parsePurchases(from sentence: String, today: Date) async throws -> [ParsedPurchase]
    /// 依統計摘要產生消費分析，用串流一段一段回傳；回覆語言跟著 `language`
    func analyzeSpending(_ summary: SpendingSummary, language: AIResponseLanguage) -> AsyncThrowingStream<String, Error>
}
