import Foundation

/// 解析使用者輸入的 Steam 帳號（純函式，方便測試）。接受三種格式：
/// 1. 17 碼 SteamID64：`76561198000000000`
/// 2. 個人檔案網址：`https://steamcommunity.com/profiles/76561198000000000`
/// 3. 自訂網址：`https://steamcommunity.com/id/自訂名稱`（之後由 Worker 轉成 SteamID64）
/// 網址可以省略 https://、www.，結尾的斜線和 ? 後面的參數都會忽略。
/// 另外為了方便，只輸入自訂名稱本身也接受。
enum SteamIDInput: Equatable {
    case steamID64(String)
    case vanity(String)

    enum Problem: LocalizedError, Equatable {
        case empty
        case invalid
        case notSteamCommunity

        var errorDescription: String? {
            switch self {
            case .empty: String(localized: "steamID.error.empty")
            case .invalid: String(localized: "steamID.error.invalid")
            case .notSteamCommunity: String(localized: "steamID.error.notSteamCommunity")
            }
        }
    }

    /// 個人帳號的 SteamID64 都是 7656119 開頭的 17 位數字
    static func isSteamID64(_ text: String) -> Bool {
        text.count == 17 && text.hasPrefix("7656119") && text.allSatisfy(\.isASCIIDigit)
    }

    /// Steam 自訂網址只能用英文字母、數字、底線和連字號，長度 2 到 32
    static func isVanityName(_ text: String) -> Bool {
        (2...32).contains(text.count)
            && text.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }

    static func parse(_ raw: String) -> Result<SteamIDInput, Problem> {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return .failure(.empty) }

        if isSteamID64(text) {
            return .success(.steamID64(text))
        }

        // 看起來像網址：有 / 或 . 就當網址解析
        if text.contains("/") || text.contains(".") {
            return parseURL(text)
        }

        // 只有數字但不是 17 碼：多半是打錯的 SteamID64，不當成自訂名稱
        if text.allSatisfy(\.isASCIIDigit) {
            return .failure(.invalid)
        }
        return isVanityName(text) ? .success(.vanity(text)) : .failure(.invalid)
    }

    private static func parseURL(_ text: String) -> Result<SteamIDInput, Problem> {
        let withScheme = text.contains("://") ? text : "https://" + text
        guard let components = URLComponents(string: withScheme), let host = components.host?.lowercased() else {
            return .failure(.invalid)
        }
        guard host == "steamcommunity.com" || host == "www.steamcommunity.com" else {
            return .failure(.notSteamCommunity)
        }

        let parts = components.path.split(separator: "/").map(String.init)
        guard parts.count >= 2 else { return .failure(.invalid) }

        switch parts[0].lowercased() {
        case "profiles" where isSteamID64(parts[1]):
            return .success(.steamID64(parts[1]))
        case "id" where isVanityName(parts[1]):
            return .success(.vanity(parts[1]))
        default:
            return .failure(.invalid)
        }
    }
}

private extension Character {
    var isASCIIDigit: Bool { isASCII && isNumber }
}
