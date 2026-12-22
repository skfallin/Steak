import SwiftUI
import SwiftData

/// Review of a photo analysis, by state: progress while it runs, questions, confirmation with editable grams, or the error.
/// Presented only by `MainTabView` from `AnalysisEngine.route`.
struct DishReviewSheet: View {
    let analysisID: UUID

    @Query private var matches: [DishAnalysis]
    @Environment(\.dismiss) private var dismiss

    init(analysisID: UUID) {
        self.analysisID = analysisID
        _matches = Query(filter: #Predicate<DishAnalysis> { $0.id == analysisID })
    }

    var body: some View {
        NavigationStack {
            // The route can outlive its analysis (deleted, or a stale notification): an empty state, never a crash.
            if let analysis = matches.first, let entry = analysis.entry {
                switch analysis.status {
                case .queued, .analyzing:
                    AnalyzingReview(analysis: analysis)
                case .needsDetail:
                    QuestionsReview(analysis: analysis, entry: entry)
                case .toConfirm, .confirmed:
                    // A new result (after a correction) starts from fresh local edits.
                    ConfirmReview(analysis: analysis, entry: entry)
                        .id(analysis.ingredientsData)
                case .failed:
                    FailedReview(analysis: analysis, entry: entry)
                }
            } else {
                ContentUnavailableView("Piatto non disponibile", systemImage: "fork.knife", description: Text("Questo piatto non c'è più nel diario."))
                    .background(Theme.paper)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Fine") { dismiss() }
                                .navBarButtonTextSize()
                        }
                    }
            }
        }
    }
}

// MARK: - Analyzing

private struct AnalyzingReview: View {
    let analysis: DishAnalysis
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Form {
            DishPhotoRow(filename: analysis.photoFilename)
            Section {
                HStack(spacing: Layout.medium) {
                    ProgressView()
                    // The title already names the state.
                    Text("Ti avviso appena la stima è pronta.")
                        .font(.steak(.body))
                }
                .accessibilityElement(children: .combine)
            }
            .listRowBackground(Theme.surface)
        }
        .steakForm()
        .navigationTitle(AnalysisStatusBadge.label(analysis.status))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Nothing to act on until the result arrives.
            ToolbarItem(placement: .cancellationAction) {
                Button("Fine") { dismiss() }
                    .navBarButtonTextSize()
            }
        }
    }
}

// MARK: - Questions

private struct QuestionsReview: View {
    let analysis: DishAnalysis
    let entry: FoodEntry

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let questions: [AnalysisQuestion]
    @State private var chosen: [String?]
    @State private var typed: [String]
    @FocusState private var focusedQuestion: Int?

    init(analysis: DishAnalysis, entry: FoodEntry) {
        self.analysis = analysis
        self.entry = entry
        let questions = analysis.questions
        self.questions = questions
        _chosen = State(initialValue: Array(repeating: nil, count: questions.count))
        _typed = State(initialValue: Array(repeating: "", count: questions.count))
    }

    /// Typed text wins over a tapped suggestion.
    private func answer(_ index: Int) -> String? {
        let text = typed[index].trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? chosen[index] : text
    }

    private var correction: String {
        questions.indices.compactMap { i in
            answer(i).map { "Domanda: \(questions[i].text) — Risposta: \($0)" }
        }
        .joined(separator: "\n")
    }

    private var isDirty: Bool { questions.indices.contains { answer($0) != nil } }

    var body: some View {
        Form {
            DishPhotoRow(filename: analysis.photoFilename, isCompact: true)
            Section {
                Text(entry.name)
                    .font(.steak(.title3, weight: .semibold))
            }
            .listRowBackground(Theme.surface)

            // By index: question ids come from the model and may repeat or be empty.
            ForEach(questions.indices, id: \.self) { i in
                Section {
                    Text(questions[i].text)
                        .font(.steak(.headline))
                    if !questions[i].suggestions.isEmpty {
                        FlowLayout(spacing: Layout.small) {
                            ForEach(questions[i].suggestions.indices, id: \.self) { s in
                                let suggestion = questions[i].suggestions[s]
                                SelectableChip(title: suggestion, isOn: chosen[i] == suggestion) {
                                    chosen[i] = chosen[i] == suggestion ? nil : suggestion
                                    typed[i] = ""
                                }
                            }
                        }
                        .padding(.vertical, Layout.xSmall)
                        .sensoryFeedback(.selection, trigger: chosen[i])
                    }
                    TextField("Scrivi una risposta", text: $typed[i], axis: .vertical)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2...6 : 1...4)
                        .focused($focusedQuestion, equals: i)
                        .accessibilityLabel("Risposta")
                        .onChange(of: typed[i]) { _, text in
                            if !text.isEmpty { chosen[i] = nil } // one answer per question
                        }
                }
                .listRowBackground(Theme.surface)
            }
        }
        .steakForm()
        .scrollDismissesKeyboard(.interactively)
        .safeAreaPadding(.bottom, Layout.keyboardToolbarClearance)
        .navigationTitle("Serve un dettaglio")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                CancelButton(isDirty: isDirty) { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Invia") { send() }
                    .font(.steak(.body, weight: .semibold))
                    .navBarButtonTextSize()
                    // The root ink foreground style turns off the system's disabled dimming.
                    .foregroundStyle(Theme.ink.opacity(isDirty ? 1 : 0.35))
                    .disabled(!isDirty)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fine") { focusedQuestion = nil }
            }
        }
        .interactiveDismissDisabled(isDirty)
    }

    private func send() {
        guard isDirty else { return }
        AnalysisEngine.shared.requestRevision(analysis, correction: correction)
        Haptics.success()
        dismiss()
    }
}

// MARK: - Confirm

private struct ConfirmReview: View {
    let analysis: DishAnalysis
    let entry: FoodEntry

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(ToastCenter.self) private var toast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let original: [AnalysisIngredient]
    private let originalMeal: MealType
    // Local until "Conferma" or "Aggiorna stima": closing the sheet throws them away.
    @State private var ingredients: [AnalysisIngredient]
    @State private var gramsTexts: [String]
    @State private var meal: MealType
    @State private var isCorrecting = false
    @State private var correctionText = ""
    @State private var gramsEdits = 0
    @State private var saveError = false
    @FocusState private var focus: Field?

    private enum Field: Hashable { case grams(Int), correction }

    init(analysis: DishAnalysis, entry: FoodEntry) {
        self.analysis = analysis
        self.entry = entry
        let ingredients = analysis.ingredients
        original = ingredients
        originalMeal = entry.mealType
        _ingredients = State(initialValue: ingredients)
        _gramsTexts = State(initialValue: ingredients.map(\.grams.inputText))
        _meal = State(initialValue: entry.mealType)
    }

    private var totals: NutritionTotals { ingredients.totals }
    private var isConfirmed: Bool { analysis.status == .confirmed }
    private var hasEdits: Bool { ingredients != original || meal != originalMeal }
    private var isDirty: Bool { hasEdits || !correctionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func isValidGrams(_ text: String) -> Bool {
        guard let grams = Units.parseDecimal(text) else { return false }
        return grams.isFinite && grams >= 0 && grams <= NutritionSafety.maximumPortionGrams
    }

    /// Never from an empty (or undecodable) ingredient list, and only with every quantity readable.
    private var canApply: Bool {
        !ingredients.isEmpty
            && gramsTexts.allSatisfy(isValidGrams)
            && NutritionSafety.isValidServingGrams(totals.grams)
            && NutritionSafety.isValidTotals(calories: totals.kcal, protein: totals.protein, carbs: totals.carbs, fat: totals.fat)
    }

    private var canConfirm: Bool { canApply && (!isConfirmed || hasEdits) }

    private var confidenceLevel: String? {
        switch analysis.confidence {
        case .high: "alta"
        case .medium: "media"
        case .low: "bassa"
        case nil: nil
        }
    }

    /// A correction that could not be applied: the estimate is back to confirm, the reason shown under it.
    private var revisionError: AnalysisError? {
        guard analysis.status == .toConfirm else { return nil }
        return analysis.lastErrorCode.flatMap(AnalysisError.init(code:))
    }

    var body: some View {
        ScrollViewReader { proxy in
            Form {
                DishPhotoRow(filename: analysis.photoFilename)
                Section {
                    summary
                } footer: {
                    if let revisionError {
                        Label("Stima non aggiornata. \(revisionError.userMessage)", systemImage: "exclamationmark.triangle.fill")
                            .font(.steak(.footnote))
                            .foregroundStyle(Color.steakTint)
                    }
                }
                .listRowBackground(Theme.surface)

                Section("Ingredienti") {
                    if ingredients.isEmpty {
                        Text("Nessun ingrediente leggibile. Descrivi il piatto con «No, c'è qualche problema».")
                            .font(.steak(.subheadline))
                            .foregroundStyle(Theme.muted)
                    }
                    // By index: ingredient ids come from the model and may repeat.
                    ForEach(ingredients.indices, id: \.self) { i in
                        let macros = ingredientMacros(i)
                        VStack(alignment: .leading, spacing: Layout.xSmall) {
                            NumericField(ingredientLabel(i), text: gramsBinding(i), suffix: "g", spokenUnit: "grammi", spokenDetail: macros?.spoken ?? "")
                                .focused($focus, equals: .grams(i))
                            macros?.text
                                .font(.steak(.footnote).monospacedDigit())
                                .foregroundStyle(Theme.muted)
                                .accessibilityHidden(true) // read as part of the field
                        }
                    }
                }
                .listRowBackground(Theme.surface)

                Section("Pasto") {
                    MealPicker(selection: $meal)
                        .labelsHidden() // the section header already says "Pasto"
                }
                .listRowBackground(Theme.surface)

                correctionSection
            }
            // The form does not lift the correction field over the keyboard by itself.
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                guard focus == .correction else { return }
                withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo("correction", anchor: .bottom) }
            }
        }
        .steakForm()
        .scrollDismissesKeyboard(.interactively)
        .safeAreaPadding(.bottom, Layout.keyboardToolbarClearance)
        .navigationTitle(isConfirmed ? "Piatto confermato" : "Da confermare")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                CancelButton(isDirty: isDirty) { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(isConfirmed ? "Salva" : "Conferma") { confirm() }
                    .font(.steak(.body, weight: .semibold))
                    .navBarButtonTextSize()
                    .foregroundStyle(Theme.ink.opacity(canConfirm ? 1 : 0.35))
                    .disabled(!canConfirm)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fine") { focus = nil }
            }
        }
        .task(id: gramsEdits) {
            // Once typing settles, so VoiceOver does not read a total per keystroke.
            guard gramsEdits > 0 else { return }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            AccessibilityNotification.Announcement(
                "Totale \(totals.kcal.kcalText) chilocalorie, proteine \(totals.protein.gramsText) grammi, carboidrati \(totals.carbs.gramsText) grammi, grassi \(totals.fat.gramsText) grammi"
            ).post()
        }
        .errorHaptic(when: saveError)
        .alert("Salvataggio non riuscito", isPresented: $saveError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("L'alimento non è stato salvato. Riprova.")
        }
        .interactiveDismissDisabled(isDirty)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: Layout.small) {
            Text(entry.name)
                .font(.steak(.title2, weight: .bold))
                .accessibilityAddTraits(.isHeader)

            let kcal = totals.kcal.kcalText
            Group {
                if let confidenceLevel {
                    Text("\(Text("~\(kcal) kcal").font(.steakNumber(.headline, weight: .semibold))) · affidabilità \(confidenceLevel)")
                        .accessibilityLabel("Circa \(kcal) chilocalorie, affidabilità \(confidenceLevel)")
                } else {
                    Text("~\(kcal) kcal")
                        .font(.steakNumber(.headline, weight: .semibold))
                        .accessibilityLabel("Circa \(kcal) chilocalorie")
                }
            }
            .font(.steak(.subheadline))
            .contentTransition(.numericText(value: totals.kcal))
            .animation(reduceMotion ? nil : .smooth, value: totals.kcal)

            if analysis.confidence == .low, let reason = analysis.confidenceReason, !reason.isEmpty {
                Text(reason)
                    .font(.steak(.subheadline))
                    .foregroundStyle(Theme.muted)
            }

            let macros = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Layout.xSmall))
                : AnyLayout(HStackLayout(spacing: Layout.large))
            macros {
                macro("Proteine", value: totals.protein, color: Theme.proteinColor)
                macro("Carboidrati", value: totals.carbs, color: Theme.carbsColor)
                macro("Grassi", value: totals.fat, color: Theme.fatColor)
            }
            .padding(.top, Layout.xSmall)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Proteine \(totals.protein.gramsText) grammi, carboidrati \(totals.carbs.gramsText) grammi, grassi \(totals.fat.gramsText) grammi")
        }
        .padding(.vertical, Layout.xSmall)
    }

    private func macro(_ label: String, value: Double, color: Color) -> some View {
        // Label over value: three columns side by side never break "Carboidrati" mid-word.
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: Layout.xSmall) {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(label)
                    .font(.steak(.caption))
                    .foregroundStyle(Theme.muted)
            }
            Text("\(value.gramsText) g")
                .font(.steak(.subheadline, weight: .semibold).monospacedDigit())
                .contentTransition(.numericText(value: value))
                .animation(reduceMotion ? nil : .smooth, value: value)
        }
        .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? nil : .infinity, alignment: .leading)
    }

    @ViewBuilder private var correctionSection: some View {
        if isCorrecting {
            Section {
                TextField("Es. era pollo, non maiale", text: $correctionText, axis: .vertical)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2...6 : 1...4)
                    .focused($focus, equals: .correction)
                    .accessibilityLabel("Esempio: era pollo, non maiale")
                Button("Aggiorna stima") { sendCorrection() }
                    .font(.steak(.body, weight: .semibold))
                    .disabled(correctionText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .id("correction")
            }
            .listRowBackground(Theme.surface)
        } else {
            Section {
                Button {
                    withAnimation(reduceMotion ? nil : .smooth) { isCorrecting = true }
                    focus = .correction
                } label: {
                    Text("No, c'è qualche problema").frame(maxWidth: .infinity)
                }
                .buttonStyle(SteakButtonStyle(prominent: false))
                .padding(.vertical, Layout.xSmall)
                .accessibilityHint("Apri il campo per correggere la stima")
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
    }

    /// This ingredient's own kcal and macros from the grams typed now; nil while the field is not a valid quantity.
    private func ingredientMacros(_ i: Int) -> (text: Text, spoken: String)? {
        guard isValidGrams(gramsTexts[i]), let grams = Units.parseDecimal(gramsTexts[i]) else { return nil }
        let item = ingredients[i], factor = grams / 100
        let (kcal, p, c, f) = (item.kcalPer100g * factor, item.proteinPer100g * factor, item.carbsPer100g * factor, item.fatPer100g * factor)
        // Non-breaking spaces: at large text sizes the line wraps between macros, never inside one.
        func part(_ tag: String, _ value: Double, _ color: Color) -> Text {
            Text(tag).foregroundStyle(color).fontWeight(.bold) + Text("\u{A0}\(value.gramsText)\u{A0}g")
        }
        let text = Text("\(kcal.kcalText)\u{A0}kcal").font(.steakNumber(.footnote, weight: .semibold)) + Text("  ·  ")
            + part("P", p, Theme.proteinColor) + Text("  ·  ")
            + part("C", c, Theme.carbsColor) + Text("  ·  ")
            + part("G", f, Theme.fatColor)
        return (text, "\(kcal.kcalText) chilocalorie, proteine \(p.gramsText) grammi, carboidrati \(c.gramsText) grammi, grassi \(f.gramsText) grammi")
    }

    private func ingredientLabel(_ i: Int) -> String {
        let item = ingredients[i]
        return item.state.isEmpty ? item.name : "\(item.name), \(item.state)"
    }

    /// Grams typed for one ingredient: the totals follow at once, and the ingredient counts as edited by hand.
    private func gramsBinding(_ i: Int) -> Binding<String> {
        Binding {
            gramsTexts[i]
        } set: { text in
            gramsTexts[i] = text
            guard isValidGrams(text), let grams = Units.parseDecimal(text), grams != ingredients[i].grams else { return }
            ingredients[i].grams = grams
            ingredients[i].isManual = true
            gramsEdits += 1
        }
    }

    /// Writes the local edits; the totals only from a valid ingredient list.
    private func applyEdits() {
        if canApply {
            analysis.ingredients = ingredients
            entry.applyTotals(totals)
        }
        entry.mealType = meal
    }

    private func confirm() {
        guard canConfirm else { return }
        focus = nil
        applyEdits()
        analysis.status = .confirmed
        analysis.lastErrorCode = nil
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            saveError = true
            return
        }
        AnalysisNotifications.remove(analysisID: analysis.id)
        // The overlay plays the success haptic.
        toast.show("Piatto confermato", style: .success)
        dismiss()
    }

    private func sendCorrection() {
        let text = correctionText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        focus = nil
        applyEdits() // hand edits first: the revision keeps grams marked as manual
        AnalysisEngine.shared.requestRevision(analysis, correction: text) // saves
        Haptics.success()
        dismiss()
    }
}

// MARK: - Failed

private struct FailedReview: View {
    let analysis: DishAnalysis
    let entry: FoodEntry

    @Environment(\.dismiss) private var dismiss
    @Environment(ToastCenter.self) private var toast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var deleteFailed = false
    @State private var showsSettings = false

    private var error: AnalysisError? { analysis.lastErrorCode.flatMap(AnalysisError.init(code:)) }

    var body: some View {
        Form {
            DishPhotoRow(filename: analysis.photoFilename)
            Section {
                Label {
                    Text(error?.userMessage ?? AnalysisStatusBadge.label(.failed))
                        .font(.steak(.body))
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Color.steakTint)
                }
            }
            .listRowBackground(Theme.surface)

            Section {
                VStack(spacing: Layout.medium) {
                    // An unknown code keeps "Riprova": only a refused or non-food photo would fail the same way again.
                    if error?.offersRetry ?? true {
                        Button { AnalysisEngine.shared.retry(analysis) } label: {
                            Text("Riprova").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SteakButtonStyle())
                    }

                    if error?.opensSettings == true {
                        // A button, not a NavigationLink: inside a list row the link drops the button style for a disclosure row.
                        Button { showsSettings = true } label: {
                            Text("Apri Impostazioni").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(SteakButtonStyle(prominent: false))
                    }

                    Button(role: .destructive) { delete() } label: {
                        Text("Elimina")
                            .font(.steak(.body, weight: .semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .foregroundStyle(Color.steakTint)
                }
                .padding(.vertical, Layout.xSmall)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        .steakForm()
        .navigationTitle("Analisi non riuscita")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Fine") { dismiss() }
                    .navBarButtonTextSize()
            }
        }
        .navigationDestination(isPresented: $showsSettings) { PhotoAnalysisSettingsView() }
        .errorHaptic(when: deleteFailed)
        .alert("Eliminazione non riuscita", isPresented: $deleteFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("L'alimento non è stato eliminato. Riprova.")
        }
    }

    /// The diary's own delete: undo toast, engine cancel and photo cleanup.
    private func delete() {
        if FoodEntryDeletion.delete(entry, toast: toast, reduceMotion: reduceMotion) {
            dismiss()
        } else {
            deleteFailed = true
        }
    }
}

// MARK: - Photo

/// Full-width dish photo at the top of a review form. Decorative: the dish name carries the meaning.
private struct DishPhotoRow: View {
    let filename: String
    var isCompact = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Section {
            DishPhoto(filename: filename, maxPixelSize: 900)
                // Smaller at accessibility sizes, so the text below stays on screen.
                .frame(height: dynamicTypeSize.isAccessibilitySize ? 120 : (isCompact ? 160 : 220))
                .frame(maxWidth: .infinity)
                .listRowInsets(EdgeInsets())
        }
        .listRowBackground(Theme.blush)
    }
}

/// A stored dish photo, decoded at the size it is shown; blush until it loads or when the file is gone.
struct DishPhoto: View {
    let filename: String
    let maxPixelSize: CGFloat

    @State private var image: UIImage?

    var body: some View {
        // The clear frame sets the size; the photo fills it without pushing the layout wider.
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            }
            .background(Theme.blush)
            .clipped()
            .accessibilityHidden(true)
            .task(id: filename) {
                // shortcut: decoded on the main actor; the files are at most 300 KB. Move off-main if thumbnails lag.
                image = (try? Data(contentsOf: DishPhotoStore.url(for: filename)))
                    .flatMap { DishPhotoStore.downsample($0, maxPixelSize: maxPixelSize) }
            }
    }
}
