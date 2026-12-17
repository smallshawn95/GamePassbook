import Foundation

/// 申訴 Steam ID 被冒用、檢舉不當暱稱。
protocol ReportServicing: Sendable {
    func submit(_ report: Report, reporterUid: String) async throws
}
