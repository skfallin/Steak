import SwiftUI

/// Form row for a number: label on the leading edge, field and unit on the trailing edge.
/// Tapping anywhere on the row focuses the field; gaining focus selects the whole value. The value and suffix use the environment font,
/// the label stays in the body font. Focus chain and the keyboard "Fine" button belong to the caller
/// (`.focused(_:equals:)`, `.submitLabel`, `.onSubmit`).
struct NumericField: View {
    private let label: String
    @Binding private var text: String
    private let suffix: String
    /// Spoken after the value by VoiceOver, e.g. "chilocalorie".
    private let spokenUnit: String
    private let keyboard: UIKeyboardType
    private let prompt: String
    /// Extra spoken words after the value (e.g. a row's macros), so a caption under the field reads as part of it.
    private let spokenDetail: String

    @FocusState private var isFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(
        _ label: String,
        text: Binding<String>,
        suffix: String = "",
        spokenUnit: String = "",
        keyboard: UIKeyboardType = .decimalPad,
        prompt: String = "0",
        spokenDetail: String = ""
    ) {
        self.label = label
        _text = text
        self.suffix = suffix
        self.spokenUnit = spokenUnit
        self.keyboard = keyboard
        self.prompt = prompt
        self.spokenDetail = spokenDetail
    }

    var body: some View {
        LabeledContent {
            HStack(spacing: Layout.xSmall) {
                TextField(label, text: $text, prompt: Text(prompt))
                    .keyboardType(keyboard)
                    .multilineTextAlignment(.trailing)
                    // Side by side, the field is as wide as its value so a long label ("Obiettivo giornaliero") is not truncated; the row still focuses it on tap.
                    .fixedSize(horizontal: !dynamicTypeSize.isAccessibilitySize, vertical: false)
                    .focused($isFocused)
                    .accessibilityLabel(label)
                    .accessibilityValue(spokenValue)
                if !suffix.isEmpty {
                    Text(suffix)
                        .foregroundStyle(Theme.muted)
                        .accessibilityHidden(true)
                }
            }
        } label: {
            Text(label)
                .font(.steak(.body))
                .accessibilityHidden(true)
        }
        .contentShape(.rect)
        .onTapGesture { isFocused = true }
        .onChange(of: isFocused) { _, focused in
            guard focused else { return }
            // Typing replaces the value. Deferred: the tap that focused the field places the caret after this runs.
            DispatchQueue.main.async {
                UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
            }
        }
    }

    private var spokenValue: String {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let spoken = value.isEmpty || spokenUnit.isEmpty ? value : "\(value) \(spokenUnit)"
        return spokenDetail.isEmpty ? spoken : "\(spoken), \(spokenDetail)"
    }
}
