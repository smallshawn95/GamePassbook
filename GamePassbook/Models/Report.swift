import Foundation

/// 申訴與檢舉，對應 Firestore `reports/{reportID}`。
struct Report: Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case steamIDClaim
        case nickname
    }

    var kind: Kind
    var message: String
    var targetUid: String?
    var steamID: String?
}
