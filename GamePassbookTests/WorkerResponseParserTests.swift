import Foundation
import Testing
@testable import GamePassbook

struct WorkerResponseParserTests {
    @Test func parsesOwnedGames() throws {
        let json = """
        { "games": [
            { "appid": 1145360, "name": "Hades", "playtime_forever": 3720, "img_icon_url": "abc123" },
            { "appid": 620, "playtime_forever": 0 }
        ] }
        """
        let games = try WorkerResponseParser.ownedGames(from: Data(json.utf8))
        #expect(games.count == 2)
        #expect(games[0] == SteamOwnedGame(
            appID: 1145360, name: "Hades", playtimeMinutes: 3720,
            iconURL: URL(string: "https://media.steampowered.com/steamcommunity/public/images/apps/1145360/abc123.jpg")
        ))
        // 缺少名稱和圖示時仍然可以解析
        #expect(games[1].name == "App 620")
        #expect(games[1].iconURL == nil)
    }

    @Test func parsesEmptyLibrary() throws {
        #expect(try WorkerResponseParser.ownedGames(from: Data(#"{ "games": [] }"#.utf8)).isEmpty)
    }

    @Test func rejectsMalformedPlaytime() {
        #expect(throws: ServiceError.invalidResponse) {
            try WorkerResponseParser.ownedGames(from: Data(#"{ "error": "oops" }"#.utf8))
        }
    }

    @Test func parsesResolvedSteamID() throws {
        #expect(try WorkerResponseParser.steamID(from: Data(#"{ "steamid": "76561198000000042" }"#.utf8)) == "76561198000000042")
    }

    @Test func rejectsInvalidResolvedSteamID() {
        #expect(throws: ServiceError.invalidResponse) {
            try WorkerResponseParser.steamID(from: Data(#"{ "steamid": "123" }"#.utf8))
        }
    }
}
