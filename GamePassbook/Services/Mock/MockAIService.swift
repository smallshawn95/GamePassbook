import Foundation

/// 示範模式的 AI：用規則解析句子，消費分析用統計數字套固定模板。
/// 解析規則在階段 7 補完；目前先回傳空結果。
struct MockAIService: AIServicing {
    func parsePurchases(from sentence: String, today: Date) async throws -> [ParsedPurchase] {
        []
    }

    func analyzeSpending(_ summary: SpendingSummary) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            continuation.finish()
        }
    }
}
