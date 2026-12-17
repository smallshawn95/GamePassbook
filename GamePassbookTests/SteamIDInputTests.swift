import Testing
@testable import GamePassbook

struct SteamIDInputTests {
    private let id = "76561198000000042"

    // MARK: - 格式 1：SteamID64

    @Test func acceptsSteamID64() {
        #expect(SteamIDInput.parse(id) == .success(.steamID64(id)))
    }

    @Test func trimsWhitespaceAroundSteamID64() {
        #expect(SteamIDInput.parse("  \(id)\n") == .success(.steamID64(id)))
    }

    @Test func rejectsWrongLengthOrPrefix() {
        #expect(SteamIDInput.parse("7656119800000004") == .failure(.invalid))
        #expect(SteamIDInput.parse("765611980000000421") == .failure(.invalid))
        #expect(SteamIDInput.parse("12345678901234567") == .failure(.invalid))
    }

    // MARK: - 格式 2：/profiles/ 網址

    @Test(arguments: [
        "https://steamcommunity.com/profiles/76561198000000042",
        "https://steamcommunity.com/profiles/76561198000000042/",
        "http://steamcommunity.com/profiles/76561198000000042",
        "steamcommunity.com/profiles/76561198000000042",
        "https://www.steamcommunity.com/profiles/76561198000000042/?l=tchinese",
        "https://steamcommunity.com/profiles/76561198000000042/games/?tab=all",
    ])
    func acceptsProfileURLs(_ url: String) {
        #expect(SteamIDInput.parse(url) == .success(.steamID64(id)))
    }

    @Test func rejectsProfileURLWithBadID() {
        #expect(SteamIDInput.parse("https://steamcommunity.com/profiles/123") == .failure(.invalid))
    }

    // MARK: - 格式 3：/id/ 自訂網址

    @Test(arguments: [
        "https://steamcommunity.com/id/gaben",
        "https://steamcommunity.com/id/gaben/",
        "steamcommunity.com/id/gaben",
        "www.steamcommunity.com/id/gaben/?xml=1",
    ])
    func acceptsVanityURLs(_ url: String) {
        #expect(SteamIDInput.parse(url) == .success(.vanity("gaben")))
    }

    @Test func acceptsVanityWithUnderscoreAndDash() {
        #expect(SteamIDInput.parse("steamcommunity.com/id/Pixel_Hunter-tw") == .success(.vanity("Pixel_Hunter-tw")))
    }

    @Test func acceptsBareVanityName() {
        #expect(SteamIDInput.parse("gaben") == .success(.vanity("gaben")))
    }

    // MARK: - 錯誤

    @Test func rejectsEmptyInput() {
        #expect(SteamIDInput.parse("   ") == .failure(.empty))
    }

    @Test func rejectsOtherWebsites() {
        #expect(SteamIDInput.parse("https://store.steampowered.com/app/1145360") == .failure(.notSteamCommunity))
        #expect(SteamIDInput.parse("https://example.com/id/gaben") == .failure(.notSteamCommunity))
    }

    @Test func rejectsSteamCommunityPagesWithoutProfile() {
        #expect(SteamIDInput.parse("https://steamcommunity.com/") == .failure(.invalid))
        #expect(SteamIDInput.parse("https://steamcommunity.com/market/listings") == .failure(.invalid))
    }

    @Test func rejectsVanityWithInvalidCharacters() {
        #expect(SteamIDInput.parse("遊戲玩家") == .failure(.invalid))
        #expect(SteamIDInput.parse("steamcommunity.com/id/a") == .failure(.invalid))
    }

    @Test func rejectsShortNumbers() {
        #expect(SteamIDInput.parse("12345") == .failure(.invalid))
    }
}
