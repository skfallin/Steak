import Foundation
import SwiftData

/// Built against the current models: opens the baseline store, which SwiftData must migrate in place.
@main
struct MigrationVerify {
    static func main() throws {
        let url = URL(fileURLWithPath: CommandLine.arguments[1])
        let container = try ModelContainer(for: UserProfile.self, FoodEntry.self, DishAnalysis.self, configurations: ModelConfiguration(url: url))
        let context = ModelContext(container)
        let profiles = try context.fetch(FetchDescriptor<UserProfile>())
        precondition(profiles.count == 1 && profiles[0].name == "Fra" && profiles[0].hasCompletedOnboarding)
        let entries = try context.fetch(FetchDescriptor<FoodEntry>(sortBy: [SortDescriptor(\.name)]))
        precondition(entries.map(\.name) == ["Mela", "Pasta al pomodoro", "Yogurt greco"], "\(entries.map(\.name))")
        precondition(entries.map(\.calories) == [52, 520, 130])
        precondition(entries.allSatisfy { $0.originRaw == nil && $0.origin == nil && $0.analysis == nil })
        precondition(try! context.fetchCount(FetchDescriptor<DishAnalysis>()) == 0)

        // The migrated store must accept the new model and relationship.
        let entry = entries[0]
        entry.origin = .photoAI
        entry.analysis = DishAnalysis(photoFilename: "migrated.jpg")
        try context.save()
        precondition(try! context.fetchCount(FetchDescriptor<DishAnalysis>()) == 1)
        print("Migration check passed")
    }
}
