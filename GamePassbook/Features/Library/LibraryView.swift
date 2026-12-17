import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \OwnedGame.purchaseDate, order: .reverse) private var games: [OwnedGame]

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
                ToolbarItem(placement: .primaryAction) {
                    Button("library.add", systemImage: "plus") { isAdding = true }
                }
            }
            .sheet(isPresented: $isAdding) {
                GameFormView(mode: .add())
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
        List {
            Section {
                LibrarySummaryView(games: games)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                ForEach(games) { game in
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
    }

    private func delete(_ game: OwnedGame) {
        do {
            try LibraryRepository(context: modelContext).delete(game)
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
        .modelContainer(PreviewData.container)
}
