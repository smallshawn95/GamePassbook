import Foundation

/// 示範模式的 Steam 連結：存在 UserDefaults。
/// 輸入 `takenSteamID` 會回報「已被其他帳號使用」，用來示範申訴流程。
actor MockSteamLinkService: SteamLinkServicing {
    /// 示範用：假裝已經被別人連結的 Steam ID
    static let takenSteamID = "76561198000000001"

    private enum Keys {
        static let steamID = "mock.steam.steamID"
        static let lastSync = "mock.steam.lastSync"
    }

    private let defaults: UserDefaults

    /// UserDefaults 不是 Sendable，不能從外面傳進 actor，所以只傳 suite 名稱
    init(suiteName: String? = nil) {
        defaults = suiteName.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    #if DEBUG
    /// UI 測試用：清掉示範模式存的 Steam 連結
    nonisolated static func resetStoredLink(in defaults: UserDefaults) {
        defaults.removeObject(forKey: Keys.steamID)
        defaults.removeObject(forKey: Keys.lastSync)
    }
    #endif

    func currentLink(uid: String) async throws -> SteamLink? {
        guard let steamID = defaults.string(forKey: Keys.steamID) else { return nil }
        return SteamLink(steamID: steamID, lastSync: defaults.object(forKey: Keys.lastSync) as? Date)
    }

    func link(steamID: String, uid: String) async throws {
        try await Task.sleep(for: .milliseconds(300))
        if steamID == Self.takenSteamID {
            throw ServiceError.steamIDAlreadyLinked
        }
        if defaults.string(forKey: Keys.steamID) != steamID {
            defaults.removeObject(forKey: Keys.lastSync)
        }
        defaults.set(steamID, forKey: Keys.steamID)
    }

    func unlink(steamID: String, uid: String) async throws {
        defaults.removeObject(forKey: Keys.steamID)
        defaults.removeObject(forKey: Keys.lastSync)
    }

    func recordSync(uid: String, at date: Date) async throws {
        defaults.set(date, forKey: Keys.lastSync)
    }
}
