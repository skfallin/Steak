import Foundation

struct FoodPortion {
    enum Unit: Hashable {
        case grams, servings
    }

    let servingGrams: Double?
    private(set) var unit: Unit
    var amountText: String

    init(servingGrams: Double?) {
        self.servingGrams = servingGrams.flatMap {
            NutritionSafety.isValidServingGrams($0) ? $0 : nil
        }
        unit = self.servingGrams == nil ? .grams : .servings
        amountText = self.servingGrams == nil ? "100" : "1"
    }

    var amount: Double? {
        let text = amountText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Double(text.replacingOccurrences(of: ",", with: ".")),
              value.isFinite, value > 0 else { return nil }
        return value
    }

    var grams: Double? {
        guard let amount else { return nil }
        let grams: Double
        switch unit {
        case .grams:
            grams = amount
        case .servings:
            guard let servingGrams else { return nil }
            grams = amount * servingGrams
        }
        return NutritionSafety.isValidServingGrams(grams) ? grams : nil
    }

    mutating func selectUnit(_ newUnit: Unit) {
        guard newUnit != unit, newUnit != .servings || servingGrams != nil else { return }
        let currentGrams = grams
        unit = newUnit
        guard let currentGrams else {
            amountText = ""
            return
        }
        let newAmount: Double
        if newUnit == .servings, let servingGrams {
            newAmount = currentGrams / servingGrams
        } else {
            newAmount = currentGrams
        }
        // Keep full precision; display formatting can round or add grouping separators.
        amountText = newAmount.inputText
    }
}

extension Double {
    /// Editable text with full precision and no trailing ".0".
    var inputText: String {
        let text = String(self)
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }
}
