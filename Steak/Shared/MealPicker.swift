import SwiftUI

/// Meal selector: segmented when the four meals fit, otherwise (and always at accessibility sizes) a menu.
struct MealPicker: View {
    @Binding var selection: MealType

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            menu
        } else {
            ViewThatFits(in: .horizontal) {
                picker.pickerStyle(.segmented)
                menu
            }
        }
    }

    /// Outside a Form a menu picker shows only its value, so the label is drawn here.
    /// Callers whose section header already says "Pasto" hide it with `.labelsHidden()`.
    private var menu: some View {
        LabeledContent("Pasto") {
            picker.pickerStyle(.menu).labelsHidden()
        }
    }

    private var picker: some View {
        Picker("Pasto", selection: $selection) {
            ForEach(MealType.allCases) { meal in
                Label(meal.label, systemImage: meal.icon).tag(meal)
            }
        }
    }
}
