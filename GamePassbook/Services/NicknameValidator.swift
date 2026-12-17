import Foundation

/// 排行榜暱稱的規則：去掉前後空白後 2 到 20 個字，不能換行或含控制字元。
enum NicknameValidator {
    static let lengthRange = 2...20

    enum Problem: LocalizedError, Equatable {
        case tooShort
        case tooLong
        case invalidCharacters

        var errorDescription: String? {
            switch self {
            case .tooShort: String(localized: "nickname.error.tooShort")
            case .tooLong: String(localized: "nickname.error.tooLong")
            case .invalidCharacters: String(localized: "nickname.error.invalidCharacters")
            }
        }
    }

    /// 新帳號的預設暱稱，例如「玩家 4821」。不用登入帳號上的姓名，因為排行榜是公開的。
    static func defaultNickname(number: Int = Int.random(in: 1000...9999)) -> String {
        String(localized: "auth.defaultDisplayName") + " " + String(number)
    }

    /// 通過時回傳整理過（去掉前後空白）的暱稱
    static func validate(_ raw: String) -> Result<String, Problem> {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.unicodeScalars.contains(where: { CharacterSet.newlines.contains($0) || CharacterSet.controlCharacters.contains($0) }) {
            return .failure(.invalidCharacters)
        }
        if name.count < lengthRange.lowerBound { return .failure(.tooShort) }
        if name.count > lengthRange.upperBound { return .failure(.tooLong) }
        return .success(name)
    }
}
