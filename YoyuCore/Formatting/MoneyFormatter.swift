import Foundation

public enum MoneyFormatter {
    public static func currency(cents: Int, decimals: Int = 2) -> String {
        currency(cents: Decimal(cents), decimals: decimals)
    }

    public static func currency(cents: Decimal, decimals: Int = 2) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.numberStyle = .currency
        formatter.currencyCode = "CNY"
        formatter.currencySymbol = "¥"
        formatter.minimumFractionDigits = decimals
        formatter.maximumFractionDigits = decimals
        formatter.roundingMode = .halfUp
        formatter.usesGroupingSeparator = true
        let yuan = cents / Decimal(100)
        return formatter.string(from: NSDecimalNumber(decimal: yuan)) ?? (decimals == 0 ? "¥0" : "¥0.00")
    }

    public static func wholeOrCurrency(cents: Int) -> String {
        currency(cents: cents, decimals: cents % 100 == 0 ? 0 : 2)
    }

    public static func yuan(cents: Int, decimals: Int = 2) -> String {
        yuan(cents: Decimal(cents), decimals: decimals)
    }

    public static func yuan(cents: Decimal, decimals: Int = 2) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = decimals
        formatter.maximumFractionDigits = decimals
        formatter.roundingMode = .halfUp
        formatter.usesGroupingSeparator = true
        let yuan = cents / Decimal(100)
        return formatter.string(from: NSDecimalNumber(decimal: yuan)) ?? (decimals == 0 ? "0" : "0.00")
    }
}

public enum MoneyParser {
    public static func cents(from text: String, allowNegative: Bool = false) -> Int? {
        let cleaned = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "，", with: "")
            .replacingOccurrences(of: "¥", with: "")
        guard !cleaned.isEmpty else { return nil }

        let pattern = allowNegative ? #"^-?\d{1,9}(\.\d{1,2})?$"# : #"^\d{1,9}(\.\d{1,2})?$"#
        guard cleaned.range(of: pattern, options: .regularExpression) != nil else {
            return nil
        }
        guard let decimal = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")) else {
            return nil
        }

        let centsValue = decimal * Decimal(100)
        var rounded = Decimal()
        var raw = centsValue
        NSDecimalRound(&rounded, &raw, 0, .plain)
        guard rounded <= Decimal(Int.max), rounded >= Decimal(Int.min) else { return nil }
        return NSDecimalNumber(decimal: rounded).intValue
    }
}

/// Shared decimal keypad reducer used identically by QuickEntrySheetView and the 4x2 interactive Widget.
public enum NumericAmountInput {
    public static func apply(key: String, to current: String) -> String {
        if key == "⌫" || key == "backspace" {
            return current.isEmpty ? "" : String(current.dropLast())
        }
        if key == "." {
            if current.contains(".") { return current }
            return current.isEmpty ? "0." : current + "."
        }
        guard key.count == 1, let ch = key.first, ch.isASCII && ch.isNumber else {
            return current
        }
        if current.contains(".") {
            let parts = current.split(separator: ".", omittingEmptySubsequences: false)
            if parts.count > 1 && parts[1].count >= 2 { return current }
        }
        if current == "0" {
            return key
        }
        guard current.count < 9 else { return current }
        return current + key
    }

    public static func cents(from text: String) -> Int {
        guard !text.isEmpty else { return 0 }
        let normalized = text.hasPrefix(".") ? "0" + text : text
        return MoneyParser.cents(from: normalized) ?? 0
    }
}

/// Expression-capable keypad reducer (`+` / `-`, `00`, `=`) used by QuickEntrySheetView.
public enum NumericExpressionInput {
    public static func hasOperator(_ text: String) -> Bool {
        text.contains("+") || text.contains("-")
    }

    public static func apply(key: String, to current: String) -> String {
        if key == "⌫" || key == "backspace" {
            return current.isEmpty ? "" : String(current.dropLast())
        }

        if key == "=" {
            guard hasOperator(current) else { return current }
            let total = evaluateCents(from: current)
            guard total > 0 else { return "" }
            return formattedInput(fromCents: total)
        }

        if key == "+" || key == "-" {
            guard !current.isEmpty else { return "" }
            var trimmed = current
            if let last = trimmed.last, last == "+" || last == "-" || last == "." {
                trimmed.removeLast()
            }
            guard !trimmed.isEmpty, trimmed.count < 23 else { return trimmed }
            return trimmed + key
        }

        if key == "00" {
            var next = apply(key: "0", to: current)
            next = apply(key: "0", to: next)
            return next
        }

        guard current.count < 24 else { return current }
        let (prefix, operand) = splitLastOperand(current)
        let updatedOperand = NumericAmountInput.apply(key: key, to: operand)
        return prefix + updatedOperand
    }

    public static func evaluateCents(from text: String) -> Int {
        guard !text.isEmpty else { return 0 }
        var total = 0
        var sign = 1
        var buffer = ""

        func flush() {
            guard !buffer.isEmpty else { return }
            total += sign * NumericAmountInput.cents(from: buffer)
            buffer.removeAll(keepingCapacity: true)
        }

        for ch in text {
            if ch == "+" {
                flush()
                sign = 1
            } else if ch == "-" {
                flush()
                sign = -1
            } else {
                buffer.append(ch)
            }
        }
        flush()
        return max(0, total)
    }

    private static func splitLastOperand(_ text: String) -> (prefix: String, operand: String) {
        if let idx = text.lastIndex(where: { $0 == "+" || $0 == "-" }) {
            let nextIdx = text.index(after: idx)
            return (String(text[..<nextIdx]), String(text[nextIdx...]))
        }
        return ("", text)
    }

    private static func formattedInput(fromCents cents: Int) -> String {
        if cents % 100 == 0 {
            return String(cents / 100)
        }
        let whole = cents / 100
        let frac = cents % 100
        let fracString = String(format: "%02d", frac)
        if fracString.hasSuffix("0") {
            return "\(whole).\(fracString.dropLast())"
        }
        return "\(whole).\(fracString)"
    }
}
