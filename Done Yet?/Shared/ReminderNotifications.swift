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

    /// A nudge still owed for an occurrence that has already alerted. Kept apart from the next
    /// occurrence's nudge so rescheduling doesn't drop either.
    private nonisolated static func lateNudgeRequestID(for reminderID: UUID) -> String {
        "reminder-\(reminderID.uuidString)-late"
    }

    private nonisolated static func allRequestIDs(for reminderID: UUID) -> [String] {
        [requestID(for: reminderID), nudgeRequestID(for: reminderID), lateNudgeRequestID(for: reminderID)]
    }

    /// Replaces any pending notifications for the reminder with one at `fireDate` (or none) and a
    /// follow-up nudge `nudgeDelay` after it. `missedDate` is an occurrence that already passed
    /// uncompleted: its nudge is kept if it hasn't fired yet. `badge` is the app icon's number at
    /// a given moment.
    @MainActor
    static func update(for reminder: Reminder, fireDate: Date?, missedDate: Date?, badge: (Date) -> Int) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: allRequestIDs(for: reminder.id))

        func schedule(_ identifier: String, at date: Date) {
            center.add(request(identifier: identifier, reminder: reminder, fireDate: date, badge: badge(date)))
        }

        if let missedDate, missedDate.addingTimeInterval(nudgeDelay) > .now {
            schedule(lateNudgeRequestID(for: reminder.id), at: missedDate.addingTimeInterval(nudgeDelay))
        }
        guard let fireDate else { return }
        schedule(requestID(for: reminder.id), at: fireDate)
        schedule(nudgeRequestID(for: reminder.id), at: fireDate.addingTimeInterval(nudgeDelay))
    }

    private static func request(identifier: String, reminder: Reminder, fireDate: Date, badge: Int) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.completionButtonText
        content.sound = .default
        content.badge = NSNumber(value: badge)
        content.userInfo = ["reminderID": reminder.id.uuidString]

        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    }

    /// Removes pending and already-delivered notifications for the reminder, nudge included.
    nonisolated static func cancel(reminderID: UUID) {
        let center = UNUserNotificationCenter.current()
        let identifiers = allRequestIDs(for: reminderID)
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }
}
