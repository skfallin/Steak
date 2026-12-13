import SwiftUI
import SwiftData

struct ManualFoodForm: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var brand = ""
    @State private var amountText = ""
    @State private var kcalText = ""
    @State private var proteinText = ""
    @State private var carbsText = ""
    @State private var fatText = ""
    @State private var mealType: MealType = MealType.suggested()
    @State private var saveError: String?
    @FocusState private var focus: Field?
    private let barcode: String?

    private enum Field: CaseIterable {
        case name, brand, grams, calories, protein, carbs, fat
    }

    /// `prefill` carries what a scan already knows: barcode and, when available, name and brand.
    init(prefill: OFFProduct? = nil) {
        _name = State(initialValue: prefill?.name ?? "")
        _brand = State(initialValue: prefill?.brand ?? "")
        barcode = prefill.flatMap { $0.barcode.isEmpty ? nil : $0.barcode }
    }

    private var draft: ManualDraft? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, trimmedName.count <= 160, trimmedBrand.count <= 160,
              let calories = parseRequired(kcalText),
              let protein = parseOptional(proteinText),
              let carbs = parseOptional(carbsText),
              let fat = parseOptional(fatText),
              let grams = parseOptional(amountText),
              NutritionSafety.isValidTotals(calories: calories, protein: protein, carbs: carbs, fat: fat),
              amountText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || NutritionSafety.isValidServingGrams(grams) else {
            return nil
        }
        return ManualDraft(
            name: trimmedName,
            brand: trimmedBrand,
            calories: calories,
            protein: protein,
            carbs: carbs,
            fat: fat,
            grams: grams
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                Section("Alimento") {
                    TextField("Nome", text: $name)
                        .focused($focus, equals: .name)
                    TextField("Marca (facoltativa)", text: $brand)
                        .focused($focus, equals: .brand)
                }

                Section("Quantità") {
                    NumericField("Grammi mangiati", text: $amountText, suffix: "g", spokenUnit: "grammi", prompt: "Facoltativo")
                        .focused($focus, equals: .grams)
                }

                Section("Valori per questa quantità") {
                    NumericField("Calorie", text: $kcalText, suffix: "kcal", spokenUnit: "chilocalorie")
                        .focused($focus, equals: .calories)
                    NumericField("Proteine", text: $proteinText, suffix: "g", spokenUnit: "grammi")
                        .focused($focus, equals: .protein)
                    NumericField("Carboidrati", text: $carbsText, suffix: "g", spokenUnit: "grammi")
                        .focused($focus, equals: .carbs)
                    NumericField("Grassi", text: $fatText, suffix: "g", spokenUnit: "grammi")
                        .focused($focus, equals: .fat)
                }

                Section("Pasto") {
                    Picker("Pasto", selection: $mealType) {
                        ForEach(MealType.allCases) { meal in
                            Label(meal.label, systemImage: meal.icon).tag(meal)
                        }
                    }
                    .pickerStyle(.menu)
                }
                }
                .listRowBackground(Theme.surface)
            }
            .submitLabel(.next)
            .onSubmit(focusNext)
            .steakForm()
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Nuovo alimento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Annulla") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Aggiungi") { addEntry() }
                        .font(.steak(.body, weight: .semibold))
                        .disabled(draft == nil)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fine") { focus = nil }
                }
            }
        }
        .alert("Salvataggio non riuscito", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "Controlla quantità e valori nutrizionali, poi riprova.")
        }
    }

    /// Return moves to the next field; the last one closes the keyboard.
    private func focusNext() {
        guard let focus, let index = Field.allCases.firstIndex(of: focus) else { return }
        let next = Field.allCases.index(after: index)
        self.focus = next < Field.allCases.endIndex ? Field.allCases[next] : nil
    }

    private func parseRequired(_ text: String) -> Double? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return parseOptional(text)
    }

    private func parseOptional(_ text: String) -> Double? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return 0 }
        return Units.parseDecimal(text)
    }

    private func addEntry() {
        guard let draft else {
            saveError = "Inserisci un nome e valori nutrizionali validi, non negativi. Le porzioni devono essere tra 1 e 10.000 g."
            return
        }

        let entry = FoodEntry(
            name: draft.name,
            brand: draft.brand,
            barcode: barcode,
            calories: draft.calories,
            protein: draft.protein,
            carbs: draft.carbs,
            fat: draft.fat,
            grams: draft.grams,
            servingLabel: "",
            mealType: mealType
        )
        modelContext.insert(entry)
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            saveError = "L'alimento non è stato salvato. Riprova."
        }
    }
}

private struct ManualDraft {
    let name: String
    let brand: String
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double
    let grams: Double
}
