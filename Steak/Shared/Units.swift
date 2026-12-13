import SwiftUI

enum Units {
    /// Weight value in kg from a user-entered display string.
    static func parseWeightToKg(_ text: String, system: UnitsSystem) -> Double? {
        guard let value = parseDecimal(text), value > 0 else { return nil }
        switch system {
        case .metric: return value
        case .imperial: return value / 2.20462
        }
    }

    /// Height value in cm from a user-entered display string.
    static func parseHeightToCm(_ text: String, system: UnitsSystem) -> Double? {
        guard let value = parseDecimal(text), value > 0 else { return nil }
        switch system {
        case .metric: return value
        case .imperial: return value * 2.54
        }
    }

    /// Editable weight in the user's units (kg or lb), without the unit: what `parseWeightToKg` reads back.
    static func editableWeight(kg: Double, system: UnitsSystem) -> String {
        editable(system == .metric ? kg : kg * 2.20462)
    }

    /// Editable height in the user's units (cm or inches), without the unit: what `parseHeightToCm` reads back.
    static func editableHeight(cm: Double, system: UnitsSystem) -> String {
        editable(system == .metric ? cm : cm / 2.54)
    }

    private static func editable(_ value: Double) -> String {
        guard value.isFinite else { return "" }
        return value.formatted(.number.precision(.fractionLength(0...1)).grouping(.never))
    }

    /// Decimal from user input: trims spaces/newlines, accepts a comma, rejects non-finite values.
    static func parseDecimal(_ text: String) -> Double? {
        guard let value = Double(text.replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespacesAndNewlines)), value.isFinite else {
            return nil
        }
        return value
    }
}

extension Double {
    var kcalText: String {
        guard isFinite else { return "—" }
        return formatted(.number.precision(.fractionLength(0)))
    }

    var gramsText: String {
        guard isFinite else { return "—" }
        let fractionDigits = abs(self) >= 100 || rounded() == self ? 0 : 1
        return formatted(.number.precision(.fractionLength(fractionDigits)))
    }
}
