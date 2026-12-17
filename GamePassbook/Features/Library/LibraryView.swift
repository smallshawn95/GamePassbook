import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.modelContext) private var modelContext
    @Environment(SessionStore.self) private var session
    @Query private var games: [OwnedGame]

    @State private var filter = LibraryFilter()
    @State private var isAdding = false
    @State private var editingGame: OwnedGame?
    @State private var errorMessage: String?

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
                if filter.isFiltering {
                    Button("library.filter.clear") { filter.clearFilters() }
                        .font(.footnote)
                }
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

extension Optional where Wrapped == String {
    /// 讓 `String?` 可以直接綁定到 alert 的 isPresented
    var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}

#Preview {
    LibraryView()
        .environment(AppEnvironment.mock())
        .environment(SessionStore.preview())
        .modelContainer(PreviewData.container)
}
