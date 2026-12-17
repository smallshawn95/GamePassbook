import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.modelContext) private var modelContext
    @Environment(SessionStore.self) private var session
    @Environment(SteamStore.self) private var steam
    @Query private var games: [OwnedGame]

    @State private var filter = LibraryFilter()
    @State private var isAdding = false
    @State private var editingGame: OwnedGame?
    @State private var errorMessage: String?
    /// 下拉更新後顯示在清單頂部的結果
    @State private var refreshMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if games.isEmpty {
                    emptyView
                } else {
                    list
                }
            }
            .navigationTitle("tab.library")
            .navigationDestination(for: OwnedGame.self) { game in
                GameDetailView(game: game)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !games.isEmpty { sortFilterMenu }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("library.add", systemImage: "plus") { isAdding = true }
                        .accessibilityIdentifier("library.add")
                }
            }
            .sheet(isPresented: $isAdding) {
                AddGameView(catalog: environment.catalog)
            }
            .sheet(item: $editingGame) { game in
                GameFormView(mode: .edit(game))
            }
            .alert("common.error", isPresented: $errorMessage.isPresent) {
                Button("common.ok", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private var emptyView: some View {
        ContentUnavailableView {
            Label("library.empty.title", systemImage: "books.vertical")
        } description: {
            Text("library.empty.message")
        } actions: {
            Button("library.add") { isAdding = true }
                .buttonStyle(.borderedProminent)
        }
    }

    private var list: some View {
        let visible = filter.apply(to: games)
        return List {
            Section {
                LibrarySummaryView(games: visible)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if let refreshMessage {
                        Label(refreshMessage, systemImage: "arrow.triangle.2.circlepath")
                            .accessibilityIdentifier("library.refreshMessage")
                    }
                    if filter.isFiltering {
                        Button("library.filter.clear") { filter.clearFilters() }
                    }
                }
                .font(.footnote)
            }

            if visible.isEmpty {
                ContentUnavailableView.search(text: filter.searchText)
                    .listRowBackground(Color.clear)
            }

            Section {
                ForEach(visible) { game in
                    NavigationLink(value: game) {
                        LibraryRow(game: game)
                    }
                    .swipeActions(edge: .trailing) {
                        Button("common.delete", systemImage: "trash", role: .destructive) {
                            delete(game)
                        }
                    }
                    .swipeActions(edge: .leading) {
                        Button("common.edit", systemImage: "pencil") {
                            editingGame = game
                        }
                        .tint(.accentColor)
                    }
                }
            }
        }
        .searchable(text: $filter.searchText, prompt: Text("library.search.prompt"))
        .refreshable { await refresh() }
    }

    private var sortFilterMenu: some View {
        Menu {
            Picker("library.sort", selection: $filter.sort) {
                ForEach(LibrarySort.allCases) { sort in
                    Text(sort.title).tag(sort)
                }
            }
            .pickerStyle(.menu)

            Picker("library.filter.genre", selection: $filter.genre) {
                Text("library.filter.all").tag(String?.none)
                ForEach(LibraryFilter.availableGenres(in: games), id: \.self) { genre in
                    Text(verbatim: genre).tag(String?.some(genre))
                }
            }
            .pickerStyle(.menu)

            Picker("library.filter.year", selection: $filter.year) {
                Text("library.filter.all").tag(Int?.none)
                ForEach(LibraryFilter.availableYears(in: games), id: \.self) { year in
                    Text(verbatim: String(year)).tag(Int?.some(year))
                }
            }
            .pickerStyle(.menu)

            if filter.isFiltering {
                Button("library.filter.clear", systemImage: "xmark.circle") { filter.clearFilters() }
            }
        } label: {
            Label(
                "library.sortFilter",
                systemImage: filter.isFiltering
                    ? "line.3.horizontal.decrease.circle.fill"
                    : "line.3.horizontal.decrease.circle"
            )
        }
    }

    /// 下拉更新：和雲端合併收藏庫，有連結 Steam 時也更新遊玩時數（10 分鐘內只能一次）
    private func refresh() async {
        guard let uid = session.user?.uid else { return }
        await session.syncLibrary(context: modelContext)
        do {
            switch try await steam.manualSync(uid: uid, context: modelContext, session: session) {
            case .synced(let count) where count > 0:
                refreshMessage = String(localized: "steamSync.updated \(count)")
            case .synced:
                refreshMessage = String(localized: "steamSync.upToDate")
            case .coolingDown(let remaining):
                let minutes = Int((remaining / 60).rounded(.up))
                refreshMessage = String(localized: "steamSync.cooldown \(minutes)")
            case .notLinked:
                refreshMessage = nil
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func delete(_ game: OwnedGame) {
        do {
            try LibraryRepository(context: modelContext, session: session).delete(game)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// 清單頂部的款數和總花費
struct LibrarySummaryView: View {
    let games: [OwnedGame]

    var body: some View {
        HStack(spacing: 12) {
            StatCard(title: "library.summary.count", value: games.count.formatted(), systemImage: "square.stack")
            StatCard(
                title: "library.summary.spent",
                value: games.reduce(0) { $0 + $1.purchasePrice }.twd,
                systemImage: "dollarsign.circle"
            )
        }
    }
}

#Preview {
    LibraryView()
        .environment(AppEnvironment.mock())
        .environment(SessionStore.preview())
        .environment(SteamStore.preview())
        .modelContainer(PreviewData.container)
}
