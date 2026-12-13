import Foundation
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

@main
struct ShareSummaryChecks {
    static func main() {
        func entry(_ meal: MealType, kcal: Double, p: Double = 0, label: String = "", at seconds: TimeInterval = 0) -> FoodEntry {
            let food = FoodEntry(name: "x", calories: kcal, protein: p, carbs: 1, fat: 2, grams: 50, servingLabel: label, mealType: meal)
            food.createdAt = Date(timeIntervalSince1970: seconds)
            return food
        }
        let entries = [
            entry(.dinner, kcal: 500, p: 30), entry(.breakfast, kcal: 200, p: 10, at: 1),
            entry(.breakfast, kcal: 100, p: 5, at: 2), entry(.snack, kcal: .infinity),
        ]

        let day = ShareSummary(entries: entries, date: .now, scope: .day, goal: 2000)
        precondition(day.sections.map(\.meal) == [.breakfast, .dinner, .snack], "empty meals dropped, MealType order")
        precondition(day.sections[0].calories == 300 && day.sections[0].entries.count == 2)
        precondition(day.sections[0].entries.map(\.calories) == [100, 200], "newest first, like the diary")
        precondition(day.calories == 0, "a non-finite entry makes the sum 0 instead of inf")
        precondition(day.protein == 45 && day.carbs == 4 && day.fat == 8)

        let breakfast = ShareSummary(entries: entries, date: .now, scope: .meal(.breakfast), goal: 2000)
        precondition(breakfast.sections.map(\.meal) == [.breakfast])
        precondition(breakfast.calories == 300 && breakfast.protein == 15)

        let none = ShareSummary(entries: entries, date: .now, scope: .meal(.lunch), goal: 2000)
        precondition(none.sections.isEmpty && none.calories == 0)

        precondition(entry(.lunch, kcal: 1, label: "1 porzione").portionText == "1 porzione")
        precondition(entry(.lunch, kcal: 1).portionText == "50 g")

        for meal in MealType.allCases {
            #if canImport(UIKit)
            precondition(UIImage(systemName: meal.icon) != nil, "\(meal.icon) is not an SF Symbol")
            #else
            precondition(NSImage(systemSymbolName: meal.icon, accessibilityDescription: nil) != nil, "\(meal.icon) is not an SF Symbol")
            #endif
        }

        // Export rows: a photo dish with two ingredients, a one-ingredient dish named like it, a manual entry.
        func ingredient(_ name: String, _ state: String, grams: Double, kcal: Double, p: Double, c: Double, f: Double) -> AnalysisIngredient {
            AnalysisIngredient(id: name, name: name, state: state, grams: grams, kcalPer100g: kcal, proteinPer100g: p, carbsPer100g: c, fatPer100g: f, isManual: false)
        }
        func photoDish(_ name: String, _ ingredients: [AnalysisIngredient], at seconds: TimeInterval) -> FoodEntry {
            let food = FoodEntry(name: name, calories: 0, protein: 0, carbs: 0, fat: 0, grams: 0, mealType: .lunch, origin: .photoAI)
            let analysis = DishAnalysis(photoFilename: "x.jpg")
            analysis.ingredients = ingredients
            food.applyTotals(ingredients.totals)
            food.analysis = analysis
            food.createdAt = Date(timeIntervalSince1970: seconds)
            return food
        }
        let pasta = photoDish("Pasta al ragù", [
            ingredient("Pasta", "cotta", grams: 180, kcal: 158, p: 5.8, c: 31, f: 0.9),
            ingredient("Parmigiano", "", grams: 10, kcal: 392, p: 33, c: 0, f: 28),
        ], at: 3)
        let rice = photoDish("Insalata di riso", [ingredient("Insalata di riso", "", grams: 250, kcal: 160, p: 4, c: 25, f: 5)], at: 2)
        let manual = entry(.lunch, kcal: 120, p: 3, at: 1)
        let lunch = ShareSummary(entries: [manual, rice, pasta], date: .now, scope: .day, goal: 2000).sections[0]

        let simple = lunch.dishes(.simple)
        let detailed = lunch.dishes(.detailed)
        precondition(simple.map(\.row.name) == ["Pasta al ragù", "Insalata di riso", "x"], "same order as the section")
        precondition(simple.allSatisfy(\.ingredients.isEmpty), "simple lists dishes only")
        precondition(simple.count == 3 && detailed.count == 3, "one dish row per entry in both levels")
        precondition(detailed.map(\.ingredients.count) == [2, 0, 0], "ingredients only under photo dishes, no self-repeating single ingredient")
        precondition(detailed.reduce(0) { $0 + 1 + $1.ingredients.count } == 5)

        let pastaRow = detailed[0].ingredients[0]
        precondition(pastaRow.name == "Pasta, cotta" && pastaRow.portion == "180 g")
        precondition(abs(pastaRow.kcal - 284.4) < 0.001 && abs(pastaRow.protein - 10.44) < 0.001, "grams × per100 / 100")
        precondition(abs(pastaRow.carbs - 55.8) < 0.001 && abs(pastaRow.fat - 1.62) < 0.001)
        precondition(detailed[0].ingredients[1].name == "Parmigiano", "no trailing comma without a state")
        let ingredientKcal = detailed[0].ingredients.map(\.kcal).reduce(0, +)
        precondition(abs(ingredientKcal - detailed[0].row.kcal) < 0.001, "ingredients add up to their dish")
        precondition(abs(lunch.calories - simple.map(\.row.kcal).reduce(0, +)) < 0.001, "meal subtotal is the sum of its dishes")

        var components = DateComponents()
        (components.year, components.month, components.day) = (2026, 12, 13)
        let date = Calendar.current.date(from: components)!
        precondition(ShareSummary(entries: [], date: date, scope: .day, goal: 1).fileName(extension: "pdf") == "Steak 13-12-2026.pdf")
        precondition(ShareSummary(entries: [], date: date, scope: .meal(.dinner), goal: 1).fileName(extension: "png") == "Steak 13-12-2026 Cena.png")

        precondition(ShareSummary.pages(heights: [300, 300, 300, 100], pageHeight: 700, spacing: 20) == [[0, 1], [2, 3]], "a block that doesn't fit starts a page")
        precondition(ShareSummary.pages(heights: [100, 900, 100], pageHeight: 700, spacing: 20) == [[0], [1], [2]], "an oversize block gets its own page")
        precondition(ShareSummary.pages(heights: [], pageHeight: 700, spacing: 20).isEmpty)

        print("Share summary checks passed: meal grouping, scope filter, totals, non-finite input, portion text, entry order, meal icons exist, export rows, ingredient math, file name, pagination.")
    }
}
