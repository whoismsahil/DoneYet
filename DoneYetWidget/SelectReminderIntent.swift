import AppIntents
import Foundation
import SwiftData

/// Offers active and paused reminders in "Edit Widget". The stored value is the reminder's ID;
/// each option is labelled with the reminder's title.
struct ReminderOptionsProvider: DynamicOptionsProvider {
    func results() async throws -> ItemCollection<String> {
        let context = ModelContext(AppSchema.modelContainer)
        let never = RepeatType.never.rawValue
        let active = try context.fetch(FetchDescriptor<Reminder>(
            predicate: #Predicate { $0.isActive },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        ))
        let paused = try context.fetch(FetchDescriptor<Reminder>(
            predicate: #Predicate { !$0.isActive && $0.repeatTypeRaw != never },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        ))
        let pairs = (active + paused).map { ($0.id.uuidString, $0.title) }
        return ItemCollection {
            ItemSection(items: pairs.map { id, title in
                IntentItem(id, title: "\(title)")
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
