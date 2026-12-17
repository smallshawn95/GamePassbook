import FirebaseFirestore
import Foundation

/// 正式模式的申訴與檢舉：寫入 `reports`，在 Firebase 主控台處理。
/// 安全規則：登入就能新增、reporterUid 必須是自己，一般使用者不能讀取。
struct FirestoreReportService: ReportServicing {
    func submit(_ report: Report, reporterUid: String) async throws {
        var data: [String: Any] = [
            "type": report.kind.rawValue,
            "reporterUid": reporterUid,
            "message": report.message,
            "status": "open",
            "createdAt": FieldValue.serverTimestamp(),
        ]
        if let targetUid = report.targetUid { data["targetUid"] = targetUid }
        if let steamID = report.steamID { data["steamID"] = steamID }
        _ = try await Firestore.firestore().collection("reports").addDocument(data: data)
    }
}
