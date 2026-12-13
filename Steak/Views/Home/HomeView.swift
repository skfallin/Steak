import SwiftUI
import SwiftData

struct HomeView: View {
    let onAddTapped: () -> Void

    var body: some View {
        NavigationStack {
            DiaryList(day: Calendar.current.startOfDay(for: .now), onAddTapped: onAddTapped)
                .toolbar(.hidden, for: .navigationBar)
        }
    }
}

/// The diary of one day: summary cards, then one section per meal with swipeable rows.
private struct DiaryList: View {
    let day: Date
    let onAddTapped: () -> Void

    @Environment(ToastCenter.self) private var toast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Query private var entries: [FoodEntry]
    @Query private var profiles: [UserProfile]

    @State private var persistenceFailure: PersistenceFailure?
    @State private var entryBeingEdited: FoodEntry?
    @State private var isChoosingExport = false
    @State private var sharedImage: ShareImage?
    @State private var exportFailed = false
    @ScaledMetric(relativeTo: .headline) private var exportButtonSize = 44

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

    var body: some View {
        let summary = ShareSummary(entries: entries, date: day, scope: .day, goal: goal)

        List {
            VStack(alignment: .leading, spacing: Layout.xxLarge) {
                dailyHeader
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

            ForEach(summary.sections, id: \.meal) { section in
                Section {
                    ForEach(section.entries) { entry in
                        row(entry)
                    }
                } header: {
                    Label(section.meal.label, systemImage: section.meal.icon)
                        .font(.steak(.headline))
                        .foregroundStyle(Color.steakTint)
                        .textCase(nil)
                        .listRowInsets(EdgeInsets(
                            top: Layout.small, leading: Layout.xLarge + Layout.xSmall,
                            bottom: Layout.xSmall, trailing: Layout.xLarge
                        ))
                }
                .listSectionSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.paper)
        .contentMargins(.bottom, Layout.xxLarge, for: .scrollContent)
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
        }
        .confirmationDialog("Cosa vuoi esportare?", isPresented: $isChoosingExport, titleVisibility: .visible) {
            Button("Tutta la giornata") { export(.day) }
            ForEach(summary.sections, id: \.meal) { section in
                Button(section.meal.label) { export(.meal(section.meal)) }
            }
            Button("Annulla", role: .cancel) {}
        }
        .sheet(item: $sharedImage) { shared in
            ShareSheet(image: shared.image) { sharedImage = nil }
        }
        .alert("Esportazione non riuscita", isPresented: $exportFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Non è stato possibile creare l'immagine. Prova a esportare un solo pasto.")
        }
    }

    // MARK: - Summary

    private var dailyHeader: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("steak.")
                    .font(.steakNumber(.largeTitle))
                    .foregroundStyle(Color.steakTint)
                Text(day.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                    .font(.steak(.subheadline))
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            if !entries.isEmpty {
                Button { isChoosingExport = true } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.headline)
                        .foregroundStyle(Color.steakTint)
                        .frame(width: exportButtonSize, height: exportButtonSize)
                        .steakPanel(radius: exportButtonSize / 2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Esporta come immagine")
            }
        }
    }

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
                Text("Macro")
                    .font(.steak(.title2, weight: .bold))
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
            Text("Pasti di oggi")
                .font(.steak(.title2, weight: .bold))
            Spacer()
            Text(entries.count == 1 ? "1 voce" : "\(entries.count) voci")
                .font(.steak(.caption))
                .foregroundStyle(Theme.muted)
        }
    }

    private var emptyState: some View {
        VStack(spacing: Layout.medium) {
            SteakIllustration().frame(width: 96)
            Text("Oggi non hai registrato niente")
                .font(.steak(.title3, weight: .semibold))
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
        .frame(maxWidth: .infinity)
        .padding(.vertical, Layout.section)
        .padding(.horizontal, Layout.xxLarge)
        .steakPanel(fill: Theme.blush, radius: 20)
    }

    // MARK: - Rows

    private func row(_ entry: FoodEntry) -> some View {
        Button { entryBeingEdited = entry } label: {
            FoodEntryRow(entry: entry)
        }
        .buttonStyle(PressableRowStyle())
        .contentShape(.contextMenuPreview, .rect(cornerRadius: 16))
        .contextMenu {
            Button("Modifica", systemImage: "pencil") { entryBeingEdited = entry }
            Button("Elimina", systemImage: "trash", role: .destructive) { delete(entry) }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button("Elimina", systemImage: "trash", role: .destructive) { delete(entry) }
            Button("Modifica", systemImage: "pencil") { entryBeingEdited = entry }
                .tint(.steakTint)
        }
        .listRowInsets(EdgeInsets(
            top: Layout.xSmall, leading: Layout.xLarge, bottom: Layout.xSmall, trailing: Layout.xLarge
        ))
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    // MARK: - Actions

    private func export(_ scope: ShareScope) {
        let summary = ShareSummary(entries: entries, date: day, scope: scope, goal: goal)
        // A very long card can exceed the GPU texture limit at 3x: retry smaller before giving up.
        for scale in [3.0, 2.0, 1.0] {
            let renderer = ImageRenderer(content: ShareCard(summary: summary))
            renderer.scale = scale
            if let image = renderer.uiImage {
                sharedImage = ShareImage(image: image)
                return
            }
        }
        exportFailed = true
    }

    private func delete(_ entry: FoodEntry) {
        guard let context = entry.modelContext else { return }
        let snapshot = FoodEntrySnapshot(entry)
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
        if failed {
            persistenceFailure = .delete
            return
        }
        // The overlay plays the warning haptic: no sensoryFeedback here.
        toast.show("Eliminato", style: .warning) {
            withAnimation(reduceMotion ? nil : .smooth) {
                context.insert(snapshot.makeEntry())
                do {
                    try context.save()
                } catch {
                    context.rollback()
                    persistenceFailure = .restore
                }
            }
        }
    }
}

private struct PersistenceFailure {
    let title: String
    let message: String

    static let delete = PersistenceFailure(
        title: "Eliminazione non riuscita", message: "L'alimento non è stato eliminato. Riprova."
    )
    static let restore = PersistenceFailure(
        title: "Ripristino non riuscito", message: "L'alimento non è stato ripristinato. Riprova."
    )
}

/// Press feedback for a tappable diary card; Reduce Motion keeps the dim and drops the scale.
private struct PressableRowStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: configuration.isPressed)
    }
}
