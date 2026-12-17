import Foundation

/// 示範模式的排行榜：內建 15 位假玩家和 2 個假群組，自己上傳的統計也會一起排名。
actor MockLeaderboardService: LeaderboardServicing {
    private var players: [String: LeaderboardEntry]
    private var groupsByCode: [String: LeaderboardGroup]

    init(myUID: String = MockAuthService.mockUID) {
        players = Dictionary(uniqueKeysWithValues: Self.fakePlayers.map { ($0.uid, $0) })
        let dorm = LeaderboardGroup(
            inviteCode: "DRM304",
            name: String(localized: "mock.group.dorm"),
            ownerUid: "mock-01",
            memberUids: ["mock-01", "mock-02", "mock-03", "mock-04", "mock-05", myUID]
        )
        let club = LeaderboardGroup(
            inviteCode: "CLUB42",
            name: String(localized: "mock.group.club"),
            ownerUid: "mock-06",
            memberUids: ["mock-06", "mock-07", "mock-08", "mock-09", "mock-10", "mock-11", "mock-12", myUID]
        )
        groupsByCode = [dorm.inviteCode: dorm, club.inviteCode: club]
    }

    func uploadProfile(uid: String, displayName: String, showAmounts: Bool, stats: UserStats) async throws {
        // 和正式版一樣：不公開金額時連數字都不保存
        var stored = stats
        if !showAmounts {
            stored.totalSpent = 0
            stored.totalValue = 0
            stored.totalSaved = 0
        }
        players[uid] = LeaderboardEntry(uid: uid, displayName: displayName, showAmounts: showAmounts, stats: stored)
    }

    func entries(metric: LeaderboardMetric, scope: LeaderboardScope) async throws -> [LeaderboardEntry] {
        try await Task.sleep(for: .milliseconds(300))
        var candidates = Array(players.values)
        if case .group(let group) = scope {
            let members = Set(groupsByCode[group.inviteCode]?.memberUids ?? group.memberUids)
            candidates = candidates.filter { members.contains($0.uid) }
        }
        if metric.involvesAmount {
            candidates = candidates.filter(\.showAmounts)
        }
        return Array(
            candidates
                .sorted { metric.value(in: $0.stats) > metric.value(in: $1.stats) }
                .prefix(50)
        )
    }

    func groups(uid: String) async throws -> [LeaderboardGroup] {
        groupsByCode.values
            .filter { $0.memberUids.contains(uid) }
            .sorted { $0.name < $1.name }
    }

    func createGroup(name: String, uid: String) async throws -> LeaderboardGroup {
        var code = Self.makeInviteCode()
        while groupsByCode[code] != nil { code = Self.makeInviteCode() }
        let group = LeaderboardGroup(inviteCode: code, name: name, ownerUid: uid, memberUids: [uid])
        groupsByCode[code] = group
        return group
    }

    func joinGroup(inviteCode: String, uid: String) async throws -> LeaderboardGroup {
        let code = inviteCode.uppercased()
        guard var group = groupsByCode[code] else { throw ServiceError.groupNotFound }
        if !group.memberUids.contains(uid) { group.memberUids.append(uid) }
        groupsByCode[code] = group
        return group
    }

    func leaveGroup(inviteCode: String, uid: String) async throws {
        groupsByCode[inviteCode]?.memberUids.removeAll { $0 == uid }
    }

    func removeProfile(uid: String) async throws {
        players[uid] = nil
        for code in groupsByCode.keys {
            groupsByCode[code]?.memberUids.removeAll { $0 == uid }
        }
    }

    /// 邀請碼不用 0、O、1、I 這類容易看錯的字元
    static func makeInviteCode() -> String {
        let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        return String((0..<6).map { _ in alphabet.randomElement()! })
    }

    private static let fakePlayers: [LeaderboardEntry] = {
        // (暱稱, 公開金額, 款數, 總花費, 總價值, 遊玩時數)
        let rows: [(String, Bool, Int, Int, Int, Double)] = [
            ("PixelHunter", true, 142, 18_430, 52_900, 2_310),
            ("SaleSniper", true, 268, 21_050, 98_700, 1_480),
            ("Nyanko", true, 57, 9_870, 15_200, 1_920),
            ("RogueLiker", false, 93, 12_600, 31_400, 3_050),
            ("Kaito_tw", true, 34, 6_120, 8_940, 860),
            ("BacklogKing", true, 411, 27_800, 154_300, 990),
            ("MeowMeow", true, 18, 3_460, 4_200, 640),
            ("Ironclad", false, 76, 11_200, 22_800, 2_740),
            ("Hollowbean", true, 49, 7_380, 12_650, 1_210),
            ("Tanuki", true, 122, 14_900, 41_000, 1_670),
            ("LateNightLoot", true, 65, 10_450, 19_800, 1_050),
            ("QuietFarmer", false, 23, 2_980, 4_760, 2_200),
            ("StarRider", true, 88, 16_300, 26_100, 1_390),
            ("BlueLobster", true, 12, 1_850, 2_400, 320),
            ("GG_Ray", true, 151, 19_700, 47_300, 2_060),
        ]
        return rows.enumerated().map { index, row in
            let (name, showAmounts, count, spent, value, hours) = row
            return LeaderboardEntry(
                uid: String(format: "mock-%02d", index + 1),
                displayName: name,
                showAmounts: showAmounts,
                stats: UserStats(gameCount: count, totalSpent: spent, totalValue: value, totalSaved: value - spent, totalHours: hours)
            )
        }
    }()
}
