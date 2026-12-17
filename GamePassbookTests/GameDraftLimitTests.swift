import Testing
@testable import GamePassbook

/// 這些上限要和 firestore.rules 一致，否則雲端同步會被規則拒絕
struct GameDraftLimitTests {
    @Test func nameIsCutToTheRulesLimit() {
        var draft = GameDraft()
        draft.name = String(repeating: "A", count: 300)
        #expect(draft.trimmedName.count == GameDraft.maxNameLength)
        #expect(draft.makeGame().name.count == 200)
    }

    @Test func genresAreCutToTwenty() {
        var draft = GameDraft()
        draft.genresText = (1...30).map { "G\($0)" }.joined(separator: ", ")
        #expect(draft.genres.count == GameDraft.maxGenres)
        #expect(draft.genres.first == "G1")
    }

    @Test func limitsMatchFirestoreRules() {
        #expect(GameDraft.maxNameLength == 200)
        #expect(GameDraft.maxNoteLength == 2000)
        #expect(GameDraft.maxGenres == 20)
        #expect(GameDraft.priceRange == 0...100_000)
    }
}
