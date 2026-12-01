import AppIntents
import Foundation

/// Offers the person's lists in the Shortcuts action, so they can pick one instead of typing an ID.
struct ReminderListOptionsProvider: DynamicOptionsProvider {
    @MainActor
    func results() async throws -> ItemCollection<String> {
        let groups = try ReminderService().groups()
        return ItemCollection {
            ItemSection(items: groups.map { IntentItem($0.id.uuidString, title: "\($0.name)") })
        }
    }
}

/// Adds a reminder from the Shortcuts app (or Siri). Runs in the main app, not the widget
/// extension, since it writes through `ReminderService` like every other add/edit path.
struct AddReminderIntent: AppIntent {
    static let title: LocalizedStringResource = "Add Reminder"
    static let description = IntentDescription(
        "Adds a new reminder to Done Yet?. The title can include a day, time or repeat, the same as typing it into the app — \"pay rent tomorrow at 5pm\" sets itself up."
    )
    static let openAppWhenRun = false

    @Parameter(title: "Title", requestValueDialog: "What's the reminder?")
    var title: String

    @Parameter(title: "List", optionsProvider: ReminderListOptionsProvider())
    var listID: String?

    @Parameter(title: "Date")
    var date: Date?

    @Parameter(title: "Time")
    var time: Date?

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$title)") {
            \.$listID
            \.$date
            \.$time
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let calendar = Calendar.current
        let service = ReminderService()
        let listOptions = (try? service.groups())?.map { SmartTitleParser.ListOption(id: $0.id, name: $0.name) } ?? []
        let parsed = SmartTitleParser(calendar: calendar).parse(title, lists: listOptions)
        let cleanTitle = parsed.title.isEmpty ? title : parsed.title

        var draft = ReminderDraft(title: cleanTitle)

        if let repeatType = parsed.repeatType {
            draft.repeatType = repeatType
            draft.repeatInterval = parsed.interval
            draft.weekdays = parsed.weekdays.isEmpty ? nil : Array(parsed.weekdays)
        }

        // Explicit Date/Time parameters win over whatever the title itself implied, since
        // someone wiring this into a Shortcut typically means those to be authoritative.
        if let date {
            draft.scheduledDate = calendar.startOfDay(for: date)
        } else if let day = parsed.day {
            draft.scheduledDate = day
        }

        if let time {
            let components = calendar.dateComponents([.hour, .minute], from: time)
            draft.reminderHour = components.hour
            draft.reminderMinute = components.minute
            if draft.scheduledDate == nil { draft.scheduledDate = calendar.startOfDay(for: .now) }
        } else if let hour = parsed.hour {
            draft.reminderHour = hour
            draft.reminderMinute = parsed.minute ?? 0
        }

        if let listID, let groupID = UUID(uuidString: listID) {
            draft.groupID = groupID
        } else if let groupID = parsed.groupID {
            draft.groupID = groupID
        }

        _ = try service.create(from: draft)
        return .result(dialog: "Added “\(cleanTitle)”.")
    }
}

/// Surfaces `AddReminderIntent` in the Shortcuts app's gallery and to Siri, with a default phrase.
struct DoneYetShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddReminderIntent(),
            phrases: [
                "Add a reminder in \(.applicationName)",
                "Add reminder to \(.applicationName)"
            ],
            shortTitle: "Add Reminder",
            systemImageName: "plus.circle"
        )
    }
}
