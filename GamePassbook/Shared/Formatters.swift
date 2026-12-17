import Foundation

extension Int {
    /// 台幣整數元，不顯示小數
    var twd: String {
        formatted(.currency(code: "TWD").precision(.fractionLength(0)))
    }
}

extension Double {
    /// 金額型的 Double（例如每小時成本）四捨五入成整數元顯示
    var twd: String {
        Int(rounded()).twd
    }

    /// 遊玩時數，最多一位小數
    var hoursText: String {
        formatted(.number.precision(.fractionLength(0...1)))
    }

    /// 0.35 → 35%
    var percentText: String {
        formatted(.percent.precision(.fractionLength(0)))
    }
}

extension Date {
    var shortDate: String {
        formatted(date: .abbreviated, time: .omitted)
    }
}
