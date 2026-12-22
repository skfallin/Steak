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
    let origin: FoodEntryOrigin?
    /// Deleting the entry cascades to its analysis, so undo must recreate it too.
    let analysis: DishAnalysisSnapshot?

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
        origin = entry.origin
        analysis = entry.analysis.map(DishAnalysisSnapshot.init)
    }

    func makeEntry() -> FoodEntry {
        let entry = FoodEntry(name: name, brand: brand, barcode: barcode, calories: calories, protein: protein, carbs: carbs, fat: fat, grams: grams, servingLabel: servingLabel, mealType: .snack, day: day, origin: origin)
        entry.id = id
        entry.mealTypeRaw = mealTypeRaw
        entry.createdAt = createdAt
        entry.analysis = analysis?.makeAnalysis()
        return entry
    }
}

/// Every stored field of `DishAnalysis` except the `entry` back-link, which `makeEntry()` restores.
struct DishAnalysisSnapshot {
    let id: UUID
    let photoFilename: String
    let statusRaw: String
    let confidenceRaw: String?
    let confidenceReason: String?
    let userDetail: String
    let chipKeys: [String]
    let ingredientsData: Data
    let questionsData: Data
    let questionRounds: Int
    let pendingCorrection: String?
    let attempts: Int
    let providerRaw: String?
    let modelName: String?
    let lastErrorCode: String?

    init(_ analysis: DishAnalysis) {
        id = analysis.id
        photoFilename = analysis.photoFilename
        statusRaw = analysis.statusRaw
        confidenceRaw = analysis.confidenceRaw
        confidenceReason = analysis.confidenceReason
        userDetail = analysis.userDetail
        chipKeys = analysis.chipKeys
        ingredientsData = analysis.ingredientsData
        questionsData = analysis.questionsData
        questionRounds = analysis.questionRounds
        pendingCorrection = analysis.pendingCorrection
        attempts = analysis.attempts
        providerRaw = analysis.providerRaw
        modelName = analysis.modelName
        lastErrorCode = analysis.lastErrorCode
    }

    func makeAnalysis() -> DishAnalysis {
        let analysis = DishAnalysis(id: id, photoFilename: photoFilename)
        analysis.statusRaw = statusRaw
        analysis.confidenceRaw = confidenceRaw
        analysis.confidenceReason = confidenceReason
        analysis.userDetail = userDetail
        analysis.chipKeys = chipKeys
        analysis.ingredientsData = ingredientsData
        analysis.questionsData = questionsData
        analysis.questionRounds = questionRounds
        analysis.pendingCorrection = pendingCorrection
        analysis.attempts = attempts
        analysis.providerRaw = providerRaw
        analysis.modelName = modelName
        analysis.lastErrorCode = lastErrorCode
        return analysis
    }
}
