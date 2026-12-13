import SwiftUI

/// Kcal and macros of a portion, updating live while the quantity is typed. One VoiceOver element.
struct NutritionPreview: View {
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(calories.kcalText)
                    .font(.steakNumber(.largeTitle).monospacedDigit())
                    .contentTransition(.numericText(value: calories))
                Text("kcal")
                    .foregroundStyle(Theme.muted)
                Spacer()
            }

            HStack(spacing: 0) {
                macroPill("P", value: protein, color: Theme.proteinColor)
                macroPill("C", value: carbs, color: Theme.carbsColor)
                macroPill("G", value: fat, color: Theme.fatColor)
            }
        }
        .animation(reduceMotion ? nil : .smooth, value: [calories, protein, carbs, fat])
        .padding(18)
        .steakPanel(fill: Theme.blush, radius: 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(calories.kcalText) chilocalorie, proteine \(protein.gramsText) grammi, carboidrati \(carbs.gramsText) grammi, grassi \(fat.gramsText) grammi")
    }

    private func macroPill(_ label: String, value: Double, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.steak(.subheadline))
                .foregroundStyle(color)
            Text("\(value.gramsText) g")
                .font(.steak(.subheadline, weight: .semibold).monospacedDigit())
                .contentTransition(.numericText(value: value))
        }
        .frame(maxWidth: .infinity)
    }
}
