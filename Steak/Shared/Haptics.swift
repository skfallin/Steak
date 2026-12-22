import SwiftUI
import UIKit

/// Outcome feedback for actions whose view goes away with them (sheet dismissed, screen replaced):
/// `.sensoryFeedback` would leave the hierarchy before it plays. Actions that show a toast need nothing here,
/// the toast already plays its own.
@MainActor
enum Haptics {
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

extension View {
    /// Error haptic as a failure alert comes up; silent when it is dismissed.
    func errorHaptic(when isFailing: Bool) -> some View {
        sensoryFeedback(trigger: isFailing) { _, failing in failing ? .error : nil }
    }
}
