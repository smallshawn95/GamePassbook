import FirebaseAILogic
import Foundation

/// 正式模式的 AI：Firebase AI Logic（Gemini Developer API）。裝置不支援 Apple 裝置端模型時使用。
/// - 一句話新增：用 responseSchema 要求固定的 JSON，再交給 `AIResponseParser` 檢查
/// - 消費分析：只送統計摘要，用 generateContentStream 串流回傳
/// - 搭配 App Check（見 AppCheckSetup.swift），並使用限定次數的 App Check token，降低 token 被重複使用的風險
struct FirebaseAIService: AIServicing {
    /// 不確定處：Gemini 的模型名稱會隨 Google 更新而淘汰。
    /// 這裡用 firebase-ios-sdk 13.3 測試裡列出的模型；若主控台回報模型不存在，
    /// 請對照 https://firebase.google.com/docs/ai-logic/models 換成目前的 Flash 模型。
    static let modelName = "gemini-3.1-flash-lite"

    let source = AISource.gemini

    private var ai: FirebaseAI {
        FirebaseAI.firebaseAI(backend: .googleAI(), useLimitedUseAppCheckTokens: true)
    }

    /// `{ games: [{ name, price?, date? }] }`
    static let purchaseSchema = Schema.object(properties: [
        "games": .array(
            items: .object(
                properties: [
                    "name": .string(description: "Official game title as listed on Steam"),
                    "price": .integer(description: "Amount paid in New Taiwan dollars"),
                    "date": .string(description: "Purchase date as yyyy-MM-dd"),
                ],
                optionalProperties: ["price", "date"]
            ),
            maxItems: AIPrompts.maxPurchases
        ),
    ])

    func parsePurchases(from sentence: String, today: Date) async throws -> [ParsedPurchase] {
        let model = ai.generativeModel(
            modelName: Self.modelName,
            // Gemini 3 以後不支援 temperature 等取樣參數，只設定輸出格式
            generationConfig: GenerationConfig(
                responseMIMEType: "application/json",
                responseSchema: Self.purchaseSchema
            ),
            systemInstruction: ModelContent(role: "system", parts: AIPrompts.parseInstruction(today: today))
        )
        do {
            let response = try await model.generateContent(sentence)
            guard let text = response.text else { throw ServiceError.invalidResponse }
            return try AIResponseParser.purchases(from: text, today: today)
        } catch {
            throw Self.map(error)
        }
    }

    func analyzeSpending(_ summary: SpendingSummary, language: AIResponseLanguage) -> AsyncThrowingStream<String, Error> {
        let model = ai.generativeModel(
            modelName: Self.modelName,
            generationConfig: GenerationConfig(maxOutputTokens: 1024),
            systemInstruction: ModelContent(role: "system", parts: AIPrompts.analysisInstruction(language: language))
        )
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let message = try AIPrompts.analysisMessage(summary)
                    for try await response in try model.generateContentStream(message) {
                        if let text = response.text {
                            continuation.yield(text)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: Self.map(error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// 把 SDK 的錯誤轉成畫面上看得懂的訊息
    static func map(_ error: any Error) -> any Error {
        switch error {
        case is CancellationError, is ServiceError:
            return error
        case let error as GenerateContentError:
            switch error {
            case .promptBlocked, .responseStoppedEarly:
                return ServiceError.aiBlocked
            case .internalError(let underlying):
                return mapUnderlying(underlying)
            default:
                return ServiceError.aiUnavailable
            }
        default:
            return mapUnderlying(error)
        }
    }

    private static func mapUnderlying(_ error: any Error) -> any Error {
        if error is URLError || (error as NSError).domain == NSURLErrorDomain {
            return ServiceError.network
        }
        // 不確定處：SDK 沒有公開配額錯誤的型別，只能從訊息判斷（HTTP 429 / RESOURCE_EXHAUSTED）
        let description = String(describing: error)
        if description.contains("429") || description.contains("RESOURCE_EXHAUSTED") {
            return ServiceError.rateLimited
        }
        return ServiceError.aiUnavailable
    }
}
