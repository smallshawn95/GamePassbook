import XCTest

/// 用正式的 Firebase 實測：登入 → 新增遊戲 → 直接向 Firebase 確認資料存在 → 清除手機資料後從雲端還原。
///
/// 需要一個測試專用帳號，由環境變數提供，沒有設定時略過：
/// TEST_RUNNER_GP_EMAIL、TEST_RUNNER_GP_PASSWORD、TEST_RUNNER_GP_API_KEY、TEST_RUNNER_GP_PROJECT_ID
/// （xcodebuild 會去掉 TEST_RUNNER_ 前綴再傳給測試）。密碼不會寫進截圖或錯誤訊息。
final class LiveFirebaseTests: XCTestCase {
    private struct Account {
        let email: String
        let password: String
        let backend: FirebaseREST
    }

    override func setUp() {
        continueAfterFailure = false
    }

    private func account() throws -> Account {
        let values = ProcessInfo.processInfo.environment
        guard
            let email = values["GP_EMAIL"], !email.isEmpty,
            let password = values["GP_PASSWORD"], !password.isEmpty,
            let apiKey = values["GP_API_KEY"], !apiKey.isEmpty,
            let projectID = values["GP_PROJECT_ID"], !projectID.isEmpty
        else { throw XCTSkip("沒有設定 Firebase 測試帳號") }
        return Account(email: email, password: password, backend: FirebaseREST(apiKey: apiKey, projectID: projectID))
    }

    @MainActor
    func testSignInAndCloudSync() async throws {
        let account = try account()
        let login = try await account.backend.signIn(email: account.email, password: account.password)
        let existing = Set(try await account.backend.library(login).keys)

        let app = XCUIApplication()
        app.launchArguments = ["-uiTestTips", "hide", "-AppleLanguages", "(zh-Hant)", "-AppleLocale", "zh_TW"]
        app.launch()

        // 1. 用 Email 登入正式的 Firebase
        signIn(app, account)
        app.openTab(.settings)
        XCTAssertTrue(app.staticTexts["收藏庫已備份到雲端"].waitForExistence(timeout: 20), "設定頁應該顯示已連上 Firebase")
        // 設定頁會顯示信箱，而公開專案的截圖任何人都能下載，所以這裡不截圖

        // 2. 新增一款遊戲
        app.openTab(.library)
        app.buttons["library.add"].firstMatch.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("cuphead")
        // 共用資料裡已經有這款遊戲時會直接出現，否則到 Steam 搜尋
        let result = app.buttons["result.268910"].firstMatch
        if !result.waitForExistence(timeout: 5) {
            app.buttons["add.searchSteam"].firstMatch.tap()
        }
        XCTAssertTrue(result.waitForExistence(timeout: 20))
        result.tap()
        let save = app.buttons["儲存"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: 20))
        save.tap()
        XCTAssertTrue(app.staticTexts["Cuphead"].firstMatch.waitForExistence(timeout: 10))
        Screenshots.save(app, "live-1-added")

        // 3. 不透過 App，直接向 Firestore 查詢，確認資料真的在雲端
        var created: String?
        for _ in 0..<15 where created == nil {
            try await Task.sleep(for: .seconds(2))
            created = try await account.backend.library(login).first { !existing.contains($0.key) && $0.value == "Cuphead" }?.key
        }
        let documentID = try XCTUnwrap(created, "Firestore 裡找不到剛新增的遊戲")

        // 4. 排行榜的公開資料也要更新
        var gameCount = 0
        for _ in 0..<10 where gameCount != existing.count + 1 {
            try await Task.sleep(for: .seconds(2))
            gameCount = try await account.backend.leaderboardGameCount(login)
        }
        XCTAssertEqual(gameCount, existing.count + 1)
        app.openTab(.leaderboard)
        XCTAssertTrue(app.buttons["leaderboard.groups"].firstMatch.waitForExistence(timeout: 10))
        Screenshots.save(app, "live-2-leaderboard")

        // 5. 清除手機上的資料再登入，遊戲應該從雲端還原
        app.openTab(.settings)
        app.buttons["settings.signOut"].firstMatch.tap()
        let clear = app.buttons["清除本機資料並登出"].firstMatch
        XCTAssertTrue(clear.waitForExistence(timeout: 5))
        clear.tap()
        signIn(app, account)
        XCTAssertTrue(app.staticTexts["Cuphead"].firstMatch.waitForExistence(timeout: 20), "重新登入後應該從雲端還原")
        Screenshots.save(app, "live-3-restored")

        // 只刪除這次測試新增的那一筆
        try await account.backend.deleteGame(documentID, login)
    }

    @MainActor
    private func signIn(_ app: XCUIApplication, _ account: Account) {
        let button = app.buttons["login.email"].firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 20))
        // 正式模式沒有設定 Apple 登入，不能出現按了沒用的按鈕
        XCTAssertFalse(app.buttons["login.apple"].exists)
        Screenshots.save(app, "live-0-login")
        button.tap()

        let email = app.textFields["email.address"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        email.typeText(account.email)
        let password = app.secureTextFields["email.password"]
        password.tap()
        password.typeText(account.password)
        app.buttons["email.submit"].firstMatch.tap()

        XCTAssertTrue(app.buttons["library.add"].firstMatch.waitForExistence(timeout: 30), "登入失敗")
        dismissSavePasswordPrompt(app, account)
    }

    /// iOS 可能詢問要不要儲存密碼，這時 App 的按鈕都不能點
    @MainActor
    private func dismissSavePasswordPrompt(_ app: XCUIApplication, _ account: Account) {
        let tab = app.tabBars.buttons.element(boundBy: 0)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let labels = ["Not Now", "以後再說", "稍後再說", "現在不要", "稍後", "暫時不要", "不要儲存"]
        let predicate = NSPredicate(format: "label IN %@", labels)
        for _ in 0..<8 {
            for host in [app, springboard] {
                let notNow = host.buttons.matching(predicate).firstMatch
                if notNow.exists { notNow.tap() }
            }
            Thread.sleep(forTimeInterval: 1)
        }
        guard !tab.isHittable else { return }
        // 只列出按鈕和文字的標籤，用來判斷是什麼擋住畫面。紀錄是公開的，所以先遮掉帳號和密碼
        for (name, host) in [("app", app), ("springboard", springboard)] {
            let description = host.debugDescription
                .replacingOccurrences(of: account.email, with: "***", options: .caseInsensitive)
                .replacingOccurrences(of: account.password, with: "***")
            for line in description.split(separator: "\n") where line.contains("label:") || line.contains("Window") {
                print("DIAG \(name) \(line.trimmingCharacters(in: .whitespaces).prefix(160))")
            }
        }
        XCTFail("登入後畫面被擋住")
    }
}

/// 不使用 App 的程式碼，直接呼叫 Firebase REST API，當作獨立的驗證
private struct FirebaseREST: Sendable {
    struct Login: Sendable {
        let token: String
        let uid: String
    }

    struct Failure: Error {
        let status: Int
    }

    let apiKey: String
    let projectID: String

    func signIn(email: String, password: String) async throws -> Login {
        var request = URLRequest(url: URL(string: "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword")!)
        request.httpMethod = "POST"
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["email": email, "password": password, "returnSecureToken": true])
        let json = try await send(request)
        return Login(token: try XCTUnwrap(json["idToken"] as? String), uid: try XCTUnwrap(json["localId"] as? String))
    }

    /// 文件 ID → 遊戲名稱
    func library(_ login: Login) async throws -> [String: String] {
        let json = try await send(request("users/\(login.uid)/library?pageSize=300", login))
        let documents = json["documents"] as? [[String: Any]] ?? []
        return documents.reduce(into: [:]) { result, document in
            guard let path = document["name"] as? String, let id = path.split(separator: "/").last else { return }
            let fields = document["fields"] as? [String: [String: Any]]
            result[String(id)] = fields?["name"]?["stringValue"] as? String ?? ""
        }
    }

    func leaderboardGameCount(_ login: Login) async throws -> Int {
        let json = try await send(request("users/\(login.uid)", login))
        let fields = json["fields"] as? [String: Any]
        let stats = (fields?["stats"] as? [String: Any])?["mapValue"] as? [String: Any]
        let count = (stats?["fields"] as? [String: Any])?["gameCount"] as? [String: Any]
        return Int(count?["integerValue"] as? String ?? "") ?? -1
    }

    func deleteGame(_ id: String, _ login: Login) async throws {
        var request = request("users/\(login.uid)/library/\(id)", login)
        request.httpMethod = "DELETE"
        _ = try await send(request)
    }

    private func request(_ path: String, _ login: Login) -> URLRequest {
        let base = "https://firestore.googleapis.com/v1/projects/\(projectID)/databases/(default)/documents/"
        var request = URLRequest(url: URL(string: base + path)!)
        request.setValue("Bearer \(login.token)", forHTTPHeaderField: "Authorization")
        return request
    }

    private func send(_ request: URLRequest) async throws -> [String: Any] {
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else { throw Failure(status: status) }
        return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
    }
}
