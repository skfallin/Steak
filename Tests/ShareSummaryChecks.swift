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

        print("Share summary checks passed: meal grouping, scope filter, totals, non-finite input, portion text, entry order, meal icons exist.")
    }
}
