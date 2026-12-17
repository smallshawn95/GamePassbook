import SwiftData
import SwiftUI

struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \OwnedGame.purchaseDate, order: .reverse) private var games: [OwnedGame]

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
                    LibraryRow(game: game)
                        .swipeActions(edge: .trailing) {
                            Button("common.delete", systemImage: "trash", role: .destructive) {
                                delete(game)
                            }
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
