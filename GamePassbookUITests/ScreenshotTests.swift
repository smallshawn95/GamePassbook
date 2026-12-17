import XCTest

/// 在模擬器上自動操作 App 並存下截圖，用來在沒有螢幕的情況下檢查畫面。
/// 執行：scripts/remote-build.sh ui [測試名稱]，截圖會放在 .screenshots/
final class ScreenshotTests: XCTestCase {
    private let shotsDirectory = URL(fileURLWithPath: "/tmp/gp-shots")

    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    private func launch(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        // 預設以訪客身分進入主畫面；個別測試可以用 -uiTestSession signedOut 覆蓋
        app.launchArguments += ["-seedSampleData", "YES", "-uiTestSession", "guest"] + arguments
        app.launch()
        return app
    }

    /// 從登入畫面用示範帳號登入，回到收藏庫
    @MainActor
    private func launchSignedIn() -> XCUIApplication {
        let app = launch(["-uiTestSession", "signedOut"])
        let apple = app.buttons["login.apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 10))
        apple.tap()
        XCTAssertTrue(app.buttons["library.add"].waitForExistence(timeout: 10))
        return app
    }

    @MainActor
    private func snap(_ app: XCUIApplication, _ name: String) {
        // 等動畫和圖片載入
        Thread.sleep(forTimeInterval: 1.5)
        try? FileManager.default.createDirectory(at: shotsDirectory, withIntermediateDirectories: true)
        let data = app.screenshot().pngRepresentation
        try? data.write(to: shotsDirectory.appendingPathComponent("\(name).png"))
    }

    @MainActor
    func testLibrary() {
        let app = launch()
        XCTAssertTrue(app.buttons["library.add"].waitForExistence(timeout: 10))
        snap(app, "library")

        app.cells.element(boundBy: 1).tap()
        snap(app, "detail")
    }

    @MainActor
    func testAddGameFromSteam() {
        let app = launch()
        app.buttons["library.add"].tap()
        snap(app, "add-empty")

        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("hades")

        let steamButton = app.buttons["add.searchSteam"]
        XCTAssertTrue(steamButton.waitForExistence(timeout: 10))
        snap(app, "add-catalog")
        steamButton.tap()

        let hades = app.buttons["result.1145360"]
        XCTAssertTrue(hades.waitForExistence(timeout: 20))
        snap(app, "add-steam-results")

        hades.tap()
        XCTAssertTrue(app.navigationBars.element.waitForExistence(timeout: 20))
        Thread.sleep(forTimeInterval: 2)
        snap(app, "purchase-form")
    }

    @MainActor
    func testStats() {
        let app = launch()
        let statsTab = app.tabBars.buttons.element(boundBy: 1)
        XCTAssertTrue(statsTab.waitForExistence(timeout: 10))
        statsTab.tap()
        snap(app, "stats-top")

        app.swipeUp()
        snap(app, "stats-middle")

        app.swipeUp()
        snap(app, "stats-bottom")

        app.swipeUp()
        snap(app, "stats-end")
    }

    @MainActor
    func testLogin() {
        let app = launch(["-uiTestSession", "signedOut"])
        let apple = app.buttons["login.apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 10))
        snap(app, "login")

        apple.tap()
        XCTAssertTrue(app.buttons["library.add"].waitForExistence(timeout: 10))

        app.tabBars.buttons.element(boundBy: 3).tap()
        XCTAssertTrue(app.buttons["settings.signOut"].waitForExistence(timeout: 5))
        snap(app, "settings-signed-in")

        app.buttons["settings.signOut"].tap()
        snap(app, "sign-out-dialog")
    }

    @MainActor
    func testGuestSettings() {
        let app = launch()
        app.tabBars.buttons.element(boundBy: 3).tap()
        let signIn = app.buttons["settings.signIn"]
        XCTAssertTrue(signIn.waitForExistence(timeout: 5))
        snap(app, "settings-guest")

        signIn.tap()
        let apple = app.buttons["login.apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 5))
        snap(app, "login-sheet")

        // 訪客登入後，設定頁改成顯示帳號
        apple.tap()
        XCTAssertTrue(app.buttons["settings.signOut"].waitForExistence(timeout: 10))
        snap(app, "settings-after-guest-sign-in")
    }

    @MainActor
    func testDeleteAccount() {
        let app = launch(["-uiTestSession", "signedOut"])
        let apple = app.buttons["login.apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 10))
        apple.tap()
        XCTAssertTrue(app.buttons["library.add"].waitForExistence(timeout: 10))

        app.tabBars.buttons.element(boundBy: 3).tap()
        let delete = app.buttons["settings.deleteAccount"]
        XCTAssertTrue(delete.waitForExistence(timeout: 5))
        snap(app, "settings-delete-section")

        delete.tap()
        let confirm = app.buttons["login.apple"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        snap(app, "delete-account")

        confirm.tap()
        // 刪除完成後回到登入畫面，收藏庫也清空了
        XCTAssertTrue(app.buttons["login.guest"].waitForExistence(timeout: 10))
        app.buttons["login.guest"].tap()
        XCTAssertTrue(app.buttons["library.add"].waitForExistence(timeout: 10))
        snap(app, "after-delete")
    }

    @MainActor
    func testLeaderboard() {
        let app = launchSignedIn()
        app.tabBars.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(app.buttons["metric.totalHours"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 2)
        snap(app, "leaderboard")

        app.buttons["metric.totalSpent"].tap()
        snap(app, "leaderboard-amounts")
    }

    @MainActor
    func testLeaderboardGuest() {
        let app = launch()
        app.tabBars.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(app.buttons["leaderboard.signIn"].waitForExistence(timeout: 5))
        snap(app, "leaderboard-guest")
    }

    @MainActor
    func testGroups() {
        let app = launchSignedIn()
        app.tabBars.buttons.element(boundBy: 2).tap()
        let groupsButton = app.buttons["leaderboard.groups"]
        XCTAssertTrue(groupsButton.waitForExistence(timeout: 10))
        groupsButton.tap()
        XCTAssertTrue(app.buttons["groups.create"].waitForExistence(timeout: 5))
        snap(app, "groups")

        app.buttons["groups.create"].tap()
        let field = app.alerts.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.typeText("Speedrun Club")
        snap(app, "groups-create")
        app.buttons["groups.create.confirm"].firstMatch.tap()
        let ok = app.buttons["groups.created.ok"].firstMatch
        XCTAssertTrue(ok.waitForExistence(timeout: 5))
        snap(app, "groups-created")
        ok.tap()
        snap(app, "groups-after-create")

        // 回到排行榜，切換到「宿舍 304」群組
        app.buttons["common.done.button"].firstMatch.tap()
        app.buttons["leaderboard.scope"].firstMatch.tap()
        let dorm = app.buttons["宿舍 304"].firstMatch
        if dorm.waitForExistence(timeout: 5) {
            dorm.tap()
            Thread.sleep(forTimeInterval: 1.5)
            snap(app, "leaderboard-group")
        }
    }

    @MainActor
    func testReportNickname() {
        let app = launchSignedIn()
        app.tabBars.buttons.element(boundBy: 2).tap()
        let first = app.staticTexts["BacklogKing"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        first.press(forDuration: 1.2)
        snap(app, "report-menu")

        app.buttons["report.nickname.action"].firstMatch.tap()
        let submit = app.buttons["report.submit"].firstMatch
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        snap(app, "report-form")

        submit.tap()
        XCTAssertTrue(app.buttons["report.submitted.ok"].firstMatch.waitForExistence(timeout: 5))
        snap(app, "report-submitted")
    }

    @MainActor
    func testLeaderboardSettings() {
        let app = launchSignedIn()
        app.tabBars.buttons.element(boundBy: 3).tap()
        let toggle = app.switches["settings.showAmounts"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        snap(app, "settings-leaderboard")

        // 改暱稱
        app.buttons["settings.nickname"].firstMatch.tap()
        let field = app.textFields["nickname.field"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.press(forDuration: 1.0)
        if app.menuItems.firstMatch.waitForExistence(timeout: 2) {
            app.menuItems.element(boundBy: 0).tap()
        }
        field.typeText(XCUIKeyboardKey.delete.rawValue)
        snap(app, "nickname-invalid")
        field.typeText("我是測試玩家")
        snap(app, "nickname")
        app.navigationBars.buttons.element(boundBy: app.navigationBars.buttons.count - 1).tap()

        // 公開金額後，金額排行就會出現自己
        XCTAssertTrue(toggle.waitForExistence(timeout: 5))
        toggle.switches.firstMatch.tap()
        app.tabBars.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(app.buttons["metric.totalSpent"].waitForExistence(timeout: 10))
        app.buttons["metric.totalSpent"].tap()
        Thread.sleep(forTimeInterval: 1.5)
        snap(app, "leaderboard-public-amounts")
    }
}
