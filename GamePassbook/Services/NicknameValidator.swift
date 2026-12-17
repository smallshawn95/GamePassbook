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
