import Foundation

enum LibrarySort: String, CaseIterable, Identifiable {
    case dateNewest
    case dateOldest
    case name
    case purchasePriceHigh
    case savedMost
    case playtimeMost

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .dateNewest: "library.sort.dateNewest"
        case .dateOldest: "library.sort.dateOldest"
        case .name: "library.sort.name"
        case .purchasePriceHigh: "library.sort.purchasePriceHigh"
        case .savedMost: "library.sort.savedMost"
        case .playtimeMost: "library.sort.playtimeMost"
        }
    }
}

/// 收藏庫清單的搜尋、篩選和排序。收藏庫通常只有幾百筆，直接在記憶體處理。
struct LibraryFilter: Equatable {
    var searchText = ""
    var genre: String?
    var year: Int?
    var sort: LibrarySort = .dateNewest

    /// 有沒有啟用篩選（不含搜尋文字和排序）
    var isFiltering: Bool { genre != nil || year != nil }

    mutating func clearFilters() {
        genre = nil
        year = nil
    }

    func apply(to games: [OwnedGame], calendar: Calendar = .current) -> [OwnedGame] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        let filtered = games.filter { game in
            if !query.isEmpty, !game.name.localizedStandardContains(query) { return false }
            if let genre, !game.genres.contains(genre) { return false }
            if let year, calendar.component(.year, from: game.purchaseDate) != year { return false }
            return true
        }
        return filtered.sorted(by: areInIncreasingOrder)
    }

    private func areInIncreasingOrder(_ lhs: OwnedGame, _ rhs: OwnedGame) -> Bool {
        switch sort {
        case .dateNewest:
            return lhs.purchaseDate > rhs.purchaseDate
        case .dateOldest:
            return lhs.purchaseDate < rhs.purchaseDate
        case .name:
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        case .purchasePriceHigh:
            return lhs.purchasePrice != rhs.purchasePrice
                ? lhs.purchasePrice > rhs.purchasePrice
                : lhs.purchaseDate > rhs.purchaseDate
        case .savedMost:
            return lhs.savedAmount != rhs.savedAmount
                ? lhs.savedAmount > rhs.savedAmount
                : lhs.purchaseDate > rhs.purchaseDate
        case .playtimeMost:
            // 沒填時數的排在最後
            let l = lhs.playtimeHours ?? -1
            let r = rhs.playtimeHours ?? -1
            return l != r ? l > r : lhs.purchaseDate > rhs.purchaseDate
        }
    }

    /// 篩選選單用：收藏庫裡出現過的類型，依出現次數排序
    static func availableGenres(in games: [OwnedGame]) -> [String] {
        var counts: [String: Int] = [:]
        for genre in games.flatMap(\.genres) { counts[genre, default: 0] += 1 }
        return counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.map(\.key)
    }

    /// 篩選選單用：有購買紀錄的年份，新的在前
    static func availableYears(in games: [OwnedGame], calendar: Calendar = .current) -> [Int] {
        Set(games.map { calendar.component(.year, from: $0.purchaseDate) }).sorted(by: >)
    }
}
