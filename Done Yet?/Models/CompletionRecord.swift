import Foundation
import SwiftData

/// One completion of a reminder. Keeps a snapshot of the reminder so History
/// stays accurate after the reminder is edited or deleted, and so it can be restored.
@Model
final class CompletionRecord {
    var id: UUID
    var reminderID: UUID
    var completedAt: Date
    var title: String = ""
    var completionText: String
    var repeatTypeRaw: String = RepeatType.never.rawValue
    var repeatInterval: Int?
    var weekdays: [Int]?
    var reminderHour: Int?
    var reminderMinute: Int?
    var scheduledDate: Date?
    var iconEmoji: String = ""
    var showsIconOnWidget: Bool = true

    init(reminder: Reminder, completedAt: Date) {
        self.id = UUID()
        self.reminderID = reminder.id
        self.completedAt = completedAt
        self.title = reminder.title
        self.completionText = reminder.completionButtonText
        self.repeatTypeRaw = reminder.repeatTypeRaw
        self.repeatInterval = reminder.repeatInterval
        self.weekdays = reminder.weekdays
        self.reminderHour = reminder.reminderHour
        self.reminderMinute = reminder.reminderMinute
        self.scheduledDate = reminder.scheduledDate
        self.iconEmoji = reminder.iconEmoji
        self.showsIconOnWidget = reminder.showsIconOnWidget
    }

    var repeatType: RepeatType {
        RepeatType(rawValue: repeatTypeRaw) ?? .never
    }
}
