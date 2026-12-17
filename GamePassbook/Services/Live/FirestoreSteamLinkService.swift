import FirebaseFirestore
import Foundation

/// 正式模式的 Steam 連結。
/// - `steamLinks/{steamID}`：`{ uid, createdAt }`，規則只允許在文件不存在時建立、uid 必須是自己
/// - `users/{uid}`：`steamID`、`lastPlaytimeSync`
struct FirestoreSteamLinkService: SteamLinkServicing {
    private var db: Firestore { Firestore.firestore() }

    func currentLink(uid: String) async throws -> SteamLink? {
        let snapshot = try await db.collection("users").document(uid).getDocument()
        guard let steamID = snapshot.data()?["steamID"] as? String else { return nil }
        let lastSync = (snapshot.data()?["lastPlaytimeSync"] as? Timestamp)?.dateValue()
        return SteamLink(steamID: steamID, lastSync: lastSync)
    }

    func link(steamID: String, uid: String) async throws {
        let linkReference = db.collection("steamLinks").document(steamID)

        // 先檢查有沒有人用過（登入後就能讀 steamLinks）
        let existing = try await linkReference.getDocument()
        if let owner = existing.data()?["uid"] as? String {
            guard owner == uid else { throw ServiceError.steamIDAlreadyLinked }
        } else {
            do {
                try await linkReference.setData([
                    "uid": uid,
                    "createdAt": FieldValue.serverTimestamp(),
                ])
            } catch let error as NSError where error.code == FirestoreErrorCode.permissionDenied.rawValue {
                // 檢查和寫入之間剛好被別人搶先登記，規則會拒絕這次寫入
                throw ServiceError.steamIDAlreadyLinked
            }
        }

        // 換了 Steam ID 時，舊的連結要釋放出來給別人用
        if let previous = try await currentLink(uid: uid), previous.steamID != steamID {
            try? await db.collection("steamLinks").document(previous.steamID).delete()
        }

        try await db.collection("users").document(uid).setData([
            "steamID": steamID,
            "lastPlaytimeSync": FieldValue.delete(),
        ], merge: true)
    }

    func unlink(steamID: String, uid: String) async throws {
        try await db.collection("steamLinks").document(steamID).delete()
        try await db.collection("users").document(uid).setData([
            "steamID": FieldValue.delete(),
            "lastPlaytimeSync": FieldValue.delete(),
        ], merge: true)
    }

    func recordSync(uid: String, at date: Date) async throws {
        db.collection("users").document(uid).setData(
            ["lastPlaytimeSync": Timestamp(date: date)],
            merge: true,
            completion: nil
        )
    }
}
