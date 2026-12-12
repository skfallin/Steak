import Foundation

@main
struct ShareSummaryChecks {
    static func main() {
        func entry(_ meal: MealType, kcal: Double, p: Double = 0, label: String = "") -> FoodEntry {
            FoodEntry(name: "x", calories: kcal, protein: p, carbs: 1, fat: 2, grams: 50, servingLabel: label, mealType: meal)
        }
        let entries = [
            entry(.dinner, kcal: 500, p: 30), entry(.breakfast, kcal: 200, p: 10),
            entry(.breakfast, kcal: 100, p: 5), entry(.snack, kcal: .infinity),
        ]

        let day = ShareSummary(entries: entries, date: .now, scope: .day, goal: 2000)
        precondition(day.sections.map(\.meal) == [.breakfast, .dinner, .snack], "empty meals dropped, MealType order")
        precondition(day.sections[0].calories == 300 && day.sections[0].entries.count == 2)
        precondition(day.calories == 0, "a non-finite entry makes the sum 0 instead of inf")
        precondition(day.protein == 45 && day.carbs == 4 && day.fat == 8)

        let breakfast = ShareSummary(entries: entries, date: .now, scope: .meal(.breakfast), goal: 2000)
        precondition(breakfast.sections.map(\.meal) == [.breakfast])
        precondition(breakfast.calories == 300 && breakfast.protein == 15)

        let none = ShareSummary(entries: entries, date: .now, scope: .meal(.lunch), goal: 2000)
        precondition(none.sections.isEmpty && none.calories == 0)

        precondition(entry(.lunch, kcal: 1, label: "1 porzione").portionText == "1 porzione")
        precondition(entry(.lunch, kcal: 1).portionText == "50 g")

        print("Share summary checks passed: meal grouping, scope filter, totals, non-finite input, portion text.")
    }
}
