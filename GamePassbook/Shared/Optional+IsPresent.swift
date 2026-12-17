import Foundation

extension Optional {
    /// 讓 Optional 可以直接綁定到 alert、sheet、confirmationDialog 的 isPresented：
    /// `$errorMessage.isPresent`。關閉時把值設回 nil。
    var isPresent: Bool {
        get { self != nil }
        set { if !newValue { self = nil } }
    }
}
