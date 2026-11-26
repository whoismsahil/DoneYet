import SwiftUI

@Observable
@MainActor
final class HomeViewModel {
    private(set) var reminders: [Reminder] = []
    private(set) var pausedReminders: [Reminder] = []
    private(set) var groups: [ReminderGroup] = []
    private(set) var errorMessage: String?

    var hasAnyReminders: Bool {
        !reminders.isEmpty || !pausedReminders.isEmpty
    }

    /// Owns the context the displayed reminders belong to. Replaced on every load so the
    /// list reflects changes saved by the widget extension.
    private var service = ReminderService()

    func loadReminders() {
        service = ReminderService()
        do {
            reminders = try service.activeReminders()
            pausedReminders = try service.pausedReminders()
            groups = try service.groups()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ reminder: Reminder) {
        perform { try service.delete(reminder) }
    }

    func pause(_ reminder: Reminder) {
        perform { try service.pause(reminder) }
    }

    func resume(_ reminder: Reminder) {
        perform { try service.resume(reminder) }
    }

    /// Returns a toast message only for a repeating reminder, where it answers something the UI
    /// doesn't otherwise show (when it comes back) — a one-off completion already gets its own
    /// checkbox/strikethrough feedback, so it doesn't need a toast on top.
    func complete(_ reminder: Reminder) -> String? {
        var message: String?
        perform {
            guard try service.complete(reminder) else { return }
            message = reminder.repeats ? reminder.repeatingCompletionToast() : nil
        }
        return message
    }

    private func perform(_ action: () throws -> Void) {
        var actionError: Error?
        do {
            try action()
        } catch {
            actionError = error
        }
        loadReminders()
        if let actionError {
            errorMessage = actionError.localizedDescription
        }
    }

    func clearError() {
        errorMessage = nil
    }
}
