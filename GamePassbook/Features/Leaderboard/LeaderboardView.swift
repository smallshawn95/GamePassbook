import SwiftUI
import TipKit

struct LeaderboardView: View {
    @Environment(SessionStore.self) private var session

    var body: some View {
        NavigationStack {
            Group {
                if let user = session.user {
                    LeaderboardContent(user: user)
                } else {
                    GuestLeaderboardView()
                }
            }
            .navigationTitle("tab.leaderboard")
        }
    }
}

/// 訪客看到的提示：排行榜需要登入
private struct GuestLeaderboardView: View {
    @State private var isShowingLogin = false

    var body: some View {
        ContentUnavailableView {
            Label("leaderboard.guest.title", systemImage: "trophy")
        } description: {
            Text("leaderboard.guest.message")
        } actions: {
            Button("settings.guest.signIn") {
                isShowingLogin = true
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("leaderboard.signIn")
        }
        .sheet(isPresented: $isShowingLogin) {
            LoginView(allowsGuest: false)
        }
    }
}

private struct LeaderboardContent: View {
    let user: AppUser

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionStore.self) private var session
    @State private var model = LeaderboardModel()
    @State private var isShowingGroups = false
    @State private var entryToReport: LeaderboardEntry?
    @State private var isShowingPrivacyTip = false

    private let privacyTip = LeaderboardPrivacyTip()

    var body: some View {
        List {
            if isShowingPrivacyTip {
                TipSection(tip: privacyTip)
            }

            Section {
                scopePicker
                metricPicker
            }

            Section {
                myRankCard
            }

            rowsSection
        }
        .tipAvailability(privacyTip, isAvailable: $isShowingPrivacyTip)
        .task {
            await model.loadGroups(service: environment.leaderboard, uid: user.uid)
        }
        .task(id: model.reloadKey) {
            await model.load(service: environment.leaderboard)
        }
        .refreshable {
            await model.loadGroups(service: environment.leaderboard, uid: user.uid)
            await model.load(service: environment.leaderboard)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingGroups = true
                } label: {
                    Image(systemName: "person.3")
                }
                .accessibilityLabel("groups.title")
                .accessibilityIdentifier("leaderboard.groups")
            }
        }
        .sheet(item: $entryToReport) { entry in
            ReportNicknameView(entry: entry)
        }
        .sheet(isPresented: $isShowingGroups) {
            NavigationStack {
                GroupsView {
                    Task {
                        await model.loadGroups(service: environment.leaderboard, uid: user.uid)
                        await model.load(service: environment.leaderboard)
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("common.done") { isShowingGroups = false }
                            .accessibilityIdentifier("common.done.button")
                    }
                }
            }
        }
    }

    // MARK: - 篩選

    private var scopePicker: some View {
        Picker("leaderboard.scope", selection: $model.scope) {
            Label("leaderboard.scope.global", systemImage: "globe.asia.australia")
                .tag(LeaderboardModel.ScopeChoice.global)
            if !model.groups.isEmpty {
                Section("leaderboard.scope.groups") {
                    ForEach(model.groups) { group in
                        Label(group.name, systemImage: "person.3")
                            .tag(LeaderboardModel.ScopeChoice.group(inviteCode: group.inviteCode))
                    }
                }
            }
        }
        .pickerStyle(.menu)
        .accessibilityIdentifier("leaderboard.scope")
    }

    private var metricPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(LeaderboardMetric.allCases) { metric in
                    MetricChip(metric: metric, isSelected: model.metric == metric) {
                        model.metric = metric
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
        .listRowInsets(EdgeInsets())
        .scrollClipDisabled()
    }

    // MARK: - 我的名次

    @ViewBuilder
    private var myRankCard: some View {
        switch model.phase {
        case .loaded(let rows):
            let status = LeaderboardRanking.myStatus(in: rows, uid: user.uid, metric: model.metric, showAmounts: session.showAmounts)
            switch status {
            case .ranked(let row):
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("leaderboard.myRank")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(verbatim: "#\(row.rank)")
                            .font(.largeTitle.bold().monospacedDigit())
                    }
                    Spacer()
                    Text(model.metric.formatted(row.value))
                        .font(.title3.weight(.semibold).monospacedDigit())
                }
                .accessibilityElement(children: .combine)
            case .amountsHidden:
                Label("leaderboard.myRank.amountsHidden", systemImage: "eye.slash")
                    .foregroundStyle(.secondary)
            case .notListed:
                Label("leaderboard.myRank.notListed", systemImage: "chart.line.uptrend.xyaxis")
                    .foregroundStyle(.secondary)
            }
        case .loading, .failed:
            HStack {
                Text("leaderboard.myRank")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(verbatim: "—")
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 名單

    @ViewBuilder
    private var rowsSection: some View {
        switch model.phase {
        case .loading:
            Section {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding()
            }
        case .failed(let message):
            Section {
                ContentUnavailableView {
                    Label("leaderboard.error.title", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(message)
                } actions: {
                    Button("common.retry") {
                        Task { await model.load(service: environment.leaderboard) }
                    }
                }
            }
        case .loaded(let rows) where rows.isEmpty:
            Section {
                ContentUnavailableView("leaderboard.empty.title", systemImage: "person.3", description: Text("leaderboard.empty.message"))
            }
        case .loaded(let rows):
            Section {
                ForEach(rows) { row in
                    LeaderboardRow(row: row, metric: model.metric, isMe: row.entry.uid == user.uid)
                        .listRowBackground(row.entry.uid == user.uid ? Color.accentColor.opacity(0.12) : nil)
                        .contextMenu {
                            // 長按其他玩家可以檢舉暱稱，自己那一列不顯示
                            if row.entry.uid != user.uid {
                                Button(role: .destructive) {
                                    entryToReport = row.entry
                                } label: {
                                    Label("report.nickname.action", systemImage: "exclamationmark.bubble")
                                }
                                .accessibilityIdentifier("report.nickname.action")
                            }
                        }
                }
            } footer: {
                Text(footerText)
            }
        }
    }

    private var footerText: LocalizedStringKey {
        switch (model.scope, model.metric.involvesAmount) {
        case (.global, true): "leaderboard.footer.global.amounts"
        case (.global, false): "leaderboard.footer.global"
        case (.group, true): "leaderboard.footer.group.amounts"
        case (.group, false): "leaderboard.footer.group"
        }
    }
}

private struct MetricChip: View {
    let metric: LeaderboardMetric
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: metric.systemImage)
                    .accessibilityHidden(true)
                Text(metric.title)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .background(isSelected ? Color.accentColor : Color(.tertiarySystemFill), in: .capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("metric.\(metric.rawValue)")
    }
}

struct LeaderboardRow: View {
    let row: LeaderboardRanking.Row
    let metric: LeaderboardMetric
    let isMe: Bool

    var body: some View {
        HStack(spacing: 12) {
            RankBadge(rank: row.rank)
            Text(verbatim: String(row.entry.displayName.prefix(1)).uppercased())
                .font(.headline)
                .foregroundStyle(.tint)
                .frame(width: 36, height: 36)
                .background(Color.accentColor.opacity(0.15), in: .circle)
                .accessibilityHidden(true)
            HStack(spacing: 6) {
                Text(row.entry.displayName)
                    .lineLimit(1)
                if isMe {
                    Text("leaderboard.me")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .foregroundStyle(.white)
                        .background(Color.accentColor, in: .capsule)
                }
            }
            Spacer(minLength: 8)
            Text(metric.formatted(row.value))
                .font(.body.weight(.semibold).monospacedDigit())
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("leaderboard.row.accessibility \(row.rank) \(row.entry.displayName) \(metric.formatted(row.value))"))
    }
}

/// 名次：前三名用金、銀、銅色的圓形底色
private struct RankBadge: View {
    let rank: Int

    var body: some View {
        Group {
            if let color = medalColor {
                Text(verbatim: "\(rank)")
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(color, in: .circle)
            } else {
                Text(verbatim: "\(rank)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 32)
        .accessibilityHidden(true)
    }

    private var medalColor: Color? {
        switch rank {
        case 1: Color(red: 0.85, green: 0.65, blue: 0.13)
        case 2: Color(red: 0.6, green: 0.62, blue: 0.66)
        case 3: Color(red: 0.72, green: 0.45, blue: 0.2)
        default: nil
        }
    }
}

#Preview {
    LeaderboardView()
        .environment(AppEnvironment.mock())
        .environment(SessionStore.preview(guest: false))
        .modelContainer(PreviewData.container)
}
