import Foundation

/// 示範模式的收藏庫同步：什麼都不做，資料只存在本機 SwiftData。
struct NoopLibrarySync: LibrarySyncing {
    func upsert(_ record: OwnedGameRecord, uid: String) async throws {}
    func delete(id: UUID, uid: String) async throws {}
    func fetchAll(uid: String) async throws -> [OwnedGameRecord] { [] }
    func deleteAll(uid: String) async throws {}
}
