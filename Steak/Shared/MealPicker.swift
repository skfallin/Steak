import SwiftUI

/// Meal selector: segmented when the four meals fit, otherwise (and always at accessibility sizes) a menu.
struct MealPicker: View {
    @Binding var selection: MealType

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            picker.pickerStyle(.menu)
        } else {
            ViewThatFits(in: .horizontal) {
                picker.pickerStyle(.segmented)
                picker.pickerStyle(.menu)
            }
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
