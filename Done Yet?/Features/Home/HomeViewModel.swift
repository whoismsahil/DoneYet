import SwiftUI

@Observable
@MainActor
final class HomeViewModel {
    private(set) var reminders: [Reminder] = []
    private(set) var pausedReminders: [Reminder] = []
    private(set) var errorMessage: String?
    var filter: ReminderListFilter = .all

    var filteredActiveReminders: [Reminder] {
        guard filter != .paused else { return [] }
        return reminders.filter { filter.matchesType($0.repeatType) }
    }

    var filteredPausedReminders: [Reminder] {
        switch filter {
        case .all, .paused:
            return pausedReminders
        default:
            return pausedReminders.filter { filter.matchesType($0.repeatType) }
        }
    }

    var hasAnyReminders: Bool {
        !reminders.isEmpty || !pausedReminders.isEmpty
    }

    var hasVisibleReminders: Bool {
        !filteredActiveReminders.isEmpty || !filteredPausedReminders.isEmpty
    }

    var availableFilters: [ReminderListFilter] {
        guard hasAnyReminders else { return [] }

        let types = Set((reminders + pausedReminders).map(\.repeatType))
        var filters: [ReminderListFilter] = [.all]

        for filter in ReminderListFilter.allCases {
            guard let type = filter.matchingRepeatType, types.contains(type) else { continue }
            filters.append(filter)
        }

        if !pausedReminders.isEmpty {
            filters.append(.paused)
        }

        return filters
    }

    /// Owns the context the displayed reminders belong to. Replaced on every load so the
    /// list reflects changes saved by the widget extension.
    private var service = ReminderService()

    func loadReminders() {
        service = ReminderService()
        do {
            reminders = try service.activeReminders()
            pausedReminders = try service.pausedReminders()
            errorMessage = nil
            if !availableFilters.contains(filter) {
                filter = .all
            }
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

    /// Returns the confirmation message, or nil if nothing was completed.
    func complete(_ reminder: Reminder) -> String? {
        var message: String?
        perform {
            guard try service.complete(reminder) else { return }
            message = reminder.repeats ? reminder.repeatingCompletionToast() : "Done"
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
