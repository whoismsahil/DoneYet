import AppIntents
import Foundation

/// Offers active and paused reminders in "Edit Widget". The stored value is the reminder's ID;
/// each option is labelled with the reminder's title.
struct ReminderOptionsProvider: DynamicOptionsProvider {
    func results() async throws -> ItemCollection<String> {
        let pairs: [(id: String, title: String)] = try await MainActor.run {
            let service = ReminderService()
            let reminders = try service.activeReminders() + service.pausedReminders()
            return reminders.map { ($0.id.uuidString, $0.title) }
        }
        return ItemCollection {
            ItemSection(items: pairs.map { pair in
                IntentItem(pair.id, title: LocalizedStringResource(stringLiteral: pair.title))
            })
        }
    }
}

struct SelectReminderIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Select Reminder"
    static let description = IntentDescription("Choose the reminder this widget shows.")

    @Parameter(title: "Reminder", optionsProvider: ReminderOptionsProvider())
    var reminderID: String?

    init() {}

    var selectedReminderID: UUID? {
        reminderID.flatMap(UUID.init(uuidString:))
    }
}
