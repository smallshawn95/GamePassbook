import Foundation

/// Gemini：一句話新增、消費分析。
protocol AIServicing: Sendable {
    /// 從「昨天特賣 90 塊買了 Hades」這類句子解析出購買紀錄
    func parsePurchases(from sentence: String, today: Date) async throws -> [ParsedPurchase]
    /// 依統計摘要產生消費分析，用串流一段一段回傳；回覆語言跟著 `language`
    func analyzeSpending(_ summary: SpendingSummary, language: AIResponseLanguage) -> AsyncThrowingStream<String, Error>
}
