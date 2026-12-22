import Foundation
import SwiftData

enum FoodEntryOrigin: String, Codable, Sendable {
    case manual, barcode, search, photoAI
}

enum AnalysisStatus: String, Codable, Sendable {
    case queued, analyzing, needsDetail, toConfirm, confirmed, failed
}

enum AnalysisConfidence: String, Codable, Sendable {
    case high, medium, low
}

struct AnalysisIngredient: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var name: String
    /// Free text, e.g. "cotta", "crudo".
    var state: String
    var grams: Double
    var kcalPer100g: Double
    var proteinPer100g: Double
    var carbsPer100g: Double
    var fatPer100g: Double
    /// Edited by the user: a new analysis round must not overwrite it.
    var isManual: Bool
}

struct AnalysisQuestion: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var text: String
    var suggestions: [String]
}

struct NutritionTotals: Equatable, Sendable {
    var kcal, protein, carbs, fat, grams: Double
}

extension Array where Element == AnalysisIngredient {
    var totals: NutritionTotals {
        reduce(into: NutritionTotals(kcal: 0, protein: 0, carbs: 0, fat: 0, grams: 0)) { t, i in
            let factor = i.grams / 100
            t.kcal += i.kcalPer100g * factor
            t.protein += i.proteinPer100g * factor
            t.carbs += i.carbsPer100g * factor
            t.fat += i.fatPer100g * factor
            t.grams += i.grams
        }
    }
}

/// AI analysis of a dish photo. Ingredients and questions are stored as JSON `Data`:
/// composite Codable arrays in SwiftData are fragile, and nobody queries them.
@Model
final class DishAnalysis {
    @Attribute(.unique) var id: UUID
    /// File name in Application Support, not a full path (the container path changes between installs).
    var photoFilename: String
    var statusRaw: String
    var confidenceRaw: String?
    var confidenceReason: String?
    var userDetail: String
    /// `chip.*` keys of the copy deck.
    var chipKeys: [String]
    var ingredientsData: Data
    var questionsData: Data
    var questionRounds: Int
    /// User correction for the next round; nil means first analysis.
    var pendingCorrection: String?
    var attempts: Int
    var providerRaw: String?
    var modelName: String?
    var lastErrorCode: String?
    var entry: FoodEntry?

    init(id: UUID = UUID(), photoFilename: String, status: AnalysisStatus = .queued) {
        self.id = id
        self.photoFilename = photoFilename
        self.statusRaw = status.rawValue
        self.userDetail = ""
        self.chipKeys = []
        self.ingredientsData = Data("[]".utf8)
        self.questionsData = Data("[]".utf8)
        self.questionRounds = 0
        self.attempts = 0
    }

    var status: AnalysisStatus {
        get { AnalysisStatus(rawValue: statusRaw) ?? .failed }
        set { statusRaw = newValue.rawValue }
    }

    var confidence: AnalysisConfidence? {
        get { confidenceRaw.flatMap(AnalysisConfidence.init(rawValue:)) }
        set { confidenceRaw = newValue?.rawValue }
    }

    var ingredients: [AnalysisIngredient] {
        get { (try? JSONDecoder().decode([AnalysisIngredient].self, from: ingredientsData)) ?? [] }
        set { ingredientsData = (try? JSONEncoder().encode(newValue)) ?? Data("[]".utf8) }
    }

    var questions: [AnalysisQuestion] {
        get { (try? JSONDecoder().decode([AnalysisQuestion].self, from: questionsData)) ?? [] }
        set { questionsData = (try? JSONEncoder().encode(newValue)) ?? Data("[]".utf8) }
    }
}
