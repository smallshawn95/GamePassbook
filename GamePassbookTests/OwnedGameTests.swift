import Foundation
import Testing
@testable import GamePassbook

struct OwnedGameTests {
    @Test func savedAmountNeverNegative() {
        let cheap = OwnedGame(name: "A", originalPrice: 500, purchasePrice: 150)
        let pricey = OwnedGame(name: "B", originalPrice: 300, purchasePrice: 400)
        #expect(cheap.savedAmount == 350)
        #expect(pricey.savedAmount == 0)
    }

    @Test func discountRate() {
        let game = OwnedGame(name: "A", originalPrice: 400, purchasePrice: 100)
        #expect(game.discountRate == 0.75)
        #expect(OwnedGame(name: "Free", originalPrice: 0, purchasePrice: 0).discountRate == nil)
    }

    @Test func costPerHourNeedsPositivePlaytime() {
        #expect(OwnedGame(name: "A", originalPrice: 0, purchasePrice: 300, playtimeHours: 10).costPerHour == 30)
        #expect(OwnedGame(name: "B", originalPrice: 0, purchasePrice: 300, playtimeHours: 0).costPerHour == nil)
        #expect(OwnedGame(name: "C", originalPrice: 0, purchasePrice: 300).costPerHour == nil)
    }

    @Test func recordRoundTrip() {
        let game = OwnedGame(
            appID: 1145360, name: "Hades", headerImageURL: "https://example.com/h.jpg",
            originalPrice: 468, genres: ["Action", "Indie"], purchasePrice: 187,
            playtimeHours: 62, playtimeFromSteam: true, note: "sale"
        )
        let copy = OwnedGame(record: game.record)
        #expect(copy.record == game.record)

        var changed = game.record
        changed.purchasePrice = 200
        changed.playtimeFromSteam = false
        copy.apply(changed)
        #expect(copy.purchasePrice == 200)
        #expect(copy.playtimeFromSteam == false)
        #expect(copy.id == game.id)
    }
}
