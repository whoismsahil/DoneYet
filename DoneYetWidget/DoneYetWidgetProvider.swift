import Foundation
import OSLog
import WidgetKit

struct DoneYetWidgetEntry: TimelineEntry {
    let date: Date
    let reminder: WidgetReminder?
    /// When true, the widget shows `listTitle`/`listReminders` instead — a whole list, each
    /// reminder with its own checkmark, no single "DONE YET?" button and no pet.
    let isListMode: Bool
    let listTitle: String?
    let listReminders: [WidgetReminder]
    /// Colours come from the app's accent.
    let accent: AccentOption
    let pet: WidgetPet
    /// Whether the pet is mid-pop (see `WidgetPetPop`).
    let isPetPopped: Bool
}

struct DoneYetWidgetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> DoneYetWidgetEntry {
        galleryEntry()
    }

    func snapshot(for configuration: SelectReminderIntent, in context: Context) async -> DoneYetWidgetEntry {
        if context.isPreview {
            return galleryEntry()
        }
        return await MainActor.run {
            entry(for: load(configuration), at: .now, isPetPopped: false)
        }
    }

    func timeline(for configuration: SelectReminderIntent, in context: Context) async -> Timeline<DoneYetWidgetEntry> {
        await MainActor.run {
            let now = Date()
            let loaded = load(configuration)
            let calendar = Calendar.current
            let startOfTomorrow = calendar.date(
                byAdding: .day,
                value: 1,
                to: calendar.startOfDay(for: now)
            ) ?? now.addingTimeInterval(86_400)

            // A fresh tap pops the pet right away, in this first entry — in list mode the pet
            // only actually shows once every reminder in it is done, but the pop still needs to
            // be timed off whichever tap triggered this reload.
            let petSettles = WidgetPetPop.settleDate(now: now, tappedAt: WidgetPetStore.popStartedAt)

            // Re-render when the pet settles, when a shown reminder becomes due, and at midnight
            // (day labels like "Today" change). Reload the timeline after the last entry.
            let occurrences = loaded.isListMode
                ? loaded.listReminders.compactMap(\.nextOccurrence)
                : [loaded.reminder?.nextOccurrence].compactMap { $0 }
            let changes = ([petSettles] + occurrences).compactMap { $0 }
            let dates = Set(changes.filter { $0 > now && $0 < startOfTomorrow })
                .union([now, startOfTomorrow])
                .sorted()

            let entries = dates.map { date in
                entry(for: loaded, at: date, isPetPopped: petSettles.map { date < $0 } ?? false)
            }
            return Timeline(entries: entries, policy: .atEnd)
        }
    }

    private static let logger = Logger(subsystem: "DoneYet", category: "Widget")

    /// What's configured, resolved once so the rest of the provider doesn't branch on mode.
    private struct LoadedConfiguration {
        let isListMode: Bool
        let reminder: Reminder?
        let listTitle: String?
        let listReminders: [Reminder]
    }

    @MainActor
    private func load(_ configuration: SelectReminderIntent) -> LoadedConfiguration {
        guard configuration.mode == .list else {
            return LoadedConfiguration(
                isListMode: false,
                reminder: loadReminder(configuration),
                listTitle: nil,
                listReminders: []
            )
        }

        guard let groupID = configuration.selectedGroupID else {
            Self.logger.info("No list configured")
            return LoadedConfiguration(isListMode: true, reminder: nil, listTitle: nil, listReminders: [])
        }
        do {
            let service = ReminderService()
            guard let group = try service.group(id: groupID) else {
                Self.logger.error("Configured list \(groupID) not found")
                return LoadedConfiguration(isListMode: true, reminder: nil, listTitle: nil, listReminders: [])
            }
            let pending = (try service.activeReminders() + service.pausedReminders())
                .filter { $0.group?.id == groupID }
            // A completed one-off reminder goes inactive for good (see `ReminderService.complete`),
            // so without this it would vanish from the list the moment it's checked instead of
            // staying put with a strikethrough — which is what made completing one feel like it
            // was just disappearing rather than being crossed off. Keeping ones completed today
            // means the list still reads "every item here, some done" right up until it resets
            // the next day, the same as the rest of the app treats "today".
            let completedToday = try service.completedTodayOneOffReminders(groupID: groupID)
            return LoadedConfiguration(
                isListMode: true,
                reminder: nil,
                listTitle: group.name,
                listReminders: pending + completedToday
            )
        } catch {
            Self.logger.error("Could not load list \(groupID): \(error)")
            return LoadedConfiguration(isListMode: true, reminder: nil, listTitle: nil, listReminders: [])
        }
    }

    @MainActor
    private func loadReminder(_ configuration: SelectReminderIntent) -> Reminder? {
        guard let id = configuration.selectedReminderID else {
            Self.logger.info("No reminder configured")
            return nil
        }
        do {
            let reminder = try ReminderService().reminder(id: id)
            if reminder == nil {
                Self.logger.error("Configured reminder \(id) not found")
            }
            return reminder
        } catch {
            Self.logger.error("Could not load reminder \(id): \(error)")
            return nil
        }
    }

    @MainActor
    private func entry(for loaded: LoadedConfiguration, at date: Date, isPetPopped: Bool) -> DoneYetWidgetEntry {
        DoneYetWidgetEntry(
            date: date,
            reminder: loaded.reminder.map { WidgetReminder(reminder: $0, at: date) },
            isListMode: loaded.isListMode,
            listTitle: loaded.listTitle,
            listReminders: loaded.listReminders.map { WidgetReminder(reminder: $0, at: date) },
            accent: .current,
            pet: WidgetPetStore.current,
            isPetPopped: isPetPopped
        )
    }

    private func galleryEntry() -> DoneYetWidgetEntry {
        DoneYetWidgetEntry(
            date: .now,
            reminder: WidgetReminder(
                id: UUID(),
                title: "LOCKED MY DOOR?",
                pickerLabel: "Locked my Door?",
                buttonText: Reminder.defaultCompletionLabel,
                status: .pending
            ),
            isListMode: false,
            listTitle: nil,
            listReminders: [],
            accent: .tangerine,
            pet: .cat,
            isPetPopped: false
        )
    }
}
