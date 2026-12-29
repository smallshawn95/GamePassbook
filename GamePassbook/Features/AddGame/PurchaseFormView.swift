import SwiftData
import SwiftUI

/// 選定遊戲後輸入購買資訊。遊戲資料（名稱、封面、原價、類型）來自共用資料，不能修改。
struct PurchaseFormView: View {
    let game: CatalogGame
    var onSaved: () -> Void

    @Environment(\.modelContext) private var modelContext

    @Environment(SessionStore.self) private var session
    /// 收藏庫裡已經有同一款遊戲的紀錄（例如送禮會買第二份）
    @Query private var sameGameRecords: [OwnedGame]

    @State private var draft: GameDraft
    @State private var errorMessage: String?

    init(game: CatalogGame, suggestedPrice: Int?, onSaved: @escaping () -> Void) {
        self.game = game
        self.onSaved = onSaved

        var draft = GameDraft()
        draft.appID = game.appID
        draft.name = game.name
        draft.headerImageURL = game.headerImage
        draft.genresText = game.genres.joined(separator: ", ")
        draft.originalPrice = game.hasKnownPrice ? game.originalPrice : nil
        draft.purchasePrice = suggestedPrice ?? (game.isFree ? 0 : nil)
        _draft = State(initialValue: draft)

        let appID: Int? = game.appID
        _sameGameRecords = Query(filter: #Predicate<OwnedGame> { $0.appID == appID })
    }

    var body: some View {
        Form {
            Section {
                header
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            if !sameGameRecords.isEmpty {
                Section {
                    Label("purchase.duplicate \(sameGameRecords.count)", systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                if game.hasKnownPrice {
                    LabeledContent("form.originalPrice") {
                        if game.isFree {
                            Text("purchase.free")
                        } else {
                            Text(game.originalPrice.twd)
                        }
                    }
                } else {
                    PriceField(title: "form.originalPrice", value: $draft.originalPrice)
                }
                PriceField(title: "form.purchasePrice", value: $draft.purchasePrice)
                    .accessibilityIdentifier("purchase.price")
            } header: {
                Text("form.section.price")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if !game.hasKnownPrice {
                        Text("purchase.unknownPrice.footer")
                    }
                    SavedAmountFooter(originalPrice: draft.originalPrice, purchasePrice: draft.purchasePrice)
                }
            }

            Section("form.section.purchase") {
                DatePicker("form.purchaseDate", selection: $draft.purchaseDate, in: ...Date.now, displayedComponents: .date)
                PlaytimeField(value: $draft.playtimeHours)
            }

            Section("form.section.note") {
                TextField("form.note", text: $draft.note, axis: .vertical)
                    .lineLimit(3...6)
                    .onChange(of: draft.note) { _, newValue in
                        if newValue.count > GameDraft.maxNoteLength {
                            draft.note = String(newValue.prefix(GameDraft.maxNoteLength))
                        }
                    }
            }
        }
        .navigationTitle("purchase.title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("common.save", action: save)
                    .disabled(!draft.isValid)
            }
        }
        .alert("common.error", isPresented: $errorMessage.isPresent) {
            Button("common.ok", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            GameCoverView(url: game.headerImageURL, cornerRadius: 12)
            // 這一列沒有內距，而且列表的圓角會遮住左下角，文字要自己留邊
            VStack(alignment: .leading, spacing: 4) {
                Text(game.name)
                    .font(.title3.weight(.semibold))
                if !game.genres.isEmpty || !game.developers.isEmpty {
                    Text((game.developers + game.genres).joined(separator: " · "))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 16)
        }
        .accessibilityElement(children: .combine)
    }

    private func save() {
        do {
            try LibraryRepository(context: modelContext, session: session).add(draft.makeGame())
            onSaved()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    NavigationStack {
        PurchaseFormView(
            game: CatalogGame(appID: 1145360, name: "Hades", headerImage: nil, originalPrice: 408, isFree: false,
                              genres: ["動作", "獨立製作"], developers: ["Supergiant Games"], releaseDate: nil),
            suggestedPrice: 163,
            onSaved: {}
        )
    }
    .modelContainer(PreviewData.container)
    .environment(SessionStore.preview())
}
