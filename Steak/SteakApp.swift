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
    @Bindable private var engine = AnalysisEngine.shared
    #if DEBUG
    @Environment(\.modelContext) private var modelContext
    #endif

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
        .sensoryFeedback(.selection, trigger: selection)
        .overlay(alignment: .bottom) {
            // Sits above the floating tab bar; only the capsule itself takes touches.
            ToastOverlay().padding(.bottom, 72)
        }
        .sheet(item: $engine.route) { route in
            DishReviewSheet(analysisID: route.id)
        }
        .environment(toasts)
        #if DEBUG
        .task { await PhotoUITestSeed.runIfRequested(in: modelContext, engine: engine) }
        #endif
    }
}

#if DEBUG
/// DEBUG-only: `-uitest-seed-photos` adds one photo dish per analysis state to today's diary;
/// `-uitest-review <low|medium|detail|failed|analyzing|confirmed>` then opens that dish's review.
@MainActor enum PhotoUITestSeed {
    static func runIfRequested(in context: ModelContext, engine: AnalysisEngine) async {
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("-uitest-seed-photos") else { return }
        // After the engine's launch recovery, which would requeue the seeded "analyzing" dish (and fail it: no provider).
        try? await Task.sleep(for: .seconds(1))

        func ingredient(_ name: String, _ state: String, _ grams: Double, _ kcal: Double, _ p: Double, _ c: Double, _ f: Double) -> AnalysisIngredient {
            AnalysisIngredient(id: name, name: name, state: state, grams: grams, kcalPer100g: kcal, proteinPer100g: p, carbsPer100g: c, fatPer100g: f, isManual: false)
        }
        let dishes: [(key: String, name: String, status: AnalysisStatus, confidence: AnalysisConfidence?, color: UIColor, meal: MealType)] = [
            ("low", "Pasta al ragù", .toConfirm, .low, .systemOrange, .lunch),
            ("medium", "Pollo con patate al forno", .toConfirm, .medium, .systemBrown, .dinner),
            ("detail", "Panino farcito", .needsDetail, nil, .systemYellow, .lunch),
            ("failed", "Foto del piatto", .failed, nil, .systemGray, .snack),
            ("analyzing", "Foto del piatto", .analyzing, nil, .systemGreen, .snack),
            ("confirmed", "Insalata di riso", .confirmed, .high, .systemTeal, .lunch),
        ]

        // Idempotent: the same fixed ids replace last launch's dishes.
        let ids = dishes.indices.map { UUID(uuidString: "00000000-0000-0000-0000-00000000000\($0 + 1)")! }
        let existing = (try? context.fetch(FetchDescriptor<DishAnalysis>())) ?? []
        for analysis in existing where ids.contains(analysis.id) {
            if let entry = analysis.entry { context.delete(entry) }
            context.delete(analysis)
        }
        try? context.save()

        for (dish, id) in zip(dishes, ids) {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 450)).image { ctx in
                dish.color.setFill()
                ctx.fill(CGRect(x: 0, y: 0, width: 600, height: 450))
                UIColor.white.withAlphaComponent(0.85).setFill()
                ctx.cgContext.fillEllipse(in: CGRect(x: 150, y: 75, width: 300, height: 300))
            }
            guard let jpeg = image.jpegData(compressionQuality: 0.8),
                  let filename = try? DishPhotoStore.save(jpeg, id: id) else { continue }

            let entry = FoodEntry(name: dish.name, calories: 0, protein: 0, carbs: 0, fat: 0, grams: 0, mealType: dish.meal, origin: .photoAI)
            let analysis = DishAnalysis(id: id, photoFilename: filename, status: dish.status)
            analysis.confidence = dish.confidence
            switch dish.key {
            case "low":
                analysis.confidenceReason = "La quantità di sugo è difficile da stimare dalla foto."
                analysis.ingredients = [
                    ingredient("Pasta", "cotta", 180, 158, 5.8, 31, 0.9),
                    ingredient("Ragù di carne", "cotto", 90, 140, 9, 4, 10),
                    ingredient("Parmigiano", "grattugiato", 10, 392, 33, 0, 28),
                ]
            case "medium":
                analysis.ingredients = [
                    ingredient("Petto di pollo", "arrosto", 150, 165, 31, 0, 3.6),
                    ingredient("Patate", "al forno", 200, 93, 2.5, 21, 0.1),
                    ingredient("Olio d'oliva", "", 10, 884, 0, 0, 100),
                ]
            case "confirmed":
                analysis.ingredients = [ingredient("Insalata di riso", "", 250, 160, 4, 25, 5)]
            case "detail":
                analysis.questions = [
                    AnalysisQuestion(id: "q1", text: "Che tipo di affettato c'è nel panino?", suggestions: ["Prosciutto crudo", "Prosciutto cotto", "Salame", "Mortadella"]),
                    AnalysisQuestion(id: "q2", text: "C'è del formaggio?", suggestions: ["Sì", "No"]),
                ]
            case "failed":
                analysis.lastErrorCode = AnalysisError.notConfigured.code
            default:
                break
            }
            entry.applyTotals(analysis.ingredients.totals)
            entry.analysis = analysis
            context.insert(entry)
        }
        try? context.save()

        if let index = args.firstIndex(of: "-uitest-review"), args.indices.contains(index + 1),
           let dish = dishes.firstIndex(where: { $0.key == args[index + 1] }) {
            engine.autoOpen(ids[dish])
        }
    }
}
#endif
