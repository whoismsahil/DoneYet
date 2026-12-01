import Foundation

/// Reminders for one day: what falls on it, and what was done on it.
@Observable
@MainActor
final class TodayViewModel {
    struct Row: Identifiable {
        let id: UUID
        let title: String
        let time: String?
        let isDone: Bool
        /// Present for a live reminder; nil for one that was deleted after being done.
        let reminder: Reminder?
    }

    /// Days the strip offers: today through a year ahead, so a monthly or weekly repeat still
    /// shows its next 12 occurrences in list mode, not just the first couple.
    static let dayRange = 0...365

    private(set) var errorMessage: String?
    private var reminders: [Reminder] = []
    private var records: [CompletionRecord] = []
    private let calendar = Calendar.current
    /// Recreated on every load so the list reflects completions made from the widget.
    private var service = ReminderService()

    /// Days the strip offers: today, then only the coming days that have something on them.
    private(set) var days: [Date] = [Calendar.current.startOfDay(for: .now)]

    // Worked out once per load: the strip, list and calendar ask for days on every redraw, and
    // walking a year of repeats each time made the tab slow.
    @ObservationIgnored private var loadedDay = Date.distantPast
    @ObservationIgnored private var windowEnd = Date.distantPast
    @ObservationIgnored private var repeatDays: [UUID: Set<Date>] = [:]
    @ObservationIgnored private var doneByDay: [Date: Set<UUID>] = [:]
    @ObservationIgnored private var rowsCache: [Date: [Row]] = [:]

    /// Every reminder in `month`, day by day: a repeating reminder appears once per day it falls on.
    func rows(inMonth month: Date) -> [(day: Date, row: Row)] {
        monthGrid(for: month).compactMap { $0 }.flatMap { day in
            rows(on: day).map { (day: day, row: $0) }
        }
    }

    /// Whether the calendar can go back from `month`. Everything starts from today, so never before
    /// the current month.
    func canShowMonth(before month: Date) -> Bool {
        guard let start = calendar.dateInterval(of: .month, for: month)?.start else { return false }
        let thisMonth = calendar.dateInterval(of: .month, for: .now)?.start ?? start
        return start > thisMonth
    }

    /// The days of `month`'s grid, with nil padding before the 1st so columns line up with weekdays.
    func monthGrid(for month: Date) -> [Date?] {
        guard let interval = calendar.dateInterval(of: .month, for: month),
              let count = calendar.range(of: .day, in: .month, for: month)?.count else { return [] }
        let leading = (calendar.component(.weekday, from: interval.start) - calendar.firstWeekday + 7) % 7
        let days = (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
        return Array(repeating: nil, count: leading) + days.map(Optional.some)
    }

    /// How a day looks in the calendar: how many reminders fall on it, and whether they're all done.
    func summary(on day: Date) -> (count: Int, allDone: Bool) {
        let rows = rows(on: day)
        return (rows.count, !rows.isEmpty && rows.allSatisfy(\.isDone))
    }

    func load() {
        service = ReminderService()
        do {
            reminders = try service.activeReminders()
            records = try service.completionRecords()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        prepare()
    }

    private func prepare() {
        let today = calendar.startOfDay(for: .now)
        let recurrence = RecurrenceService(calendar: calendar)
        loadedDay = today
        windowEnd = calendar.date(byAdding: .day, value: Self.dayRange.upperBound, to: today) ?? today
        rowsCache = [:]
        doneByDay = Dictionary(grouping: records) { calendar.startOfDay(for: $0.completedAt) }
            .mapValues { Set($0.map(\.reminderID)) }
        repeatDays = [:]
        for reminder in reminders where reminder.repeats {
            var found = Set<Date>()
            var from = today
            while from <= windowEnd, let next = recurrence.occurrence(onOrAfterDay: from, for: reminder) {
                let day = calendar.startOfDay(for: next)
                guard day <= windowEnd, let after = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                found.insert(day)
                from = after
            }
            repeatDays[reminder.id] = found
        }
        days = Self.dayRange.compactMap { offset -> Date? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            return offset == 0 || !rows(on: day).isEmpty ? day : nil
        }
    }

    /// What's still to do on `day`. Everything starts from today: earlier days are empty, and
    /// done reminders are left out (they live in History).
    func rows(on day: Date) -> [Row] {
        let today = calendar.startOfDay(for: .now)
        let key = calendar.startOfDay(for: day)
        guard key >= today else { return [] }
        // Past midnight since the last load, the prepared days are stale: work it out directly.
        let isPrepared = today == loadedDay
        if isPrepared, let cached = rowsCache[key] { return cached }

        let recurrence = RecurrenceService(calendar: calendar)
        let isToday = key == today
        let doneToday = isPrepared
            ? doneByDay[key] ?? []
            : Set(records.filter { calendar.isDate($0.completedAt, inSameDayAs: day) }.map(\.reminderID))

        let open = reminders.filter { reminder in
            guard !doneToday.contains(reminder.id), reminder.repeats || reminder.state() != .done else { return false }
            if reminder.repeats, isPrepared, key <= windowEnd {
                if repeatDays[reminder.id]?.contains(key) == true { return true }
            } else if recurrence.occurs(on: day, for: reminder) {
                return true
            }
            // Undated reminders have no day of their own: they wait in today until done.
            return isToday && !reminder.repeats && reminder.scheduledDate == nil && !reminder.hasScheduledTime
        }

        // Timed first, by time; then the rest.
        let rows = open
            .map { Row(id: $0.id, title: $0.title, time: $0.scheduleSummary, isDone: false, reminder: $0) }
            .sorted { ($0.reminder?.minuteOfDay ?? Int.max) < ($1.reminder?.minuteOfDay ?? Int.max) }
        if isPrepared { rowsCache[key] = rows }
        return rows
    }

    /// Only today's reminders can be ticked off here.
    func canComplete(_ row: Row, on day: Date) -> Bool {
        guard calendar.isDateInToday(day), !row.isDone, let reminder = row.reminder else { return false }
        return reminder.canComplete()
    }

    /// Returns a toast message only for a repeating reminder, where it answers something the UI
    /// doesn't otherwise show (when it comes back) — a one-off completion already gets its own
    /// checkbox/strikethrough feedback, so it doesn't need a toast on top.
    func complete(_ reminder: Reminder) -> String? {
        defer { load() }
        do {
            guard try service.complete(reminder) else { return nil }
            return reminder.repeats ? reminder.repeatingCompletionToast() : nil
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func togglePause(_ reminder: Reminder) {
        perform { reminder.isPaused ? try service.resume(reminder) : try service.pause(reminder) }
    }

    func delete(_ reminder: Reminder) {
        perform { try service.delete(reminder) }
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
        load()
    }

    func clearError() {
        errorMessage = nil
    }
}

private extension Reminder {
    var minuteOfDay: Int? {
        guard let reminderHour, let reminderMinute else { return nil }
        return reminderHour * 60 + reminderMinute
    }
}
