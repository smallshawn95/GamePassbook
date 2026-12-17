import Foundation
import Testing
@testable import GamePassbook

struct SteamStoreParserTests {
    @Test(arguments: [(40800, 408), (0, 0), (9950, 100), (12345, 123)])
    func centsToDollars(cents: Int, dollars: Int) {
        #expect(SteamStoreParser.dollars(fromCents: cents) == dollars)
    }

    @Test func parsesSearchResults() throws {
        let json = """
        {"total":3,"items":[
          {"type":"app","name":"Hades","id":1145360,
           "price":{"currency":"TWD","initial":40800,"final":16300},
           "tiny_image":"https://example.com/capsule.jpg","metascore":"93"},
          {"type":"app","name":"Free Game","id":570,"tiny_image":"https://example.com/f.jpg"},
          {"type":"sub","name":"Bundle","id":999}
        ]}
        """
        let results = try SteamStoreParser.searchResults(from: Data(json.utf8))
        #expect(results.map(\.appID) == [1145360, 570])
        #expect(results[0].price == 163)
        #expect(results[0].imageURL?.absoluteString == "https://example.com/capsule.jpg")
        #expect(results[0].source == .steam)
        #expect(results[1].price == nil)
    }

    @Test func parsesPaidGameDetails() throws {
        let json = """
        {"1145360":{"success":true,"data":{
          "type":"game","name":"Hades","steam_appid":1145360,"is_free":false,
          "header_image":"https://example.com/header.jpg",
          "developers":["Supergiant Games"],
          "price_overview":{"currency":"TWD","initial":40800,"final":16300,"discount_percent":60,
                            "initial_formatted":"NT$ 408","final_formatted":"NT$ 163"},
          "genres":[{"id":"1","description":"動作"},{"id":"23","description":"獨立製作"}],
          "release_date":{"coming_soon":false,"date":"2020 年 9 月 17 日"}
        }}}
        """
        let game = try SteamStoreParser.catalogGame(from: Data(json.utf8), appID: 1145360)
        #expect(game.name == "Hades")
        // 原價用 initial（不是特價後的 final），並從「分」換成元
        #expect(game.originalPrice == 408)
        #expect(game.isFree == false)
        #expect(game.hasKnownPrice)
        #expect(game.genres == ["動作", "獨立製作"])
        #expect(game.developers == ["Supergiant Games"])
        #expect(game.releaseDate == "2020 年 9 月 17 日")
    }

    @Test func freeGameHasNoPriceOverview() throws {
        let json = """
        {"570":{"success":true,"data":{"type":"game","name":"Dota 2","steam_appid":570,"is_free":true}}}
        """
        let game = try SteamStoreParser.catalogGame(from: Data(json.utf8), appID: 570)
        #expect(game.originalPrice == 0)
        #expect(game.isFree)
        #expect(game.hasKnownPrice)
        #expect(game.genres.isEmpty)
    }

    @Test func paidGameWithoutPriceIsUnknown() throws {
        let json = """
        {"42":{"success":true,"data":{"type":"game","name":"Region Locked","steam_appid":42,"is_free":false}}}
        """
        let game = try SteamStoreParser.catalogGame(from: Data(json.utf8), appID: 42)
        #expect(game.hasKnownPrice == false)
    }

    @Test func unsuccessfulLookupThrowsNotFound() {
        let json = #"{"999999999":{"success":false}}"#
        #expect(throws: ServiceError.notFound) {
            try SteamStoreParser.catalogGame(from: Data(json.utf8), appID: 999_999_999)
        }
    }

    @Test func malformedJSONThrows() {
        #expect(throws: (any Error).self) {
            try SteamStoreParser.searchResults(from: Data("null".utf8))
        }
    }
}
