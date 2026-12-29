import FirebaseAuth
import FirebaseFirestore
import Foundation
import OSLog

/// 正式版的遊戲資料：先查 Firestore 共用資料 `games/{appID}`，沒有才呼叫 Steam 的 appdetails，
/// 再寫回 Firestore 讓其他人共用。
final class FirestoreGameCatalogService: GameCatalogServicing {
    private let store: SteamStoreService
    private let logger = Logger(subsystem: "com.smallshawn95.gamepassbook", category: "Catalog")

    init(store: SteamStoreService = SteamStoreService()) {
        self.store = store
    }

    private var games: CollectionReference {
        Firestore.firestore().collection(CatalogGame.collection)
    }

    func searchCatalog(prefix: String) async throws -> [CatalogSearchResult] {
        let key = prefix.lowercased().trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else { return [] }
        do {
            // 前綴查詢：nameLower >= key 且 < key + "\u{f8ff}"
            let snapshot = try await games
                .whereField("nameLower", isGreaterThanOrEqualTo: key)
                .whereField("nameLower", isLessThan: key + "\u{f8ff}")
                .order(by: "nameLower")
                .limit(to: 20)
                .getDocuments()
            return snapshot.documents.compactMap { document in
                guard let appID = Int(document.documentID),
                      let game = CatalogGame(appID: appID, firestoreData: document.data())
                else { return nil }
                return CatalogSearchResult(
                    appID: appID, name: game.name, imageURL: game.headerImageURL,
                    price: nil, source: .catalog
                )
            }
        } catch {
            logger.error("Catalog search failed: \(error.localizedDescription, privacy: .public)")
            throw ServiceError.network
        }
    }

    func searchSteam(term: String) async throws -> [CatalogSearchResult] {
        try await store.search(term: term)
    }

    func game(appID: Int) async throws -> CatalogGame {
        let reference = games.document(String(appID))

        // Firestore 讀取失敗（例如離線）時不要擋住使用者，直接改問 Steam
        if let snapshot = try? await reference.getDocument(),
           snapshot.exists,
           let data = snapshot.data(),
           let cached = CatalogGame(appID: appID, firestoreData: data) {
            return cached
        }

        let game = try await store.appDetails(appID: appID)
        await save(game, to: reference)
        return game
    }

    /// 寫回共用資料。Security Rules 只允許登入的人「新增」，所以訪客模式不寫；
    /// 別人剛好同時寫入時會被拒絕（不能修改），這種失敗可以忽略。
    private func save(_ game: CatalogGame, to reference: DocumentReference) async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        var fields = game.firestoreFields
        fields["createdAt"] = FieldValue.serverTimestamp()
        fields["createdBy"] = uid
        do {
            try await reference.setData(fields)
        } catch {
            logger.notice("Skip writing games/\(game.appID): \(error.localizedDescription, privacy: .public)")
        }
    }
}
