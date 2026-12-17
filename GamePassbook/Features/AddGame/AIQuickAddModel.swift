import Foundation
import Observation
import SwiftData

/// 一句話新增：AI 解析句子 → 每一筆走搜尋流程找出對應的遊戲 → 使用者確認後才存檔。
@MainActor
@Observable
final class AIQuickAddModel {
    enum Phase: Equatable {
        case input
        case parsing
        case review
        case failed(String)
    }

    enum Match: Equatable {
        case searching
        case found(CatalogGame)
        case notFound
        /// 網路等問題造成搜尋失敗（和「真的找不到」分開，才不會讓使用者誤以為沒有這款遊戲）
        case failed
    }

    /// 搜尋一筆的結果
    enum Resolution: Sendable {
        case found(CatalogGame, suggestedPrice: Int?)
        case notFound
        case failed
    }

    struct Item: Identifiable {
        let id = UUID()
        let parsed: ParsedPurchase
        var match = Match.searching
        var price: Int?
        var date: Date
        var isIncluded = true
        var isAlreadyOwned = false

        var displayName: String {
            if case .found(let game) = match { game.name } else { parsed.name }
        }

        var game: CatalogGame? {
            if case .found(let game) = match { game } else { nil }
        }

        /// 勾選的項目要搜尋完、而且填好合理的金額才能存
        var isReady: Bool {
            guard isIncluded else { return true }
            guard match != .searching, let price else { return false }
            return GameDraft.priceRange.contains(price)
        }
    }

    static let maxSentenceLength = 200

    private let ai: any AIServicing
    private let catalog: any GameCatalogServicing

    var sentence = ""
    private(set) var phase = Phase.input
    var items: [Item] = []
    private(set) var isSaving = false

    init(ai: any AIServicing, catalog: any GameCatalogServicing) {
        self.ai = ai
        self.catalog = catalog
    }

    var trimmedSentence: String {
        sentence.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var includedCount: Int { items.filter(\.isIncluded).count }

    var canSave: Bool {
        phase == .review && includedCount > 0 && !isSaving && items.allSatisfy(\.isReady)
    }

    func parse(ownedAppIDs: Set<Int>) async {
        let text = trimmedSentence
        guard !text.isEmpty, phase != .parsing else { return }
        phase = .parsing
        items = []
        do {
            let parsed = try await ai.parsePurchases(from: text, today: .now)
            guard !parsed.isEmpty else {
                phase = .failed(String(localized: "aiAdd.error.nothingFound"))
                return
            }
            items = parsed.map { Item(parsed: $0, price: $0.price, date: $0.date ?? .now) }
            phase = .review
        } catch is CancellationError {
            phase = .input
            return
        } catch {
            phase = .failed(error.localizedDescription)
            return
        }

        self.ownedAppIDs = ownedAppIDs
        await resolve(ids: items.map(\.id))
    }

    @ObservationIgnored private var ownedAppIDs: Set<Int> = []

    /// 搜尋失敗的那一筆再試一次
    func retry(_ id: UUID) async {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].match = .searching
        await resolve(ids: [id])
    }

    /// 每一筆同時搜尋，找到就更新那一列
    private func resolve(ids: [UUID]) async {
        let catalog = catalog
        let names = Dictionary(uniqueKeysWithValues: items.filter { ids.contains($0.id) }.map { ($0.id, $0.parsed.name) })
        await withTaskGroup(of: (UUID, Resolution).self) { group in
            for (id, name) in names {
                group.addTask {
                    (id, await Self.resolve(name: name, catalog: catalog))
                }
            }
            for await (id, resolution) in group {
                guard let index = items.firstIndex(where: { $0.id == id }) else { continue }
                switch resolution {
                case .found(let game, let suggestedPrice):
                    items[index].match = .found(game)
                    if items[index].price == nil {
                        items[index].price = suggestedPrice ?? (game.isFree ? 0 : nil)
                    }
                    if ownedAppIDs.contains(game.appID) {
                        // 已經在收藏庫的遊戲預設不勾選，避免重複新增
                        items[index].isAlreadyOwned = true
                        items[index].isIncluded = false
                    }
                case .notFound:
                    items[index].match = .notFound
                case .failed:
                    items[index].match = .failed
                }
            }
        }
    }

    /// 和手動新增一樣：先查共用資料，名稱對不上再查 Steam，最後取得完整資料
    /// 兩個來源都出錯時算搜尋失敗；其中一個成功但沒有結果才算找不到
    nonisolated static func resolve(
        name: String,
        catalog: any GameCatalogServicing
    ) async -> Resolution {
        let target = AIQuickAdd.normalize(name)
        var hadError = false

        var catalogResults: [CatalogSearchResult] = []
        do {
            catalogResults = try await catalog.searchCatalog(prefix: name)
        } catch {
            hadError = true
        }
        var best = AIQuickAdd.bestMatch(for: name, in: catalogResults)

        if best.map({ AIQuickAdd.normalize($0.name) != target }) ?? true {
            do {
                let steamResults = try await catalog.searchSteam(term: name)
                hadError = false
                if let steamBest = AIQuickAdd.bestMatch(for: name, in: steamResults),
                   best == nil || AIQuickAdd.normalize(steamBest.name) == target {
                    best = steamBest
                }
            } catch {
                hadError = hadError || best == nil
            }
        }

        guard let best else { return hadError ? .failed : .notFound }
        do {
            let game = try await catalog.game(appID: best.appID)
            return .found(game, suggestedPrice: best.price)
        } catch {
            return .failed
        }
    }

    func editSentence() {
        phase = .input
        items = []
    }

    /// - Returns: 實際存了幾款
    func save(context: ModelContext, session: SessionStore) -> Int {
        guard canSave else { return 0 }
        isSaving = true
        defer { isSaving = false }
        let repository = LibraryRepository(context: context, session: session)
        var count = 0
        for item in items where item.isIncluded {
            guard let price = item.price else { continue }
            let record = AIQuickAdd.record(
                name: item.parsed.name, catalog: item.game, purchasePrice: price, purchaseDate: item.date
            )
            do {
                try repository.add(OwnedGame(record: record))
                count += 1
            } catch {
                phase = .failed(error.localizedDescription)
                break
            }
        }
        return count
    }
}
