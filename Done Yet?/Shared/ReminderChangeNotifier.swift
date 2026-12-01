import Foundation

/// Tells the app that reminder data changed, including changes made by the widget extension.
/// A Darwin notification crosses processes and is also delivered to the posting process.
enum ReminderChangeNotifier {
    nonisolated static let localName = Notification.Name("DoneYet.reminderDidChange")
    private nonisolated static let darwinName = "DoneYet.reminderDidChange" as CFString

    nonisolated static func post() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(darwinName),
            nil,
            nil,
            true
        )
    }

    /// Re-posts Darwin notifications as `localName` on the main queue. Call once at app launch.
    @MainActor
    static func startObserving() {
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            nil,
            { _, _, _, _, _ in
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: ReminderChangeNotifier.localName, object: nil)
                }
            },
            darwinName,
            nil,
            .deliverImmediately
        )
    }
}
