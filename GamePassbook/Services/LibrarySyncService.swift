import Foundation

/// 本機 SwiftData 收藏庫和雲端備份 `users/{uid}/library` 之間的同步。
protocol LibrarySyncing: Sendable {
    func upsert(_ record: OwnedGameRecord, uid: String) async throws
    func delete(id: UUID, uid: String) async throws
    func fetchAll(uid: String) async throws -> [OwnedGameRecord]
    func deleteAll(uid: String) async throws
}
