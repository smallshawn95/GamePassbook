import Foundation
import Observation

/// 排行榜頁的狀態：目前的範圍、排行項目、載入結果。
@MainActor
@Observable
final class LeaderboardModel {
    enum ScopeChoice: Hashable {
        case global
        case group(inviteCode: String)
    }

    enum Phase {
        case loading
        case loaded([LeaderboardRanking.Row])
        case failed(String)
    }

    var metric: LeaderboardMetric = .gameCount
    var scope: ScopeChoice = .global
    private(set) var groups: [LeaderboardGroup] = []
    private(set) var phase: Phase = .loading

    /// 範圍或項目改變時重新載入
    var reloadKey: String { "\(scope)-\(metric.rawValue)" }

    var selectedGroup: LeaderboardGroup? {
        guard case .group(let code) = scope else { return nil }
        return groups.first { $0.inviteCode == code }
    }

    func loadGroups(service: any LeaderboardServicing, uid: String) async {
        groups = (try? await service.groups(uid: uid)) ?? groups
        // 退出的群組不能再被選著
        if case .group(let code) = scope, !groups.contains(where: { $0.inviteCode == code }) {
            scope = .global
        }
    }

    func load(service: any LeaderboardServicing) async {
        if case .loaded = phase {} else { phase = .loading }
        let leaderboardScope: LeaderboardScope = if let selectedGroup { .group(selectedGroup) } else { .global }
        do {
            let entries = try await service.entries(metric: metric, scope: leaderboardScope)
            phase = .loaded(LeaderboardRanking.rows(entries, metric: metric))
        } catch is CancellationError {
            // 切換項目時上一次的載入被取消
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}

extension LeaderboardMetric {
    var title: LocalizedStringResource {
        switch self {
        case .gameCount: "leaderboard.metric.gameCount"
        case .totalSpent: "leaderboard.metric.totalSpent"
        case .totalValue: "leaderboard.metric.totalValue"
        case .totalSaved: "leaderboard.metric.totalSaved"
        case .totalHours: "leaderboard.metric.totalHours"
        }
    }

    var systemImage: String {
        switch self {
        case .gameCount: "square.stack.3d.up"
        case .totalSpent: "creditcard"
        case .totalValue: "shippingbox"
        case .totalSaved: "arrow.down.circle"
        case .totalHours: "clock"
        }
    }

    func formatted(_ value: Double) -> String {
        switch self {
        case .gameCount: String(localized: "leaderboard.value.games \(Int(value))")
        case .totalSpent, .totalValue, .totalSaved: Int(value).twd
        case .totalHours: String(localized: "common.hours \(value.hoursText)")
        }
    }
}
