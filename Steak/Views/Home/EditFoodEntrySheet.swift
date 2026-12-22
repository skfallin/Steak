import SwiftUI
import SwiftData

struct EditFoodEntrySheet: View {
    let entry: FoodEntry

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private let originalGrams: Double
    private let originalCalories: Double
    private let originalProtein: Double
    private let originalCarbs: Double
    private let originalFat: Double

    @State private var mealType: MealType
    @State private var gramsText: String
    @State private var day: Date
    @State private var saveError: String?
    @FocusState private var isGramsFocused: Bool

    init(entry: FoodEntry) {
        self.entry = entry
        originalGrams = entry.grams
        originalCalories = entry.calories
        originalProtein = entry.protein
        originalCarbs = entry.carbs
        originalFat = entry.fat
        _mealType = State(initialValue: entry.mealType)
        _gramsText = State(initialValue: entry.grams.inputText)
        _day = State(initialValue: entry.day)
    }

    private var hasValidNutritionBaseline: Bool {
        NutritionSafety.isValidTotals(
            calories: originalCalories,
            protein: originalProtein,
            carbs: originalCarbs,
            fat: originalFat
        )
    }

    private var canEditGrams: Bool {
        NutritionSafety.isValidServingGrams(originalGrams) && hasValidNutritionBaseline
    }

    private var gramsUnavailableMessage: String {
        if !NutritionSafety.isValidServingGrams(originalGrams) {
            return "I grammi non si possono modificare perché questa voce non ha una quantità originale valida."
        }
        return "I grammi non si possono modificare perché i valori nutrizionali originali di questa voce non sono validi."
    }

    private var grams: Double? { Units.parseDecimal(gramsText) }

    private var scaledNutrition: (calories: Double, protein: Double, carbs: Double, fat: Double)? {
        guard canEditGrams,
              let grams,
              NutritionSafety.isValidServingGrams(grams) else {
            return nil
        }

        let ratio = grams / originalGrams
        let values = (
            calories: originalCalories * ratio,
            protein: originalProtein * ratio,
            carbs: originalCarbs * ratio,
            fat: originalFat * ratio
        )
        return NutritionSafety.isValidTotals(
            calories: values.calories,
            protein: values.protein,
            carbs: values.carbs,
            fat: values.fat
        ) ? values : nil
    }

    /// Live values for the typed grams; the saved ones while the grams are empty or invalid.
    private var preview: (calories: Double, protein: Double, carbs: Double, fat: Double) {
        scaledNutrition ?? (originalCalories, originalProtein, originalCarbs, originalFat)
    }

    private var dayChanged: Bool { !Calendar.current.isDate(day, inSameDayAs: entry.day) }

    private var isDirty: Bool {
        mealType != entry.mealType || dayChanged || (canEditGrams && grams != originalGrams)
    }

    private var canSave: Bool {
        let mealOrDayChanged = mealType != entry.mealType || dayChanged
        guard canEditGrams else { return mealOrDayChanged }
        guard let grams, NutritionSafety.isValidServingGrams(grams) else { return false }
        guard grams != originalGrams else { return mealOrDayChanged }
        return scaledNutrition != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section("Alimento") {
                        Text(entry.name)
                        if !entry.brand.isEmpty {
                            Text(entry.brand)
                                .foregroundStyle(Theme.muted)
                        }
                    }

                    Section("Quantità") {
                        if canEditGrams {
                            NumericField("Grammi", text: $gramsText, suffix: "g", spokenUnit: "grammi")
                                .focused($isGramsFocused)
                        } else {
                            Text(gramsUnavailableMessage)
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
                .listRowBackground(Theme.surface)

                // Outside the surface groups: their row background would cover the clear one.
                Section {
                    NutritionPreview(
                        calories: preview.calories,
                        protein: preview.protein,
                        carbs: preview.carbs,
                        fat: preview.fat
                    )
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                Group {
                    Section("Pasto") {
                        MealPicker(selection: $mealType)
                            .labelsHidden() // the section header already says "Pasto"
                    }

                    Section {
                        DatePicker("Giorno", selection: $day, in: ...Date.now, displayedComponents: .date)
                            .datePickerStyle(.compact)
                            .environment(\.locale, Locale(identifier: "it_IT"))
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .steakForm()
            .scrollDismissesKeyboard(.immediately)
            .safeAreaPadding(.bottom, Layout.keyboardToolbarClearance)
            .onAppear { if canEditGrams { isGramsFocused = true } }
            .navigationTitle("Modifica")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelButton(isDirty: isDirty) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") { save() }
                        .font(.steak(.body, weight: .semibold))
                        .navBarButtonTextSize()
                        // The root ink foreground style turns off the system's disabled dimming.
                        .foregroundStyle(Theme.ink.opacity(canSave ? 1 : 0.35))
                        .disabled(!canSave)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fine") { isGramsFocused = false }
                }
            }
        }
        .errorHaptic(when: saveError != nil)
        .alert("Salvataggio non riuscito", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "Controlla pasto e grammi, poi riprova.")
        }
        .sensoryFeedback(.selection, trigger: day)
        .interactiveDismissDisabled(isDirty)
    }

    private func save() {
        let mealChanged = mealType != entry.mealType
        var gramsChanged = false
        var updatedNutrition: (calories: Double, protein: Double, carbs: Double, fat: Double)?

        if canEditGrams {
            guard let grams, NutritionSafety.isValidServingGrams(grams) else {
                saveError = "Inserisci una porzione tra 1 e 10.000 g."
                return
            }
            gramsChanged = grams != originalGrams
            if gramsChanged {
                guard let scaledNutrition else {
                    saveError = "Questa porzione dà valori nutrizionali non validi."
                    return
                }
                updatedNutrition = scaledNutrition
            }
        }

        guard mealChanged || dayChanged || gramsChanged else { return }

        entry.mealType = mealType
        if dayChanged {
            entry.day = Calendar.current.startOfDay(for: day)
        }
        if gramsChanged, let updatedNutrition, let grams {
            entry.grams = grams
            entry.calories = updatedNutrition.calories
            entry.protein = updatedNutrition.protein
            entry.carbs = updatedNutrition.carbs
            entry.fat = updatedNutrition.fat
            entry.servingLabel = ""
        }

        do {
            try modelContext.save()
            Haptics.success()
            dismiss()
        } catch {
            modelContext.rollback()
            saveError = "L'alimento non è stato salvato. Riprova."
        }
    }
}
