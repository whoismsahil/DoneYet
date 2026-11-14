import Foundation
import SwiftData
import Testing

@testable import Done_Yet_

@MainActor
struct ReminderServiceTests {
    private func makeService() throws -> ReminderService {
        let schema = Schema([Reminder.self, CompletionRecord.self])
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
}
