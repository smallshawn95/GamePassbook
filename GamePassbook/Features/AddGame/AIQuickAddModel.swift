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

        // 每一筆同時搜尋，找到就更新那一列
        let catalog = catalog
        await withTaskGroup(of: (UUID, CatalogGame?, Int?).self) { group in
            for item in items {
                let name = item.parsed.name
                group.addTask {
                    let resolved = await Self.resolve(name: name, catalog: catalog)
                    return (item.id, resolved?.game, resolved?.suggestedPrice)
                }
            }
            for await (id, game, suggestedPrice) in group {
                guard let index = items.firstIndex(where: { $0.id == id }) else { continue }
                if let game {
                    items[index].match = .found(game)
                    if items[index].price == nil {
                        items[index].price = suggestedPrice ?? (game.isFree ? 0 : nil)
                    }
                    if ownedAppIDs.contains(game.appID) {
                        // 已經在收藏庫的遊戲預設不勾選，避免重複新增
                        items[index].isAlreadyOwned = true
                        items[index].isIncluded = false
                    }
                } else {
                    items[index].match = .notFound
                }
            }
        }
    }

    /// 和手動新增一樣：先查共用資料，名稱對不上再查 Steam，最後取得完整資料
    nonisolated static func resolve(
        name: String,
        catalog: any GameCatalogServicing
    ) async -> (game: CatalogGame, suggestedPrice: Int?)? {
        let target = AIQuickAdd.normalize(name)
        let catalogResults = (try? await catalog.searchCatalog(prefix: name)) ?? []
        var best = AIQuickAdd.bestMatch(for: name, in: catalogResults)

        if best.map({ AIQuickAdd.normalize($0.name) != target }) ?? true {
            let steamResults = (try? await catalog.searchSteam(term: name)) ?? []
            if let steamBest = AIQuickAdd.bestMatch(for: name, in: steamResults),
               best == nil || AIQuickAdd.normalize(steamBest.name) == target {
                best = steamBest
            }
        }

        guard let best, let game = try? await catalog.game(appID: best.appID) else { return nil }
        return (game, best.price)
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
