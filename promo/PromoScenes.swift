import XCTest

/// 宣傳影片用的操作腳本：放慢動作，並記下每次點擊的時間和位置，剪輯時用來對齊字幕。
/// 只由 .github/workflows/record-demo.yml 複製進 UI 測試 target 執行，一律使用示範資料。
final class PromoScenes: XCTestCase {
    private var app: XCUIApplication!
    private var scene = ""

    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: - 場景

    /// 先開一次，讓封面圖片進快取
    @MainActor
    func test00Warmup() {
        start("warmup")
        for _ in 0..<3 { scroll(0.4) }
        pause(4)
        finish()
    }

    @MainActor
    func test01Login() {
        start("login", ["-uiTestSession", "signedOut"], ready: "login.email")
        pause(2)
        shot("01-login")
        tap(app.buttons["login.email"].firstMatch)
        type("player@example.com", into: app.textFields["email.address"].firstMatch)
        type("abc123", into: app.secureTextFields["email.password"].firstMatch)
        pause(0.6)
        tap(app.buttons["email.submit"].firstMatch)
        XCTAssertTrue(app.buttons["library.add"].firstMatch.waitForExistence(timeout: 20))
        pause(2)
        finish()
    }

    @MainActor
    func test02Library() {
        start("library")
        pause(2)
        shot("02-library")
        scroll(0.42)
        pause(0.8)
        scroll(-0.5)
        pause(0.8)
        tap(app.staticTexts["Hades"].firstMatch)
        pause(2)
        shot("03-game-detail")
        scroll(0.3)
        pause(1.5)
        finish()
    }

    @MainActor
    func test03AddFromSteam() {
        start("steam")
        pause(1)
        tap(app.buttons["library.add"].firstMatch)
        type("hades", into: app.searchFields.firstMatch)
        let search = app.buttons["add.searchSteam"].firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 15))
        pause(0.6)
        tap(search)
        let result = app.buttons["result.1145350"].firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 30))
        pause(2)
        shot("04-steam-search")
        tap(result)
        let save = app.buttons["儲存"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 30))
        pause(2.5)
        shot("05-purchase-form")
        tap(save)
        XCTAssertTrue(app.staticTexts["Hades II"].firstMatch.waitForExistence(timeout: 10))
        pause(2.5)
        finish()
    }

    @MainActor
    func test04AIQuickAdd() {
        start("ai")
        pause(1)
        tap(app.buttons["library.add"].firstMatch)
        tap(app.buttons["add.ai"].firstMatch)
        let field = app.descendants(matching: .any)["aiAdd.field"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        pause(0.8)
        mark("type")
        for part in ["昨天", "特賣", " 120 塊", "買了", "死亡", "細胞"] { field.typeText(part) }
        mark("typed")
        pause(0.8)
        tap(app.buttons["aiAdd.parse"].firstMatch)
        let save = app.buttons["aiAdd.save"].firstMatch
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: save)
        waitForExpectations(timeout: 30)
        pause(2.5)
        shot("06-ai-quick-add")
        tap(save)
        XCTAssertTrue(app.staticTexts["Dead Cells"].firstMatch.waitForExistence(timeout: 10))
        pause(2.5)
        finish()
    }

    @MainActor
    func test05Stats() {
        start("stats")
        tap(app.tabBars.buttons.element(boundBy: 1))
        pause(2.5)
        shot("07-stats")
        scroll(0.55)
        pause(2)
        shot("08-genres")
        scroll(0.55)
        pause(2)
        shot("09-cost-per-hour")
        finish()
    }

    @MainActor
    func test06Insight() {
        start("insight")
        tap(app.tabBars.buttons.element(boundBy: 1))
        pause(1.5)
        tap(app.buttons["stats.aiInsight"].firstMatch)
        let share = app.buttons.matching(NSPredicate(format: "label CONTAINS '分享'")).firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 40))
        pause(2.5)
        shot("10-ai-insight")
        finish()
    }

    @MainActor
    func test07Leaderboard() {
        start("leaderboard", ["-uiTestSession", "signedOut"], ready: "login.apple")
        app.buttons["login.apple"].firstMatch.tap()
        XCTAssertTrue(app.buttons["library.add"].firstMatch.waitForExistence(timeout: 20))
        pause(1)
        tap(app.tabBars.buttons.element(boundBy: 2))
        XCTAssertTrue(app.buttons["metric.totalHours"].firstMatch.waitForExistence(timeout: 10))
        pause(2)
        shot("11-leaderboard")
        tap(app.buttons["metric.totalHours"].firstMatch)
        pause(2)
        tap(app.buttons["leaderboard.scope"].firstMatch)
        tap(app.buttons["宿舍 304"].firstMatch)
        pause(2.5)
        shot("12-friend-group")
        finish()
    }

    @MainActor
    func test08SteamImport() {
        start("import", ["-uiTestSession", "signedOut"], ready: "login.apple")
        app.buttons["login.apple"].firstMatch.tap()
        XCTAssertTrue(app.buttons["library.add"].firstMatch.waitForExistence(timeout: 20))
        tap(app.tabBars.buttons.element(boundBy: 3))
        pause(1.5)
        shot("13-settings")
        tap(app.buttons["settings.steam"].firstMatch)
        type("76561198000000000\n", into: app.textFields["steamID.field"].firstMatch, chunk: 6)
        XCTAssertTrue(app.buttons["steamID.unlink"].firstMatch.waitForExistence(timeout: 15))
        pause(2)
        tap(app.navigationBars.buttons.element(boundBy: 0))
        tap(app.buttons["settings.steamImport"].firstMatch)
        let game = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'steamImport.game.'")).firstMatch
        XCTAssertTrue(game.waitForExistence(timeout: 15))
        pause(1.5)
        tap(game)
        type("299", into: app.textFields.firstMatch, chunk: 3)
        pause(0.8)
        shot("14-steam-import")
        tap(app.buttons["steamImport.import"].firstMatch)
        XCTAssertTrue(app.buttons["steamImport.done.ok"].firstMatch.waitForExistence(timeout: 20))
        pause(2)
        finish()
    }

    @MainActor
    func test09DarkMode() {
        XCUIDevice.shared.appearance = .light
        start("dark")
        tap(app.tabBars.buttons.element(boundBy: 1))
        pause(2)
        mark("dark")
        XCUIDevice.shared.appearance = .dark
        pause(2.5)
        shot("15-dark-stats")
        tap(app.tabBars.buttons.element(boundBy: 0))
        pause(2.5)
        shot("16-dark-library")
        finish()
        XCUIDevice.shared.appearance = .light
    }

    @MainActor
    func test10English() {
        start("english", language: "en", locale: "en_US")
        pause(2)
        shot("17-english-library")
        tap(app.tabBars.buttons.element(boundBy: 1))
        pause(2.5)
        shot("18-english-stats")
        finish()
    }

    // MARK: - 輔助

    @MainActor
    private func start(
        _ name: String, _ arguments: [String] = [], ready: String = "library.add",
        language: String = "zh-Hant", locale: String = "zh_TW"
    ) {
        scene = name
        app = XCUIApplication()
        app.launchArguments = [
            "-seedSampleData", "YES", "-uiTestSession", "guest",
            "-AppleLanguages", "(\(language))", "-AppleLocale", locale,
        ] + arguments
        app.launch()
        XCTAssertTrue(app.buttons[ready].firstMatch.waitForExistence(timeout: 30))
        pause(1)
        mark("start")
    }

    @MainActor
    private func finish() {
        mark("end")
        app.terminate()
    }

    private func pause(_ seconds: Double) {
        Thread.sleep(forTimeInterval: seconds)
    }

    @MainActor
    private func tap(_ element: XCUIElement) {
        XCTAssertTrue(element.waitForExistence(timeout: 15))
        let frame = element.frame
        let screen = app.frame
        let x = frame.midX / screen.width
        let y = frame.midY / screen.height
        mark("tap", x: x, y: y)
        element.tap()
        mark("tapped")
    }

    @MainActor
    private func type(_ text: String, into field: XCUIElement, chunk: Int = 4) {
        tap(field)
        mark("type")
        var rest = Substring(text)
        while !rest.isEmpty {
            field.typeText(String(rest.prefix(chunk)))
            rest = rest.dropFirst(chunk)
        }
        mark("typed")
    }

    /// 正數往下捲、負數往上捲，單位是螢幕高度的比例
    @MainActor
    private func scroll(_ amount: Double) {
        let from = 0.5 + amount / 2
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from - amount))
        mark("scroll")
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: 700, thenHoldForDuration: 0.05)
        mark("scrolled")
    }

    @MainActor
    private func shot(_ name: String) {
        mark("shot")
        let url = Self.directory.appendingPathComponent("screenshots")
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: url.appendingPathComponent("\(name).png"))
    }

    private static let directory = URL(fileURLWithPath: "/tmp/gp-promo")

    /// 一行一筆 JSON：時間（Unix 秒）、場景、動作、螢幕上的相對位置
    private func mark(_ event: String, x: Double = -1, y: Double = -1) {
        let line = String(
            format: "{\"t\":%.3f,\"scene\":\"%@\",\"event\":\"%@\",\"x\":%.4f,\"y\":%.4f}\n",
            Date().timeIntervalSince1970, scene, event, x, y
        )
        let url = Self.directory.appendingPathComponent("markers.jsonl")
        try? FileManager.default.createDirectory(at: Self.directory, withIntermediateDirectories: true)
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            try? handle.close()
        } else {
            try? Data(line.utf8).write(to: url)
        }
    }
}
