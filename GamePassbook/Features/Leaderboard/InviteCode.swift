import Foundation

/// 群組邀請碼和群組名稱的格式檢查（純函式，方便測試）
enum InviteCode {
    static let length = 6

    /// 把使用者輸入的邀請碼整理成標準格式：去掉空白和連字號、轉大寫。格式不對時回傳 nil。
    static func normalize(_ input: String) -> String? {
        let code = input
            .uppercased()
            .filter { !$0.isWhitespace && $0 != "-" }
        // 只檢查是英文字母或數字。新產生的邀請碼雖然不用 0、O、1、I，
        // 但不能因此拒絕含有這些字元的舊邀請碼
        guard code.count == length, code.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return nil }
        return code
    }

    static let groupNameRange = 1...30

    /// 群組名稱去掉前後空白後 1 到 30 個字，不符合時回傳 nil
    static func normalizeGroupName(_ input: String) -> String? {
        let name = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard groupNameRange.contains(name.count), !name.contains(where: \.isNewline) else { return nil }
        return name
    }
}
