import SwiftUI

/// Meal selector: segmented when the four meals fit, otherwise (and always at accessibility sizes) a menu.
struct MealPicker: View {
    @Binding var selection: MealType

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                menu
            } else {
                ViewThatFits(in: .horizontal) {
                    picker(title: "Pasto").pickerStyle(.segmented)
                    menu
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    /// Outside a Form a menu picker shows only its value, so the label is drawn here.
    /// Callers whose section header already says "Pasto" hide it with `.labelsHidden()`.
    private var menu: some View {
        LabeledContent {
            // Empty title: the menu button would otherwise read its title plus the label ("Pasto, Pasto").
            picker(title: "").pickerStyle(.menu).labelsHidden()
                .accessibilityLabel("Pasto")
                .accessibilityValue(selection.label)
        } label: {
            Text("Pasto").accessibilityHidden(true)
        }
        .labeledContentStyle(.stackedAtAccessibilitySizes)
    }

    private func picker(title: String) -> some View {
        Picker(title, selection: $selection) {
            // Text only, like the other menu rows (Tema, Sesso, Età): a tinted icon read as a different control.
            ForEach(MealType.allCases) { meal in
                Text(meal.label).tag(meal)
            }
        }
    }
}
