import Foundation

/// 新增或編輯遊戲時表單的暫存資料。按下儲存才寫回 OwnedGame。
struct GameDraft: Equatable {
    enum Issue: Equatable {
        case nameEmpty
        case originalPriceInvalid
        case purchasePriceInvalid
        case playtimeInvalid
    }

    /// 和 Firestore rules 一致：原價必須介於 0 到 100000
    static let priceRange = 0...100_000
    /// 和 Firestore rules 一致：名稱最多 200 字、備註最多 2000 字、類型最多 20 個
    static let maxNameLength = 200
    static let maxNoteLength = 2000
    static let maxGenres = 20

    var name = ""
    var originalPrice: Int?
    var purchasePrice: Int?
    var purchaseDate = Date.now
    var playtimeHours: Double?
    var genresText = ""
    var note = ""

    // 從共用資料帶入的欄位，表單上不能改
    var appID: Int?
    var headerImageURL: String?

    /// 編輯時記住原本的時數來源；使用者改了時數就不再算 Steam 同步
    private var playtimeFromSteam = false
    private var initialPlaytime: Double?

    init() {}

    init(game: OwnedGame) {
        name = game.name
        originalPrice = game.originalPrice
        purchasePrice = game.purchasePrice
        purchaseDate = game.purchaseDate
        playtimeHours = game.playtimeHours
        genresText = game.genres.joined(separator: ", ")
        note = game.note ?? ""
        appID = game.appID
        headerImageURL = game.headerImageURL
        playtimeFromSteam = game.playtimeFromSteam
        initialPlaytime = game.playtimeHours
    }

    var trimmedName: String {
        String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.maxNameLength))
    }

    /// 支援半形逗號、全形逗號和頓號分隔，去掉空白和重複
    var genres: [String] {
        var seen = Set<String>()
        return genresText
            .split(whereSeparator: { $0 == "," || $0 == "，" || $0 == "、" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
            .prefix(Self.maxGenres)
            .map { $0 }
    }

    var issues: [Issue] {
        var issues: [Issue] = []
        if trimmedName.isEmpty { issues.append(.nameEmpty) }
        if !(originalPrice.map(Self.priceRange.contains) ?? false) { issues.append(.originalPriceInvalid) }
        if !(purchasePrice.map(Self.priceRange.contains) ?? false) { issues.append(.purchasePriceInvalid) }
        if let playtimeHours, !(0...100_000).contains(playtimeHours) { issues.append(.playtimeInvalid) }
        return issues
    }

    var isValid: Bool { issues.isEmpty }

    /// 使用者改過時數，就算是手動輸入
    var resolvedPlaytimeFromSteam: Bool {
        playtimeFromSteam && playtimeHours == initialPlaytime
    }

    func makeGame(now: Date = .now) -> OwnedGame {
        OwnedGame(
            appID: appID,
            name: trimmedName,
            headerImageURL: headerImageURL,
            originalPrice: originalPrice ?? 0,
            genres: genres,
            purchasePrice: purchasePrice ?? 0,
            purchaseDate: purchaseDate,
            playtimeHours: playtimeHours,
            playtimeFromSteam: false,
            note: note.isEmpty ? nil : note,
            createdAt: now,
            updatedAt: now
        )
    }

    func apply(to game: OwnedGame) {
        game.name = trimmedName
        game.originalPrice = originalPrice ?? 0
        game.purchasePrice = purchasePrice ?? 0
        game.purchaseDate = purchaseDate
        game.playtimeHours = playtimeHours
        game.playtimeFromSteam = resolvedPlaytimeFromSteam
        game.genres = genres
        game.note = note.isEmpty ? nil : note
    }
}
