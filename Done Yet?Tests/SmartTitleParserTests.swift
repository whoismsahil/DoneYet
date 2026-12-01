import Foundation
import Testing

@testable import Done_Yet_

/// "Now" is Monday 16 November 2026, 10:00 UTC.
struct SmartTitleParserTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    private func parse(_ text: String, lists: [SmartTitleParser.ListOption] = []) -> ParsedTitle {
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 16, hour: 10))!
        return SmartTitleParser(calendar: calendar, now: now).parse(text, lists: lists)
    }

    @Test func timeWithPeriods() {
        let result = parse("Lock door at 2 p.m.")
        #expect(result.title == "Lock door")
        #expect(result.hour == 14 && result.minute == 0)
        #expect(result.day == nil)
    }

    @Test func dailyMedicine() {
        let result = parse("Take medicine at 9pm every day")
        #expect(result.title == "Take medicine")
        #expect(result.repeatType == .everyDay)
        #expect(result.hour == 21)
    }

    @Test func fullDateAndMidnight() {
        let result = parse("Cancel subscription on 21st November 2026 at 12 am")
        #expect(result.title == "Cancel subscription")
        #expect(result.day == day(2026, 11, 21))
        #expect(result.hour == 0 && result.minute == 0)
    }

    @Test func tomorrowWithMinutes() {
        let result = parse("Call mom tomorrow at 4:30pm")
        #expect(result.title == "Call mom")
        #expect(result.day == day(2026, 11, 17))
        #expect(result.hour == 16 && result.minute == 30)
    }

    @Test func monthFirstWithoutYearRollsToNextYear() {
        let result = parse("Renew passport mar 3")
        #expect(result.title == "Renew passport")
        #expect(result.day == day(2027, 3, 3))
    }

    @Test func weekdayMeansTheComingOne() {
        #expect(parse("Gym friday").day == day(2026, 11, 20))
        #expect(parse("Standup monday").day == day(2026, 11, 16), "Today counts")
        #expect(parse("Standup next monday").day == day(2026, 11, 23))
    }

    @Test func everyWeekdayNameRepeatsWeekly() {
        let result = parse("Water plants every sunday")
        #expect(result.title == "Water plants")
        #expect(result.repeatType == .everyWeek)
        #expect(result.day == day(2026, 11, 22))
    }

    @Test func severalWeekdaysAreCustom() {
        let result = parse("Run every mon, wed and fri at 7am")
        #expect(result.title == "Run")
        #expect(result.repeatType == .custom)
        #expect(result.weekdays == [2, 4, 6])
        #expect(result.hour == 7)
    }

    @Test func everyNDays() {
        let result = parse("Change filter every 3 days")
        #expect(result.repeatType == .custom)
        #expect(result.interval == 3)
        #expect(result.title == "Change filter")
    }

    @Test func relativeDaysAndParts() {
        #expect(parse("Pay rent in 3 days").day == day(2026, 11, 19))
        #expect(parse("Read tonight").hour == 20)
        #expect(parse("Read tonight").day == day(2026, 11, 16))
        #expect(parse("Walk in the morning").hour == 9)
        #expect(parse("Lunch at noon").hour == 12)
        #expect(parse("Call at 5").hour == 17)
    }

    @Test func plainTitleIsUntouched() {
        let result = parse("Buy milk")
        #expect(result.title == "Buy milk")
        #expect(!result.hasSchedule)
        #expect(result.phrases.isEmpty)
    }

    @Test func wordsInsideOtherWordsAreLeftAlone() {
        let result = parse("Update todays notes")
        #expect(result.day == nil)
        #expect(result.title == "Update todays notes")
    }

    @Test func phrasesAreListedInOrder() {
        #expect(parse("Dentist tomorrow at 3pm").phrases == ["tomorrow", "at 3pm"])
    }

    private let groceries = SmartTitleParser.ListOption(id: UUID(), name: "Groceries")
    private let work = SmartTitleParser.ListOption(id: UUID(), name: "Work")

    @Test func listNameIsMatchedAndRemoved() {
        let result = parse("Buy milk in Groceries", lists: [groceries, work])
        #expect(result.title == "Buy milk")
        #expect(result.groupID == groceries.id)
    }

    @Test func listNameWorksWithScheduleWords() {
        let result = parse("Call mom tomorrow at 4pm in Work", lists: [groceries, work])
        #expect(result.title == "Call mom")
        #expect(result.groupID == work.id)
        #expect(result.day == day(2026, 11, 17))
        #expect(result.hour == 16)
    }

    @Test func unknownListNameIsLeftAsText() {
        let result = parse("Buy milk in Pantry", lists: [groceries, work])
        #expect(result.groupID == nil)
        #expect(result.title == "Buy milk in Pantry")
    }

    @Test func numericInPhraseIsNotMistakenForAList() {
        #expect(parse("Pay rent in 3 days", lists: [groceries, work]).groupID == nil)
    }

    @Test func longerListNameWinsOverAPrefixMatch() {
        let trips = SmartTitleParser.ListOption(id: UUID(), name: "Work Trips")
        let result = parse("Book flight in Work Trips", lists: [work, trips])
        #expect(result.groupID == trips.id)
    }
}
