import Foundation

extension WidgetReminder {
    /// What the widget shows for `reminder` at `date`.
    @MainActor
    init(reminder: Reminder, at date: Date) {
        // A paused reminder shows no button and no schedule.
        let state: ReminderState = reminder.isPaused ? .upcoming : reminder.state(at: date)

        self.init(
            id: reminder.id,
            title: reminder.displayTitle,
            pickerLabel: reminder.title,
            buttonText: reminder.completionButtonText,
            status: state == .done ? .completed : .pending,
            completedDisplayText: reminder.completedDisplayText,
            // Nothing comes next for a paused reminder or a completed one-time reminder.
            nextOccurrence: reminder.isPaused || (!reminder.repeats && state == .done) ? nil : reminder.nextOccurrence,
            repeatType: reminder.repeatType,
            hasScheduledDate: reminder.hasScheduledDate,
            showsUpcomingSchedule: state == .upcoming,
            isPaused: reminder.isPaused
        )
    }
}
