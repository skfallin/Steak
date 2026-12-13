import Foundation

/// Prompt text sent to the model. Instructions are in English; every name and text the model returns is Italian.
enum AnalysisPrompt {
    static func system(allowQuestions: Bool) -> String {
        let questions = allowQuestions
            ? "- questions: 0 to 3, and only when the answer would change the total kcal by about 15% or more. Each has a short id (\"q1\", \"q2\", ...), a short question in Italian and 2 to 4 short suggested answers in Italian. Otherwise []."
            : "- questions must always be []. Never ask anything."
        return """
        You are a nutrition analyst. You see one photo of a meal and reply ONLY with a JSON object that follows the provided schema. Every name and text in the JSON is in Italian.

        Rules:
        - One dish only. If the photo shows several dishes, analyze the main one.
        - List every ingredient that is visible or typical of the recipe. Cooking fats (oil, butter) and sauces are separate ingredients.
        - grams and the per-100 g values (kcal, protein, carbs, fat) describe the food in the same state it has on the plate: cooked if it is cooked. Name that state in "state" (for example "cotto", "crudo").
        - Estimate the portion from visual references: a flat dinner plate is about 26 cm across, and cutlery gives scale. Do not round down. Models underestimate portions, especially large ones.
        - The user's context is a fact. Use it as given and never contradict it.
        - Ingredient ids are short and stable: "i1", "i2", ...
        - confidence is "high", "medium" or "low". When it is not "high", confidence_reason is one short sentence in Italian. When it is "high", confidence_reason is "".
        \(questions)
        - If the photo does not show food: is_food is false, not_food_reason says why in Italian, dish_name is "", ingredients is [] and questions is [].
        """
    }

    static func userText(context: String) -> String {
        let trimmed = context.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Analyze the dish in the photo." }
        return "Analyze the dish in the photo.\nUser context (a fact): \(trimmed)"
    }

    static func revisionText(currentJSON: String, correction: String, manualIDs: [String]) -> String {
        var text = """
        Revise the current analysis of this dish. Reply with the full JSON again.
        Current analysis:
        \(currentJSON)

        User correction (a fact): \(correction.trimmingCharacters(in: .whitespacesAndNewlines))

        Revision rules:
        - Keep every existing ingredient id unchanged. Change only what the correction touches.
        """
        if !manualIDs.isEmpty {
            text += "\n- The grams of these ingredients were set by the user: \(manualIDs.joined(separator: ", ")). Do not change them unless the correction names that ingredient."
        }
        return text
    }
}
