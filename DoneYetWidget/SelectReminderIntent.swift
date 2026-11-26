import AppIntents
import Foundation
import SwiftData

/// Offers active and paused reminders in "Edit Widget", one section per list so the picker shows
/// the same structure as the app instead of one long flat list. The stored value is the
/// reminder's ID; each option is labelled with the reminder's title.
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
        let reminders = active + paused

        let groups = try context.fetch(FetchDescriptor<ReminderGroup>(
            sortBy: [SortDescriptor(\.sortOrder)]
        ))
        let ungrouped = reminders.filter { $0.group == nil }
        var sections: [ItemSection<String>] = []
        for group in groups {
            let items = reminders.filter { $0.group?.id == group.id }
            guard !items.isEmpty else { continue }
            sections.append(ItemSection("\(group.name)", items: items.map { IntentItem($0.id.uuidString, title: "\($0.title)") }))
        }
        if !ungrouped.isEmpty {
            let title: LocalizedStringResource = groups.isEmpty ? "" : "No List"
            sections.append(ItemSection(title, items: ungrouped.map { IntentItem($0.id.uuidString, title: "\($0.title)") }))
        }
        return ItemCollection(sections: sections)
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
