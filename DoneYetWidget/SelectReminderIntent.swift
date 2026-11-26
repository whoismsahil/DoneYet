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

/// Offers every list in "Edit Widget", for the widget's "Whole List" mode.
struct GroupOptionsProvider: DynamicOptionsProvider {
    func results() async throws -> ItemCollection<String> {
        let context = ModelContext(AppSchema.modelContainer)
        let groups = try context.fetch(FetchDescriptor<ReminderGroup>(
            sortBy: [SortDescriptor(\.sortOrder)]
        ))
        return ItemCollection {
            ItemSection(items: groups.map { IntentItem($0.id.uuidString, title: "\($0.name)") })
        }
    }
}

enum WidgetDisplayMode: String, AppEnum {
    case reminder
    case list

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Show"
    static let caseDisplayRepresentations: [WidgetDisplayMode: DisplayRepresentation] = [
        .reminder: "Single Reminder",
        .list: "Whole List"
    ]
}

struct SelectReminderIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Select Reminder"
    static let description = IntentDescription("Show one reminder, or a whole list with its own checkmarks.")

    @Parameter(title: "Show", default: .reminder)
    var mode: WidgetDisplayMode

    @Parameter(title: "Reminder", optionsProvider: ReminderOptionsProvider())
    var reminderID: String?

    @Parameter(title: "List", optionsProvider: GroupOptionsProvider())
    var groupID: String?

    init() {}

    var selectedReminderID: UUID? {
        reminderID.flatMap(UUID.init(uuidString:))
    }

    var selectedGroupID: UUID? {
        groupID.flatMap(UUID.init(uuidString:))
    }

    static var parameterSummary: some ParameterSummary {
        Switch(\.$mode) {
            Case(WidgetDisplayMode.reminder) {
                Summary("Show a reminder") {
                    \.$mode
                    \.$reminderID
                }
            }
            DefaultCase {
                Summary("Show a list") {
                    \.$mode
                    \.$groupID
                }
            }
        }
    }
}
