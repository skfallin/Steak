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
        // Sums of the whole numbers the rows show, so a column adds up to its subtotal.
        var calories: Double { finiteSum(entries.map { $0.calories.rounded() }) }
        var protein: Double { finiteSum(entries.map { $0.protein.rounded() }) }
        var carbs: Double { finiteSum(entries.map { $0.carbs.rounded() }) }
        var fat: Double { finiteSum(entries.map { $0.fat.rounded() }) }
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
    /// Photo dishes in scope left out because their estimate isn't ready (in analysis, failed, needs a detail).
    let omitted: Int

    init(entries: [FoodEntry], date: Date, scope: ShareScope, goal: Int) {
        self.date = date
        self.scope = scope
        self.goal = goal
        let inScope = entries.filter { entry in
            if case .meal(let chosen) = scope { return entry.mealType == chosen }
            return true
        }
        let ready = inScope.filter { !$0.isAwaitingEstimate }
        omitted = inScope.count - ready.count
        sections = MealType.allCases.compactMap { meal in
            let mealEntries = ready.filter { $0.mealType == meal }.sorted { $0.createdAt > $1.createdAt }
            return mealEntries.isEmpty ? nil : Section(meal: meal, entries: mealEntries)
        }
        let shown = sections.flatMap(\.entries)
        calories = finiteSum(shown.map { $0.calories.rounded() })
        protein = finiteSum(shown.map { $0.protein.rounded() })
        carbs = finiteSum(shown.map { $0.carbs.rounded() })
        fat = finiteSum(shown.map { $0.fat.rounded() })
    }

    /// "2 piatti non inclusi: la stima non è pronta.", nil when nothing was left out.
    var omittedNote: String? {
        switch omitted {
        case 0: nil
        case 1: "1 piatto non incluso: la stima non è pronta."
        default: "\(omitted) piatti non inclusi: la stima non è pronta."
        }
    }
}

extension FoodEntry {
    /// A photo dish with no estimate to show yet: the export leaves it out instead of printing 0 kcal.
    /// A dish that already has ingredients keeps counting, as its diary row does.
    var isAwaitingEstimate: Bool {
        guard origin == .photoAI, let analysis, analysis.ingredients.isEmpty else { return false }
        return [.queued, .analyzing, .needsDetail, .failed].contains(analysis.status)
    }
}

/// How much the export lists: dishes only, or dishes plus the ingredients of photo dishes.
enum ShareDetail: String, CaseIterable {
    case simple, detailed
}

enum ShareFormat: String, CaseIterable {
    case image, pdf
}

/// One table line of the export: a dish, or one of its ingredients. Values are whole, as printed.
struct ShareRow: Equatable {
    let name: String
    /// A dish's portion ("430 g", "1 porzione"); an ingredient's grams.
    let portion: String
    let kcal, protein, carbs, fat: Double

    init(name: String, portion: String, kcal: Double, protein: Double, carbs: Double, fat: Double) {
        self.name = name
        self.portion = portion
        (self.kcal, self.protein, self.carbs, self.fat) = (kcal.rounded(), protein.rounded(), carbs.rounded(), fat.rounded())
    }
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
                name: entry.name,
                portion: entry.servingLabel.isEmpty ? "\(entry.grams.rounded().gramsText) g" : entry.servingLabel,
                kcal: entry.calories, protein: entry.protein, carbs: entry.carbs, fat: entry.fat
            )
            let ingredients = detail == .detailed ? entry.analysis?.ingredients ?? [] : []
            // A dish made of one ingredient with its own name would only repeat itself.
            if ingredients.count == 1, ingredients[0].name == entry.name { return ShareDish(row: row, ingredients: []) }
            return ShareDish(row: row, ingredients: ingredients.map { item in
                let t = [item].totals
                return ShareRow(
                    name: item.state.isEmpty ? item.name : "\(item.name), \(item.state)",
                    portion: "\(item.grams.rounded().gramsText) g",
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
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "dd-MM-yyyy"
        var name = "Steak \(formatter.string(from: date))"
        if case .meal(let meal) = scope { name += " \(meal.label)" }
        return "\(name).\(ext)"
    }
}

/// One printed line of the PDF table, measured before pagination.
struct PrintLine {
    enum Kind { case header, meal, dish, ingredient }
    let kind: Kind
    let height: Double
    /// Height of the "(segue)" copy that opens a page when a meal or a dish carries over; 0 for the others.
    var continuedHeight: Double = 0
}

/// Where a line lands: its index, or the "(segue)" copy of a meal or dish row that carries over.
struct PrintPlacement: Equatable {
    let line: Int
    var continued = false
}

extension ShareSummary {
    /// Page breaks for the PDF table. A meal that fits a page is never split: it moves whole to the next page.
    /// A meal taller than a page breaks between lines; the next page repeats its row as "(segue)", and the dish
    /// row too when the break falls among its ingredients. A meal or dish row never ends a page alone.
    static func printPages(_ lines: [PrintLine], pageHeight: Double) -> [[PrintPlacement]] {
        var pages: [[PrintPlacement]] = [[]]
        var used = 0.0
        var meal: Int?
        var dish: Int?

        func place(_ placement: PrintPlacement) {
            pages[pages.count - 1].append(placement)
            let line = lines[placement.line]
            used += placement.continued ? line.continuedHeight : line.height
        }
        func fits(_ height: Double) -> Bool { used + height <= pageHeight }
        func newPage(before kind: PrintLine.Kind) {
            // A meal row left last on the page moves on with its first dish instead of repeating as "(segue)".
            var carried: PrintPlacement?
            if kind == .dish, let meal, pages[pages.count - 1].count > 1, pages[pages.count - 1].last == PrintPlacement(line: meal) {
                carried = pages[pages.count - 1].removeLast()
            }
            pages.append([])
            used = 0
            if let carried { return place(carried) }
            if kind == .dish || kind == .ingredient, let meal { place(PrintPlacement(line: meal, continued: true)) }
            if kind == .ingredient, let dish { place(PrintPlacement(line: dish, continued: true)) }
        }
        /// Height of the run that starts at `start` and ends before the next line of an outer kind.
        func run(_ start: Int, until stop: Set<PrintLine.Kind>) -> Double {
            var end = start + 1
            while end < lines.count, !stop.contains(lines[end].kind) { end += 1 }
            return lines[start..<end].reduce(0) { $0 + $1.height }
        }
        /// The line and the one after it, so a row never ends a page alone.
        func head(_ index: Int) -> Double {
            lines[index].height + (index + 1 < lines.count ? lines[index + 1].height : 0)
        }

        for index in lines.indices {
            let line = lines[index]
            let page = pages[pages.count - 1]
            // Breaking a page that holds only "(segue)" rows, or only the meal row, would leave nothing behind.
            let canBreak = page.contains { !$0.continued } && page != [PrintPlacement(line: meal ?? -1)]
            switch line.kind {
            case .header:
                if !fits(line.height), canBreak { newPage(before: .header) }
            case .meal:
                meal = index
                dish = nil
                let whole = run(index, until: [.header, .meal])
                if !fits(whole), canBreak, whole <= pageHeight || !fits(head(index)) { newPage(before: .meal) }
            case .dish:
                dish = index
                let whole = run(index, until: [.header, .meal, .dish])
                let fresh = pageHeight - (meal.map { lines[$0].continuedHeight } ?? 0)
                if !fits(whole), canBreak, whole <= fresh || !fits(head(index)) { newPage(before: .dish) }
            case .ingredient:
                if !fits(line.height), canBreak { newPage(before: .ingredient) }
            }
            place(PrintPlacement(line: index))
        }
        return pages.filter { !$0.isEmpty }
    }
}
