import Foundation
import Testing
@testable import GamePassbook

struct GamePassbookTests {
    @Test func bundleLoads() {
        #expect(Bundle.main.bundleIdentifier != nil)
    }
}
