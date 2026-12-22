import SwiftUI
import SwiftData

struct PortionPickerSheet: View {
    let product: OFFProduct
    /// `.barcode` from the scanner, `.search` from a search result.
    let origin: FoodEntryOrigin
    var onAdded: () -> Void = {}

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(ToastCenter.self) private var toast

    private let initialGrams: Double?
    private let initialMeal: MealType

    @State private var portion: FoodPortion
    @State private var mealType: MealType
    @State private var saveError: String?
    @FocusState private var isAmountFocused: Bool

    init(product: OFFProduct, origin: FoodEntryOrigin, onAdded: @escaping () -> Void = {}) {
        self.product = product
        self.origin = origin
        self.onAdded = onAdded
        let portion = FoodPortion(servingGrams: product.servingQuantityGrams)
        let meal = MealType.suggested()
        initialGrams = portion.grams
        initialMeal = meal
        _portion = State(initialValue: portion)
        _mealType = State(initialValue: meal)
    }

    private var isDirty: Bool { grams != initialGrams || mealType != initialMeal }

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
                            .sensoryFeedback(.selection, trigger: portion.unit)
                        }

                        NumericField(
                            portion.unit == .servings ? "Porzioni" : "Quantità",
                            text: $portion.amountText,
                            suffix: portion.unit == .grams ? "g" : "",
                            spokenUnit: portion.unit == .grams ? "grammi" : "",
                            prompt: portion.unit == .servings ? "1" : "100"
                        )
                        .font(.steak(.title3, weight: .semibold).monospacedDigit())
                        .focused($isAmountFocused)
                        .labeledContentStyle(.stackedAtAccessibilitySizes)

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

                    NutritionPreview(calories: scaled.calories, protein: scaled.protein, carbs: scaled.carbs, fat: scaled.fat)

                    MealPicker(selection: $mealType)
                }
                .padding(20)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaPadding(.bottom, Layout.keyboardToolbarClearance)
            // Pinned so the action stays visible at the medium detent.
            .safeAreaInset(edge: .bottom) {
                addButton
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Theme.paper)
            }
            .background(Theme.paper)
            .navigationTitle("Aggiungi")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    CancelButton(isDirty: isDirty) { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Fine") { isAmountFocused = false }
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
            Text(saveError ?? "Controlla porzione e valori nutrizionali, poi riprova.")
        }
        .interactiveDismissDisabled(isDirty)
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text(product.name)
                .font(.steak(.headline))
                .multilineTextAlignment(.center)
            if !product.brand.isEmpty {
                Text(product.brand)
                    .font(.steak(.subheadline))
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(.top, 4)
    }

    private var addButton: some View {
        Button(action: addEntry) {
            Label("Aggiungi a \(mealType.label)", systemImage: "plus")
                .font(.steak(.headline))
                .multilineTextAlignment(.center)
                .padding(.vertical, Layout.small)
                .frame(maxWidth: .infinity, minHeight: 52) // grows instead of truncating at accessibility sizes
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
            mealType: mealType,
            origin: origin
        )
        modelContext.insert(entry)
        do {
            try modelContext.save()
            toast.showAdded(entry)
            onAdded()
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
