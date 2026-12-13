import SwiftUI

/// "Annulla" for a form sheet: with unsaved changes it asks before throwing them away.
struct CancelButton: View {
    let isDirty: Bool
    let dismiss: () -> Void

    @State private var isConfirming = false

    var body: some View {
        Button("Annulla") {
            if isDirty { isConfirming = true } else { dismiss() }
        }
        .navBarButtonTextSize()
        .confirmationDialog("Scartare le modifiche?", isPresented: $isConfirming, titleVisibility: .visible) {
            Button("Scarta", role: .destructive, action: dismiss)
            Button("Continua a modificare", role: .cancel) {}
        }
    }
}
