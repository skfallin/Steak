import SwiftData
import UIKit

extension ToastCenter {
    /// How long a toast with "Annulla" stays up. VoiceOver users need time to reach it.
    static var undoDuration: Duration { UIAccessibility.isVoiceOverRunning ? .seconds(10) : .seconds(4.5) }

    /// Confirms an add from the Aggiungi tab; "Annulla" removes the entry again.
    func showAdded(_ entry: FoodEntry) {
        // The overlay plays the haptic.
        show("Aggiunto a \(entry.mealType.label)", undo: { [weak self] in
            guard let context = entry.modelContext else { return }
            context.delete(entry)
            do {
                try context.save()
            } catch {
                context.rollback()
                self?.show("Eliminazione non riuscita", style: .warning)
            }
        }, duration: Self.undoDuration)
    }
}
