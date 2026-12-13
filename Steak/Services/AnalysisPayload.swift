import Foundation

enum AnalysisValidationError: Error, Equatable {
    case malformed
    case notFood(String)
    case emptyDishName
    case noIngredients
    case invalidIngredient(id: String)
    case duplicateID(String)
    case tooManyQuestions
}

/// The JSON the model returns. An invalid response is an error, never data:
/// the app owns every bound, the schema sent to the provider carries none.
struct AnalysisPayload: Codable, Equatable {
    struct Ingredient: Codable, Equatable {
        var id: String
        var name: String
        var state: String
        var grams: Double
        var kcalPer100g: Double
        var proteinPer100g: Double
        var carbsPer100g: Double
        var fatPer100g: Double

        enum CodingKeys: String, CodingKey {
            case id, name, state, grams
            case kcalPer100g = "kcal_per_100g"
            case proteinPer100g = "protein_per_100g"
            case carbsPer100g = "carbs_per_100g"
            case fatPer100g = "fat_per_100g"
        }

        var isValid: Bool {
            let bounded: [(Double, Double)] = [(grams, 3000), (kcalPer100g, 900), (proteinPer100g, 100), (carbsPer100g, 100), (fatPer100g, 100)]
            return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && bounded.allSatisfy { $0.0.isFinite && $0.0 >= 0 && $0.0 <= $0.1 }
        }
    }

    var isFood: Bool
    var notFoodReason: String
    var dishName: String
    var confidence: AnalysisConfidence
    var confidenceReason: String
    var ingredients: [Ingredient]
    var questions: [AnalysisQuestion]

    enum CodingKeys: String, CodingKey {
        case isFood = "is_food"
        case notFoodReason = "not_food_reason"
        case dishName = "dish_name"
        case confidence
        case confidenceReason = "confidence_reason"
        case ingredients, questions
    }

    static let maxQuestions = 3
    static let maxSuggestions = 4

    var storedIngredients: [AnalysisIngredient] {
        ingredients.map {
            AnalysisIngredient(id: $0.id, name: $0.name, state: $0.state, grams: $0.grams, kcalPer100g: $0.kcalPer100g, proteinPer100g: $0.proteinPer100g, carbsPer100g: $0.carbsPer100g, fatPer100g: $0.fatPer100g, isManual: false)
        }
    }

    static func decodeValidated(_ data: Data) throws(AnalysisValidationError) -> AnalysisPayload {
        var payload: AnalysisPayload
        do { payload = try JSONDecoder().decode(AnalysisPayload.self, from: data) } catch { throw .malformed }

        guard payload.isFood else { throw .notFood(payload.notFoodReason) }
        guard !payload.dishName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw .emptyDishName }
        guard !payload.ingredients.isEmpty else { throw .noIngredients }

        var seen = Set<String>()
        for ingredient in payload.ingredients {
            guard !ingredient.id.isEmpty, ingredient.isValid else { throw .invalidIngredient(id: ingredient.id) }
            guard seen.insert(ingredient.id).inserted else { throw .duplicateID(ingredient.id) }
        }
        guard payload.questions.count <= maxQuestions else { throw .tooManyQuestions }
        // Cosmetic: extra suggestions are cut, not an error.
        payload.questions = payload.questions.map {
            AnalysisQuestion(id: $0.id, text: $0.text, suggestions: Array($0.suggestions.prefix(maxSuggestions)))
        }
        return payload
    }

    /// Strips Markdown fences and prose: first `{` to last `}`.
    static func extractJSONObject(from text: String) -> Data? {
        guard let open = text.firstIndex(of: "{"), let close = text.lastIndex(of: "}"), open < close else { return nil }
        return Data(text[open...close].utf8)
    }

    static var jsonSchema: [String: Any] {
        func object(_ properties: [String: Any]) -> [String: Any] {
            ["type": "object", "properties": properties, "required": properties.keys.sorted(), "additionalProperties": false]
        }
        let string: [String: Any] = ["type": "string"]
        let number: [String: Any] = ["type": "number"]
        return object([
            "is_food": ["type": "boolean"],
            "not_food_reason": string,
            "dish_name": string,
            "confidence": ["type": "string", "enum": ["high", "medium", "low"]],
            "confidence_reason": string,
            "ingredients": ["type": "array", "items": object([
                "id": string, "name": string, "state": string, "grams": number,
                "kcal_per_100g": number, "protein_per_100g": number, "carbs_per_100g": number, "fat_per_100g": number,
            ])],
            "questions": ["type": "array", "items": object([
                "id": string, "text": string, "suggestions": ["type": "array", "items": string],
            ])],
        ])
    }
}
