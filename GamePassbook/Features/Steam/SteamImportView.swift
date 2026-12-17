import SwiftData
import SwiftUI

/// 從 Steam 匯入：列出 Steam 上有、收藏庫還沒有的遊戲，勾選後填購買金額。
/// 遊戲資料先查共用資料（沒有才查 Steam 商店），一次最多 20 款。
struct SteamImportView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionStore.self) private var session
    @Environment(SteamStore.self) private var steam
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var library: [OwnedGame]

    private enum Phase {
        case loading
        case loaded([SteamOwnedGame])
        case failed(String)
    }

    @State private var phase = Phase.loading
    /// 依勾選順序記錄 appID
    @State private var selection: [Int] = []
    @State private var prices: [Int: Int] = [:]
    @State private var purchaseDate = Date.now
    @State private var searchText = ""
    @State private var progress: (done: Int, total: Int)?
    @State private var importedCount: Int?
    @State private var errorMessage: String?

    private var isImporting: Bool { progress != nil }

    private var canImport: Bool {
        !selection.isEmpty && !isImporting && selection.allSatisfy { appID in
            prices[appID].map(GameDraft.priceRange.contains) ?? false
        }
    }

    var body: some View {
        content
            .navigationTitle("steamImport.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        importSelected()
                    } label: {
                        Text("steamImport.import \(selection.count)")
                    }
                    .disabled(!canImport)
                    .accessibilityIdentifier("steamImport.import")
                }
            }
            .task { await load() }
            .alert("steamImport.done.title", isPresented: $importedCount.isPresent) {
                Button("common.ok") { dismiss() }
                    .accessibilityIdentifier("steamImport.done.ok")
            } message: {
                Text("steamImport.done.message \(importedCount ?? 0)")
            }
            .alert("common.error", isPresented: $errorMessage.isPresent) {
                Button("common.ok", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            ProgressView("steamImport.loading")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ContentUnavailableView {
                Label("steamImport.error.title", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("common.retry") { Task { await load() } }
                    .buttonStyle(.borderedProminent)
            }
        case .loaded(let candidates) where candidates.isEmpty:
            ContentUnavailableView {
                Label("steamImport.empty.title", systemImage: "checkmark.circle")
            } description: {
                Text("steamImport.empty.message")
            }
        case .loaded(let candidates):
            list(candidates)
        }
    }

    private func list(_ candidates: [SteamOwnedGame]) -> some View {
        let visible = searchText.isEmpty
            ? candidates
            : candidates.filter { $0.name.localizedStandardContains(searchText) }
        return Form {
            Section {
                DatePicker("form.purchaseDate", selection: $purchaseDate, in: ...Date.now, displayedComponents: .date)
            } footer: {
                Text("steamImport.date.footer")
            }

            if let progress {
                Section {
                    ProgressView(value: Double(progress.done), total: Double(progress.total)) {
                        Text("steamImport.progress \(progress.done) \(progress.total)")
                    }
                }
            }

            Section {
                ForEach(visible, id: \.appID) { game in
                    row(game)
                }
            } header: {
                Text("steamImport.section \(candidates.count)")
            } footer: {
                Text("steamImport.limit \(PlaytimeMerge.importLimit)")
            }
        }
        .searchable(text: $searchText, prompt: Text("library.search.prompt"))
        // 數字鍵盤沒有「完成」鍵，捲動清單就能收起
        .scrollDismissesKeyboard(.interactively)
        .disabled(isImporting)
    }

    private func row(_ game: SteamOwnedGame) -> some View {
        let isSelected = selection.contains(game.appID)
        let isFull = selection.count >= PlaytimeMerge.importLimit
        return VStack(alignment: .leading, spacing: 10) {
            Button {
                toggle(game.appID)
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        // 選取狀態由 .isSelected 告訴 VoiceOver，不用再念圖示名稱
                        .accessibilityHidden(true)
                    GameCoverView(url: Self.headerURL(appID: game.appID), cornerRadius: 4)
                        .frame(width: 72)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: game.name)
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                        Text("steamImport.playtime \(PlaytimeMerge.hours(fromMinutes: game.playtimeMinutes).formatted())")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(!isSelected && isFull)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            .accessibilityIdentifier("steamImport.game.\(game.appID)")

            if isSelected {
                PriceField(title: "form.purchasePrice", value: priceBinding(game.appID))
                    .accessibilityIdentifier("steamImport.price.\(game.appID)")
            }
        }
    }

    // MARK: - 動作

    /// Steam 商店的 header 圖片網址，只看 appID 就能組出來
    static func headerURL(appID: Int) -> URL? {
        URL(string: "https://shared.akamai.steamstatic.com/store_item_assets/steam/apps/\(appID)/header.jpg")
    }

    private func priceBinding(_ appID: Int) -> Binding<Int?> {
        Binding(
            get: { prices[appID] },
            set: { prices[appID] = $0 }
        )
    }

    private func toggle(_ appID: Int) {
        if let index = selection.firstIndex(of: appID) {
            selection.remove(at: index)
        } else if selection.count < PlaytimeMerge.importLimit {
            selection.append(appID)
        }
    }

    private func load() async {
        phase = .loading
        do {
            let owned = try await steam.loadOwnedGames()
            phase = .loaded(PlaytimeMerge.importCandidates(library: library.map(\.record), steam: owned))
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    private func importSelected() {
        guard case .loaded(let candidates) = phase else { return }
        let gamesByID = Dictionary(candidates.map { ($0.appID, $0) }) { first, _ in first }
        let chosen = selection.prefix(PlaytimeMerge.importLimit).compactMap { gamesByID[$0] }
        let catalog = environment.catalog
        let repository = LibraryRepository(context: modelContext, session: session)

        progress = (0, chosen.count)
        Task {
            var count = 0
            for game in chosen {
                guard let price = prices[game.appID] else { continue }
                // 共用資料查不到時，仍用 Steam 清單上的名稱匯入
                let details = try? await catalog.game(appID: game.appID)
                let record = PlaytimeMerge.importedRecord(
                    steam: game, catalog: details, purchasePrice: price, purchaseDate: purchaseDate
                )
                do {
                    try repository.add(OwnedGame(record: record))
                    count += 1
                } catch {
                    errorMessage = error.localizedDescription
                    break
                }
                progress = (count, chosen.count)
            }
            progress = nil
            if count > 0 { importedCount = count }
        }
    }
}

#Preview {
    NavigationStack {
        SteamImportView()
    }
    .environment(AppEnvironment.mock())
    .environment(SessionStore.preview(guest: false))
    .environment(SteamStore.preview())
    .modelContainer(PreviewData.container)
}
