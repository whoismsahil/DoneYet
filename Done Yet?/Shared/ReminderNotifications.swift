import Foundation
import UserNotifications

/// Local notifications for reminders: one pending request per reminder, keyed by its ID.
/// Used by the app and the widget extension. Never prompts for permission; see `NotificationService`.
enum ReminderNotifications {
    nonisolated static func requestID(for reminderID: UUID) -> String {
        "reminder-\(reminderID.uuidString)"
    }

    /// Replaces any pending notification for the reminder with one at `fireDate` (or none).
    @MainActor
    static func update(for reminder: Reminder, fireDate: Date?) {
        let center = UNUserNotificationCenter.current()
        let identifier = requestID(for: reminder.id)
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        guard let fireDate else { return }

        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.completionButtonText
        content.sound = .default
        content.userInfo = ["reminderID": reminder.id.uuidString]

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    /// Removes pending and already-delivered notifications for the reminder.
    nonisolated static func cancel(reminderID: UUID) {
        let center = UNUserNotificationCenter.current()
        let identifiers = [requestID(for: reminderID)]
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}
