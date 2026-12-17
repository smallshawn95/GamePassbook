import Foundation
import Testing
@testable import GamePassbook

struct AppConfigurationTests {
    @Test(arguments: [nil, "", "   ", "$(WORKER_BASE_URL)"])
    func emptyWorkerURLMeansMock(raw: String?) {
        #expect(AppConfiguration.parseWorkerURL(raw) == nil)
    }

    @Test func fullWorkerURLIsKept() {
        let url = AppConfiguration.parseWorkerURL("https://gp.example.workers.dev")
        #expect(url?.absoluteString == "https://gp.example.workers.dev")
    }

    @Test func missingSchemeGetsHTTPS() {
        let url = AppConfiguration.parseWorkerURL("gp.example.workers.dev")
        #expect(url?.absoluteString == "https://gp.example.workers.dev")
    }

    @Test func nonHTTPSchemeIsRejected() {
        #expect(AppConfiguration.parseWorkerURL("ftp://gp.example.workers.dev") == nil)
    }

    @Test func testBundleHasNoFirebaseConfig() {
        let configuration = AppConfiguration(bundle: Bundle(for: BundleToken.self))
        #expect(configuration.hasFirebaseConfig == false)
    }
}

private final class BundleToken {}
