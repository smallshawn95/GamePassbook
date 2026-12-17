import Foundation
import Testing
@testable import GamePassbook

struct GameDraftTests {
    private func validDraft() -> GameDraft {
        var draft = GameDraft()
        draft.name = "  Hades "
        draft.originalPrice = 468
        draft.purchasePrice = 187
        return draft
    }

    @Test func validDraftHasNoIssues() {
        #expect(validDraft().isValid)
        #expect(validDraft().makeGame().name == "Hades")
    }

    @Test func missingFieldsAreReported() {
        let draft = GameDraft()
        #expect(draft.issues == [.nameEmpty, .originalPriceInvalid, .purchasePriceInvalid])
    }

    @Test func priceMustBeWithinRange() {
        var draft = validDraft()
        draft.originalPrice = 100_001
        draft.purchasePrice = -1
        #expect(draft.issues == [.originalPriceInvalid, .purchasePriceInvalid])
    }

    @Test func negativePlaytimeIsInvalid() {
        var draft = validDraft()
        draft.playtimeHours = -3
        #expect(draft.issues == [.playtimeInvalid])
    }

    @Test func genresAcceptMixedSeparators() {
        var draft = validDraft()
        draft.genresText = "動作, 獨立，角色扮演、動作 , "
        #expect(draft.genres == ["動作", "獨立", "角色扮演"])
    }

    @Test func editingPlaytimeClearsSteamFlag() {
        let game = OwnedGame(name: "Hades", originalPrice: 468, purchasePrice: 187, playtimeHours: 10, playtimeFromSteam: true)

        var untouched = GameDraft(game: game)
        untouched.note = "changed note only"
        untouched.apply(to: game)
        #expect(game.playtimeFromSteam)

        var edited = GameDraft(game: game)
        edited.playtimeHours = 12
        edited.apply(to: game)
        #expect(game.playtimeFromSteam == false)
        #expect(game.playtimeHours == 12)
    }

    @Test func emptyNoteBecomesNil() {
        var draft = validDraft()
        draft.note = ""
        #expect(draft.makeGame().note == nil)
    }
}
