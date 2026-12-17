import SwiftData
import SwiftUI

/// 手動新增和編輯共用的表單（架構文件裡的 ManualEntryView）
struct GameFormView: View {
    enum Mode {
        case add(GameDraft = GameDraft())
        case edit(OwnedGame)
    }

    let mode: Mode
    /// 新增成功後的額外動作（例如關掉上一層的新增畫面）
    var onSaved: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var draft: GameDraft
    @State private var errorMessage: String?

    init(mode: Mode, onSaved: (() -> Void)? = nil) {
        self.mode = mode
        self.onSaved = onSaved
        switch mode {
        case .add(let draft): _draft = State(initialValue: draft)
        case .edit(let game): _draft = State(initialValue: GameDraft(game: game))
        }
    }

    private var isEditing: Bool {
        if case .edit = mode { true } else { false }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("form.name", text: $draft.name)
                        .disabled(draft.appID != nil)
                    TextField("form.genres", text: $draft.genresText)
                } header: {
                    Text("form.section.game")
                } footer: {
                    Text("form.genres.footer")
                }

                Section {
                    priceField("form.originalPrice", value: $draft.originalPrice)
                    priceField("form.purchasePrice", value: $draft.purchasePrice)
                } header: {
                    Text("form.section.price")
                } footer: {
                    if let saved = savedAmount, saved > 0 {
                        Text("form.saved \(saved.twd)")
                    }
                }

                Section("form.section.purchase") {
                    DatePicker("form.purchaseDate", selection: $draft.purchaseDate, in: ...Date.now, displayedComponents: .date)
                    LabeledContent("form.playtime") {
                        TextField("form.playtime.placeholder", value: $draft.playtimeHours, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }

                Section("form.section.note") {
                    TextField("form.note", text: $draft.note, axis: .vertical)
                        .lineLimit(3...6)
                }
            }
            .navigationTitle(isEditing ? "form.title.edit" : "form.title.add")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("common.cancel") { dismiss() }
                }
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
    }

    private var savedAmount: Int? {
        guard let original = draft.originalPrice, let purchase = draft.purchasePrice else { return nil }
        return original - purchase
    }

    private func priceField(_ title: LocalizedStringKey, value: Binding<Int?>) -> some View {
        LabeledContent(title) {
            TextField("form.price.placeholder", value: value, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
        }
    }

    private func save() {
        let repository = LibraryRepository(context: modelContext)
        do {
            switch mode {
            case .add:
                try repository.add(draft.makeGame())
            case .edit(let game):
                draft.apply(to: game)
                try repository.update(game)
            }
            dismiss()
            onSaved?()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview("Add") {
    GameFormView(mode: .add())
        .modelContainer(PreviewData.container)
}
