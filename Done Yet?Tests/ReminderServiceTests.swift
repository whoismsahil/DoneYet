import Foundation
import SwiftData
import Testing

@testable import Done_Yet_

@MainActor
struct ReminderServiceTests {
    private func makeService() throws -> ReminderService {
        let schema = Schema([Reminder.self, CompletionRecord.self, ReminderGroup.self])
        let container = try ModelContainer(for: schema, configurations: [ModelConfiguration(isStoredInMemoryOnly: true)])
        return ReminderService(context: ModelContext(container))
    }

    @Test func restoringRemovesTheEntryFromHistory() throws {
        let service = try makeService()
        let reminder = try service.create(from: ReminderDraft(title: "Lock the door"))
        #expect(try service.complete(reminder))
        #expect(try service.completionRecords().count == 1)

        try service.restore(from: try #require(service.completionRecords().first))

        #expect(try service.completionRecords().isEmpty)
        #expect(try service.activeReminders().map(\.title) == ["Lock the door"])
    }

    @Test func restoringADeletedReminderRecreatesIt() throws {
        let service = try makeService()
        let reminder = try service.create(from: ReminderDraft(title: "Water the plants"))
        try service.complete(reminder)
        try service.delete(reminder)
        #expect(try service.activeReminders().isEmpty)

        try service.restore(from: try #require(service.completionRecords().first))

        #expect(try service.completionRecords().isEmpty)
        #expect(try service.activeReminders().map(\.title) == ["Water the plants"])
    }

    @Test func badgeCountsOnlyMissedAndUndatedRemindersOutsideLists() throws {
        let service = try makeService()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: today))
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: today))
        let list = try service.createGroup(name: "Groceries", colorHex: 0)

        try service.create(from: ReminderDraft(title: "No date or time"))
        try service.create(from: ReminderDraft(title: "Missed", reminderHour: 9, reminderMinute: 0, scheduledDate: yesterday))
        try service.create(from: ReminderDraft(title: "Date passed", scheduledDate: yesterday))
        try service.create(from: ReminderDraft(title: "Today, no time", scheduledDate: today))
        try service.create(from: ReminderDraft(title: "Later", reminderHour: 9, reminderMinute: 0, scheduledDate: tomorrow))
        try service.create(from: ReminderDraft(title: "In a list", groupID: list.id))

        #expect(try service.badgeCount() == 3)
        // Tomorrow after 9: today's date-only one and tomorrow's timed one are missed too.
        let later = try #require(calendar.date(bySettingHour: 10, minute: 0, second: 0, of: tomorrow))
        #expect(try service.badgeCount(at: later) == 5)
    }

    @Test func editingAListLoadedByAnotherScreenIsSaved() throws {
        let container = try ModelContainer(
            for: Schema([Reminder.self, CompletionRecord.self, ReminderGroup.self]),
            configurations: [ModelConfiguration(isStoredInMemoryOnly: true)]
        )
        let list = try ReminderService(context: ModelContext(container)).createGroup(name: "Groceries", colorHex: 0)
        try ReminderService(context: ModelContext(container)).updateGroup(list, name: "Shopping", colorHex: 1)
        #expect(try ReminderService(context: ModelContext(container)).groups().map(\.name) == ["Shopping"])

        try ReminderService(context: ModelContext(container)).deleteGroup(list)
        #expect(try ReminderService(context: ModelContext(container)).groups().isEmpty)
    }

    @Test func reorderingWithARepeatedIDDoesNotCrash() throws {
        let service = try makeService()
        let first = try service.createGroup(name: "A", colorHex: 0)
        let second = try service.createGroup(name: "B", colorHex: 0)
        try service.reorderGroups([second.id, first.id, second.id])
        #expect(try service.groups().map(\.name) == ["B", "A"])
    }
}
