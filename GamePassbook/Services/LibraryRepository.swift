import Foundation
import SwiftData

/// 收藏庫的新增、修改、刪除都經過這裡，之後的同步也從這裡觸發。
@MainActor
struct LibraryRepository {
    let context: ModelContext

    func add(_ game: OwnedGame) throws {
        context.insert(game)
        try context.save()
    }

    /// 呼叫前先改好 game 的欄位
    func update(_ game: OwnedGame) throws {
        game.updatedAt = .now
        try context.save()
    }

    func delete(_ game: OwnedGame) throws {
        context.delete(game)
        try context.save()
    }
}
