import Foundation

/// App 支援的語言。
/// 切換時寫入 iOS 自己使用的 `AppleLanguages`，和系統設定裡「這個 App 的語言」是同一個值，所以兩邊會一致。
/// 系統只在啟動時讀取，要重新打開 App 才會生效；文字、日期、金額格式和 AI 回覆會一起改變。
enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case traditionalChinese = "zh-Hant"
    case english = "en"

    private static let defaultsKey = "AppleLanguages"

    var id: String { rawValue }

    /// 用該語言自己的寫法顯示，看不懂目前語言的人也找得到
    var name: String {
        switch self {
        case .traditionalChinese: "繁體中文"
        case .english: "English"
        }
    }

    /// 這次啟動使用的語言
    static var current: AppLanguage {
        Bundle.main.preferredLocalizations.first.flatMap(AppLanguage.init) ?? .traditionalChinese
    }

    /// 下次啟動會使用的語言
    static func selected(in defaults: UserDefaults = .standard) -> AppLanguage {
        guard let preferences = defaults.stringArray(forKey: defaultsKey) else { return current }
        // 用系統的規則挑選，結果才會和實際啟動時相同
        let match = Bundle.preferredLocalizations(from: allCases.map(\.rawValue), forPreferences: preferences).first
        return match.flatMap(AppLanguage.init) ?? current
    }

    func select(in defaults: UserDefaults = .standard) {
        defaults.set([rawValue], forKey: Self.defaultsKey)
    }
}
