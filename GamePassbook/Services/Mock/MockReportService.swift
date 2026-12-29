import Foundation
import OSLog

/// 示範模式的申訴與檢舉：只寫 log，畫面上照樣顯示「已送出」。
struct MockReportService: ReportServicing {
    private let logger = Logger(subsystem: "com.smallshawn95.gamepassbook", category: "Report")

    func submit(_ report: Report, reporterUid: String) async throws {
        try await Task.sleep(for: .milliseconds(300))
        logger.info("Mock report: \(report.kind.rawValue, privacy: .public) from \(reporterUid, privacy: .public): \(report.message, privacy: .public)")
    }
}
