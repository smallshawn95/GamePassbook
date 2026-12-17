import SwiftData
import SwiftUI

/// 用一句話新增：輸入「昨天特賣 90 塊買了 Hades」，AI 解析後列出確認清單，按「加入」才存檔。
struct AIQuickAddView: View {
    let onDone: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionStore.self) private var session
    @Environment(\.modelContext) private var modelContext
    @Query private var library: [OwnedGame]
    @State private var model: AIQuickAddModel
    @FocusState private var isFieldFocused: Bool

    init(ai: any AIServicing, catalog: any GameCatalogServicing, onDone: @escaping () -> Void) {
        self.onDone = onDone
        _model = State(initialValue: AIQuickAddModel(ai: ai, catalog: catalog))
    }

    var body: some View {
        Form {
            inputSection

            switch model.phase {
            case .input:
                if model.trimmedSentence.isEmpty { examplesSection }
            case .parsing:
                Section {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("aiAdd.parsing")
                            .foregroundStyle(.secondary)
                    }
                }
            case .failed(let message):
                Section {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.secondary)
                }
            case .review:
                reviewSection
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("aiAdd.title")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    if model.save(context: modelContext, session: session) > 0 { onDone() }
                } label: {
                    Text("aiAdd.save \(model.includedCount)")
                }
                .disabled(!model.canSave)
                .accessibilityIdentifier("aiAdd.save")
            }
        }
        .onAppear {
            isFieldFocused = true
            AIAddTip().invalidate(reason: .actionPerformed)
        }
    }

    // MARK: - 區塊

    private var inputSection: some View {
        Section {
            TextField("aiAdd.placeholder", text: $model.sentence, axis: .vertical)
                .lineLimit(2...5)
                .focused($isFieldFocused)
                .disabled(model.phase == .parsing || model.phase == .review)
                .onChange(of: model.sentence) { _, newValue in
                    if newValue.count > AIQuickAddModel.maxSentenceLength {
                        model.sentence = String(newValue.prefix(AIQuickAddModel.maxSentenceLength))
                    }
                }
                .accessibilityIdentifier("aiAdd.field")

            if model.phase == .review {
                Button("aiAdd.edit", systemImage: "pencil") {
                    model.editSentence()
                    isFieldFocused = true
                }
            } else {
                Button {
                    parse()
                } label: {
                    Label("aiAdd.parse", systemImage: "sparkles")
                }
                .disabled(model.trimmedSentence.isEmpty || model.phase == .parsing)
                .accessibilityIdentifier("aiAdd.parse")
            }
        } footer: {
            Text(environment.mode == .mock ? "aiAdd.footer.mock" : "aiAdd.footer")
        }
    }

    private var examplesSection: some View {
        Section("aiAdd.examples") {
            ForEach(Self.examples.indices, id: \.self) { index in
                let example = Self.examples[index]
                Button {
                    model.sentence = String(localized: example)
                } label: {
                    Label(example, systemImage: "text.bubble")
                }
            }
        }
    }

    private static let examples: [LocalizedStringResource] = ["aiAdd.example1", "aiAdd.example2"]

    private var reviewSection: some View {
        Section {
            ForEach($model.items) { $item in
                AIQuickAddItemRow(item: $item) {
                    Task { await model.retry(item.id) }
                }
            }
        } header: {
            Text("aiAdd.review.header \(model.items.count)")
        } footer: {
            Text("aiAdd.review.footer")
        }
    }

    private func parse() {
        isFieldFocused = false
        let owned = Set(library.compactMap(\.appID))
        Task { await model.parse(ownedAppIDs: owned) }
    }
}

/// 確認清單的一列：勾選、對應到的遊戲、購買金額、購買日期
private struct AIQuickAddItemRow: View {
    @Binding var item: AIQuickAddModel.Item
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                item.isIncluded.toggle()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: item.isIncluded ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(item.isIncluded ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        // 選取狀態由 .isSelected 告訴 VoiceOver，不用再念圖示名稱
                        .accessibilityHidden(true)
                    GameCoverView(url: item.game?.headerImageURL, cornerRadius: 4)
                        .frame(width: 72)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: item.displayName)
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                        status
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(item.match == .searching)
            .accessibilityAddTraits(item.isIncluded ? .isSelected : [])

            if item.match == .failed {
                Button("common.retry", systemImage: "arrow.clockwise", action: onRetry)
                    .font(.subheadline)
            }

            if item.isIncluded {
                PriceField(title: "form.purchasePrice", value: $item.price)
                DatePicker("form.purchaseDate", selection: $item.date, in: ...Date.now, displayedComponents: .date)
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        switch item.match {
        case .searching:
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text("aiAdd.status.searching")
            }
        case .notFound:
            Text("aiAdd.status.notFound")
        case .failed:
            Label("aiAdd.status.failed", systemImage: "wifi.exclamationmark")
                .foregroundStyle(.orange)
        case .found(let game):
            if item.isAlreadyOwned {
                Label("aiAdd.status.owned", systemImage: "exclamationmark.circle")
                    .foregroundStyle(.orange)
            } else if AIQuickAdd.normalize(game.name) != AIQuickAdd.normalize(item.parsed.name) {
                Text("aiAdd.status.heard \(item.parsed.name)")
            } else if game.hasKnownPrice, !game.isFree {
                Text("aiAdd.status.original \(game.originalPrice.twd)")
            } else if game.isFree {
                Text("aiAdd.status.free")
            }
        }
    }
}

#Preview {
    NavigationStack {
        AIQuickAddView(ai: MockAIService(), catalog: LocalGameCatalogService()) {}
    }
    .environment(AppEnvironment.mock())
    .environment(SessionStore.preview())
    .modelContainer(PreviewData.container)
}
