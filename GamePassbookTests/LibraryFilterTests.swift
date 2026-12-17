import Foundation
import Testing
@testable import GamePassbook

struct LibraryFilterTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Taipei")!
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func sampleGames() -> [OwnedGame] {
        [
            OwnedGame(name: "Hades", originalPrice: 468, genres: ["Action", "Indie"], purchasePrice: 187,
                      purchaseDate: date(2025, 6, 1), playtimeHours: 62),
            OwnedGame(name: "ELDEN RING", originalPrice: 1490, genres: ["Action", "RPG"], purchasePrice: 894,
                      purchaseDate: date(2026, 2, 14), playtimeHours: 135),
            OwnedGame(name: "Celeste", originalPrice: 268, genres: ["Indie"], purchasePrice: 268,
                      purchaseDate: date(2026, 8, 3)),
            OwnedGame(name: "Stardew Valley", originalPrice: 318, genres: ["Simulation", "Indie"], purchasePrice: 159,
                      purchaseDate: date(2024, 12, 25), playtimeHours: 164),
        ]
    }

    private func names(_ games: [OwnedGame]) -> [String] { games.map(\.name) }

    @Test func defaultSortIsNewestFirst() {
        let result = LibraryFilter().apply(to: sampleGames(), calendar: calendar)
        #expect(names(result) == ["Celeste", "ELDEN RING", "Hades", "Stardew Valley"])
    }

    @Test(arguments: [
        (LibrarySort.dateOldest, ["Stardew Valley", "Hades", "ELDEN RING", "Celeste"]),
        (.name, ["Celeste", "ELDEN RING", "Hades", "Stardew Valley"]),
        (.purchasePriceHigh, ["ELDEN RING", "Celeste", "Hades", "Stardew Valley"]),
        (.savedMost, ["ELDEN RING", "Hades", "Stardew Valley", "Celeste"]),
        (.playtimeMost, ["Stardew Valley", "ELDEN RING", "Hades", "Celeste"]),
    ])
    func sorting(sort: LibrarySort, expected: [String]) {
        var filter = LibraryFilter()
        filter.sort = sort
        #expect(names(filter.apply(to: sampleGames(), calendar: calendar)) == expected)
    }

    @Test func searchIsCaseInsensitive() {
        var filter = LibraryFilter()
        filter.searchText = " elden "
        #expect(names(filter.apply(to: sampleGames(), calendar: calendar)) == ["ELDEN RING"])
    }

    @Test func genreAndYearFiltersCombine() {
        var filter = LibraryFilter()
        filter.genre = "Indie"
        filter.year = 2026
        #expect(filter.isFiltering)
        #expect(names(filter.apply(to: sampleGames(), calendar: calendar)) == ["Celeste"])

        filter.clearFilters()
        #expect(!filter.isFiltering)
        #expect(filter.apply(to: sampleGames(), calendar: calendar).count == 4)
    }

    @Test func availableGenresSortedByFrequency() {
        #expect(LibraryFilter.availableGenres(in: sampleGames()) == ["Indie", "Action", "RPG", "Simulation"])
    }

    @Test func availableYearsNewestFirst() {
        #expect(LibraryFilter.availableYears(in: sampleGames(), calendar: calendar) == [2026, 2025, 2024])
    }
}
