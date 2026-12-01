import Foundation

/// The user-editable fields of a reminder, used to create or update one.
struct ReminderDraft: Equatable {
    var title: String
    var completionButtonText = Reminder.defaultCompletionLabel
    var repeatType: RepeatType = .never
    var repeatInterval: Int?
    var weekdays: [Int]?
    var reminderHour: Int?
    var reminderMinute: Int?
    var scheduledDate: Date?
    /// The list this reminder belongs to, if any. Resolved to a `ReminderGroup` by the service,
    /// which has the context to fetch it.
    var groupID: UUID?
}

extension ReminderDraft {
    init(record: CompletionRecord) {
        self.init(
            title: record.title,
            completionButtonText: record.completionText.isEmpty ? Reminder.defaultCompletionLabel : record.completionText,
            repeatType: record.repeatType,
            repeatInterval: record.repeatInterval,
            weekdays: record.weekdays,
            reminderHour: record.reminderHour,
            reminderMinute: record.reminderMinute,
            scheduledDate: record.scheduledDate
        )
    }

    /// `group` is resolved by the caller, which has the context to fetch it from `groupID`.
    func apply(to reminder: Reminder, group: ReminderGroup?) {
        reminder.title = title
        reminder.completionButtonText = completionButtonText
        reminder.repeatType = repeatType
        reminder.repeatInterval = repeatInterval
        reminder.weekdays = weekdays
        reminder.reminderHour = reminderHour
        reminder.reminderMinute = reminderMinute
        reminder.scheduledDate = scheduledDate
        reminder.group = group
    }

    func hasSameSchedule(as reminder: Reminder) -> Bool {
        repeatType == reminder.repeatType
            && repeatInterval == reminder.repeatInterval
            && weekdays == reminder.weekdays
            && reminderHour == reminder.reminderHour
            && reminderMinute == reminder.reminderMinute
            && scheduledDate == reminder.scheduledDate
    }
}
