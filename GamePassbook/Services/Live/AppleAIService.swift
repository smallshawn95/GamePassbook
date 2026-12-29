import Foundation
import FoundationModels
import OSLog

/// Apple Intelligence 的裝置端模型（Foundation Models，iOS 26 以上）。
/// 免費、不需要帳號和網路，句子和統計數字都不會離開手機。
///
/// 模型比 Gemini 小，所以分工不同：模型只負責理解和寫文章，
/// 價格由 `OnDevicePurchaseFilter` 核對，日期和統計數字由程式算好。
@available(iOS 26.0, *)
struct AppleAIService: AIServicing {
    let source = AISource.onDevice

    private static let logger = Logger(subsystem: "com.smallshawn95.gamepassbook", category: "AppleAI")

    /// 裝置支援、已開啟 Apple Intelligence、模型下載完成，而且支援 App 目前的語言
    static var isAvailable: Bool {
        let model = SystemLanguageModel.default
        let locale = switch AIResponseLanguage.current {
        case .traditionalChinese: Locale(identifier: "zh-Hant-TW")
        case .english: Locale(identifier: "en-US")
        }
        return model.isAvailable && model.supportsLocale(locale)
    }

    // MARK: - 一句話新增

    @Generable
    enum Status {
        case bought
        case playedOnly
        case wantsToBuy
        case notAGame
    }

    @Generable
    struct Mention {
        @Guide(description: "Game title copied from the sentence, without price or date")
        var name: String
        @Guide(description: "What the user says about this game")
        var status: Status
        @Guide(description: "Number paid for this game, copied from the sentence. Null when no price is written")
        var price: Int?
        @Guide(description: "Purchase time words copied from the sentence. Null when none are written")
        var dateText: String?
    }

    @Generable
    struct Mentions {
        @Guide(description: "Each different game once, in sentence order. Empty when no game is mentioned", .maximumCount(AIPrompts.maxPurchases))
        var games: [Mention]
    }

    func parsePurchases(from sentence: String, today: Date) async throws -> [ParsedPurchase] {
        do {
            let session = LanguageModelSession(instructions: AIPrompts.onDeviceParseInstruction)
            let response = try await session.respond(
                to: sentence,
                generating: Mentions.self,
                // 同一句話每次都得到相同結果
                options: GenerationOptions(samplingMode: .greedy, maximumResponseTokens: 800)
            )
            let mentions = response.content.games.map {
                GameMention(name: $0.name, isBought: $0.status == .bought, price: $0.price, dateText: $0.dateText)
            }
            return OnDevicePurchaseFilter.purchases(from: mentions, sentence: sentence, today: today)
        } catch {
            throw Self.map(error)
        }
    }

    // MARK: - 消費分析

    @Generable
    struct Report {
        @Guide(description: "Two or three sentences about the overview facts")
        var overview: String
        @Guide(description: "Two or three sentences about the value facts")
        var value: String
        @Guide(description: "Two or three sentences with the suggestions")
        var advice: String
    }

    func analyzeSpending(_ summary: SpendingSummary, language: AIResponseLanguage) -> AsyncThrowingStream<String, Error> {
        let facts = SpendingFacts(summary: summary)
        return AsyncThrowingStream { continuation in
            // 收藏庫是空的就沒有事實可以寫，直接回覆固定文字
            guard summary.gameCount > 0 else {
                continuation.yield(String(localized: "ai.mock.empty"))
                continuation.finish()
                return
            }
            let task = Task {
                do {
                    let session = LanguageModelSession(instructions: AIPrompts.onDeviceAnalysisInstruction(language: language))
                    let stream = session.streamResponse(
                        to: AIPrompts.onDeviceAnalysisMessage(facts),
                        generating: Report.self,
                        options: GenerationOptions(samplingMode: nil, temperature: 0.5, maximumResponseTokens: 1000)
                    )
                    // 每次收到的是「到目前為止的全部內容」，只送出新增的部分
                    var sent = ""
                    for try await snapshot in stream {
                        let report = snapshot.content
                        let text = SpendingFacts.report(
                            overview: report.overview ?? "", value: report.value ?? "", advice: report.advice ?? ""
                        )
                        guard text.hasPrefix(sent), text.count > sent.count else { continue }
                        continuation.yield(String(text.dropFirst(sent.count)))
                        sent = text
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: Self.map(error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: - 錯誤

    /// 把 SDK 的錯誤轉成畫面上看得懂的訊息。iOS 27 改用新的錯誤型別，兩種都要處理。
    static func map(_ error: any Error) -> any Error {
        if error is CancellationError || error is ServiceError { return error }
        logger.error("On-device model failed: \(String(reflecting: error), privacy: .public)")
        if #available(iOS 27.0, *), let error = error as? LanguageModelError {
            return switch error {
            case .guardrailViolation, .refusal, .unsupportedLanguageOrLocale: ServiceError.aiBlocked
            case .rateLimited: ServiceError.rateLimited
            default: ServiceError.aiUnavailable
            }
        }
        if let error = error as? LanguageModelSession.GenerationError {
            return switch error {
            case .guardrailViolation, .refusal, .unsupportedLanguageOrLocale: ServiceError.aiBlocked
            case .rateLimited: ServiceError.rateLimited
            default: ServiceError.aiUnavailable
            }
        }
        return ServiceError.aiUnavailable
    }
}
