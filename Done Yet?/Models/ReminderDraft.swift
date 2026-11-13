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
    var iconEmoji = ""
    var showsIconOnWidget = true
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
            scheduledDate: record.scheduledDate,
            iconEmoji: record.iconEmoji,
            showsIconOnWidget: record.showsIconOnWidget
        )
    }

    func apply(to reminder: Reminder) {
        reminder.title = title
        reminder.completionButtonText = completionButtonText
        reminder.repeatType = repeatType
        reminder.repeatInterval = repeatInterval
        reminder.weekdays = weekdays
        reminder.reminderHour = reminderHour
        reminder.reminderMinute = reminderMinute
        reminder.scheduledDate = scheduledDate
        reminder.iconEmoji = ReminderEmojiStyle.normalized(iconEmoji) ?? ""
        reminder.showsIconOnWidget = showsIconOnWidget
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
