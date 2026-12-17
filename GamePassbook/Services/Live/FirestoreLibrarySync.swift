import FirebaseFirestore
import Foundation

/// 正式模式的收藏庫備份：`users/{uid}/library/{id}`，只有本人能讀寫（見 firestore.rules）。
///
/// 新增、修改、刪除不等待伺服器回應：Firestore SDK 會先寫進本機快取，
/// 離線時排隊，恢復連線後自動送出。
struct FirestoreLibrarySync: LibrarySyncing {
    private func collection(uid: String) -> CollectionReference {
        Firestore.firestore()
            .collection("users").document(uid)
            .collection("library")
    }

    func upsert(_ record: OwnedGameRecord, uid: String) async throws {
        // Date 會轉成 Firestore Timestamp，UUID 轉成字串
        try collection(uid: uid)
            .document(record.id.uuidString)
            .setData(from: record, completion: nil)
    }

    func delete(id: UUID, uid: String) async throws {
        collection(uid: uid)
            .document(id.uuidString)
            .delete(completion: nil)
    }

    func fetchAll(uid: String) async throws -> [OwnedGameRecord] {
        let snapshot = try await collection(uid: uid).getDocuments()
        // 解析失敗的文件（例如舊版本的欄位）直接略過，不讓整個還原失敗
        return snapshot.documents.compactMap { try? $0.data(as: OwnedGameRecord.self) }
    }

    /// 刪除帳號時呼叫，要等伺服器確認刪除完成
    func deleteAll(uid: String) async throws {
        let snapshot = try await collection(uid: uid).getDocuments(source: .server)
        // 一個 batch 最多 500 筆寫入
        for chunk in snapshot.documents.chunked(into: 500) {
            let batch = Firestore.firestore().batch()
            for document in chunk {
                batch.deleteDocument(document.reference)
            }
            try await batch.commit()
        }
    }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
