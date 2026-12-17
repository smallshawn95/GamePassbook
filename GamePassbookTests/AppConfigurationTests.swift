import Foundation
import Testing
@testable import GamePassbook

struct AppConfigurationTests {
    @Test(arguments: [nil, "", "   ", "$(WORKER_BASE_URL)"])
    func emptyWorkerURLMeansMock(raw: String?) {
        #expect(AppConfiguration.parseURL(raw) == nil)
    }

    @Test func fullWorkerURLIsKept() {
        let url = AppConfiguration.parseURL("https://gp.example.workers.dev")
        #expect(url?.absoluteString == "https://gp.example.workers.dev")
    }

    @Test func missingSchemeGetsHTTPS() {
        let url = AppConfiguration.parseURL("gp.example.workers.dev")
        #expect(url?.absoluteString == "https://gp.example.workers.dev")
    }

    @Test func nonHTTPSchemeIsRejected() {
        #expect(AppConfiguration.parseURL("ftp://gp.example.workers.dev") == nil)
    }

    @Test func privacyPolicyURLIsParsedTheSameWay() {
        let url = AppConfiguration.parseURL("username.github.io/GamePassbook/privacy")
        #expect(url?.absoluteString == "https://username.github.io/GamePassbook/privacy")
        #expect(AppConfiguration.parseURL("$(PRIVACY_POLICY_URL)") == nil)
    }

    @Test func testBundleHasNoFirebaseConfig() {
        let configuration = AppConfiguration(bundle: Bundle(for: BundleToken.self))
        #expect(configuration.hasFirebaseConfig == false)
    }
}

private final class BundleToken {}
