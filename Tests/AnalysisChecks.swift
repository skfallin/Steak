import Foundation
import SwiftData

@main
struct AnalysisChecks {
    @MainActor
    static func main() {
        let pasta = AnalysisIngredient(id: "i1", name: "Pasta", state: "cotta", grams: 200, kcalPer100g: 150, proteinPer100g: 5, carbsPer100g: 30, fatPer100g: 1, isManual: false)
        let olio = AnalysisIngredient(id: "i2", name: "Olio", state: "crudo", grams: 10, kcalPer100g: 884, proteinPer100g: 0, carbsPer100g: 0, fatPer100g: 100, isManual: false)
        let t = [pasta, olio].totals
        precondition(abs(t.kcal - 388.4) < 0.001 && abs(t.fat - 12) < 0.001 && t.grams == 210 && abs(t.carbs - 60) < 0.001)
        precondition([AnalysisIngredient]().totals == NutritionTotals(kcal: 0, protein: 0, carbs: 0, fat: 0, grams: 0))

        let entry = FoodEntry(name: "Pasta all'olio", calories: 0, protein: 0, carbs: 0, fat: 0, grams: 0, mealType: .lunch, origin: .photoAI)
        entry.applyTotals(t)
        precondition(abs(entry.calories - 388.4) < 0.001 && abs(entry.protein - 10) < 0.001 && abs(entry.carbs - 60) < 0.001 && abs(entry.fat - 12) < 0.001 && entry.grams == 210)
        precondition(entry.origin == .photoAI && entry.originRaw == "photoAI")
        precondition(FoodEntry(name: "Mela", calories: 52, protein: 0, carbs: 14, fat: 0, grams: 150, mealType: .snack).origin == nil)

        // Snapshot round trip: every stored DishAnalysis field survives delete (cascade) and makeEntry, as in undo.
        let container = try! ModelContainer(
            for: UserProfile.self, FoodEntry.self, DishAnalysis.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let question = AnalysisQuestion(id: "q1", text: "Quanto olio?", suggestions: ["Un filo", "Un cucchiaio"])
        let analysis = DishAnalysis(photoFilename: "abc.jpg")
        analysis.status = .toConfirm
        analysis.confidence = .medium
        analysis.confidenceReason = "Condimento non visibile"
        analysis.userDetail = "con parmigiano"
        analysis.chipKeys = ["chip.homemade", "chip.restaurant"]
        analysis.ingredients = [pasta, olio]
        analysis.questions = [question]
        analysis.questionRounds = 2
        analysis.pendingCorrection = "meno olio"
        analysis.attempts = 3
        analysis.providerRaw = "gemini"
        analysis.modelName = "gemini-x"
        analysis.lastErrorCode = "timeout"
        entry.analysis = analysis
        context.insert(entry)
        try! context.save()
        precondition(analysis.entry === entry)

        let snapshot = FoodEntrySnapshot(entry)
        context.delete(entry)
        try! context.save()
        precondition(try! context.fetchCount(FetchDescriptor<DishAnalysis>()) == 0, "cascade delete")

        context.insert(snapshot.makeEntry())
        try! context.save()
        let restored = try! context.fetch(FetchDescriptor<FoodEntry>()).first!
        precondition(restored.id == entry.id && restored.origin == .photoAI && abs(restored.calories - 388.4) < 0.001)
        let a = restored.analysis!
        precondition(a.entry === restored)
        precondition(a.id == analysis.id && a.photoFilename == "abc.jpg" && a.status == .toConfirm)
        precondition(a.confidence == .medium && a.confidenceReason == "Condimento non visibile")
        precondition(a.userDetail == "con parmigiano" && a.chipKeys == ["chip.homemade", "chip.restaurant"])
        precondition(a.ingredients == [pasta, olio] && a.questions == [question])
        precondition(a.questionRounds == 2 && a.pendingCorrection == "meno olio" && a.attempts == 3)
        precondition(a.providerRaw == "gemini" && a.modelName == "gemini-x" && a.lastErrorCode == "timeout")
        precondition(try! context.fetchCount(FetchDescriptor<DishAnalysis>()) == 1)

        // A new analysis starts queued and empty.
        let fresh = DishAnalysis(photoFilename: "x.jpg")
        precondition(fresh.status == .queued && fresh.confidence == nil && fresh.ingredients.isEmpty && fresh.questions.isEmpty)
        print("Analysis checks passed: totals, applyTotals, origin, snapshot round-trip with analysis, cascade delete.")
    }
}
