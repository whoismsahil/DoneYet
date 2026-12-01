import Foundation
import SwiftUI

@Observable
@MainActor
final class ReminderEditorViewModel {
    static let titleLimit = 40
    /// Room to type a schedule after the title ("… on 21st November 2026 at 12 am").
    static let inputLimit = 120
    var title: String = ""
    var repeatType: RepeatType = .never
    var repeatInterval: Int = 2
    var selectedWeekdays: Set<Int> = []
    var hasScheduledTime: Bool = false
    var scheduledTime: Date = ReminderEditorViewModel.defaultScheduledTime
    var hasScheduledDate: Bool = false
    var scheduledDate: Date = Calendar.current.startOfDay(for: .now)
    var completionButtonText: String = Reminder.defaultCompletionLabel
    var selectedGroupID: UUID?
    private(set) var groups: [ReminderGroup] = []
    /// The schedule last read from the title. Fields change only when this changes, so manual
    /// edits stick until the title says something new.
    private(set) var parsedTitle = ParsedTitle(title: "")
    /// Set when the user dismisses the detected schedule: the title is then kept word for word.
    private(set) var ignoresSmartTitle = false
    private let mode: ReminderEditorMode

    init(mode: ReminderEditorMode) {
        self.mode = mode
        groups = (try? ReminderService().groups()) ?? []

        if case .edit(let reminder) = mode {
            selectedGroupID = reminder.group?.id
            title = String(reminder.title.prefix(Self.titleLimit))
            repeatType = reminder.repeatType
            repeatInterval = max(reminder.repeatInterval ?? 2, 2)
            if let weekdays = reminder.weekdays {
                selectedWeekdays = Set(weekdays)
            }
            if let hour = reminder.reminderHour, let minute = reminder.reminderMinute {
                hasScheduledTime = true
                var components = DateComponents()
                components.hour = hour
                components.minute = minute
                scheduledTime = Calendar.current.date(from: components) ?? Self.defaultScheduledTime
            }
            if let date = reminder.scheduledDate {
                hasScheduledDate = true
                scheduledDate = Calendar.current.startOfDay(for: date)
            }
            completionButtonText = reminder.completionButtonText
        }
    }

    var canSave: Bool {
        !trimmedTitle.isEmpty
    }

    var hasEnteredTitle: Bool {
        !trimmedTitle.isEmpty
    }

    var previewTitle: String {
        trimmedTitle.isEmpty ? "YOUR REMINDER" : trimmedTitle.uppercased()
    }

    var previewButtonText: String {
        completionButtonText.isEmpty ? Reminder.defaultCompletionLabel : completionButtonText.uppercased()
    }

    /// Turning Date on by hand starts from today.
    func setHasScheduledDate(_ enabled: Bool) {
        if enabled, !hasScheduledDate { scheduledDate = Calendar.current.startOfDay(for: .now) }
        hasScheduledDate = enabled
    }

    /// Turning Time on by hand starts from 9 PM.
    func setHasScheduledTime(_ enabled: Bool) {
        if enabled, !hasScheduledTime { scheduledTime = Self.defaultScheduledTime }
        hasScheduledTime = enabled
    }

    // MARK: - Smart title

    /// Reads the schedule out of the title and fills in whatever changed.
    func titleDidChange() {
        guard !ignoresSmartTitle else { return }
        let listOptions = groups.map { SmartTitleParser.ListOption(id: $0.id, name: $0.name) }
        let new = SmartTitleParser().parse(title, lists: listOptions)
        let old = parsedTitle

        if new.day != old.day {
            if let day = new.day {
                hasScheduledDate = true
                scheduledDate = day
            } else if old.day != nil {
                hasScheduledDate = false
            }
        }
        if new.hour != old.hour || new.minute != old.minute {
            if let hour = new.hour {
                hasScheduledTime = true
                scheduledTime = Self.time(hour: hour, minute: new.minute ?? 0)
            } else if old.hour != nil {
                hasScheduledTime = false
            }
        }
        if new.repeatType != old.repeatType || new.weekdays != old.weekdays || new.interval != old.interval {
            if let type = new.repeatType {
                repeatType = type
                selectedWeekdays = new.weekdays
                if let interval = new.interval { repeatInterval = interval }
            } else if old.repeatType != nil {
                repeatType = .never
                selectedWeekdays = []
            }
        }
        if new.groupID != old.groupID {
            if let groupID = new.groupID {
                selectedGroupID = groupID
            } else if old.groupID != nil {
                selectedGroupID = nil
            }
        }
        parsedTitle = new
    }

    /// What was understood, for the chip under the title: ["Tomorrow", "4:30 PM", "Every day"].
    var detectedSchedule: [String] {
        guard !ignoresSmartTitle else { return [] }
        var parts: [String] = []
        if let day = parsedTitle.day {
            parts.append(Reminder.dayLabel(for: day, relativeTo: .now, calendar: .current))
        }
        if let hour = parsedTitle.hour {
            parts.append(Self.time(hour: hour, minute: parsedTitle.minute ?? 0).formatted(date: .omitted, time: .shortened))
        }
        if let type = parsedTitle.repeatType {
            parts.append(Self.repeatPhrase(type, weekdays: parsedTitle.weekdays, interval: parsedTitle.interval))
        }
        return parts
    }

    /// Keeps the typed words as the title and undoes what they filled in.
    func dismissSmartTitle() {
        let empty = ParsedTitle(title: title)
        let detected = parsedTitle
        parsedTitle = empty
        if detected.day != nil { hasScheduledDate = false }
        if detected.hour != nil { hasScheduledTime = false }
        if detected.repeatType != nil {
            repeatType = .never
            selectedWeekdays = []
        }
        if detected.groupID != nil { selectedGroupID = nil }
        ignoresSmartTitle = true
    }

    /// Quick picks under the title, minus kinds the title already covers.
    var suggestions: [String] {
        guard !ignoresSmartTitle else { return [] }
        var picks: [String] = []
        if parsedTitle.day == nil { picks += ["today", "tomorrow", "this weekend", "next week"] }
        if parsedTitle.hour == nil { picks += ["morning", "evening"] }
        if parsedTitle.repeatType == nil { picks += ["every day", "every week"] }
        return picks
    }

    func applySuggestion(_ phrase: String) {
        let base = title.trimmingCharacters(in: .whitespaces)
        title = String((base.isEmpty ? phrase : "\(base) \(phrase)").prefix(Self.inputLimit))
        titleDidChange()
    }

    func save() throws {
        let service = ReminderService()
        switch mode {
        case .add:
            try service.create(from: draft)
        case .edit(let reminder):
            try service.update(id: reminder.id, with: draft)
        }
    }

    private var draft: ReminderDraft {
        let hourMinute = hasScheduledTime ? Self.hourMinute(from: scheduledTime) : nil
        return ReminderDraft(
            title: trimmedTitle,
            completionButtonText: normalizedButtonText,
            repeatType: repeatType,
            repeatInterval: repeatIntervalValue,
            weekdays: weekdaysValue,
            reminderHour: hourMinute?.hour,
            reminderMinute: hourMinute?.minute,
            scheduledDate: hasScheduledDate ? Calendar.current.startOfDay(for: scheduledDate) : nil,
            groupID: selectedGroupID
        )
    }

    func toggleWeekday(_ weekday: Int) {
        if selectedWeekdays.contains(weekday) {
            selectedWeekdays.remove(weekday)
        } else {
            selectedWeekdays.insert(weekday)
        }
    }

    /// The title to save: what's left once the schedule words are taken out.
    private var trimmedTitle: String {
        var parsed = parsedTitle.title
        // A different list picked by hand means the list words weren't meant as one: keep them.
        if parsedTitle.groupID != nil, selectedGroupID != parsedTitle.groupID {
            parsed = SmartTitleParser().parse(title).title
        }
        let source = ignoresSmartTitle || parsed.isEmpty ? title : parsed
        return String(source.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.titleLimit))
    }

    private var normalizedButtonText: String {
        let trimmed = completionButtonText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Reminder.defaultCompletionLabel : trimmed.uppercased()
    }

    /// Custom repeats use the selected weekdays if any, otherwise every N days.
    private var repeatIntervalValue: Int? {
        guard repeatType == .custom, selectedWeekdays.isEmpty else { return nil }
        return repeatInterval
    }

    private var weekdaysValue: [Int]? {
        guard repeatType == .custom, !selectedWeekdays.isEmpty else { return nil }
        return selectedWeekdays.sorted()
    }

    private static var defaultScheduledTime: Date {
        var components = DateComponents()
        components.hour = 21
        components.minute = 0
        return Calendar.current.date(from: components) ?? .now
    }

    private static func time(hour: Int, minute: Int) -> Date {
        Calendar.current.date(from: DateComponents(hour: hour, minute: minute)) ?? .now
    }

    private static func repeatPhrase(_ type: RepeatType, weekdays: Set<Int>, interval: Int?) -> String {
        switch type {
        case .everyDay: return "Every day"
        case .everyWeek: return "Every week"
        case .everyMonth: return "Every month"
        case .everyYear: return "Every year"
        case .custom:
            if let interval { return "Every \(interval) days" }
            if weekdays == [2, 3, 4, 5, 6] { return "Weekdays" }
            if weekdays == [1, 7] { return "Weekends" }
            let names = weekdays.sorted().map { Calendar.current.shortWeekdaySymbols[$0 - 1] }
            return "Every " + names.joined(separator: ", ")
        case .never: return "Once"
        }
    }

    private static func hourMinute(from date: Date) -> (hour: Int, minute: Int) {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0, components.minute ?? 0)
    }
}
