import Foundation

/// 排行榜：上傳自己的統計、讀取排行、建立和加入好友群組。
protocol LeaderboardServicing: Sendable {
    func uploadProfile(uid: String, displayName: String, showAmounts: Bool, stats: UserStats) async throws
    /// 依排行項目由高到低排序。金額類排行會排除 showAmounts == false 的玩家。
    func entries(metric: LeaderboardMetric, scope: LeaderboardScope) async throws -> [LeaderboardEntry]
    func groups(uid: String) async throws -> [LeaderboardGroup]
    func createGroup(name: String, uid: String) async throws -> LeaderboardGroup
    func joinGroup(inviteCode: String, uid: String) async throws -> LeaderboardGroup
    func leaveGroup(inviteCode: String, uid: String) async throws
    /// 刪除帳號時移除公開資料，並退出所有群組
    func removeProfile(uid: String) async throws
}
