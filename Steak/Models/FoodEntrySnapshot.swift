import Foundation

/// Plain copy of a `FoodEntry`, used to restore a deleted entry (undo).
struct FoodEntrySnapshot {
    let id: UUID
    let name: String
    let brand: String
    let barcode: String?
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double
    let grams: Double
    let servingLabel: String
    /// Raw on purpose: an unknown meal value must survive the round-trip.
    let mealTypeRaw: String
    let day: Date
    let createdAt: Date

    init(_ entry: FoodEntry) {
        id = entry.id
        name = entry.name
        brand = entry.brand
        barcode = entry.barcode
        calories = entry.calories
        protein = entry.protein
        carbs = entry.carbs
        fat = entry.fat
        grams = entry.grams
        servingLabel = entry.servingLabel
        mealTypeRaw = entry.mealTypeRaw
        day = entry.day
        createdAt = entry.createdAt
    }

    func makeEntry() -> FoodEntry {
        let entry = FoodEntry(name: name, brand: brand, barcode: barcode, calories: calories, protein: protein, carbs: carbs, fat: fat, grams: grams, servingLabel: servingLabel, mealType: .snack, day: day)
        entry.id = id
        entry.mealTypeRaw = mealTypeRaw
        entry.createdAt = createdAt
        return entry
    }
}
