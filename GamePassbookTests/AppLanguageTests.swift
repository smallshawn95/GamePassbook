import Foundation
import Testing
@testable import GamePassbook

struct AppLanguageTests {
    private func makeDefaults() throws -> UserDefaults {
        try #require(UserDefaults(suiteName: "AppLanguageTests.\(UUID().uuidString)"))
    }

    @Test("選好的語言會存下來", arguments: AppLanguage.allCases)
    func selectionIsSaved(language: AppLanguage) throws {
        let defaults = try makeDefaults()
        language.select(in: defaults)
        #expect(AppLanguage.selected(in: defaults) == language)
        #expect(defaults.stringArray(forKey: "AppleLanguages") == [language.rawValue])
    }

    @Test("看得懂系統設定寫入的語言代碼", arguments: [
        (["zh-Hant-TW", "en-TW"], AppLanguage.traditionalChinese),
        (["en-TW", "zh-Hant-TW"], .english),
        (["ja-JP", "en-US"], .english),
    ])
    func readsSystemPreferences(preferences: [String], expected: AppLanguage) throws {
        let defaults = try makeDefaults()
        defaults.set(preferences, forKey: "AppleLanguages")
        #expect(AppLanguage.selected(in: defaults) == expected)
    }

    @Test("App 真的有每個語言的翻譯")
    func everyLanguageIsBundled() {
        for language in AppLanguage.allCases {
            #expect(Bundle.main.localizations.contains(language.rawValue))
        }
    }
}
