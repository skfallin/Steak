import Foundation
import SwiftData

/// Built against the baseline (pre-analysis) models: writes the store that Verify.swift opens.
@main
struct MigrationSeed {
    static func main() throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        let container = try ModelContainer(for: UserProfile.self, FoodEntry.self, configurations: ModelConfiguration(url: url))
        let context = ModelContext(container)
        let profile = UserProfile()
        profile.name = "Fra"
        profile.hasCompletedOnboarding = true
        context.insert(profile)
        for (name, kcal) in [("Yogurt greco", 130.0), ("Pasta al pomodoro", 520.0), ("Mela", 52.0)] {
            context.insert(FoodEntry(name: name, calories: kcal, protein: 1, carbs: 2, fat: 3, grams: 100, mealType: .lunch))
        }
        try context.save()
        print("Seeded \(url.path)")
    }
}
