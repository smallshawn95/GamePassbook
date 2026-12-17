import Foundation

/// 登入時合併本機和雲端收藏庫（純函式，方便測試）。
///
/// 規則：
/// - 同一個 id：保留 `updatedAt` 較新的一邊
/// - 只在本機（例如訪客時新增）：上傳
/// - 只在雲端（例如換手機）：下載到本機
/// - id 不同但同一款 Steam 遊戲（appID 相同）：視為同一筆，保留較新的內容、沿用雲端的 id，避免重複
///
/// 限制：沒有記錄刪除紀錄（tombstone），在另一支手機刪掉、這支手機還留著的遊戲會再被上傳回去。
enum LibraryMerge {
    struct Plan: Equatable {
        /// 要從本機刪掉的紀錄（被雲端同一款遊戲取代）
        var localDeletes: [UUID] = []
        /// 要新增或覆蓋到本機的紀錄
        var localUpserts: [OwnedGameRecord] = []
        /// 要上傳到雲端的紀錄
        var remoteUpserts: [OwnedGameRecord] = []

        var isEmpty: Bool { localDeletes.isEmpty && localUpserts.isEmpty && remoteUpserts.isEmpty }
    }

    static func plan(local: [OwnedGameRecord], remote: [OwnedGameRecord]) -> Plan {
        var plan = Plan()
        var unmatchedRemote = Dictionary(remote.map { ($0.id, $0) }) { first, second in
            first.updatedAt >= second.updatedAt ? first : second
        }
        var unmatchedLocal: [OwnedGameRecord] = []

        // 1. 同一個 id
        for record in local {
            guard let remoteRecord = unmatchedRemote.removeValue(forKey: record.id) else {
                unmatchedLocal.append(record)
                continue
            }
            if remoteRecord.updatedAt > record.updatedAt {
                plan.localUpserts.append(remoteRecord)
            } else if record.updatedAt > remoteRecord.updatedAt {
                plan.remoteUpserts.append(record)
            }
        }

        // 2. 同一款 Steam 遊戲（appID 相同）
        var remoteByAppID: [Int: OwnedGameRecord] = [:]
        for record in unmatchedRemote.values.sorted(by: { $0.createdAt < $1.createdAt }) {
            if let appID = record.appID, remoteByAppID[appID] == nil {
                remoteByAppID[appID] = record
            }
        }

        for record in unmatchedLocal {
            guard let appID = record.appID, let remoteRecord = remoteByAppID.removeValue(forKey: appID) else {
                // 3. 只在本機
                plan.remoteUpserts.append(record)
                continue
            }
            unmatchedRemote.removeValue(forKey: remoteRecord.id)
            plan.localDeletes.append(record.id)
            if record.updatedAt > remoteRecord.updatedAt {
                var merged = record
                merged.id = remoteRecord.id
                merged.createdAt = min(record.createdAt, remoteRecord.createdAt)
                plan.localUpserts.append(merged)
                plan.remoteUpserts.append(merged)
            } else {
                plan.localUpserts.append(remoteRecord)
            }
        }

        // 4. 只在雲端
        plan.localUpserts += unmatchedRemote.values.sorted { $0.createdAt < $1.createdAt }
        return plan
    }
}
