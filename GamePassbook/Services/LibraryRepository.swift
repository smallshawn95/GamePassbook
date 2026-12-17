import Foundation
import SwiftData

/// 收藏庫的新增、修改、刪除都經過這裡：先存進 SwiftData，再交給 SessionStore 上傳到雲端備份。
@MainActor
struct LibraryRepository {
    let context: ModelContext
    /// 訪客或 Preview 時為 nil，不上傳
    var session: SessionStore?

    func add(_ game: OwnedGame) throws {
        context.insert(game)
        try context.save()
        session?.recordSaved(game.record)
        session?.scheduleStatsUpload(context: context)
    }

    /// 呼叫前先改好 game 的欄位
    func update(_ game: OwnedGame) throws {
        game.updatedAt = .now
        try context.save()
        session?.recordSaved(game.record)
        session?.scheduleStatsUpload(context: context)
    }

    func delete(_ game: OwnedGame) throws {
        let id = game.id
        context.delete(game)
        try context.save()
        session?.recordDeleted(id: id)
        session?.scheduleStatsUpload(context: context)
    }
}
