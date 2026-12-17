import Foundation

/// 帳號目前連結的 Steam ID，對應 `users/{uid}.steamID` 和 `lastPlaytimeSync`
struct SteamLink: Equatable, Sendable {
    var steamID: String
    var lastSync: Date?
}

/// 一個 Steam ID 只能被一個帳號使用（`steamLinks/{steamID}`，先登記先贏）。
protocol SteamLinkServicing: Sendable {
    func currentLink(uid: String) async throws -> SteamLink?
    /// 這個 Steam ID 已經被其他帳號使用時丟出 `ServiceError.steamIDAlreadyLinked`
    func link(steamID: String, uid: String) async throws
    func unlink(steamID: String, uid: String) async throws
    func recordSync(uid: String, at date: Date) async throws
}
