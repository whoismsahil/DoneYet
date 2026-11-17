import Foundation
import Testing

@testable import Done_Yet_

/// Dates are in UTC unless a test says otherwise. 17 August 2026 is a Monday.
struct RecurrenceServiceTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private var service: RecurrenceService { RecurrenceService(calendar: calendar) }

    private func makeReminder(
        _ repeatType: RepeatType,
        hour: Int? = 22,
        minute: Int? = 0,
        repeatInterval: Int? = nil,
        weekdays: [Int]? = nil,
        scheduledDate: Date? = nil,
        createdAt: Date
    ) -> Reminder {
        let reminder = Reminder(
            title: "Test",
            repeatType: repeatType,
            repeatInterval: repeatInterval,
            weekdays: weekdays,
            reminderHour: hour,
            reminderMinute: minute,
            scheduledDate: scheduledDate
        )
        reminder.createdAt = createdAt
        return reminder
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, minute: Int = 0, in calendar: Calendar? = nil) -> Date {
        (calendar ?? self.calendar).date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    /// Completes the reminder the way `ReminderService.complete` does.
    private func complete(_ reminder: Reminder, at now: Date) {
        reminder.nextOccurrence = service.occurrenceAfterCompletion(of: reminder, at: now)
        reminder.lastCompletedAt = now
    }

    // MARK: - Daily

    @Test func dailyCreatedBeforeTimeIsUpcomingUntilThen() {
        let reminder = makeReminder(.everyDay, createdAt: date(2026, 8, 17, hour: 9))
        reminder.nextOccurrence = service.initialOccurrence(for: reminder, now: date(2026, 8, 17, hour: 9))

        #expect(reminder.nextOccurrence == date(2026, 8, 17, hour: 22))
        #expect(service.state(of: reminder, at: date(2026, 8, 17, hour: 21)) == .upcoming)
        #expect(service.state(of: reminder, at: date(2026, 8, 17, hour: 22)) == .due)
    }

    @Test func dailyCreatedAfterTimeIsDueToday() {
        let now = date(2026, 8, 17, hour: 23)
        let reminder = makeReminder(.everyDay, createdAt: now)
        reminder.nextOccurrence = service.initialOccurrence(for: reminder, now: now)

        #expect(reminder.nextOccurrence == date(2026, 8, 17, hour: 22))
        #expect(service.state(of: reminder, at: now) == .due)

        complete(reminder, at: now)
        #expect(reminder.nextOccurrence == date(2026, 8, 18, hour: 22))
        #expect(service.state(of: reminder, at: now) == .done)
    }

    @Test func completingOnTimeAdvancesOneDay() {
        let reminder = makeReminder(.everyDay, createdAt: date(2026, 8, 17, hour: 9))
        reminder.nextOccurrence = date(2026, 8, 17, hour: 22)

        complete(reminder, at: date(2026, 8, 17, hour: 22, minute: 4))

        #expect(reminder.nextOccurrence == date(2026, 8, 18, hour: 22))
        #expect(service.state(of: reminder, at: date(2026, 8, 18, hour: 21)) == .done)
        #expect(service.state(of: reminder, at: date(2026, 8, 18, hour: 22)) == .due)
    }

    @Test func completingEarlyCountsForTheUpcomingOccurrence() {
        let reminder = makeReminder(.everyDay, createdAt: date(2026, 8, 17, hour: 9))
        reminder.nextOccurrence = date(2026, 8, 17, hour: 22)

        complete(reminder, at: date(2026, 8, 17, hour: 20))

        #expect(reminder.nextOccurrence == date(2026, 8, 18, hour: 22))
    }

    @Test func completingAMissedOccurrenceKeepsTodays() {
        let reminder = makeReminder(.everyDay, createdAt: date(2026, 8, 10, hour: 9))
        reminder.lastCompletedAt = date(2026, 8, 15, hour: 22)
        reminder.nextOccurrence = date(2026, 8, 16, hour: 22)

        complete(reminder, at: date(2026, 8, 17, hour: 10))

        #expect(reminder.nextOccurrence == date(2026, 8, 17, hour: 22))
    }

    @Test func untimedDailyIsDueAllDay() {
        let reminder = makeReminder(.everyDay, hour: nil, minute: nil, createdAt: date(2026, 8, 17, hour: 9))
        reminder.nextOccurrence = service.initialOccurrence(for: reminder, now: date(2026, 8, 17, hour: 9))

        #expect(reminder.nextOccurrence == date(2026, 8, 17))
        #expect(service.state(of: reminder, at: date(2026, 8, 17, hour: 9)) == .due)

        complete(reminder, at: date(2026, 8, 17, hour: 12))
        #expect(reminder.nextOccurrence == date(2026, 8, 18))
    }

    @Test func editingAfterCompletingTodayDoesNotReopenToday() {
        let reminder = makeReminder(.everyDay, hour: 23, createdAt: date(2026, 8, 17, hour: 9))
        reminder.lastCompletedAt = date(2026, 8, 17, hour: 22, minute: 30)

        let next = service.initialOccurrence(for: reminder, now: date(2026, 8, 17, hour: 22, minute: 45))
        #expect(next == date(2026, 8, 17, hour: 23))

        reminder.reminderHour = 21
        let afterEdit = service.initialOccurrence(for: reminder, now: date(2026, 8, 17, hour: 22, minute: 45))
        #expect(afterEdit == date(2026, 8, 18, hour: 21))
    }

    // MARK: - Weekly, monthly, yearly, custom

    @Test func weeklyKeepsTheAnchorWeekday() {
        let reminder = makeReminder(.everyWeek, createdAt: date(2026, 8, 17, hour: 9))
        reminder.nextOccurrence = date(2026, 8, 17, hour: 22)

        complete(reminder, at: date(2026, 8, 19, hour: 8))

        #expect(reminder.nextOccurrence == date(2026, 8, 24, hour: 22))
    }

    @Test func weeklyNotYetStartedIsUpcoming() {
        let reminder = makeReminder(.everyWeek, scheduledDate: date(2026, 8, 24), createdAt: date(2026, 8, 19))
        reminder.nextOccurrence = service.initialOccurrence(for: reminder, now: date(2026, 8, 19, hour: 9))

        #expect(reminder.nextOccurrence == date(2026, 8, 24, hour: 22))
        #expect(service.state(of: reminder, at: date(2026, 8, 19, hour: 9)) == .upcoming)
    }

    @Test func monthlyOnThe31stClampsToShortMonths() {
        let reminder = makeReminder(.everyMonth, hour: 9, scheduledDate: date(2026, 1, 31), createdAt: date(2026, 1, 1))

        #expect(service.occurrence(after: date(2026, 1, 31, hour: 10), for: reminder) == date(2026, 2, 28, hour: 9))
        #expect(service.occurrence(after: date(2026, 2, 28, hour: 10), for: reminder) == date(2026, 3, 31, hour: 9))
    }

    @Test func monthlyDoesNotDriftWithCompletionDate() {
        let reminder = makeReminder(.everyMonth, hour: 9, scheduledDate: date(2026, 8, 5), createdAt: date(2026, 8, 1))
        reminder.nextOccurrence = date(2026, 8, 5, hour: 9)

        complete(reminder, at: date(2026, 8, 9, hour: 12))

        #expect(reminder.nextOccurrence == date(2026, 9, 5, hour: 9))
    }

    @Test func yearlyUsesScheduledDate() {
        let reminder = makeReminder(.everyYear, hour: 14, scheduledDate: date(2026, 12, 25), createdAt: date(2026, 8, 17))

        #expect(service.initialOccurrence(for: reminder, now: date(2026, 8, 22)) == date(2026, 12, 25, hour: 14))
        #expect(service.occurrence(after: date(2026, 12, 25, hour: 14), for: reminder) == date(2027, 12, 25, hour: 14))
    }

    @Test func yearlyOnLeapDayFallsBackTo28th() {
        let reminder = makeReminder(.everyYear, hour: 9, scheduledDate: date(2028, 2, 29), createdAt: date(2028, 1, 1))

        #expect(service.occurrence(after: date(2028, 2, 29, hour: 10), for: reminder) == date(2029, 2, 28, hour: 9))
    }

    @Test func customWeekdaysWinOverInterval() {
        // Wednesday = 4, Friday = 6. An interval left over from the editor is ignored.
        let reminder = makeReminder(.custom, repeatInterval: 3, weekdays: [4, 6], createdAt: date(2026, 8, 17))

        #expect(service.occurrence(after: date(2026, 8, 17, hour: 10), for: reminder) == date(2026, 8, 19, hour: 22))
        #expect(service.occurrence(after: date(2026, 8, 19, hour: 22), for: reminder) == date(2026, 8, 21, hour: 22))
    }

    @Test func customIntervalCountsFromAnchor() {
        let reminder = makeReminder(.custom, repeatInterval: 3, createdAt: date(2026, 8, 17, hour: 9))
        reminder.nextOccurrence = date(2026, 8, 17, hour: 22)

        complete(reminder, at: date(2026, 8, 18, hour: 9))

        #expect(reminder.nextOccurrence == date(2026, 8, 20, hour: 22))
    }

    // MARK: - One-time

    @Test func oneTimeDoneAfterCompletion() {
        let reminder = makeReminder(.never, hour: nil, minute: nil, createdAt: date(2026, 8, 17))

        #expect(service.initialOccurrence(for: reminder, now: date(2026, 8, 17)) == nil)
        #expect(service.state(of: reminder, at: date(2026, 8, 17)) == .due)

        reminder.lastCompletedAt = date(2026, 8, 17, hour: 10)
        #expect(service.state(of: reminder, at: date(2026, 8, 17, hour: 11)) == .done)
    }

    @Test func oneTimeWithPassedTimeMovesToTomorrow() {
        let reminder = makeReminder(.never, hour: 21, createdAt: date(2026, 8, 17))

        #expect(service.initialOccurrence(for: reminder, now: date(2026, 8, 17, hour: 20)) == date(2026, 8, 17, hour: 21))
        #expect(service.initialOccurrence(for: reminder, now: date(2026, 8, 17, hour: 22)) == date(2026, 8, 18, hour: 21))
    }

    @Test func oneTimeWithDateIsUpcomingUntilDue() {
        let reminder = makeReminder(.never, hour: 9, scheduledDate: date(2026, 8, 20), createdAt: date(2026, 8, 17))
        reminder.nextOccurrence = service.initialOccurrence(for: reminder, now: date(2026, 8, 17))

        #expect(reminder.nextOccurrence == date(2026, 8, 20, hour: 9))
        #expect(service.state(of: reminder, at: date(2026, 8, 20, hour: 8)) == .upcoming)
        #expect(service.state(of: reminder, at: date(2026, 8, 20, hour: 9)) == .due)
    }

    // MARK: - Notifications

    @Test func overdueOneTimeIsNotNotifiedAgain() {
        let reminder = makeReminder(.never, hour: 9, scheduledDate: date(2026, 8, 17), createdAt: date(2026, 8, 17))
        reminder.nextOccurrence = date(2026, 8, 17, hour: 9)

        #expect(service.notificationDate(for: reminder, now: date(2026, 8, 17, hour: 8)) == date(2026, 8, 17, hour: 9))
        #expect(service.notificationDate(for: reminder, now: date(2026, 8, 17, hour: 10)) == nil)
    }

    @Test func missedRepeatingStillNotifiesNextOccurrence() {
        let reminder = makeReminder(.everyDay, createdAt: date(2026, 8, 10))
        reminder.nextOccurrence = date(2026, 8, 15, hour: 22)

        #expect(service.notificationDate(for: reminder, now: date(2026, 8, 17, hour: 23)) == date(2026, 8, 18, hour: 22))
    }

    @Test func pausedOrUntimedRemindersAreNotNotified() {
        let paused = makeReminder(.everyDay, createdAt: date(2026, 8, 17))
        paused.nextOccurrence = date(2026, 8, 18, hour: 22)
        paused.isActive = false
        #expect(service.notificationDate(for: paused, now: date(2026, 8, 17)) == nil)

        let untimed = makeReminder(.everyDay, hour: nil, minute: nil, createdAt: date(2026, 8, 17))
        untimed.nextOccurrence = date(2026, 8, 18)
        #expect(service.notificationDate(for: untimed, now: date(2026, 8, 17)) == nil)
    }

    // MARK: - Daylight saving

    @Test func dailyKeepsWallClockTimeAcrossDaylightSaving() {
        var newYork = Calendar(identifier: .gregorian)
        newYork.timeZone = TimeZone(identifier: "America/New_York")!
        let service = RecurrenceService(calendar: newYork)
        let reminder = makeReminder(.everyDay, hour: 9, createdAt: date(2026, 3, 7, in: newYork))

        // Clocks go forward on 8 March 2026.
        let next = service.occurrence(after: date(2026, 3, 7, hour: 9, in: newYork), for: reminder)
        #expect(next == date(2026, 3, 8, hour: 9, in: newYork))
        #expect(newYork.component(.hour, from: next!) == 9)
    }

    // MARK: - Day membership (Today tab)

    @Test func weeklyFallsOnlyOnItsWeekday() {
        let reminder = makeReminder(.everyWeek, createdAt: date(2026, 8, 17, hour: 9))
        #expect(service.occurs(on: date(2026, 8, 24, hour: 12), for: reminder))
        #expect(!service.occurs(on: date(2026, 8, 25, hour: 12), for: reminder))
        #expect(!service.occurs(on: date(2026, 8, 16), for: reminder), "Nothing before the anchor day")
    }

    @Test func oneTimeFallsOnItsScheduledDay() {
        let reminder = makeReminder(.never, scheduledDate: date(2026, 11, 21), createdAt: date(2026, 11, 14))
        #expect(service.occurs(on: date(2026, 11, 21, hour: 23), for: reminder))
        #expect(!service.occurs(on: date(2026, 11, 20), for: reminder))
    }

    @Test func undatedOneTimeFallsOnItsNextOccurrence() {
        let reminder = makeReminder(.never, scheduledDate: nil, createdAt: date(2026, 11, 14))
        #expect(!service.occurs(on: date(2026, 11, 14), for: reminder))
        reminder.nextOccurrence = date(2026, 11, 15, hour: 22)
        #expect(service.occurs(on: date(2026, 11, 15), for: reminder))
    }
}
