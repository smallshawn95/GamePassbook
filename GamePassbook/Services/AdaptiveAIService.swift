import Foundation
import Synchronization

/// 優先用 Apple 裝置端模型，不能用時改用備援（正式模式是 Gemini，示範模式是內建規則）。
/// 每次呼叫都重新檢查，因為使用者可能中途開啟 Apple Intelligence，或模型剛下載完。
///
/// 系統有時回報「可用」，實際執行卻失敗（例如 iOS 27 模擬器跑在 macOS 26 上）。
/// 發生後，這次啟動期間都改用備援：
/// - 備援是內建規則：資料一樣留在手機上，直接接手
/// - 備援是 Gemini：先顯示錯誤，畫面上的說明會改成 Gemini，使用者再試一次才會送出，
///   不會悄悄把原本說好留在手機上的內容送到雲端
///
/// 正式模式也用這個類別把 Gemini 和內建規則接在一起（見 `AppEnvironment.bootstrap`），
/// 這時 `onDevice` 是 Gemini。
final class AdaptiveAIService: AIServicing {
    private let onDevice: any AIServicing
    private let fallback: any AIServicing
    private let isOnDeviceAvailable: @Sendable () -> Bool
    private let hasFailed = Mutex(false)

    init(onDevice: any AIServicing, fallback: any AIServicing, isOnDeviceAvailable: @escaping @Sendable () -> Bool) {
        self.onDevice = onDevice
        self.fallback = fallback
        self.isOnDeviceAvailable = isOnDeviceAvailable
    }

    private var usesOnDevice: Bool {
        !hasFailed.withLock { $0 } && isOnDeviceAvailable()
    }

    var source: AISource { usesOnDevice ? onDevice.source : fallback.source }

    func parsePurchases(from sentence: String, today: Date) async throws -> [ParsedPurchase] {
        guard usesOnDevice else { return try await fallback.parsePurchases(from: sentence, today: today) }
        do {
            return try await onDevice.parsePurchases(from: sentence, today: today)
        } catch where shouldTakeOver(after: error) {
            return try await fallback.parsePurchases(from: sentence, today: today)
        }
    }

    func analyzeSpending(_ summary: SpendingSummary, language: AIResponseLanguage) -> AsyncThrowingStream<String, Error> {
        guard usesOnDevice else { return fallback.analyzeSpending(summary, language: language) }
        return AsyncThrowingStream { continuation in
            let task = Task {
                var hasOutput = false
                do {
                    do {
                        for try await chunk in onDevice.analyzeSpending(summary, language: language) {
                            hasOutput = true
                            continuation.yield(chunk)
                        }
                    } catch where shouldTakeOver(after: error) && !hasOutput {
                        for try await chunk in fallback.analyzeSpending(summary, language: language) {
                            continuation.yield(chunk)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// 只有「模型跑不動」才換備援；內容被安全過濾擋下、太頻繁或使用者取消都不算
    private func shouldTakeOver(after error: any Error) -> Bool {
        guard error as? ServiceError == .aiUnavailable else { return false }
        hasFailed.withLock { $0 = true }
        return fallback.source == .mock
    }

    /// iOS 26 以上包一層裝置端模型，舊版系統直接用備援
    static func make(fallback: any AIServicing, defaults: UserDefaults = .standard) -> any AIServicing {
        #if DEBUG
        // UI 測試要固定的結果，除非用 `-uiTestOnDeviceAI YES` 指定測試真的模型
        if defaults.string(forKey: "uiTestSession") != nil, !defaults.bool(forKey: "uiTestOnDeviceAI") {
            return fallback
        }
        #endif
        guard #available(iOS 26.0, *) else { return fallback }
        return AdaptiveAIService(
            onDevice: AppleAIService(),
            fallback: fallback,
            isOnDeviceAvailable: { AppleAIService.isAvailable }
        )
    }
}
