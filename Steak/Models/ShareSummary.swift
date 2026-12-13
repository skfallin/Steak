import Foundation

func finiteSum(_ values: [Double]) -> Double {
    let total = values.reduce(0, +)
    return total.isFinite ? total : 0
}

enum ShareScope: Hashable, Identifiable {
    var id: Self { self }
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

/// How much the export lists: dishes only, or dishes plus the ingredients of photo dishes.
enum ShareDetail: String, CaseIterable {
    case simple, detailed
}

enum ShareFormat: String, CaseIterable {
    case image, pdf
}

/// One table line of the export: a dish, or one of its ingredients.
struct ShareRow: Equatable {
    let name: String
    /// A dish's portion ("430 g", "1 porzione"); an ingredient's grams.
    let portion: String
    let kcal, protein, carbs, fat: Double
}

/// A dish row and, in the detailed level, its ingredient rows (empty for barcode and manual entries).
struct ShareDish: Equatable {
    let row: ShareRow
    let ingredients: [ShareRow]
}

extension ShareSummary.Section {
    /// Dishes in the section's order. Ingredient values are the review screen's: grams × per-100 g / 100.
    func dishes(_ detail: ShareDetail) -> [ShareDish] {
        entries.map { entry in
            let row = ShareRow(
                name: entry.name, portion: entry.portionText,
                kcal: entry.calories, protein: entry.protein, carbs: entry.carbs, fat: entry.fat
            )
            let ingredients = detail == .detailed ? entry.analysis?.ingredients ?? [] : []
            // A dish made of one ingredient with its own name would only repeat itself.
            if ingredients.count == 1, ingredients[0].name == entry.name { return ShareDish(row: row, ingredients: []) }
            return ShareDish(row: row, ingredients: ingredients.map { item in
                let t = [item].totals
                return ShareRow(
                    name: item.state.isEmpty ? item.name : "\(item.name), \(item.state)",
                    portion: "\(item.grams.gramsText) g",
                    kcal: t.kcal, protein: t.protein, carbs: t.carbs, fat: t.fat
                )
            })
        }
    }
}

extension ShareSummary {
    /// "Steak 13-12-2026.pdf"; a single meal adds its name.
    func fileName(extension ext: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd-MM-yyyy"
        var name = "Steak \(formatter.string(from: date))"
        if case .meal(let meal) = scope { name += " \(meal.label)" }
        return "\(name).\(ext)"
    }

    /// Greedy page breaks for blocks of the given heights: a block that doesn't fit what is left of the page
    /// starts the next one, so blocks are never split. A block taller than a page gets a page of its own.
    static func pages(heights: [Double], pageHeight: Double, spacing: Double) -> [[Int]] {
        var pages: [[Int]] = []
        var used = 0.0
        for (index, height) in heights.enumerated() {
            if let last = pages.indices.last, used + spacing + height <= pageHeight {
                pages[last].append(index)
                used += spacing + height
            } else {
                pages.append([index])
                used = height
            }
        }
        return pages
    }
}
