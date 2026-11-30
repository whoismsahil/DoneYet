import Foundation
import UserNotifications

/// Local notifications for reminders: one pending request per reminder, keyed by its ID, plus one
/// follow-up "nudge" a little after — easy to lose track of a single alert that fires once and
/// gets swiped away. Both are cancelled together the moment the reminder is completed, paused or
/// deleted, so the nudge only ever arrives if it's still genuinely outstanding.
/// Used by the app and the widget extension. Never prompts for permission; see `NotificationService`.
enum ReminderNotifications {
    /// How long after the first alert the follow-up nudge fires, if the reminder is still open.
    private static let nudgeDelay: TimeInterval = 15 * 60

    nonisolated static func requestID(for reminderID: UUID) -> String {
        "reminder-\(reminderID.uuidString)"
    }

    private nonisolated static func nudgeRequestID(for reminderID: UUID) -> String {
        "reminder-\(reminderID.uuidString)-nudge"
    }

    /// Replaces any pending notifications for the reminder with one at `fireDate` (or none), plus
    /// a follow-up nudge `nudgeDelay` after it.
    @MainActor
    static func update(for reminder: Reminder, fireDate: Date?) {
        let center = UNUserNotificationCenter.current()
        let identifier = requestID(for: reminder.id)
        let nudgeIdentifier = nudgeRequestID(for: reminder.id)
        center.removePendingNotificationRequests(withIdentifiers: [identifier, nudgeIdentifier])

        guard let fireDate else { return }

        center.add(request(identifier: identifier, reminder: reminder, fireDate: fireDate))
        center.add(request(
            identifier: nudgeIdentifier,
            reminder: reminder,
            fireDate: fireDate.addingTimeInterval(nudgeDelay)
        ))
    }

    private static func request(identifier: String, reminder: Reminder, fireDate: Date) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.completionButtonText
        content.sound = .default
        content.userInfo = ["reminderID": reminder.id.uuidString]

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    }

    /// Removes pending and already-delivered notifications for the reminder, nudge included.
    nonisolated static func cancel(reminderID: UUID) {
        let center = UNUserNotificationCenter.current()
        let identifiers = [requestID(for: reminderID), nudgeRequestID(for: reminderID)]
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}
