import Foundation

/// Merges a model revision into the ingredients the user already sees.
/// Ids stay stable; grams the user edited by hand survive unless the correction names that ingredient.
enum RevisionMerge {
    static func apply(revised: [AnalysisIngredient], current: [AnalysisIngredient], correction: String) -> [AnalysisIngredient] {
        func isCited(_ ingredient: AnalysisIngredient) -> Bool {
            correction.range(of: ingredient.name, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
        let manual = current.filter(\.isManual)
        var result = revised.map { item -> AnalysisIngredient in
            var item = item
            guard let previous = manual.first(where: { $0.id == item.id }) else { return item }
            if isCited(previous) {
                item.isManual = false
            } else {
                item.grams = previous.grams
                item.isManual = true
            }
            return item
        }
        // Only manual ingredients are restored: "c'era solo riso" legitimately drops the rest.
        let revisedIDs = Set(revised.map(\.id))
        result += manual.filter { !revisedIDs.contains($0.id) && !isCited($0) }
        return result
    }
}
