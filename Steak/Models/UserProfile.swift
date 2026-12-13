import Foundation
import SwiftData

enum Sex: String, CaseIterable, Identifiable, Codable {
    case male, female
    var id: String { rawValue }

    var label: String {
        switch self {
        case .male: return "Maschio"
        case .female: return "Femmina"
        }
    }
}

enum ActivityLevel: String, CaseIterable, Identifiable, Codable {
    case sedentary, light, moderate, active, veryActive
    var id: String { rawValue }

    var multiplier: Double {
        switch self {
        case .sedentary: return 1.2
        case .light: return 1.375
        case .moderate: return 1.55
        case .active: return 1.725
        case .veryActive: return 1.9
        }
    }

    var label: String {
        switch self {
        case .sedentary: return "Sedentario"
        case .light: return "Poco attivo"
        case .moderate: return "Moderatamente attivo"
        case .active: return "Molto attivo"
        case .veryActive: return "Estremamente attivo"
        }
    }

    var detail: String {
        switch self {
        case .sedentary: return "Lavoro d'ufficio, poco esercizio"
        case .light: return "Allenamento 1\u{2060}–\u{2060}3 giorni a settimana"
        case .moderate: return "Allenamento 3\u{2060}–\u{2060}5 giorni a settimana"
        case .active: return "Allenamento 6\u{2060}–\u{2060}7 giorni a settimana"
        case .veryActive: return "Lavoro fisico o allenamento quotidiano"
        }
    }
}

enum Goal: String, CaseIterable, Identifiable, Codable {
    case lose, maintain, gain
    var id: String { rawValue }

    var dailyDelta: Double {
        switch self {
        case .lose: return -500
        case .maintain: return 0
        case .gain: return +300
        }
    }

    var label: String {
        switch self {
        case .lose: return "Perdere peso"
        case .maintain: return "Mantenere il peso"
        case .gain: return "Aumentare massa"
        }
    }
}

enum UnitsSystem: String, CaseIterable, Identifiable, Codable {
    case metric, imperial
    var id: String { rawValue }

    var label: String {
        switch self {
        case .metric: return "Metrico (kg · cm)"
        case .imperial: return "Imperiale (lb · in)"
        }
    }
}

@Model
final class UserProfile {
    var name: String = ""
    var sexRaw: String = Sex.male.rawValue
    var age: Int = 25
    var heightCm: Double = 175
    var weightKg: Double = 70
    var activityRaw: String = ActivityLevel.moderate.rawValue
    var goalRaw: String = Goal.maintain.rawValue
    var unitsRaw: String = UnitsSystem.metric.rawValue
    var manualCalorieGoal: Int?
    var hasCompletedOnboarding: Bool = false
    var createdAt: Date = Date()

    init() {}

    var sex: Sex {
        get { Sex(rawValue: sexRaw) ?? .male }
        set { sexRaw = newValue.rawValue }
    }
    var activity: ActivityLevel {
        get { ActivityLevel(rawValue: activityRaw) ?? .moderate }
        set { activityRaw = newValue.rawValue }
    }
    var goal: Goal {
        get { Goal(rawValue: goalRaw) ?? .maintain }
        set { goalRaw = newValue.rawValue }
    }
    var units: UnitsSystem {
        get { UnitsSystem(rawValue: unitsRaw) ?? .metric }
        set { unitsRaw = newValue.rawValue }
    }

    var dailyCalorieGoal: Int { manualCalorieGoal ?? CalorieCalculator.dailyTarget(for: self) }
}
