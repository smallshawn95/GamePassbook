import Foundation

/// 示範模式的 AI：用規則解析句子，消費分析用統計數字套固定模板。
/// 解析規則在下一步補完；目前先回傳空結果。
struct MockAIService: AIServicing {
    func parsePurchases(from sentence: String, today: Date) async throws -> [ParsedPurchase] {
        []
    }

    func analyzeSpending(_ summary: SpendingSummary, language: AIResponseLanguage) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            continuation.finish()
        }
    }
}
