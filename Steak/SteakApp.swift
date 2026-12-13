import SwiftUI
import SwiftData

/// Single app-wide container, shared by the UI and the background analysis engine.
enum SteakStore {
    static let shared: ModelContainer = {
        do {
            return try ModelContainer(for: UserProfile.self, FoodEntry.self, DishAnalysis.self)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }()
}

@main
struct SteakApp: App {
    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    @Environment(\.scenePhase) private var scenePhase
    let container = SteakStore.shared

    init() {
        AppFonts.register()
        // Navigation bar titles are UIKit-drawn and ignore SwiftUI fonts.
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: AppFonts.uiFont(.largeTitle, weight: 700)]
        // Fixed 17 pt like the system inline title: a scaled one truncates between the bar buttons at accessibility sizes.
        UINavigationBar.appearance().titleTextAttributes = [.font: AppFonts.uiFont(.headline, weight: 600).withSize(17)]
        AnalysisEngine.shared.start()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .modelContainer(container)
                .tint(.steakTint)
                .preferredColorScheme(appearance.colorScheme)
                .foregroundStyle(Theme.ink)
                .font(.steak(.body))
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { AnalysisEngine.shared.sceneBecameActive() }
        }
        // Wakes the app to collect uploads that finished while it was suspended or terminated.
        .backgroundTask(.urlSession(AnalysisEngine.sessionIdentifier)) {
            await AnalysisEngine.shared.handleBackgroundEvents()
        }
    }
}

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]
    @State private var didSeed = false

    private var profile: UserProfile? { profiles.first }

    var body: some View {
        Group {
            if let profile, profile.hasCompletedOnboarding {
                MainTabView(profile: profile)
                    .transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
                #if DEBUG
                    .onAppear { seedUITestDataIfRequested() }
                #endif
            }
        }
        .animation(.smooth, value: profile?.hasCompletedOnboarding)
    }

    #if DEBUG
    /// DEBUG-only: `-uitest-seed` skips onboarding with sample data.
    private func seedUITestDataIfRequested() {
        guard !didSeed,
              ProcessInfo.processInfo.arguments.contains("-uitest-seed"),
              profiles.isEmpty else { return }
        didSeed = true

        let profile = UserProfile()
        profile.name = "Fra"
        profile.sex = .male
        profile.age = 30
        profile.heightCm = 180
        profile.weightKg = 75
        profile.activity = .moderate
        profile.goal = .maintain
        profile.hasCompletedOnboarding = true
        modelContext.insert(profile)

        let samples: [(String, String, Double, Double, Double, Double, MealType)] = [
            ("Greek Yogurt", "Chobani", 130, 16, 6, 3, .breakfast),
            ("Chicken Bowl", "Chipotle", 630, 55, 65, 18, .lunch),
            ("Nutella", "Ferrero", 269, 5, 29, 15, .snack),
        ]
        for (name, brand, kcal, p, c, f, meal) in samples {
            modelContext.insert(FoodEntry(
                name: name, brand: brand, barcode: nil,
                calories: kcal, protein: p, carbs: c, fat: f,
                grams: 100, mealType: meal
            ))
        }
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            assertionFailure("Failed to seed UI test data: \(error.localizedDescription)")
        }
    }
    #endif
}

enum AppTab: Hashable {
    case home, add, profile
}

struct MainTabView: View {
    let profile: UserProfile
    @State private var selection: AppTab = MainTabView.initialTab()
    @State private var toasts = ToastCenter()

    private static func initialTab() -> AppTab {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uitest-tab-add") { return .add }
        if args.contains("-uitest-tab-profile") { return .profile }
        #endif
        return .home
    }

    var body: some View {
        TabView(selection: $selection) {
            Tab("Diario", systemImage: "fork.knife", value: AppTab.home) {
                HomeView(onAddTapped: { selection = .add })
            }

            Tab("Aggiungi", systemImage: "plus", value: AppTab.add) {
                AddView(onPhotoSubmitted: { selection = .home })
            }

            Tab("Profilo", systemImage: "person.crop.circle", value: AppTab.profile) {
                ProfileView()
            }
        }
        .tint(.steakTint)
        .overlay(alignment: .bottom) {
            // Sits above the floating tab bar; only the capsule itself takes touches.
            ToastOverlay().padding(.bottom, 72)
        }
        .environment(toasts)
    }
}
