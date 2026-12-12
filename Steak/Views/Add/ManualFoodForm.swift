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
    private let barcode: String?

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
                    TextField("Marca (facoltativa)", text: $brand)
                }

                Section("Quantità") {
                    TextField("Grammi mangiati (facoltativo)", text: $amountText)
                        .keyboardType(.decimalPad)
                }

                Section("Valori per questa quantità") {
                    nutritionRow("Calorie", text: $kcalText, suffix: "kcal")
                    nutritionRow("Proteine", text: $proteinText, suffix: "g")
                    nutritionRow("Carboidrati", text: $carbsText, suffix: "g")
                    nutritionRow("Grassi", text: $fatText, suffix: "g")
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

    private func nutritionRow(_ label: String, text: Binding<String>, suffix: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            TextField("0", text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 90)
            Text(suffix)
                .foregroundStyle(.secondary)
        }
    }

    private func parseRequired(_ text: String) -> Double? {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return parseOptional(text)
    }

    private func parseOptional(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return 0 }
        guard let value = Double(trimmed.replacingOccurrences(of: ",", with: ".")), value.isFinite else {
            return nil
        }
        return value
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
