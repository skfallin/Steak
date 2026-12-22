import Foundation

/// How cooked the Home steak is, from the share of the calorie goal already eaten.
enum Doneness: String {
    case raw = "Cruda"
    case rare = "Al sangue"
    case medium = "Media"
    case wellDone = "Ben cotta"
    case burnt = "Bruciata"

    init(progress: Double) {
        self = switch progress {
        case ...0.08: .raw
        case ...0.4: .rare
        case ...0.7: .medium
        case ...1: .wellDone
        default: .burnt
        }
    }

    /// Shader cooking level: 0 raw, 1 browned, above 1.03 it starts to char. Jumps past the goal so "over" is visible at once.
    static func cooking(progress: Double) -> Double {
        progress <= 1 ? pow(max(progress, 0), 0.78) : min(1.4, 1.06 + (progress - 1) * 2)
    }

    /// Zero when the goal or the calories are unusable, so nothing downstream sees NaN.
    static func progress(consumed: Double, goal: Double) -> Double {
        guard consumed.isFinite, goal.isFinite, goal > 0 else { return 0 }
        return max(consumed / goal, 0)
    }
}
