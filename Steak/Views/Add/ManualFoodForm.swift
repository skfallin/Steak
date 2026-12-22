import SwiftUI
import SwiftData

struct ManualFoodForm: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(ToastCenter.self) private var toast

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
    private let prefillName: String
    private let prefillBrand: String

    private enum Field: CaseIterable {
        case name, brand, grams, calories, protein, carbs, fat
    }

    /// `prefill` carries what a scan already knows: barcode and, when available, name and brand.
    init(prefill: OFFProduct? = nil) {
        prefillName = prefill?.name ?? ""
        prefillBrand = prefill?.brand ?? ""
        _name = State(initialValue: prefillName)
        _brand = State(initialValue: prefillBrand)
        barcode = prefill.flatMap { $0.barcode.isEmpty ? nil : $0.barcode }
    }

    /// Typed by the user: what a scan prefilled does not count.
    private var isDirty: Bool {
        name != prefillName || brand != prefillBrand
            || ![amountText, kcalText, proteinText, carbsText, fatText].allSatisfy(\.isEmpty)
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
                    NumericField("Grammi", text: $amountText, suffix: "g", spokenUnit: "grammi", prompt: "Facoltativo")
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
                    MealPicker(selection: $mealType)
                        .labelsHidden() // the section header already says "Pasto"
                }
                }
                .listRowBackground(Theme.surface)
            }
            .submitLabel(.next)
            .onSubmit(focusNext)
            .steakForm()
            .scrollDismissesKeyboard(.immediately)
            .safeAreaPadding(.bottom, Layout.keyboardToolbarClearance)
            .onAppear { focus = .name }
            .navigationTitle("Nuovo alimento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelButton(isDirty: isDirty) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Aggiungi") { addEntry() }
                        .font(.steak(.body, weight: .semibold))
                        .navBarButtonTextSize()
                        // The root ink foreground style turns off the system's disabled dimming.
                        .foregroundStyle(Theme.ink.opacity(draft == nil ? 0.35 : 1))
                        .disabled(draft == nil)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fine") { focus = nil }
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
            Text(saveError ?? "Controlla quantità e valori nutrizionali, poi riprova.")
        }
        .interactiveDismissDisabled(isDirty)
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
            mealType: mealType,
            origin: .manual
        )
        modelContext.insert(entry)
        do {
            try modelContext.save()
            toast.showAdded(entry)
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
