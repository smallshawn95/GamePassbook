import FirebaseFirestore
import Foundation

/// 正式模式的排行榜：公開資料在 `users/{uid}`，好友群組在 `groups/{inviteCode}`。
///
/// 需要的 Firestore 複合索引（階段 9 的 firestore.indexes.json）：
/// `showAmounts` ＋ `stats.totalSpent`／`stats.totalValue`／`stats.totalSaved`（皆遞減）
struct FirestoreLeaderboardService: LeaderboardServicing {
    private var db: Firestore { Firestore.firestore() }
    private var users: CollectionReference { db.collection("users") }
    private var groupsCollection: CollectionReference { db.collection("groups") }

    // MARK: - 個人資料

    func uploadProfile(uid: String, displayName: String, showAmounts: Bool, stats: UserStats) async throws {
        // 關閉「公開金額」時，連金額欄位都刪掉，而不只是隱藏：
        // users/{uid} 所有登入使用者都讀得到，留著數字等於沒有保護隱私
        let amount: (Int) -> Any = { showAmounts ? $0 : FieldValue.delete() }
        let data: [String: Any] = [
            "displayName": displayName,
            "showAmounts": showAmounts,
            "stats": [
                "gameCount": stats.gameCount,
                "totalHours": stats.totalHours,
                "totalSpent": amount(stats.totalSpent),
                "totalValue": amount(stats.totalValue),
                "totalSaved": amount(stats.totalSaved),
            ],
            "updatedAt": FieldValue.serverTimestamp(),
        ]
        // 不等待伺服器回應，離線時由 Firestore 排隊
        users.document(uid).setData(data, merge: true, completion: nil)
    }

    func removeProfile(uid: String) async throws {
        for group in try await groups(uid: uid) {
            try await leaveGroup(inviteCode: group.inviteCode, uid: uid)
        }
        try await users.document(uid).delete()
    }

    // MARK: - 排行

    func entries(metric: LeaderboardMetric, scope: LeaderboardScope) async throws -> [LeaderboardEntry] {
        switch scope {
        case .global:
            var query: Query = users
            if metric.involvesAmount {
                query = query.whereField("showAmounts", isEqualTo: true)
            }
            let snapshot = try await query
                .order(by: "stats.\(metric.rawValue)", descending: true)
                .limit(to: 50)
                .getDocuments()
            return snapshot.documents.compactMap(Self.entry(from:))

        case .group(let group):
            // 群組成員最多幾十人，直接讀全部成員再在本機排序；`in` 查詢一次最多 30 個值
            let members = try await currentMembers(of: group)
            var result: [LeaderboardEntry] = []
            for chunk in members.chunked(into: 30) {
                let snapshot = try await users
                    .whereField(FieldPath.documentID(), in: chunk)
                    .getDocuments()
                result += snapshot.documents.compactMap(Self.entry(from:))
            }
            if metric.involvesAmount {
                result = result.filter(\.showAmounts)
            }
            return result.sorted { metric.value(in: $0.stats) > metric.value(in: $1.stats) }
        }
    }

    // MARK: - 群組

    func groups(uid: String) async throws -> [LeaderboardGroup] {
        let snapshot = try await groupsCollection
            .whereField("memberUids", arrayContains: uid)
            .getDocuments()
        return snapshot.documents
            .compactMap(Self.group(from:))
            .sorted { $0.name < $1.name }
    }

    func createGroup(name: String, uid: String) async throws -> LeaderboardGroup {
        // 安全規則只允許在文件不存在時建立，邀請碼撞到時寫入會被拒絕，換一組再試。
        // 32^6 約 10 億種組合，實際上幾乎不會撞到。
        for _ in 0..<3 {
            let code = MockLeaderboardService.makeInviteCode()
            let group = LeaderboardGroup(inviteCode: code, name: name, ownerUid: uid, memberUids: [uid])
            do {
                try await groupsCollection.document(code).setData([
                    "name": name,
                    "ownerUid": uid,
                    "memberUids": [uid],
                    "createdAt": FieldValue.serverTimestamp(),
                ])
            } catch let error as NSError where error.code == FirestoreErrorCode.permissionDenied.rawValue {
                continue
            }
            try await users.document(uid).setData(["joinedGroups": FieldValue.arrayUnion([code])], merge: true)
            return group
        }
        throw ServiceError.invalidResponse
    }

    func joinGroup(inviteCode: String, uid: String) async throws -> LeaderboardGroup {
        let code = inviteCode.uppercased()
        let reference = groupsCollection.document(code)
        do {
            // 非成員讀不到群組，所以先把自己加進成員名單（規則只允許加入自己的 uid），再讀取
            try await reference.updateData(["memberUids": FieldValue.arrayUnion([uid])])
        } catch let error as NSError
            where error.code == FirestoreErrorCode.notFound.rawValue
            || error.code == FirestoreErrorCode.permissionDenied.rawValue {
            // 不存在的文件，update 會因為規則讀不到 resource 而被拒絕，兩種錯誤都當作邀請碼錯誤
            throw ServiceError.groupNotFound
        }
        try await users.document(uid).setData(["joinedGroups": FieldValue.arrayUnion([code])], merge: true)

        let snapshot = try await reference.getDocument()
        guard let group = Self.group(from: snapshot) else { throw ServiceError.groupNotFound }
        return group
    }

    func leaveGroup(inviteCode: String, uid: String) async throws {
        try await groupsCollection.document(inviteCode)
            .updateData(["memberUids": FieldValue.arrayRemove([uid])])
        try await users.document(uid)
            .setData(["joinedGroups": FieldValue.arrayRemove([inviteCode])], merge: true)
    }

    // MARK: - 解析

    private func currentMembers(of group: LeaderboardGroup) async throws -> [String] {
        let snapshot = try await groupsCollection.document(group.inviteCode).getDocument()
        return Self.group(from: snapshot)?.memberUids ?? group.memberUids
    }

    private static func entry(from document: DocumentSnapshot) -> LeaderboardEntry? {
        guard let data = document.data(), let name = data["displayName"] as? String else { return nil }
        let stats = data["stats"] as? [String: Any] ?? [:]
        func int(_ key: String) -> Int { (stats[key] as? NSNumber)?.intValue ?? 0 }
        return LeaderboardEntry(
            uid: document.documentID,
            displayName: name,
            showAmounts: data["showAmounts"] as? Bool ?? false,
            stats: UserStats(
                gameCount: int("gameCount"),
                totalSpent: int("totalSpent"),
                totalValue: int("totalValue"),
                totalSaved: int("totalSaved"),
                totalHours: (stats["totalHours"] as? NSNumber)?.doubleValue ?? 0
            )
        )
    }

    private static func group(from document: DocumentSnapshot) -> LeaderboardGroup? {
        guard
            let data = document.data(),
            let name = data["name"] as? String,
            let owner = data["ownerUid"] as? String
        else { return nil }
        return LeaderboardGroup(
            inviteCode: document.documentID,
            name: name,
            ownerUid: owner,
            memberUids: data["memberUids"] as? [String] ?? []
        )
    }
}

extension Array {
    /// 切成每組最多 size 個
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
