import SwiftUI
import YoyuCore

/// Renders a monetary amount with visually de-emphasized decimal digits for quick scanning.
struct SplitAmountText: View {
    let cents: Int
    var prefix: String = "¥"
    var integerFont: Font
    var fractionFont: Font
    var integerColor: Color
    var fractionColor: Color
    var prefixFont: Font?
    var prefixColor: Color?

    var body: some View {
        Text(attributedAmount)
            .monospacedDigit()
    }

    private var attributedAmount: AttributedString {
        let formatted = MoneyFormatter.yuan(cents: abs(cents))
        let parts = formatted.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        let integerPart = parts.first.map(String.init) ?? formatted
        let fractionPart = parts.count > 1 ? ".\(parts[1])" : ""

        var result = AttributedString(prefix)
        result.font = prefixFont ?? integerFont
        result.foregroundColor = prefixColor ?? integerColor

        var intAttr = AttributedString(integerPart)
        intAttr.font = integerFont
        intAttr.foregroundColor = integerColor
        result.append(intAttr)

        if !fractionPart.isEmpty {
            var fracAttr = AttributedString(fractionPart)
            fracAttr.font = fractionFont
            fracAttr.foregroundColor = fractionColor
            result.append(fracAttr)
        }

        return result
    }
}
