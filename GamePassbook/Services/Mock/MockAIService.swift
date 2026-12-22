import Foundation

/// 示範模式的 AI：用規則解析句子，消費分析用統計數字套固定模板，再一小段一小段送出，模擬串流。
struct MockAIService: AIServicing {
    /// 測試時設成 0，不用等
    var delay: Duration = .milliseconds(35)
    let source = AISource.mock

    func parsePurchases(from sentence: String, today: Date) async throws -> [ParsedPurchase] {
        if delay > .zero { try await Task.sleep(for: .milliseconds(700)) }
        return MockPurchaseParser.parse(sentence, today: today)
    }

    func analyzeSpending(_ summary: SpendingSummary, language: AIResponseLanguage) -> AsyncThrowingStream<String, Error> {
        let text = MockSpendingAnalysis.text(for: summary)
        let delay = delay
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    if delay > .zero { try await Task.sleep(for: .milliseconds(600)) }
                    for chunk in MockSpendingAnalysis.chunks(of: text) {
                        try Task.checkCancellation()
                        continuation.yield(chunk)
                        if delay > .zero { try await Task.sleep(for: delay) }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// 示範模式的消費分析模板。文字放在 Localizable.xcstrings，所以會跟著 App 的語言。
enum MockSpendingAnalysis {
    static func text(for summary: SpendingSummary) -> String {
        guard summary.gameCount > 0 else {
            return String(localized: "ai.mock.empty")
        }

        let facts = SpendingFacts(summary: summary)
        return SpendingFacts.report(overview: facts.overview, value: facts.value, advice: facts.advice)
    }

    /// 切成小段送出，模擬串流（每段 4 個字）
    static func chunks(of text: String, size: Int = 4) -> [String] {
        var chunks: [String] = []
        var index = text.startIndex
        while index < text.endIndex {
            let end = text.index(index, offsetBy: size, limitedBy: text.endIndex) ?? text.endIndex
            chunks.append(String(text[index..<end]))
            index = end
        }
        return chunks
    }
}
