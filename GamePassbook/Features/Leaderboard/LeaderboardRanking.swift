import Foundation

/// 把排行榜資料排成名次（純函式，方便測試）。
/// 同分同名次，下一名跳號（1、2、2、4），同分時依暱稱排序讓結果固定。
enum LeaderboardRanking {
    struct Row: Hashable, Identifiable {
        var rank: Int
        var entry: LeaderboardEntry
        var value: Double

        var id: String { entry.uid }
    }

    /// 自己在目前排行中的狀態
    enum MyStatus: Equatable {
        case ranked(Row)
        /// 金額類排行，而自己沒有公開金額
        case amountsHidden
        /// 不在名單內（全站只取前 50 名）
        case notListed
    }

    static func rows(_ entries: [LeaderboardEntry], metric: LeaderboardMetric) -> [Row] {
        let scored: [(entry: LeaderboardEntry, value: Double)] = entries.map { entry in
            (entry, metric.value(in: entry.stats))
        }
        let sorted = scored.sorted { lhs, rhs in
            if lhs.value != rhs.value {
                return lhs.value > rhs.value
            }
            return lhs.entry.displayName.localizedStandardCompare(rhs.entry.displayName) == .orderedAscending
        }

        var rows: [Row] = []
        for (index, item) in sorted.enumerated() {
            let rank = if let previous = rows.last, previous.value == item.value {
                previous.rank
            } else {
                index + 1
            }
            rows.append(Row(rank: rank, entry: item.entry, value: item.value))
        }
        return rows
    }

    static func myStatus(in rows: [Row], uid: String, metric: LeaderboardMetric, showAmounts: Bool) -> MyStatus {
        if let row = rows.first(where: { $0.entry.uid == uid }) {
            return .ranked(row)
        }
        if metric.involvesAmount && !showAmounts {
            return .amountsHidden
        }
        return .notListed
    }
}
