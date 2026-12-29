import XCTest

/// 在模擬器上自動操作 App 並存下截圖，用來在沒有螢幕的情況下檢查畫面。
/// 執行：scripts/remote-build.sh ui [測試名稱]，截圖會放在 .screenshots/
final class ScreenshotTests: XCTestCase {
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
    private func launchSignedIn(_ arguments: [String] = []) -> XCUIApplication {
        let app = launch(["-uiTestSession", "signedOut"] + arguments)
        let apple = app.buttons["login.apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 10))
        apple.tap()
        XCTAssertTrue(app.buttons["library.add"].waitForExistence(timeout: 10))
        return app
    }

    @MainActor
    private func snap(_ app: XCUIApplication, _ name: String) {
        Screenshots.save(app, name)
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

        app.openTab(.settings)
        XCTAssertTrue(app.buttons["settings.signOut"].waitForExistence(timeout: 5))
        snap(app, "settings-signed-in")

        app.buttons["settings.signOut"].tap()
        snap(app, "sign-out-dialog")
    }

    /// 示範模式的 Email 登入：表單檢查、註冊，以及設定頁顯示的登入方式
    @MainActor
    func testEmailLogin() {
        let app = launch(["-uiTestSession", "signedOut"])
        let email = app.buttons["login.email"].firstMatch
        XCTAssertTrue(email.waitForExistence(timeout: 10))
        email.tap()

        let address = app.textFields["email.address"]
        XCTAssertTrue(address.waitForExistence(timeout: 5))
        let submit = app.buttons["email.submit"].firstMatch
        XCTAssertFalse(submit.isEnabled)
        address.tap()
        address.typeText("player@example.com")
        let password = app.secureTextFields["email.password"]
        password.tap()
        password.typeText("abc123")
        snap(app, "login-email")
        XCTAssertTrue(submit.isEnabled)
        submit.tap()

        XCTAssertTrue(app.buttons["library.add"].firstMatch.waitForExistence(timeout: 15))
        app.dismissSavePasswordPrompt()
        app.openTab(.settings)
        XCTAssertTrue(app.buttons["settings.signOut"].waitForExistence(timeout: 5))
        snap(app, "settings-email")
    }

    @MainActor
    func testGuestSettings() {
        let app = launch()
        app.openTab(.settings)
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

    /// 在設定頁切換成英文，重新啟動後確認生效，再切換回中文
    @MainActor
    func testSwitchLanguage() {
        let app = launch()
        selectLanguage("English", in: app)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 5))
        snap(app, "language-restart-alert")
        app.alerts.buttons.firstMatch.tap()

        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Library"].waitForExistence(timeout: 10))
        snap(app, "language-english-library")

        selectLanguage("繁體中文", in: app)
        app.alerts.buttons.firstMatch.tap()
        app.terminate()
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["收藏庫"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func selectLanguage(_ name: String, in app: XCUIApplication) {
        app.openTab(.settings)
        let picker = app.buttons["settings.language"]
        for _ in 0..<3 where !(picker.exists && picker.isHittable) { app.swipeUp() }
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        let option = app.buttons[name]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
    }

    @MainActor
    func testDeleteAccount() {
        let app = launch(["-uiTestSession", "signedOut"])
        let apple = app.buttons["login.apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 10))
        apple.tap()
        XCTAssertTrue(app.buttons["library.add"].waitForExistence(timeout: 10))

        app.openTab(.settings)
        let delete = app.buttons["settings.deleteAccount"]
        // 刪除帳號在設定頁最下方，清單是延遲建立的，要先捲過去
        for _ in 0..<4 where !delete.exists {
            app.swipeUp()
        }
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
        app.openTab(.leaderboard)
        XCTAssertTrue(app.buttons["metric.totalHours"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 2)
        snap(app, "leaderboard")

        app.buttons["metric.totalSpent"].tap()
        snap(app, "leaderboard-amounts")
    }

    @MainActor
    func testLeaderboardGuest() {
        let app = launch()
        app.openTab(.leaderboard)
        XCTAssertTrue(app.buttons["leaderboard.signIn"].waitForExistence(timeout: 5))
        snap(app, "leaderboard-guest")
    }

    @MainActor
    func testGroups() {
        let app = launchSignedIn()
        app.openTab(.leaderboard)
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
        app.openTab(.leaderboard)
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
        app.openTab(.settings)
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
        app.openTab(.leaderboard)
        XCTAssertTrue(app.buttons["metric.totalSpent"].waitForExistence(timeout: 10))
        app.buttons["metric.totalSpent"].tap()
        Thread.sleep(forTimeInterval: 1.5)
        snap(app, "leaderboard-public-amounts")
    }

    @MainActor
    func testSteamID() {
        let app = launchSignedIn()
        app.openTab(.settings)
        let steamRow = app.buttons["settings.steam"].firstMatch

        /// 每個情境都重新開啟頁面，拿到空白的輸入欄位；送出用鍵盤的「前往」（輸入結尾的 \n）
        func submit(_ text: String) {
            XCTAssertTrue(steamRow.waitForExistence(timeout: 5))
            steamRow.tap()
            let field = app.textFields["steamID.field"].firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            field.tap()
            field.typeText(text + "\n")
        }

        func goBack() {
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }

        XCTAssertTrue(steamRow.waitForExistence(timeout: 5))
        steamRow.tap()
        XCTAssertTrue(app.textFields["steamID.field"].firstMatch.waitForExistence(timeout: 5))
        snap(app, "steam-empty")
        goBack()

        // 資料未公開
        submit("76561198000000002")
        XCTAssertTrue(app.links.firstMatch.waitForExistence(timeout: 5))
        snap(app, "steam-private")
        goBack()

        // 已被其他帳號使用 → 申訴
        submit("https://steamcommunity.com/profiles/76561198000000001")
        let appeal = app.buttons["steamID.appeal"].firstMatch
        XCTAssertTrue(appeal.waitForExistence(timeout: 5))
        snap(app, "steam-taken")
        appeal.tap()
        let message = app.textFields["appeal.message"].firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        message.tap()
        message.typeText("This is my Steam account. I added GamePassbook to my profile summary.")
        snap(app, "steam-appeal")
        app.buttons["appeal.submit"].firstMatch.tap()
        let ok = app.buttons["appeal.submitted.ok"].firstMatch
        XCTAssertTrue(ok.waitForExistence(timeout: 5))
        ok.tap()
        goBack()

        // 自訂網址 → 成功連結
        submit("steamcommunity.com/id/gaben")
        XCTAssertTrue(app.buttons["steamID.unlink"].firstMatch.waitForExistence(timeout: 8) || app.staticTexts["76561198000000000"].firstMatch.waitForExistence(timeout: 2))
        snap(app, "steam-linked")
        goBack()
        XCTAssertTrue(app.buttons["settings.steamImport"].firstMatch.waitForExistence(timeout: 5))
        snap(app, "steam-settings")
    }

    @MainActor
    func testSteamSync() {
        let app = launchSignedIn()
        app.openTab(.settings)
        let steamRow = app.buttons["settings.steam"].firstMatch
        XCTAssertTrue(steamRow.waitForExistence(timeout: 5))
        steamRow.tap()
        let field = app.textFields["steamID.field"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("76561198000000000\n")
        XCTAssertTrue(app.buttons["steamID.unlink"].firstMatch.waitForExistence(timeout: 8))

        // 剛同步過，下拉更新會提示要等 10 分鐘
        app.openTab(.library)
        let top = app.cells.element(boundBy: 1)
        XCTAssertTrue(top.waitForExistence(timeout: 5))
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        start.press(forDuration: 0.1, thenDragTo: end)
        let message = app.descendants(matching: .any)["library.refreshMessage"].firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 8))
        snap(app, "steam-cooldown")
    }

    @MainActor
    func testSteamImport() {
        let app = launchSignedIn()
        app.openTab(.settings)
        let steamRow = app.buttons["settings.steam"].firstMatch
        XCTAssertTrue(steamRow.waitForExistence(timeout: 5))
        steamRow.tap()
        let field = app.textFields["steamID.field"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("76561198000000000\n")
        XCTAssertTrue(app.buttons["steamID.unlink"].firstMatch.waitForExistence(timeout: 8))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let importRow = app.buttons["settings.steamImport"].firstMatch
        XCTAssertTrue(importRow.waitForExistence(timeout: 5))
        importRow.tap()

        let firstGame = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'steamImport.game.'")).firstMatch
        _ = firstGame.waitForExistence(timeout: 8)
        snap(app, "import-list")
        XCTAssertTrue(firstGame.exists)
        firstGame.tap()
        let price = app.textFields.firstMatch
        XCTAssertTrue(price.waitForExistence(timeout: 5))
        price.tap()
        price.typeText("299")
        snap(app, "import-selected")

        app.buttons["steamImport.import"].firstMatch.tap()
        let ok = app.buttons["steamImport.done.ok"].firstMatch
        XCTAssertTrue(ok.waitForExistence(timeout: 10))
        snap(app, "import-done")
        ok.tap()
    }

    @MainActor
    func testAIQuickAdd() {
        let app = launch()
        let add = app.buttons["library.add"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        let aiEntry = app.buttons["add.ai"].firstMatch
        XCTAssertTrue(aiEntry.waitForExistence(timeout: 5))
        snap(app, "ai-entry")
        aiEntry.tap()

        let example = app.buttons.matching(NSPredicate(format: "label CONTAINS '$120'")).firstMatch
        XCTAssertTrue(example.waitForExistence(timeout: 5))
        snap(app, "ai-input")
        example.tap()
        app.buttons["aiAdd.parse"].firstMatch.tap()

        // 等搜尋完成：Dead Cells 不在範例收藏庫裡，會預設勾選，「加入」就能按
        let save = app.buttons["aiAdd.save"].firstMatch
        let enabled = NSPredicate(format: "isEnabled == true")
        expectation(for: enabled, evaluatedWith: save)
        waitForExpectations(timeout: 20)
        snap(app, "ai-review")
        save.tap()
        XCTAssertTrue(app.buttons["library.add"].firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor
    func testAIInsight() {
        let app = launch()
        app.openTab(.stats)
        let card = app.buttons["stats.aiInsight"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        snap(app, "ai-insight-card")
        card.tap()

        // 串流中
        let text = app.descendants(matching: .any)["aiInsight.text"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 5))
        snap(app, "ai-insight-streaming")

        // 完成後才會出現分享按鈕
        let share = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'share' OR label CONTAINS '分享'")).firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 30))
        snap(app, "ai-insight-done")
        app.buttons["aiInsight.done"].firstMatch.tap()
    }

    /// 用真的 Apple 裝置端模型。執行測試的 Mac 要支援並開啟 Apple Intelligence，否則略過。
    /// 模擬器的 iOS 版本比 macOS 新時模型會執行失敗，這時驗證的是「改用內建規則」的流程，
    /// 從截圖下方的說明可以看出實際由誰產生。
    @MainActor
    func testOnDeviceAI() throws {
        let app = launch(["-uiTestOnDeviceAI", "YES"])
        app.openTab(.settings)
        let source = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Apple Intelligence'")).firstMatch
        try XCTSkipUnless(source.waitForExistence(timeout: 5), "這台 Mac 不能使用 Apple 裝置端模型")
        snap(app, "on-device-settings")

        // 消費分析
        app.openTab(.stats)
        app.buttons["stats.aiInsight"].firstMatch.tap()
        let share = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'share' OR label CONTAINS '分享'")).firstMatch
        let finished = share.waitForExistence(timeout: 40)
        snap(app, "on-device-insight")
        XCTAssertTrue(finished)
        app.buttons["aiInsight.done"].firstMatch.tap()

        // 一句話新增
        app.openTab(.library)
        app.buttons["library.add"].firstMatch.tap()
        let aiEntry = app.buttons["add.ai"].firstMatch
        XCTAssertTrue(aiEntry.waitForExistence(timeout: 5))
        aiEntry.tap()
        let example = app.buttons.matching(NSPredicate(format: "label CONTAINS '$120'")).firstMatch
        XCTAssertTrue(example.waitForExistence(timeout: 5))
        example.tap()
        snap(app, "on-device-add-input")
        app.buttons["aiAdd.parse"].firstMatch.tap()
        let save = app.buttons["aiAdd.save"].firstMatch
        let ready = save.waitForExistence(timeout: 20)
        Thread.sleep(forTimeInterval: 4)
        snap(app, "on-device-add-review")
        XCTAssertTrue(ready && save.isEnabled)
    }

    @MainActor
    func testTips() {
        // 忽略顯示條件，讓 5 個 Tip 都出現
        let app = launchSignedIn(["-uiTestTips", "show"])
        // 泡泡 Tip 出現得比較慢，多等一下
        Thread.sleep(forTimeInterval: 2)
        snap(app, "tip-library")

        // 「＋」上的泡泡會吃掉第一下點擊，點到新增畫面出現為止
        let add = app.buttons["library.add"].firstMatch
        let aiEntry = app.buttons["add.ai"].firstMatch
        for _ in 0..<3 where !aiEntry.exists {
            add.tap()
            _ = aiEntry.waitForExistence(timeout: 3)
        }
        XCTAssertTrue(aiEntry.exists)
        snap(app, "tip-add")

        let search = app.searchFields.firstMatch
        search.tap()
        search.typeText("zzzz")
        XCTAssertTrue(app.buttons["add.searchSteam"].firstMatch.waitForExistence(timeout: 8))
        snap(app, "tip-steam-search")
        // 重新啟動再看排行榜，比關掉搜尋列和新增畫面穩定
        app.terminate()
        let leaderboardApp = launchSignedIn(["-uiTestTips", "show"])
        leaderboardApp.openTab(.leaderboard)
        XCTAssertTrue(leaderboardApp.buttons["leaderboard.groups"].firstMatch.waitForExistence(timeout: 8))
        snap(leaderboardApp, "tip-leaderboard")
    }

    @MainActor
    func testAddGameTip() {
        // 空收藏庫，只顯示「＋」上的泡泡
        let app = launch(["-uiTestTips", "addGame", "-uiTestEmptyLibrary", "YES"])
        XCTAssertTrue(app.buttons["library.add"].firstMatch.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 2)
        snap(app, "tip-add-game")
    }

    @MainActor
    func testEnglish() {
        let app = launch(["-AppleLanguages", "(en)", "-AppleLocale", "en_US"])
        XCTAssertTrue(app.buttons["library.add"].firstMatch.waitForExistence(timeout: 10))
        snap(app, "en-library")
        app.openTab(.stats)
        snap(app, "en-stats")
        app.openTab(.settings)
        snap(app, "en-settings")
        app.openTab(.library)
        app.buttons["library.add"].firstMatch.tap()
        XCTAssertTrue(app.buttons["add.ai"].firstMatch.waitForExistence(timeout: 5))
        snap(app, "en-add")
    }

    @MainActor
    func testLargeText() {
        // 無障礙超大字級，檢查文字會不會被截斷或重疊
        let app = launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"])
        XCTAssertTrue(app.buttons["library.add"].firstMatch.waitForExistence(timeout: 10))
        snap(app, "xl-library")
        app.openTab(.stats)
        snap(app, "xl-stats")
        app.openTab(.settings)
        snap(app, "xl-settings")
        app.openTab(.library)
        app.buttons["library.add"].firstMatch.tap()
        XCTAssertTrue(app.buttons["add.ai"].firstMatch.waitForExistence(timeout: 5))
        snap(app, "xl-add")
    }

    @MainActor
    func testHomeScreenIcon() {
        let app = launch()
        XCTAssertTrue(app.buttons["library.add"].firstMatch.waitForExistence(timeout: 10))
        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        let directory = URL(fileURLWithPath: "/tmp/gp-shots")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: directory.appendingPathComponent("home-icon.png"))
    }
}

enum Screenshots {
    /// 等動畫和圖片載入後截圖，存到 /tmp/gp-shots
    @MainActor
    static func save(_ app: XCUIApplication, _ name: String) {
        Thread.sleep(forTimeInterval: 1.5)
        let directory = URL(fileURLWithPath: "/tmp/gp-shots")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? app.screenshot().pngRepresentation.write(to: directory.appendingPathComponent("\(name).png"))
    }
}

extension XCUIApplication {
    enum Tab: Int {
        case library, stats, leaderboard, settings
    }

    /// 點分頁並確認真的切換過去。畫面剛切換完時按鈕可能還不能點，慢的機器上直接點會沒有反應。
    @MainActor
    func openTab(_ tab: Tab, file: StaticString = #filePath, line: UInt = #line) {
        let button = tabBars.buttons.element(boundBy: tab.rawValue)
        XCTAssertTrue(button.waitForExistence(timeout: 10), file: file, line: line)
        for _ in 0..<10 {
            if button.isSelected { return }
            if button.isHittable { button.tap() }
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertTrue(button.isSelected, "無法切換到 \(tab) 分頁", file: file, line: line)
    }

    /// 用 Email 登入後，iOS 會詢問要不要儲存密碼。按「稍後再說」之前，App 的按鈕都不能點
    @MainActor
    func dismissSavePasswordPrompt() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let predicate = NSPredicate(format: "label IN {'Not Now', '稍後再說', '以後再說'}")
        // 提示會晚幾秒才出現，也可能不出現
        for _ in 0..<10 {
            for host in [self, springboard] {
                let notNow = host.buttons.matching(predicate).firstMatch
                if notNow.exists {
                    notNow.tap()
                    return
                }
            }
            Thread.sleep(forTimeInterval: 1)
        }
    }
}
