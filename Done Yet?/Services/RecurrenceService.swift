import Foundation

/// Where a reminder stands right now.
nonisolated enum ReminderState {
    /// Due: show "DONE YET?".
    case due
    /// Scheduled for later and not done yet.
    case upcoming
    /// Completed (one-time), or the current occurrence is done and the next isn't due yet.
    case done
}

/// Pure date logic for reminders. All rules are evaluated in `calendar`, so time zones and
/// daylight-saving changes follow the user's calendar (wall-clock times stay the same).
///
/// Rules:
/// - An occurrence is due at the reminder's time on a matching day, or at the start of that day
///   when no time is set.
/// - Repeats are anchored to `scheduledDate` (or the creation day): weekly keeps that weekday,
///   monthly that day of the month, yearly that date (clamped to short months), custom intervals
///   count days from it.
/// - Completing advances to the first occurrence after the one just completed, so
///   completing early counts for the upcoming occurrence and nothing is skipped or repeated.
struct RecurrenceService {
    let calendar: Calendar

    init(calendar: Calendar = .current) {
        self.calendar = calendar
    }

    func state(of reminder: Reminder, at date: Date = .now) -> ReminderState {
        if !reminder.repeats, reminder.lastCompletedAt != nil {
            return .done
        }
        guard let next = reminder.nextOccurrence, date < next else {
            return .due
        }
        return reminder.repeats && reminder.lastCompletedAt != nil ? .done : .upcoming
    }

    /// The occurrence to store when a reminder is created, resumed, or its schedule changes.
    func initialOccurrence(for reminder: Reminder, now: Date = .now) -> Date? {
        guard reminder.repeats else {
            return oneTimeOccurrence(for: reminder, now: now)
        }

        let candidate = occurrence(onOrAfterDay: now, for: reminder)
        // Already completed this occurrence (e.g. edited after completing today): move past it.
        if let candidate, let last = reminder.lastCompletedAt, candidate <= last {
            return occurrence(after: last, for: reminder)
        }
        return candidate
    }

    /// The occurrence to store after completing a repeating reminder.
    func occurrenceAfterCompletion(of reminder: Reminder, at now: Date) -> Date? {
        let completedOccurrence = max(now, reminder.nextOccurrence ?? now)
        return occurrence(after: completedOccurrence, for: reminder)
    }

    /// When the next notification should fire, or nil when none should be scheduled.
    func notificationDate(for reminder: Reminder, now: Date = .now) -> Date? {
        guard reminder.isActive, reminder.hasScheduledTime else { return nil }

        if !reminder.repeats {
            guard reminder.lastCompletedAt == nil, let next = reminder.nextOccurrence, next > now else { return nil }
            return next
        }

        if let next = reminder.nextOccurrence, next > now {
            return next
        }
        // Missed occurrence: still remind at the following one.
        return occurrence(after: now, for: reminder)
    }

    /// First occurrence strictly after `date`.
    func occurrence(after date: Date, for reminder: Reminder) -> Date? {
        guard let sameDay = occurrence(onOrAfterDay: date, for: reminder) else { return nil }
        if sameDay > date { return sameDay }
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: sameDay)) else {
            return nil
        }
        return occurrence(onOrAfterDay: nextDay, for: reminder)
    }

    /// First repeating occurrence on the day of `date` or later (time of day is ignored).
    func occurrence(onOrAfterDay date: Date, for reminder: Reminder) -> Date? {
        guard reminder.repeats else { return nil }

        let anchor = anchorDay(for: reminder)
        var day = max(calendar.startOfDay(for: date), anchor)

        // Two years covers every rule, including yearly on 29 February.
        for _ in 0..<(366 * 2) {
            if matches(day, anchor: anchor, reminder: reminder) {
                return time(on: day, for: reminder)
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { return nil }
            day = next
        }
        return nil
    }

    /// Whether `reminder` has an occurrence on the day of `day`. One-time reminders fall on their
    /// scheduled day, or the day they're next due.
    func occurs(on day: Date, for reminder: Reminder) -> Bool {
        if reminder.repeats {
            guard let occurrence = occurrence(onOrAfterDay: day, for: reminder) else { return false }
            return calendar.isDate(occurrence, inSameDayAs: day)
        }
        guard let date = reminder.scheduledDate ?? reminder.nextOccurrence else { return false }
        return calendar.isDate(date, inSameDayAs: day)
    }

    // MARK: - Private

    private func oneTimeOccurrence(for reminder: Reminder, now: Date) -> Date? {
        if let scheduledDate = reminder.scheduledDate {
            return time(on: calendar.startOfDay(for: scheduledDate), for: reminder)
        }
        guard reminder.hasScheduledTime, let today = time(on: calendar.startOfDay(for: now), for: reminder) else {
            return nil
        }
        if today > now { return today }
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else {
            return nil
        }
        return time(on: tomorrow, for: reminder)
    }

    private func anchorDay(for reminder: Reminder) -> Date {
        calendar.startOfDay(for: reminder.scheduledDate ?? reminder.createdAt)
    }

    private func matches(_ day: Date, anchor: Date, reminder: Reminder) -> Bool {
        switch reminder.repeatType {
        case .never:
            return false
        case .everyDay:
            return true
        case .everyWeek:
            return weekday(of: day) == weekday(of: anchor)
        case .everyMonth:
            return dayOfMonth(day) == clampedDay(calendar.component(.day, from: anchor), in: day)
        case .everyYear:
            return calendar.component(.month, from: day) == calendar.component(.month, from: anchor)
                && dayOfMonth(day) == clampedDay(calendar.component(.day, from: anchor), in: day)
        case .custom:
            if let weekdays = reminder.weekdays, !weekdays.isEmpty {
                return weekdays.contains(weekday(of: day))
            }
            let interval = max(reminder.repeatInterval ?? 1, 1)
            let days = calendar.dateComponents([.day], from: anchor, to: day).day ?? 0
            return days % interval == 0
        }
    }

    /// The reminder's time on `day`, or the start of the day when it has no time.
    private func time(on day: Date, for reminder: Reminder) -> Date? {
        guard let hour = reminder.reminderHour, let minute = reminder.reminderMinute else { return day }
        // Skips forward over a daylight-saving gap instead of failing.
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day)
    }

    private func weekday(of date: Date) -> Int {
        calendar.component(.weekday, from: date)
    }

    private func dayOfMonth(_ date: Date) -> Int {
        calendar.component(.day, from: date)
    }

    private func clampedDay(_ day: Int, in month: Date) -> Int {
        let length = calendar.range(of: .day, in: .month, for: month)?.count ?? 28
        return min(day, length)
    }
}
