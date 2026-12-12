import Foundation

func finiteSum(_ values: [Double]) -> Double {
    let total = values.reduce(0, +)
    return total.isFinite ? total : 0
}

enum ShareScope: Hashable {
    case day
    case meal(MealType)
}

/// Totals and per-meal grouping behind the exported share card.
struct ShareSummary {
    struct Section {
        let meal: MealType
        let entries: [FoodEntry]
        var calories: Double { finiteSum(entries.map(\.calories)) }
    }

    let date: Date
    let scope: ShareScope
    /// Non-empty meals only, in MealType order; entries newest first, like the diary.
    let sections: [Section]
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double
    let goal: Int

    init(entries: [FoodEntry], date: Date, scope: ShareScope, goal: Int) {
        self.date = date
        self.scope = scope
        self.goal = goal
        sections = MealType.allCases.compactMap { meal in
            if case .meal(let chosen) = scope, chosen != meal { return nil }
            let mealEntries = entries.filter { $0.mealType == meal }.sorted { $0.createdAt > $1.createdAt }
            return mealEntries.isEmpty ? nil : Section(meal: meal, entries: mealEntries)
        }
        let shown = sections.flatMap(\.entries)
        calories = finiteSum(shown.map(\.calories))
        protein = finiteSum(shown.map(\.protein))
        carbs = finiteSum(shown.map(\.carbs))
        fat = finiteSum(shown.map(\.fat))
    }
}
