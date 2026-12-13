import SwiftData
import UIKit

extension ToastCenter {
    /// Confirms an add from the Aggiungi tab; "Annulla" removes the entry again.
    func showAdded(_ entry: FoodEntry) {
        // The overlay plays the haptic. VoiceOver users need time to reach "Annulla".
        show("Aggiunto a \(entry.mealType.label)", undo: { [weak self] in
            guard let context = entry.modelContext else { return }
            context.delete(entry)
            do {
                try context.save()
            } catch {
                context.rollback()
                self?.show("L'alimento non è stato eliminato. Riprova.", style: .warning)
            }
        }, duration: UIAccessibility.isVoiceOverRunning ? .seconds(10) : .seconds(4.5))
    }
}
