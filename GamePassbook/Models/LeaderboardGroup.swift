import Foundation

/// 好友群組，對應 Firestore `groups/{inviteCode}`。
struct LeaderboardGroup: Codable, Hashable, Sendable, Identifiable {
    /// 6 碼邀請碼，同時是文件 ID
    var inviteCode: String
    var name: String
    var ownerUid: String
    var memberUids: [String]

    var id: String { inviteCode }
}

/// 排行範圍
enum LeaderboardScope: Hashable, Sendable {
    case global
    case group(LeaderboardGroup)
}
