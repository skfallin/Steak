import SwiftUI
import SwiftData

struct HomeView: View {
    let onAddTapped: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedDay = Calendar.current.startOfDay(for: .now)
    @State private var lastActive = Date.now
    @State private var isPickingDay = false

    private var isShowingToday: Bool { Calendar.current.isDateInToday(selectedDay) }

    var body: some View {
        NavigationStack {
            DiaryList(day: selectedDay, onAddTapped: onAddTapped)
                .navigationTitle("steak.")
                .navigationBarTitleDisplayMode(.large)
                .navigationSubtitle(DayNavigation.subtitle(for: selectedDay))
                .toolbar {
                    if !isShowingToday {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Oggi") { selectedDay = Calendar.current.startOfDay(for: .now) }
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Scegli il giorno", systemImage: "calendar") { isPickingDay = true }
                            .popover(isPresented: $isPickingDay) { dayPicker }
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                selectedDay = DayNavigation.dayAfterBecomingActive(selected: selectedDay, lastActive: lastActive)
                // Also after .inactive (Control Center, calls): a stale value would pull a browsed day back to today.
                lastActive = .now
            case .background:
                lastActive = .now
            default:
                break
            }
        }
        // Midnight in the foreground: whoever was on "today" moves to the new today.
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: DispatchQueue.main)) { _ in
            selectedDay = DayNavigation.dayAfterBecomingActive(selected: selectedDay, lastActive: .now.addingTimeInterval(-60))
            lastActive = .now
        }
    }

    private var dayPicker: some View {
        DatePicker(
            "Scegli il giorno",
            selection: Binding(
                get: { selectedDay },
                set: {
                    selectedDay = Calendar.current.startOfDay(for: $0)
                    isPickingDay = false
                }
            ),
            in: ...Date.now,
            displayedComponents: .date
        )
        .datePickerStyle(.graphical)
        .labelsHidden()
        .environment(\.locale, Locale(identifier: "it_IT"))
        .padding()
        .frame(minWidth: 320)
        .presentationCompactAdaptation(.popover)
    }
}

/// The diary of one day: summary cards, then one section per meal with swipeable rows.
private struct DiaryList: View {
    let day: Date
    let onAddTapped: () -> Void

    @Environment(ToastCenter.self) private var toast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .headline) private var mealIconWidth: CGFloat = 24

    @Query private var entries: [FoodEntry]
    @Query private var profiles: [UserProfile]

    @State private var persistenceFailure: PersistenceFailure?
    @State private var entryBeingEdited: FoodEntry?
    @State private var exportScope: ShareScope?

    init(day: Date, onAddTapped: @escaping () -> Void) {
        self.day = day
        self.onAddTapped = onAddTapped
        let range = DayNavigation.range(of: day)
        let start = range.lowerBound
        let end = range.upperBound
        _entries = Query(
            filter: #Predicate<FoodEntry> { $0.day >= start && $0.day < end },
            sort: \.createdAt,
            order: .reverse
        )
    }

    private var goal: Int { profiles.first?.dailyCalorieGoal ?? 2000 }
    /// Every entry by meal, pending photo dishes included: only the export leaves those out.
    private var diarySections: [ShareSummary.Section] {
        MealType.allCases.compactMap { meal in
            let mealEntries = entries.filter { $0.mealType == meal }.sorted { $0.createdAt > $1.createdAt }
            return mealEntries.isEmpty ? nil : ShareSummary.Section(meal: meal, entries: mealEntries)
        }
    }
    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        let summary = ShareSummary(entries: entries, date: day, scope: .day, goal: goal)

        List {
            VStack(alignment: .leading, spacing: Layout.xxLarge) {
                PendingDishesCard()
                ringCard(summary)
                macroCard(summary)
                if entries.isEmpty {
                    emptyState
                } else {
                    mealsTitle
                }
            }
            .padding(.horizontal, Layout.xLarge)
            .padding(.top, Layout.large)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            ForEach(diarySections, id: \.meal) { section in
                Section {
                    ForEach(section.entries) { entry in
                        row(entry)
                    }
                } header: {
                    mealHeader(section.meal)
                }
                .listSectionSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.paper)
        .contentMargins(.bottom, Layout.xxLarge, for: .scrollContent)
        // Opaque edge: the collapsed title must not sit on the red ring card.
        .scrollEdgeEffectStyle(.hard, for: .top)
        .alert(
            persistenceFailure?.title ?? "",
            isPresented: Binding(
                get: { persistenceFailure != nil },
                set: { if !$0 { persistenceFailure = nil } }
            ),
            presenting: persistenceFailure
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { failure in
            Text(failure.message)
        }
        .sheet(item: $entryBeingEdited) { entry in
            EditFoodEntrySheet(entry: entry)
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $exportScope) { scope in
            ShareExportSheet(summary: ShareSummary(entries: entries, date: day, scope: scope, goal: goal))
        }
        #if DEBUG
        .task(id: entries.count) { ShareExportDump.run(summary) }
        #endif
        .toolbar {
            if !entries.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Condividi", systemImage: "square.and.arrow.up") {
                        Button("Tutta la giornata", systemImage: "fork.knife") { exportScope = .day }
                        ForEach(summary.sections, id: \.meal) { section in
                            Button(section.meal.label, systemImage: section.meal.icon) { exportScope = .meal(section.meal) }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Summary

    private func ringCard(_ summary: ShareSummary) -> some View {
        VStack(alignment: .leading, spacing: Layout.medium) {
            CalorieRing(consumed: summary.calories, goal: Double(goal))
                .frame(maxWidth: .infinity)
                .frame(height: dynamicTypeSize.isAccessibilitySize ? nil : 218)

            Rectangle().fill(.white.opacity(0.45)).frame(height: 1)

            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Layout.large) { dailyStats(summary) }
                } else {
                    HStack(spacing: Layout.medium) { dailyStats(summary) }
                }
            }
            .foregroundStyle(.white)
        }
        .padding(Layout.xLarge)
        .steakPanel(fill: .steakAccent, radius: 28, raised: true)
    }

    private func dailyStats(_ summary: ShareSummary) -> some View {
        Group {
            statLine(label: "Assunte", value: summary.calories)
            statLine(label: "Obiettivo", value: Double(goal))
        }
    }

    private func statLine(label: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.steak(.subheadline))
                .foregroundStyle(.white.opacity(0.85))
            Text("\(value.kcalText) kcal")
                .font(.steakNumber(.title3).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText(value: value))
                .animation(reduceMotion ? nil : .smooth, value: value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func macroCard(_ summary: ShareSummary) -> some View {
        let targets = CalorieCalculator.macroTargets(totalCalories: goal)

        return VStack(alignment: .leading, spacing: Layout.large) {
            HStack(alignment: .center) {
                SectionHeader("Macro")
                Spacer()
                if !dynamicTypeSize.isAccessibilitySize {
                    SteakIllustration()
                        .frame(width: 56)
                        .rotationEffect(.degrees(12))
                }
            }

            VStack(spacing: Layout.medium) {
                MacroBar(label: "Proteine", value: summary.protein, target: targets.protein, color: Theme.proteinColor)
                MacroBar(label: "Carboidrati", value: summary.carbs, target: targets.carbs, color: Theme.carbsColor)
                MacroBar(label: "Grassi", value: summary.fat, target: targets.fat, color: Theme.fatColor)
            }
        }
        .padding(Layout.xLarge)
        .steakPanel(radius: 20)
    }

    private var mealsTitle: some View {
        HStack(alignment: .firstTextBaseline) {
            SectionHeader(isToday ? "Pasti di oggi" : "Pasti")
            Spacer()
            Text(entries.count == 1 ? "1 voce" : "\(entries.count) voci")
                .font(.steak(.caption))
                .foregroundStyle(Theme.muted)
        }
    }

    private var emptyState: some View {
        VStack(spacing: Layout.medium) {
            SteakIllustration().frame(width: 96)
            Text(isToday ? "Oggi non hai registrato niente" : "Nessun alimento registrato")
                .font(.steak(.title3, weight: .semibold))
                .multilineTextAlignment(.center)
            // Adds always go to today: on another day the prompt and button would mislead.
            if isToday {
                Text("Scansiona un codice a barre o cerca un alimento per iniziare.")
                    .font(.steak(.subheadline))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                Button(action: onAddTapped) {
                    Label("Aggiungi alimento", systemImage: "plus")
                        .font(.steak(.subheadline, weight: .semibold))
                }
                .buttonStyle(SteakButtonStyle())
                .tint(.steakTint)
                .padding(.top, Layout.small)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Layout.section)
        .padding(.horizontal, Layout.xxLarge)
        .steakPanel(fill: Theme.blush, radius: 20)
    }

    /// Pinned header: opaque and full width so rows scrolling under it stay hidden.
    private func mealHeader(_ meal: MealType) -> some View {
        HStack(spacing: Layout.small) {
            Image(systemName: meal.icon)
                .frame(width: mealIconWidth)
                .accessibilityHidden(true)
            Text(meal.label)
                .textCase(nil)
        }
        .font(.steak(.headline))
        .foregroundStyle(Color.steakTint)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, Layout.xLarge + Layout.xSmall)
        .padding(.trailing, Layout.xLarge)
        .padding(.top, Layout.small)
        .padding(.bottom, Layout.xSmall)
        .background(Theme.paper)
        .listRowInsets(EdgeInsets())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(meal.label)
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Rows

    private func row(_ entry: FoodEntry) -> some View {
        // The clear row background and the opaque card hide the system highlight, so the row gives its own press feedback.
        Button { open(entry) } label: {
            Group {
                if let status = entry.analysis?.status {
                    FoodEntryRow(entry: entry, accessibilityStatus: AnalysisStatusBadge.accessibilityStatus(status)) {
                        AnalysisStatusBadge(status: status)
                    }
                } else {
                    FoodEntryRow(entry: entry)
                }
            }
            .foregroundStyle(Theme.ink) // keeps the row from taking the tint
        }
        .buttonStyle(PressableRowStyle())
        .contentShape(.contextMenuPreview, .rect(cornerRadius: 16))
        .contextMenu {
            Button("Modifica", systemImage: "pencil") { open(entry) }
            Button("Elimina", systemImage: "trash", role: .destructive) { delete(entry) }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button("Elimina", systemImage: "trash", role: .destructive) { delete(entry) }
            Button("Modifica", systemImage: "pencil") { open(entry) }
                .tint(.gray) // steakTint reads as the same red as Elimina
        }
        .listRowInsets(EdgeInsets(
            top: Layout.xSmall, leading: Layout.xLarge, bottom: Layout.xSmall, trailing: Layout.xLarge
        ))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    // MARK: - Actions

    /// Photo entries open their review; the others the plain edit sheet.
    private func open(_ entry: FoodEntry) {
        if entry.origin == .photoAI, let analysis = entry.analysis {
            AnalysisEngine.shared.route = .review(analysis.id)
        } else {
            entryBeingEdited = entry
        }
    }

    private func delete(_ entry: FoodEntry) {
        if !FoodEntryDeletion.delete(entry, toast: toast, reduceMotion: reduceMotion) {
            persistenceFailure = .delete
        }
    }
}

/// The one delete path for a diary entry (diary rows and the dish review): undo toast, engine cancel, photo cleanup.
@MainActor
enum FoodEntryDeletion {
    /// False when the save failed and nothing was deleted.
    static func delete(_ entry: FoodEntry, toast: ToastCenter, reduceMotion: Bool) -> Bool {
        guard let context = entry.modelContext else { return true } // already gone
        let snapshot = FoodEntrySnapshot(entry)
        let photoFilename = snapshot.analysis?.photoFilename
        let failed = withAnimation(reduceMotion ? nil : .smooth) {
            context.delete(entry)
            do {
                try context.save()
                return false
            } catch {
                context.rollback()
                return true
            }
        }
        if failed { return false }
        if let analysisID = snapshot.analysis?.id {
            AnalysisEngine.shared.cancel(analysisID: analysisID)
            AnalysisNotifications.remove(analysisID: analysisID)
        }
        // The overlay plays the warning haptic: no sensoryFeedback here.
        // VoiceOver users need time to reach "Annulla".
        // The photo outlives the entry until the undo window closes: the snapshot points at the same file.
        toast.show("Eliminato", style: .warning, undo: {
            withAnimation(reduceMotion ? nil : .smooth) {
                let restored = snapshot.makeEntry()
                if let analysis = restored.analysis, analysis.status == .analyzing { analysis.status = .queued }
                context.insert(restored)
                do {
                    try context.save()
                    if restored.analysis?.status == .queued { AnalysisEngine.shared.pump() }
                } catch {
                    context.rollback()
                    if let photoFilename { DishPhotoStore.delete(photoFilename) } // the entry is gone for good
                    toast.show("Ripristino non riuscito", style: .warning)
                }
            }
        }, duration: ToastCenter.undoDuration, onExpire: {
            if let photoFilename { DishPhotoStore.delete(photoFilename) }
        })
        return true
    }
}

private struct PersistenceFailure {
    let title: String
    let message: String

    static let delete = PersistenceFailure(
        title: "Eliminazione non riuscita", message: "L'alimento non è stato eliminato. Riprova."
    )
}
