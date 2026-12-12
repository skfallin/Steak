import SwiftUI
import SwiftData

struct PortionPickerSheet: View {
    let product: OFFProduct

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var portion: FoodPortion
    @State private var mealType: MealType = MealType.suggested()
    @State private var saveError: String?

    init(product: OFFProduct) {
        self.product = product
        _portion = State(initialValue: FoodPortion(servingGrams: product.servingQuantityGrams))
    }

    private var grams: Double? { portion.grams }

    private var scaled: (calories: Double, protein: Double, carbs: Double, fat: Double) {
        guard let grams, NutritionSafety.isValidServingGrams(grams) else {
            return (0, 0, 0, 0)
        }
        let values = product.scaled(grams: grams)
        return NutritionSafety.isValidTotals(
            calories: values.calories,
            protein: values.protein,
            carbs: values.carbs,
            fat: values.fat
        ) ? values : (0, 0, 0, 0)
    }

    private var isValidEntry: Bool {
        guard let grams, NutritionSafety.isValidServingGrams(grams), product.hasNutrition else { return false }
        let values = product.scaled(grams: grams)
        return NutritionSafety.isValidTotals(
            calories: values.calories,
            protein: values.protein,
            carbs: values.carbs,
            fat: values.fat
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    header

                    VStack(spacing: 14) {
                        if portion.servingGrams != nil {
                            Picker("Unità", selection: Binding(
                                get: { portion.unit },
                                set: { portion.selectUnit($0) }
                            )) {
                                Text("Grammi").tag(FoodPortion.Unit.grams)
                                Text("Porzioni").tag(FoodPortion.Unit.servings)
                            }
                            .pickerStyle(.segmented)
                        }

                        HStack {
                            Text(portion.unit == .servings ? "Porzioni" : "Quantità")
                                .foregroundStyle(.secondary)
                            Spacer()
                            TextField(portion.unit == .servings ? "1" : "100", text: $portion.amountText)
                                .keyboardType(.decimalPad)
                                .accessibilityLabel(portion.unit == .servings ? "Numero di porzioni" : "Quantità in grammi")
                                .multilineTextAlignment(.trailing)
                                .font(.steak(.title3, weight: .semibold).monospacedDigit())
                                .frame(width: 90)
                            if portion.unit == .grams {
                                Text("g")
                                    .foregroundStyle(.secondary)
                            }
                        }

                        if let serving = portion.servingGrams {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("1 porzione = \(serving.formatted()) g")
                                    .font(.steak(.subheadline))
                                if portion.unit == .servings, let grams {
                                    Text("Totale: \(grams.formatted()) g")
                                        .font(.steak(.subheadline, weight: .semibold))
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(18)
                    .steakPanel(radius: 20)

                    previewCard

                    Picker("Pasto", selection: $mealType) {
                        ForEach(MealType.allCases) { meal in
                            Label(meal.label, systemImage: meal.icon).tag(meal)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(20)
            }
            .scrollBounceBehavior(.basedOnSize)
            // Pinned so the action stays visible at the medium detent.
            .safeAreaInset(edge: .bottom) {
                addButton
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Theme.paper)
            }
            .background(Theme.paper)
            .navigationTitle("Aggiungi alimento")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Annulla") { dismiss() }
                }
            }
        }
        .alert("Salvataggio non riuscito", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "Controlla porzione e valori nutrizionali, poi riprova.")
        }
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text(product.name)
                .font(.steak(.headline))
                .multilineTextAlignment(.center)
            if !product.brand.isEmpty {
                Text(product.brand)
                    .font(.steak(.subheadline))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 4)
    }

    private var previewCard: some View {
        VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(scaled.calories.kcalText)
                    .font(.steakNumber(.largeTitle).monospacedDigit())
                    .contentTransition(.numericText())
                Text("kcal")
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .animation(.smooth, value: scaled.calories)

            HStack(spacing: 0) {
                macroPill("P", value: scaled.protein, color: Theme.proteinColor)
                macroPill("C", value: scaled.carbs, color: Theme.carbsColor)
                macroPill("G", value: scaled.fat, color: Theme.fatColor)
            }
        }
        .padding(18)
        .steakPanel(fill: Theme.blush, radius: 20)
    }

    private func macroPill(_ label: String, value: Double, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.steak(.subheadline))
                .foregroundStyle(color)
            Text("\(value.gramsText) g")
                .font(.steak(.subheadline, weight: .semibold).monospacedDigit())
        }
        .frame(maxWidth: .infinity)
    }

    private var addButton: some View {
        Button(action: addEntry) {
            Label("Aggiungi a \(mealType.label)", systemImage: "plus")
                .font(.steak(.headline))
                .frame(maxWidth: .infinity)
                .frame(height: 52)
        }
        .buttonStyle(SteakButtonStyle())
        .disabled(!isValidEntry)
    }

    private func addEntry() {
        guard let grams, NutritionSafety.isValidServingGrams(grams) else {
            saveError = "Inserisci una porzione tra 1 e 10.000 g."
            return
        }
        let values = product.scaled(grams: grams)
        guard NutritionSafety.isValidTotals(
            calories: values.calories,
            protein: values.protein,
            carbs: values.carbs,
            fat: values.fat
        ) else {
            saveError = "I valori nutrizionali di questo prodotto non sono affidabili e non si possono salvare."
            return
        }

        let entry = FoodEntry(
            name: product.name,
            brand: product.brand,
            barcode: product.barcode.isEmpty ? nil : product.barcode,
            calories: values.calories,
            protein: values.protein,
            carbs: values.carbs,
            fat: values.fat,
            grams: grams,
            servingLabel: servingLabel,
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

    private var servingLabel: String {
        guard portion.unit == .servings, let amount = portion.amount, let grams else { return "" }
        let unit = amount == 1 ? "porzione" : "porzioni"
        return "\(amount.formatted()) \(unit) (\(grams.formatted()) g)"
    }
}
