import Foundation
import UserNotifications

/// Local notifications for finished analyses. The identifier is the analysis id.
enum AnalysisNotifications {
    static func requestAuthorizationIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    static func post(for analysis: DishAnalysis, dishName: String) {
        let content = UNMutableNotificationContent()
        switch analysis.status {
        case .toConfirm:
            content.title = "Piatto analizzato: conferma"
            content.body = "La stima è pronta nel diario. Tocca per controllare e confermare."
        case .needsDetail:
            content.title = "Serve un dettaglio sul piatto"
            content.body = "Rispondi a una domanda per completare la stima."
            // Without the entitlement the system delivers it as an active notification, no error.
            content.interruptionLevel = .timeSensitive
        default:
            return
        }
        content.subtitle = dishName
        content.sound = .default
        content.userInfo = ["analysisID": analysis.id.uuidString]
        let request = UNNotificationRequest(identifier: analysis.id.uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    static func remove(analysisID: UUID) {
        let center = UNUserNotificationCenter.current()
        center.removeDeliveredNotifications(withIdentifiers: [analysisID.uuidString])
        center.removePendingNotificationRequests(withIdentifiers: [analysisID.uuidString])
    }
}

/// A tap on an analysis notification opens its review sheet.
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let raw = response.notification.request.content.userInfo["analysisID"] as? String,
              let id = UUID(uuidString: raw) else { return }
        await MainActor.run { AnalysisEngine.shared.route = .review(id) }
    }
}
