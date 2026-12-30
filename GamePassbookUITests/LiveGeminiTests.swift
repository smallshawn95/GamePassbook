import XCTest

/// 用正式的 Gemini 實測兩個 AI 功能：一句話新增、消費分析。
///
/// Gemini 只接受通過 App Check 的 App，所以要有一組已登記的 debug token，由環境變數提供，沒有設定時略過：
/// TEST_RUNNER_GP_APP_CHECK_TOKEN（xcodebuild 會去掉 TEST_RUNNER_ 前綴再傳給測試）。
/// 使用訪客身分和範例資料，不會讀寫任何帳號。
final class LiveGeminiTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testGeminiAnswers() throws {
        let token = ProcessInfo.processInfo.environment["GP_APP_CHECK_TOKEN"] ?? ""
        try XCTSkipIf(token.isEmpty, "沒有設定 App Check debug token")

        let app = XCUIApplication()
        app.launchArguments = ["-uiTestTips", "hide", "-seedSampleData", "YES", "-AppleLanguages", "(zh-Hant)", "-AppleLocale", "zh_TW"]
        app.launchEnvironment["AppCheckDebugToken"] = token
        app.launch()
        let guest = app.buttons["login.guest"].firstMatch
        XCTAssertTrue(guest.waitForExistence(timeout: 20))
        guest.tap()

        // 1. 一句話新增：「上週六用 NT$120 買了死亡細胞和蔚藍 67 元」
        let add = app.buttons["library.add"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        let aiEntry = app.buttons["add.ai"].firstMatch
        XCTAssertTrue(aiEntry.waitForExistence(timeout: 10))
        aiEntry.tap()
        let example = app.buttons.matching(NSPredicate(format: "label CONTAINS '$120'")).firstMatch
        XCTAssertTrue(example.waitForExistence(timeout: 10))
        example.tap()
        app.buttons["aiAdd.parse"].firstMatch.tap()
        let save = app.buttons["aiAdd.save"].firstMatch
        for _ in 0..<60 where !(save.exists && save.isEnabled) { Thread.sleep(forTimeInterval: 1) }
        Screenshots.save(app, "gemini-1-quick-add")
        XCTAssertTrue(save.exists && save.isEnabled, "一句話新增沒有得到可以加入的結果")

        save.tap()
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        assertUsesGemini(app, "一句話新增")

        // 2. 消費分析
        app.openTab(.stats)
        let card = app.buttons["stats.aiInsight"].firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        card.tap()
        // 完成後才會出現分享按鈕
        let share = app.buttons.matching(NSPredicate(format: "label CONTAINS '分享'")).firstMatch
        let finished = share.waitForExistence(timeout: 60)
        Screenshots.save(app, "gemini-2-insight")
        XCTAssertTrue(finished, "消費分析沒有完成")
        // 改用內建規則時，下方的說明會變成「示範模式」
        let footer = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '由 Gemini 產生'")).firstMatch
        for _ in 0..<4 where !footer.exists { app.swipeUp() }
        XCTAssertTrue(footer.exists, "消費分析不是由 Gemini 產生")
        app.buttons["aiInsight.done"].firstMatch.tap()

        assertUsesGemini(app, "消費分析")
        Screenshots.save(app, "gemini-3-settings")
    }

    /// Gemini 失敗時 App 會改用內建規則，設定頁最下方的「AI 功能」也會跟著改變
    @MainActor
    private func assertUsesGemini(_ app: XCUIApplication, _ feature: String, line: UInt = #line) {
        app.openTab(.settings)
        let source = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Gemini'")).firstMatch
        for _ in 0..<4 where !source.exists { app.swipeUp() }
        XCTAssertTrue(source.waitForExistence(timeout: 3), "\(feature)改用了備援，不是 Gemini", line: line)
    }
}
