import Testing
@testable import GamePassbook

struct LeaderboardRankingTests {
    private func entry(_ uid: String, _ name: String, games: Int = 0, spent: Int = 0, hours: Double = 0, public isPublic: Bool = true) -> LeaderboardEntry {
        LeaderboardEntry(
            uid: uid, displayName: name, showAmounts: isPublic,
            stats: UserStats(gameCount: games, totalSpent: spent, totalValue: spent, totalSaved: 0, totalHours: hours)
        )
    }

    @Test func sortsByMetricDescending() {
        let rows = LeaderboardRanking.rows(
            [entry("a", "A", games: 3), entry("b", "B", games: 10), entry("c", "C", games: 5)],
            metric: .gameCount
        )
        #expect(rows.map(\.entry.uid) == ["b", "c", "a"])
        #expect(rows.map(\.rank) == [1, 2, 3])
    }

    @Test func tiesShareRankAndSkipNext() {
        let rows = LeaderboardRanking.rows(
            [entry("a", "Amy", hours: 50), entry("b", "Bob", hours: 80), entry("c", "Cat", hours: 50), entry("d", "Dan", hours: 10)],
            metric: .totalHours
        )
        #expect(rows.map(\.rank) == [1, 2, 2, 4])
        // 同分依暱稱排序
        #expect(rows.map(\.entry.uid) == ["b", "a", "c", "d"])
    }

    @Test func usesTheSelectedMetric() {
        let entries = [entry("a", "A", games: 1, spent: 900), entry("b", "B", games: 9, spent: 100)]
        #expect(LeaderboardRanking.rows(entries, metric: .totalSpent).first?.entry.uid == "a")
        #expect(LeaderboardRanking.rows(entries, metric: .gameCount).first?.entry.uid == "b")
    }

    @Test func emptyEntriesGiveNoRows() {
        #expect(LeaderboardRanking.rows([], metric: .gameCount).isEmpty)
    }

    @Test func myStatusFindsMyRow() {
        let rows = LeaderboardRanking.rows([entry("me", "Me", games: 4), entry("x", "X", games: 7)], metric: .gameCount)
        let status = LeaderboardRanking.myStatus(in: rows, uid: "me", metric: .gameCount, showAmounts: false)
        guard case .ranked(let row) = status else {
            Issue.record("expected ranked, got \(status)")
            return
        }
        #expect(row.rank == 2)
    }

    @Test func myStatusExplainsHiddenAmounts() {
        let rows = LeaderboardRanking.rows([entry("x", "X", spent: 100)], metric: .totalSpent)
        #expect(LeaderboardRanking.myStatus(in: rows, uid: "me", metric: .totalSpent, showAmounts: false) == .amountsHidden)
        #expect(LeaderboardRanking.myStatus(in: rows, uid: "me", metric: .totalSpent, showAmounts: true) == .notListed)
        #expect(LeaderboardRanking.myStatus(in: rows, uid: "me", metric: .gameCount, showAmounts: false) == .notListed)
    }
}
