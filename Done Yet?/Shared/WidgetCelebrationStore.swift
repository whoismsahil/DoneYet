import Foundation

/// Remembers when a reminder was last completed from the widget, so the widget can play
/// a short confirmation animation.
enum WidgetCelebrationStore {
    nonisolated static let duration: TimeInterval = 2.2
    private nonisolated static let storageKey = "widget_celebrate_at"

    private nonisolated static var defaults: UserDefaults? {
        UserDefaults(suiteName: AppGroupConstants.identifier)
    }

    nonisolated static func record(at date: Date = .now) {
        defaults?.set(date, forKey: storageKey)
    }

    nonisolated static func isCelebrating(at date: Date) -> Bool {
        guard let end = celebrationEnd else { return false }
        return date < end && date >= end.addingTimeInterval(-duration)
    }

    /// When the most recent celebration ends.
    nonisolated static var celebrationEnd: Date? {
        (defaults?.object(forKey: storageKey) as? Date)?.addingTimeInterval(duration)
    }
}
