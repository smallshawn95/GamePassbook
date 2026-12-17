import SwiftUI

/// 表單裡的金額欄位：標題在左、數字鍵盤輸入在右
struct PriceField: View {
    let title: LocalizedStringKey
    @Binding var value: Int?

    var body: some View {
        LabeledContent(title) {
            TextField("form.price.placeholder", value: $value, format: .number)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
        }
    }
}

/// 表單裡的遊玩時數欄位（選填）
struct PlaytimeField: View {
    @Binding var value: Double?

    var body: some View {
        LabeledContent("form.playtime") {
            TextField("form.playtime.placeholder", value: $value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
        }
    }
}

/// 原價和購買金額都填了才顯示「這次省下 …」
struct SavedAmountFooter: View {
    let originalPrice: Int?
    let purchasePrice: Int?

    var body: some View {
        if let originalPrice, let purchasePrice, originalPrice > purchasePrice {
            Text("form.saved \((originalPrice - purchasePrice).twd)")
        }
    }
}
