import SwiftData
import SwiftUI

struct GameDetailView: View {
    let game: OwnedGame

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(SessionStore.self) private var session

    @State private var isEditing = false
    @State private var isConfirmingDelete = false
    @State private var errorMessage: String?

    var body: some View {
        List {
            Section {
                GameCoverView(url: game.headerURL, cornerRadius: 12)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section("detail.section.price") {
                LabeledContent("form.originalPrice", value: game.originalPrice.twd)
                LabeledContent("form.purchasePrice", value: game.purchasePrice.twd)
                LabeledContent("detail.saved", value: game.savedAmount.twd)
                if let rate = game.discountRate {
                    LabeledContent("detail.discount", value: rate.percentText)
                }
            }

            Section("detail.section.play") {
                LabeledContent("form.purchaseDate", value: game.purchaseDate.shortDate)
                LabeledContent("form.playtime") {
                    if let hours = game.playtimeHours {
                        VStack(alignment: .trailing) {
                            Text("common.hours \(hours.hoursText)")
                            if game.playtimeFromSteam {
                                Text("detail.playtime.fromSteam")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    } else {
                        Text("detail.notSet")
                    }
                }
                LabeledContent("detail.costPerHour") {
                    if let cost = game.costPerHour {
                        Text(cost.twd)
                    } else {
                        Text("detail.notSet")
                    }
                }
            }

            if !game.genres.isEmpty {
                Section("detail.section.genres") {
                    Text(game.genres.formatted(.list(type: .and, width: .narrow)))
                }
            }

            if let note = game.note, !note.isEmpty {
                Section("form.section.note") {
                    Text(note)
                }
            }

            Section {
                Button("detail.delete", role: .destructive) {
                    isConfirmingDelete = true
                }
            }
        }
        .navigationTitle(game.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("common.edit") { isEditing = true }
        }
        .sheet(isPresented: $isEditing) {
            GameFormView(mode: .edit(game))
        }
        .confirmationDialog("detail.delete.confirm", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("common.delete", role: .destructive, action: delete)
        }
        .alert("common.error", isPresented: $errorMessage.isPresent) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func delete() {
        do {
            try LibraryRepository(context: modelContext, session: session).delete(game)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    NavigationStack {
        GameDetailView(game: PreviewData.sampleGame)
    }
    .modelContainer(PreviewData.container)
    .environment(SessionStore.preview())
}
