import Foundation
import Testing
@testable import GamePassbook

struct CatalogGameFirestoreTests {
    private let hades = CatalogGame(
        appID: 1145360, name: "Hades", headerImage: "https://example.com/h.jpg",
        originalPrice: 408, isFree: false, genres: ["動作", "獨立製作"],
        developers: ["Supergiant Games"], releaseDate: "2020 年 9 月 17 日"
    )

    @Test func fieldsIncludeLowercasedName() {
        let fields = hades.firestoreFields
        #expect(fields["nameLower"] as? String == "hades")
        #expect(fields["originalPrice"] as? Int == 408)
        #expect(fields["createdAt"] == nil)
    }

    @Test func roundTrip() {
        let decoded = CatalogGame(appID: hades.appID, firestoreData: hades.firestoreFields)
        #expect(decoded == hades)
    }

    @Test func numbersFromFirestoreMayBeInt64() {
        let data: [String: Any] = ["name": "Celeste", "originalPrice": NSNumber(value: Int64(268))]
        let game = CatalogGame(appID: 504230, firestoreData: data)
        #expect(game?.originalPrice == 268)
        #expect(game?.isFree == false)
        #expect(game?.genres == [])
    }

    @Test func missingRequiredFieldsReturnNil() {
        #expect(CatalogGame(appID: 1, firestoreData: ["name": "No price"]) == nil)
        #expect(CatalogGame(appID: 1, firestoreData: ["originalPrice": 100]) == nil)
    }
}
