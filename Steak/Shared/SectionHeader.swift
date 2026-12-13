import SwiftUI

/// Title of a custom section outside a Form; VoiceOver lists it in the headings rotor.
/// `Section("…")` headers inside a Form are already system headers.
struct SectionHeader: View {
    private let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.steak(.title2, weight: .bold))
            .accessibilityAddTraits(.isHeader)
    }
}
