import SwiftUI
import SwiftData

struct HomeView: View {
    let onAddTapped: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var persistenceError: String?
    @State private var openEntryID: UUID?
    @State private var entryBeingEdited: FoodEntry?
    @State private var isChoosingExport = false
    @State private var sharedImage: ShareImage?
    @State private var exportFailed = false
    @ScaledMetric(relativeTo: .headline) private var exportButtonSize = 44

    @Query(sort: \FoodEntry.createdAt, order: .reverse)
    private var allEntries: [FoodEntry]

    @Query private var profiles: [UserProfile]

    private var profile: UserProfile? { profiles.first }

    private var todayEntries: [FoodEntry] {
        allEntries.filter { Calendar.current.isDateInToday($0.day) }
    }

    private var consumed: Double {
        finiteSum(todayEntries.map(\.calories))
    }

    private var totals: (protein: Double, carbs: Double, fat: Double) {
        (
            finiteSum(todayEntries.map(\.protein)),
            finiteSum(todayEntries.map(\.carbs)),
            finiteSum(todayEntries.map(\.fat))
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtmosphericBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: Layout.xxLarge) {
                        dailyHeader
                        ringCard
                        macroCard
                        mealsSection
                    }
                    .padding(.horizontal, Layout.xLarge)
                    .padding(.top, Layout.large)
                    .padding(.bottom, Layout.xxLarge)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .alert("Eliminazione non riuscita", isPresented: Binding(
            get: { persistenceError != nil },
            set: { if !$0 { persistenceError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(persistenceError ?? "L'alimento non è stato eliminato. Riprova.")
        }
        .sheet(item: $entryBeingEdited) { entry in
            EditFoodEntrySheet(entry: entry)
        }
        .confirmationDialog("Cosa vuoi esportare?", isPresented: $isChoosingExport, titleVisibility: .visible) {
            Button("Tutta la giornata") { export(.day) }
            ForEach(MealType.allCases.filter { meal in todayEntries.contains { $0.mealType == meal } }) { meal in
                Button(meal.label) { export(.meal(meal)) }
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

    private var dailyHeader: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("steak.")
                    .font(.steakNumber(.largeTitle))
                    .foregroundStyle(Color.steakTint)
                Text(Date.now.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                    .font(.steak(.subheadline))
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            if !todayEntries.isEmpty {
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
            if !dynamicTypeSize.isAccessibilitySize {
                SteakIllustration()
                    .frame(width: 78)
                    .rotationEffect(.degrees(12))
            }
        }
    }

    private var ringCard: some View {
        VStack(alignment: .leading, spacing: Layout.medium) {
            CalorieRing(consumed: consumed, goal: Double(profile?.dailyCalorieGoal ?? 2000))
                .frame(maxWidth: .infinity)
                .frame(height: dynamicTypeSize.isAccessibilitySize ? nil : 218)

            Rectangle().fill(.white.opacity(0.45)).frame(height: 1)

            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Layout.large) { dailyStats }
                } else {
                    HStack(spacing: Layout.medium) { dailyStats }
                }
            }
            .foregroundStyle(.white)
        }
        .padding(Layout.xLarge)
        .steakPanel(fill: .steakAccent, radius: 28, raised: true)
    }

    private var dailyStats: some View {
        Group {
            statLine(label: "Assunte", value: consumed.kcalText)
            statLine(label: "Obiettivo", value: Double(profile?.dailyCalorieGoal ?? 2000).kcalText)
        }
    }

    private func statLine(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.steak(.subheadline))
                .foregroundStyle(.white.opacity(0.85))
            Text("\(value) kcal")
                .font(.steakNumber(.title3).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var macroCard: some View {
        let goal = profile?.dailyCalorieGoal ?? 2000
        let targets = CalorieCalculator.macroTargets(totalCalories: goal)
        let t = totals

        return VStack(alignment: .leading, spacing: Layout.large) {
            Text("Macro")
                .font(.steak(.title2, weight: .bold))

            VStack(spacing: Layout.medium) {
                MacroBar(label: "Proteine", value: t.protein, target: targets.protein, color: Theme.proteinColor)
                MacroBar(label: "Carboidrati", value: t.carbs, target: targets.carbs, color: Theme.carbsColor)
                MacroBar(label: "Grassi", value: t.fat, target: targets.fat, color: Theme.fatColor)
            }
        }
        .padding(Layout.xLarge)
        .steakPanel(radius: 20)
    }

    private var mealsSection: some View {
        VStack(alignment: .leading, spacing: Layout.large) {
            HStack(alignment: .firstTextBaseline) {
                Text("Pasti di oggi")
                    .font(.steak(.title2, weight: .bold))
                Spacer()
                if !todayEntries.isEmpty {
                    Text(todayEntries.count == 1 ? "1 voce" : "\(todayEntries.count) voci")
                        .font(.steak(.caption))
                        .foregroundStyle(Theme.muted)
                }
            }

            if todayEntries.isEmpty {
                emptyState
            } else {
                ForEach(MealType.allCases, id: \.self) { meal in
                    let entries = todayEntries.filter { $0.mealType == meal }
                        .sorted { $0.createdAt > $1.createdAt }
                    if !entries.isEmpty {
                        mealGroup(meal, entries: entries)
                    }
                }
            }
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

    private func mealGroup(_ meal: MealType, entries: [FoodEntry]) -> some View {
        VStack(alignment: .leading, spacing: Layout.small) {
            Label(meal.label, systemImage: meal.icon)
                .font(.steak(.headline))
                .foregroundStyle(Color.steakTint)
                .padding(.leading, 4)

            VStack(spacing: Layout.small) {
                ForEach(entries) { entry in
                    entryRow(entry)
                }
            }
        }
    }

    private func entryRow(_ entry: FoodEntry) -> some View {
        FoodEntrySwipeRow(
            isOpen: openEntryID == entry.id,
            onOpen: { openEntryID = entry.id },
            onClose: { openEntryID = nil },
            onEdit: {
                openEntryID = nil
                entryBeingEdited = entry
            },
            onDelete: {
                openEntryID = nil
                delete(entry)
            }
        ) {
            entryCard(entry)
        }
    }

    private func entryCard(_ entry: FoodEntry) -> some View {
        HStack(spacing: Layout.medium) {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name)
                    .font(.steak(.body))
                    .lineLimit(1)
                if !entry.brand.isEmpty {
                    Text(entry.brand)
                        .font(.steak(.caption))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                Text(entry.portionText)
                    .font(.steak(.caption).monospacedDigit())
                    .foregroundStyle(Theme.muted)
            }
            Spacer()
            Text("\(entry.calories.kcalText)")
                .font(.steakNumber(.headline, weight: .semibold).monospacedDigit())
            Text("kcal")
                .font(.steak(.caption2))
                .foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, Layout.large)
        .padding(.vertical, Layout.medium)
        .steakPanel(radius: 16)
    }

    private func export(_ scope: ShareScope) {
        let summary = ShareSummary(
            entries: todayEntries, date: .now, scope: scope, goal: profile?.dailyCalorieGoal ?? 2000
        )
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
        context.delete(entry)
        do {
            try context.save()
        } catch {
            context.rollback()
            persistenceError = "L'alimento non è stato eliminato. Riprova."
        }
    }
}

private struct FoodEntrySwipeRow<Content: View>: View {
    private let revealWidth: CGFloat = 144

    let isOpen: Bool
    let onOpen: () -> Void
    let onClose: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var dragOffset: CGFloat = 0
    @State private var isHorizontalDrag: Bool?

    private var cardOffset: CGFloat {
        isHorizontalDrag == true ? dragOffset : (isOpen ? -revealWidth : 0)
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            actionButtons

            content()
                .offset(x: cardOffset)
                .accessibilityAction(named: Text("Modifica")) {
                    onEdit()
                }
                .accessibilityAction(named: Text("Elimina")) {
                    onDelete()
                }
                .simultaneousGesture(swipeGesture)
        }
        .frame(maxWidth: .infinity)
        .clipped()
        .animation(.snappy, value: isOpen)
    }

    private var actionButtons: some View {
        HStack(spacing: 8) {
            actionButton(
                title: "Modifica",
                icon: "pencil",
                color: .steakTint,
                action: onEdit
            )
            actionButton(
                title: "Elimina",
                icon: "trash",
                color: .red,
                action: onDelete
            )
        }
        .frame(width: revealWidth, alignment: .trailing)
        .allowsHitTesting(isOpen)
        .accessibilityHidden(!isOpen)
    }

    private func actionButton(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.bold))
                Text(title)
                    .font(.steak(.caption2, weight: .semibold))
            }
            .frame(width: 68, height: 48)
            .background(color.opacity(0.28), in: .rect(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .foregroundStyle(color)
        .accessibilityLabel(title)
        .accessibilityHint("\(title) questa voce")
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                if isHorizontalDrag == nil {
                    let horizontal = abs(value.translation.width)
                    let vertical = abs(value.translation.height)
                    if horizontal > 4 || vertical > 4 {
                        isHorizontalDrag = horizontal > vertical
                    }
                }

                guard isHorizontalDrag == true else { return }
                let initialOffset = isOpen ? -revealWidth : 0
                dragOffset = min(0, max(-revealWidth, initialOffset + value.translation.width))
            }
            .onEnded { value in
                defer {
                    isHorizontalDrag = nil
                    dragOffset = 0
                }

                guard isHorizontalDrag == true else { return }
                let initialOffset = isOpen ? -revealWidth : 0
                let predictedOffset = min(
                    0,
                    max(-revealWidth, initialOffset + value.predictedEndTranslation.width)
                )
                if predictedOffset < -revealWidth / 2 {
                    onOpen()
                } else {
                    onClose()
                }
            }
    }
}
