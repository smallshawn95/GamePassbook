import SwiftUI
import TipKit

/// 新增遊戲：搜尋共用資料 → 在 Steam 搜尋更多 → 選定後填購買資訊。找不到可以手動輸入。
struct AddGameView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @State private var model: AddGameModel
    @State private var isManualEntry = false
    @State private var isShowingAIAddTip = false
    @State private var isShowingSteamSearchTip = false

    private let aiAddTip = AIAddTip()
    private let steamSearchTip = SteamSearchTip()

    init(catalog: any GameCatalogServicing) {
        _model = State(initialValue: AddGameModel(catalog: catalog))
    }

    var body: some View {
        NavigationStack {
            List {
                if model.trimmedQuery.isEmpty {
                    if isShowingAIAddTip {
                        TipSection(tip: aiAddTip)
                    }
                    aiSection
                    ContentUnavailableView {
                        Label("add.empty.title", systemImage: "magnifyingglass")
                    } description: {
                        Text("add.empty.message")
                    }
                    .listRowBackground(Color.clear)
                } else {
                    catalogSection
                    steamSection
                }
                manualSection
            }
            .disabled(model.loadingAppID != nil)
            .searchable(
                text: $model.query,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: Text("add.search.prompt")
            )
            .autocorrectionDisabled()
            .task(id: model.query) { await model.queryChanged() }
            .tipAvailability(aiAddTip, isAvailable: $isShowingAIAddTip)
            .tipAvailability(steamSearchTip, isAvailable: $isShowingSteamSearchTip)
            .onChange(of: model.catalogPhase) { _, phase in
                // 共用資料搜尋不到時，才提示可以到 Steam 搜尋
                if phase == .loaded {
                    SteamSearchTip.catalogHadNoResults = model.catalogResults.isEmpty
                }
            }
            .navigationTitle("add.title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                        .accessibilityIdentifier("add.cancel")
                }
            }
            .navigationDestination(item: $model.selection) { selection in
                PurchaseFormView(game: selection.game, suggestedPrice: selection.suggestedPrice) {
                    dismiss()
                }
            }
            .sheet(isPresented: $isManualEntry) {
                GameFormView(mode: .add(manualDraft)) {
                    dismiss()
                }
            }
            .alert("common.error", isPresented: $model.errorMessage.isPresent) {
                Button("common.ok", role: .cancel) {}
            } message: {
                Text(model.errorMessage ?? "")
            }
        }
    }

    // MARK: Sections

    @ViewBuilder
    private var catalogSection: some View {
        Section("add.section.catalog") {
            switch model.catalogPhase {
            case .idle, .loading:
                loadingRow
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
            case .loaded:
                if model.catalogResults.isEmpty {
                    Text("add.catalog.noResults")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.catalogResults) { result in
                        resultButton(result)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var steamSection: some View {
        if isShowingSteamSearchTip && model.steamPhase == .idle {
            TipSection(tip: steamSearchTip)
        }
        Section {
            switch model.steamPhase {
            case .idle:
                Button {
                    steamSearchTip.invalidate(reason: .actionPerformed)
                    Task { await model.searchSteam() }
                } label: {
                    Label("add.searchSteam \(model.trimmedQuery)", systemImage: "magnifyingglass.circle")
                }
                .accessibilityIdentifier("add.searchSteam")
            case .loading:
                loadingRow
            case .failed(let message):
                VStack(alignment: .leading, spacing: 8) {
                    Label(message, systemImage: "wifi.exclamationmark")
                        .foregroundStyle(.secondary)
                    Button("common.retry") {
                        Task { await model.searchSteam() }
                    }
                }
            case .loaded:
                if model.steamResults.isEmpty {
                    Text("add.steam.noResults")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.steamResults) { result in
                        resultButton(result)
                    }
                }
            }
        } header: {
            Text("add.section.steam")
        } footer: {
            if model.steamPhase == .loaded {
                Text("add.steam.footer")
            }
        }
    }

    /// 用一句話新增（AI）
    private var aiSection: some View {
        Section {
            NavigationLink {
                AIQuickAddView(ai: environment.ai, catalog: environment.catalog) {
                    dismiss()
                }
            } label: {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("aiAdd.title")
                        Text("aiAdd.entry.subtitle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "sparkles")
                        .foregroundStyle(.tint)
                }
            }
            .accessibilityIdentifier("add.ai")
        }
    }

    private var manualSection: some View {
        Section {
            Button("add.manual", systemImage: "square.and.pencil") {
                isManualEntry = true
            }
        } footer: {
            Text("add.manual.footer")
        }
    }

    private var loadingRow: some View {
        HStack {
            Spacer()
            ProgressView()
            Spacer()
        }
    }

    private func resultButton(_ result: CatalogSearchResult) -> some View {
        Button {
            Task { await model.select(result) }
        } label: {
            SearchResultRow(result: result, isLoading: model.loadingAppID == result.appID)
        }
        .tint(.primary)
        .accessibilityIdentifier("result.\(result.appID)")
    }

    /// 手動輸入時把搜尋的文字帶進名稱欄位
    private var manualDraft: GameDraft {
        var draft = GameDraft()
        draft.name = model.trimmedQuery
        return draft
    }
}

private struct SearchResultRow: View {
    let result: CatalogSearchResult
    let isLoading: Bool

    var body: some View {
        HStack(spacing: 12) {
            GameCoverView(url: result.imageURL)
                .frame(width: 80)
            Text(result.name)
                .lineLimit(2)
            Spacer(minLength: 8)
            if isLoading {
                ProgressView()
            } else if let price = result.price {
                Text(price.twd)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    AddGameView(catalog: LocalGameCatalogService())
        .environment(AppEnvironment.mock())
        .modelContainer(PreviewData.container)
        .environment(SessionStore.preview())
}
