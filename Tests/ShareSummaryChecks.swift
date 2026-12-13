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
        func photoDish(_ name: String, _ ingredients: [AnalysisIngredient], at seconds: TimeInterval, status: AnalysisStatus = .toConfirm, meal: MealType = .lunch) -> FoodEntry {
            let food = FoodEntry(name: name, calories: 0, protein: 0, carbs: 0, fat: 0, grams: 0, mealType: meal, origin: .photoAI)
            let analysis = DishAnalysis(photoFilename: "x.jpg")
            analysis.status = status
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
        precondition(pastaRow.kcal == 284 && pastaRow.protein == 10, "grams × per100 / 100, printed whole")
        precondition(pastaRow.carbs == 56 && pastaRow.fat == 2)
        precondition(detailed[0].ingredients[1].name == "Parmigiano", "no trailing comma without a state")
        precondition(detailed[0].row.kcal == 324 && detailed[0].row.portion == "190 g")
        precondition(lunch.calories == simple.map(\.row.kcal).reduce(0, +), "meal subtotal is the sum of its dishes as printed")
        precondition(lunch.protein == simple.map(\.row.protein).reduce(0, +))

        // Pending photo dishes: left out of rows and totals, counted in the note; a meal left empty disappears.
        let waiting = photoDish("In analisi", [], at: 4, status: .analyzing)
        let failed = photoDish("Fallito", [], at: 5, status: .failed, meal: .dinner)
        let asking = photoDish("Domanda", [ingredient("Riso", "", grams: 100, kcal: 130, p: 3, c: 28, f: 0)], at: 6, status: .needsDetail)
        let confirmed = photoDish("Confermato", [ingredient("Mela", "", grams: 150, kcal: 52, p: 0, c: 14, f: 0)], at: 7, status: .confirmed, meal: .snack)
        let mixed = ShareSummary(entries: [manual, pasta, waiting, failed, asking, confirmed], date: .now, scope: .day, goal: 2000)
        precondition(mixed.sections.map(\.meal) == [.lunch, .snack], "the dinner with only a failed dish is dropped")
        precondition(mixed.sections[0].entries.map(\.name) == ["Domanda", "Pasta al ragù", "x"], "pending dishes are not rows; one with an estimate is")
        precondition(mixed.omitted == 2 && mixed.omittedNote == "2 piatti non inclusi: la stima non è pronta.")
        let shown = mixed.sections.flatMap { $0.dishes(.simple) }.map(\.row)
        precondition(mixed.calories == shown.map(\.kcal).reduce(0, +) && mixed.calories == 324 + 120 + 130 + 78, "totals are the sum of the printed rows")
        precondition(mixed.carbs == shown.map(\.carbs).reduce(0, +))
        let lunchOnly = ShareSummary(entries: [manual, waiting, failed], date: .now, scope: .meal(.lunch), goal: 2000)
        precondition(lunchOnly.omitted == 1 && lunchOnly.omittedNote == "1 piatto non incluso: la stima non è pronta.", "only dishes in scope count")
        precondition(day.omitted == 0 && day.omittedNote == nil)
        precondition(ShareSummary(entries: [waiting], date: .now, scope: .day, goal: 1).sections.isEmpty)

        var components = DateComponents()
        (components.year, components.month, components.day) = (2026, 12, 13)
        let date = Calendar.current.date(from: components)!
        precondition(ShareSummary(entries: [], date: date, scope: .day, goal: 1).fileName(extension: "pdf") == "Steak 13-12-2026.pdf")
        precondition(ShareSummary(entries: [], date: date, scope: .meal(.dinner), goal: 1).fileName(extension: "png") == "Steak 13-12-2026 Cena.png")

        // PDF pagination, on a 100-pt page; "(segue)" rows are 10 pt.
        func lines(_ spec: [(PrintLine.Kind, Double)]) -> [PrintLine] {
            spec.map { PrintLine(kind: $0.0, height: $0.1, continuedHeight: $0.0 == .meal || $0.0 == .dish ? 10 : 0) }
        }
        func pages(_ spec: [(PrintLine.Kind, Double)]) -> [[PrintPlacement]] { ShareSummary.printPages(lines(spec), pageHeight: 100) }
        func at(_ indices: Int...) -> [PrintPlacement] { indices.map { PrintPlacement(line: $0) } }

        precondition(pages([]).isEmpty)
        precondition(pages([(.header, 30), (.meal, 10), (.dish, 20)]) == [at(0, 1, 2)], "all on one page")
        precondition(pages([(.header, 30), (.meal, 10), (.dish, 20), (.meal, 10), (.dish, 20), (.dish, 20)]) == [at(0, 1, 2), at(3, 4, 5)],
                     "a meal that fits a page moves whole instead of splitting")
        let long = pages([(.meal, 10)] + Array(repeating: (.dish, 20), count: 6))
        precondition(long == [at(0, 1, 2, 3, 4), [PrintPlacement(line: 0, continued: true)] + at(5, 6)], "a meal taller than a page carries on as \"(segue)\"")
        let orphan = pages([(.header, 65), (.meal, 10), (.dish, 10)] + Array(repeating: (.ingredient, 10), count: 4) + Array(repeating: (.dish, 20), count: 3))
        precondition(orphan[0] == at(0) && orphan[1].first == PrintPlacement(line: 1), "a meal title never ends a page alone")
        let tall = pages([(.meal, 10), (.dish, 10)] + Array(repeating: (.ingredient, 10), count: 12))
        precondition(tall.count == 2 && tall[0] == at(0, 1, 2, 3, 4, 5, 6, 7, 8, 9), "ingredients fill the page under their dish")
        precondition(tall[1] == [PrintPlacement(line: 0, continued: true), PrintPlacement(line: 1, continued: true)] + at(10, 11, 12, 13),
                     "a dish taller than a page repeats meal and dish as \"(segue)\"")

        print("Share summary checks passed: meal grouping, scope filter, totals, non-finite input, portion text, entry order, meal icons exist, export rows, ingredient math, pending dishes left out, file name, print pagination.")
    }
}
