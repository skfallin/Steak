import Foundation

/// Text the engine sends with the photo, built from what the user entered.
enum AnalysisContext {
    /// `chip.*.prompt` phrases of the copy deck, keyed by chip.
    private static let chipPhrases = [
        "chip.fried": "Il piatto era fritto.",
        "chip.oilButter": "Il piatto è cucinato o condito con olio o burro.",
        "chip.sauce": "Il piatto contiene salsa o condimento.",
        "chip.half": "Ho mangiato solo metà della porzione nella foto.",
        "chip.large": "La porzione è abbondante rispetto a una porzione normale.",
    ]

    static func text(chipKeys: [String], userDetail: String) -> String {
        let detail = userDetail.trimmingCharacters(in: .whitespacesAndNewlines)
        return (chipKeys.compactMap { chipPhrases[$0] } + [detail]).filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// The current analysis in the response schema, so the revised reply comes back in the same shape.
    /// `isManual` stays out: the model learns about manual grams from the revision rules.
    static func currentJSON(dishName: String, confidence: AnalysisConfidence, confidenceReason: String, ingredients: [AnalysisIngredient]) -> String {
        let payload = AnalysisPayload(
            isFood: true, notFoodReason: "", dishName: dishName, confidence: confidence, confidenceReason: confidenceReason,
            ingredients: ingredients.map {
                .init(id: $0.id, name: $0.name, state: $0.state, grams: $0.grams, kcalPer100g: $0.kcalPer100g, proteinPer100g: $0.proteinPer100g, carbsPer100g: $0.carbsPer100g, fatPer100g: $0.fatPer100g)
            },
            questions: []
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(payload)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
    }
}
