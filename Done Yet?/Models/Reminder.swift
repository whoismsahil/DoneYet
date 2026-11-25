import Foundation
import SwiftData

@Model
final class Reminder {
    static let defaultCompletionLabel = "DONE YET?"

    var id: UUID
    var title: String
    var completionButtonText: String

    /// Stored as a raw string so the value persists reliably in SwiftData.
    var repeatTypeRaw: String = RepeatType.never.rawValue
    /// Custom repeat: every N days. Ignored when `weekdays` is set.
    var repeatInterval: Int?
    /// Custom repeat: Calendar weekday numbers (1 = Sunday … 7 = Saturday).
    var weekdays: [Int]?

    var reminderHour: Int?
    var reminderMinute: Int?
    /// Start of the chosen day. One-time: the day it is due. Repeating: the anchor day.
    var scheduledDate: Date?

    var createdAt: Date
    var updatedAt: Date

    /// One-time reminders become inactive once completed; repeating reminders when paused.
    var isActive: Bool

    var lastCompletedAt: Date?
    /// When the current (or upcoming) occurrence becomes due. See `RecurrenceService`.
    var nextOccurrence: Date?
    // Left over from the removed emoji feature; kept so saved data still opens. Unused.
    var iconEmoji: String = ""
    var showsIconOnWidget: Bool = true

    /// The list this reminder belongs to, if any. Deleting the group un-assigns its reminders
    /// rather than deleting them.
    @Relationship(deleteRule: .nullify)
    var group: ReminderGroup?

    init(
        id: UUID = UUID(),
        title: String,
        completionButtonText: String = Reminder.defaultCompletionLabel,
        repeatType: RepeatType = .never,
        repeatInterval: Int? = nil,
        weekdays: [Int]? = nil,
        reminderHour: Int? = nil,
        reminderMinute: Int? = nil,
        scheduledDate: Date? = nil
    ) {
        let now = Date()
        self.id = id
        self.title = title
        self.completionButtonText = completionButtonText
        self.repeatTypeRaw = repeatType.rawValue
        self.repeatInterval = repeatInterval
        self.weekdays = weekdays
        self.reminderHour = reminderHour
        self.reminderMinute = reminderMinute
        self.scheduledDate = scheduledDate
        self.createdAt = now
        self.updatedAt = now
        self.isActive = true
    }
}

extension Reminder {
    var repeatType: RepeatType {
        get { RepeatType(rawValue: repeatTypeRaw) ?? .never }
        set { repeatTypeRaw = newValue.rawValue }
    }

    var repeats: Bool {
        repeatType.isRepeating
    }

    var hasScheduledDate: Bool {
        scheduledDate != nil
    }

    var hasScheduledTime: Bool {
        reminderHour != nil && reminderMinute != nil
    }

    var isPaused: Bool {
        repeats && !isActive
    }

    func state(at date: Date = .now) -> ReminderState {
        RecurrenceService().state(of: self, at: date)
    }

    /// Due now (shows "DONE YET?").
    func isPending(at date: Date = .now) -> Bool {
        state(at: date) == .due
    }

    /// Can be marked complete in the app: due, or upcoming (completing early counts for that occurrence).
    func canComplete(at date: Date = .now) -> Bool {
        isActive && state(at: date) != .done
    }

    var scheduleSummary: String? {
        guard hasScheduledTime,
              let hour = reminderHour,
              let minute = reminderMinute else { return nil }

        var components = DateComponents()
        components.hour = hour
        components.minute = minute

        let calendar = Calendar.current
        guard let date = calendar.date(from: components) else { return nil }

        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    var repeatSummary: String {
        switch repeatType {
        case .never:
            return "Never"
        case .everyDay:
            return "Daily"
        case .everyWeek:
            return "Weekly"
        case .everyMonth:
            return "Monthly"
        case .everyYear:
            return "Yearly"
        case .custom:
            if let interval = repeatInterval, interval > 1 {
                return "Every \(interval) days"
            }
            if let weekdays, !weekdays.isEmpty {
                let symbols = Calendar.current.shortWeekdaySymbols
                let names = weekdays.sorted().compactMap { (day: Int) -> String? in
                    guard day >= 1, day <= 7 else { return nil }
                    return symbols[day - 1]
                }
                if names.isEmpty {
                    return "Custom"
                }
                return names.joined(separator: ", ")
            }
            return "Custom"
        }
    }

    var metadataLine: String {
        var parts = [repeatSummary]
        if hasScheduledDate, let date = scheduledDate {
            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            parts.append(formatter.string(from: date))
        }
        if let time = scheduleSummary {
            parts.append(time)
        }
        return parts.joined(separator: " · ")
    }

    var displayTitle: String {
        title.uppercased()
    }

    var completedDisplayText: String {
        "\(completionButtonText) ✓"
    }

    func nextOccurrenceSummary(relativeTo date: Date = .now, calendar: Calendar = .current) -> String? {
        guard let nextOccurrence else { return nil }

        let formatter = DateFormatter()
        formatter.timeStyle = .short

        let dayStart = calendar.startOfDay(for: date)
        let nextDayStart = calendar.startOfDay(for: nextOccurrence)

        let dayLabel: String
        if nextDayStart == dayStart {
            dayLabel = "Today"
        } else if let tomorrow = calendar.date(byAdding: .day, value: 1, to: dayStart),
                  nextDayStart == calendar.startOfDay(for: tomorrow) {
            dayLabel = "Tomorrow"
        } else {
            formatter.dateStyle = .medium
            formatter.timeStyle = .none
            dayLabel = formatter.string(from: nextOccurrence)
            formatter.dateStyle = .none
        }

        if hasScheduledTime {
            return "\(dayLabel) · \(formatter.string(from: nextOccurrence))"
        }

        return dayLabel
    }

    func repeatingCompletionToast(relativeTo date: Date = .now, calendar: Calendar = .current) -> String {
        guard let nextOccurrence else {
            switch repeatType {
            case .everyDay:
                return "Done. Repeats tomorrow."
            case .everyWeek:
                return "Done. Repeats next week."
            case .everyMonth:
                return "Done. Repeats next month."
            case .everyYear:
                return "Done. Repeats next year."
            case .custom:
                if let interval = repeatInterval, interval > 1 {
                    return "Done. Repeats in \(interval) days."
                }
                return "Done. Repeats later."
            case .never:
                return "Done."
            }
        }

        return "Done. Next: \(nextOccurrencePhrase(for: nextOccurrence, relativeTo: date, calendar: calendar))."
    }

    private func nextOccurrencePhrase(for nextOccurrence: Date, relativeTo date: Date, calendar: Calendar) -> String {
        let timeFormatter = DateFormatter()
        timeFormatter.timeStyle = .short

        let dayStart = calendar.startOfDay(for: date)
        let nextDayStart = calendar.startOfDay(for: nextOccurrence)
        let days = calendar.dateComponents([.day], from: dayStart, to: nextDayStart).day ?? 0

        let dayPhrase: String
        if days == 0 {
            dayPhrase = "today"
        } else if days == 1 {
            dayPhrase = "tomorrow"
        } else if days < 7 {
            let weekdayFormatter = DateFormatter()
            weekdayFormatter.dateFormat = "EEEE"
            dayPhrase = weekdayFormatter.string(from: nextOccurrence)
        } else {
            let dateFormatter = DateFormatter()
            dateFormatter.dateStyle = .medium
            dateFormatter.timeStyle = .none
            dayPhrase = dateFormatter.string(from: nextOccurrence)
        }

        if hasScheduledTime {
            return "\(dayPhrase) at \(timeFormatter.string(from: nextOccurrence))"
        }

        return dayPhrase
    }
}
