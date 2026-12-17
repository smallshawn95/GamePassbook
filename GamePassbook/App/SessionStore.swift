import Foundation
import Observation
import OSLog
import SwiftData

/// 目前的登入狀態：未登入（顯示登入畫面）、訪客、已登入。
/// 訪客狀態記在 UserDefaults，已登入狀態由 AuthServicing 恢復。
@MainActor
@Observable
final class SessionStore {
    enum State: Equatable {
        case signedOut
        case guest
        case signedIn(AppUser)
    }

    private(set) var state: State

    @ObservationIgnored private let auth: any AuthServicing
    @ObservationIgnored private let sync: any LibrarySyncing
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let logger = Logger(subsystem: "com.example.gamepassbook", category: "Session")

    private static let guestKey = "session.guest"

    init(auth: any AuthServicing, sync: any LibrarySyncing, defaults: UserDefaults = .standard) {
        self.auth = auth
        self.sync = sync
        self.defaults = defaults

        if let user = auth.currentUser {
            state = .signedIn(user)
        } else if defaults.bool(forKey: Self.guestKey) {
            state = .guest
        } else {
            state = .signedOut
        }

        #if DEBUG
        applyUITestOverride()
        #endif
    }

    var user: AppUser? {
        if case .signedIn(let user) = state { user } else { nil }
    }

    var isGuest: Bool { state == .guest }

    // MARK: - 登入、訪客、登出

    func continueAsGuest() {
        defaults.set(true, forKey: Self.guestKey)
        state = .guest
    }

    func signIn(with credential: SignInCredential, context: ModelContext) async throws {
        let user = try await auth.signIn(with: credential)
        defaults.removeObject(forKey: Self.guestKey)
        state = .signedIn(user)
    }

    /// - Parameter keepLocalData: false 時清空這支手機上的收藏庫（雲端備份不受影響）
    func signOut(keepLocalData: Bool, context: ModelContext) throws {
        try auth.signOut()
        if !keepLocalData {
            try deleteLocalLibrary(context: context)
        }
        defaults.removeObject(forKey: Self.guestKey)
        state = .signedOut
    }

    // MARK: - 收藏庫變動時上傳

    /// LibraryRepository 存檔後呼叫。訪客不上傳。
    /// 不等待結果：Firestore SDK 會把離線時的寫入排隊，恢復連線後自動送出。
    func recordSaved(_ record: OwnedGameRecord) {
        guard let uid = user?.uid else { return }
        let sync = sync, logger = logger
        Task {
            do {
                try await sync.upsert(record, uid: uid)
            } catch {
                logger.error("上傳收藏庫失敗：\(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func recordDeleted(id: UUID) {
        guard let uid = user?.uid else { return }
        let sync = sync, logger = logger
        Task {
            do {
                try await sync.delete(id: id, uid: uid)
            } catch {
                logger.error("刪除雲端收藏庫紀錄失敗：\(error.localizedDescription, privacy: .public)")
            }
        }
    }

    // MARK: - 私有

    private func deleteLocalLibrary(context: ModelContext) throws {
        try context.delete(model: OwnedGame.self)
        try context.save()
    }

    #if DEBUG
    /// UI 測試用：啟動參數 `-uiTestSession guest|signedOut` 直接指定登入狀態
    private func applyUITestOverride() {
        switch defaults.string(forKey: "uiTestSession") {
        case "guest":
            try? auth.signOut()
            state = .guest
        case "signedOut":
            try? auth.signOut()
            defaults.removeObject(forKey: Self.guestKey)
            state = .signedOut
        default:
            break
        }
    }
    #endif
}
