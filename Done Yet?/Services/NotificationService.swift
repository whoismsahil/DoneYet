import Foundation
import UserNotifications

/// Notification permission state for the UI. Scheduling lives in `ReminderNotifications`.
@Observable
@MainActor
final class NotificationService {
    private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    init() {
        ReminderNotificationCenterDelegate.shared.activate()
        Task { await refreshAuthorizationStatus() }
    }

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    /// Asks for permission, then schedules notifications for existing reminders if granted.
    @discardableResult
    func requestPermission() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        await refreshAuthorizationStatus()
        if granted {
            ReminderService().refreshNotifications()
        }
        return granted
    }
}

final class ReminderNotificationCenterDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderNotificationCenterDelegate()

    func activate() {
        UNUserNotificationCenter.current().delegate = self
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
