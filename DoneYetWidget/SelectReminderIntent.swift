import AppIntents
import Foundation

/// Offers active and paused reminders in "Edit Widget". The stored value is the reminder's ID;
/// each option is labelled with the reminder's title.
struct ReminderOptionsProvider: DynamicOptionsProvider {
    @MainActor
    func results() async throws -> ItemCollection<String> {
        let service = ReminderService()
        let reminders = try service.activeReminders() + service.pausedReminders()
        return ItemCollection {
            ItemSection(items: reminders.map { reminder in
                IntentItem(reminder.id.uuidString, title: "\(reminder.title)")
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
