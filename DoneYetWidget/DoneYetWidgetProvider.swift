import Foundation
import OSLog
import WidgetKit

struct DoneYetWidgetEntry: TimelineEntry {
    let date: Date
    let reminder: WidgetReminder?
    let theme: WidgetTheme
    let usesEmojiColor: Bool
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
            entry(for: loadReminder(configuration), at: .now)
        }
    }

    func timeline(for configuration: SelectReminderIntent, in context: Context) async -> Timeline<DoneYetWidgetEntry> {
        await MainActor.run {
            let now = Date()
            let reminder = loadReminder(configuration)
            let calendar = Calendar.current
            let startOfTomorrow = calendar.date(
                byAdding: .day,
                value: 1,
                to: calendar.startOfDay(for: now)
            ) ?? now.addingTimeInterval(86_400)

            // Re-render when the pet pops and settles, when the reminder becomes due, and at midnight
            // (day labels like "Today" change). Reload the timeline after the last entry.
            let changes = WidgetPetPop.dates(startedAt: WidgetPetStore.popStartedAt) + [reminder?.nextOccurrence].compactMap { $0 }
            let dates = Set(changes.filter { $0 > now && $0 < startOfTomorrow })
                .union([now, startOfTomorrow])
                .sorted()

            let entries = dates.map { entry(for: reminder, at: $0) }
            return Timeline(entries: entries, policy: .atEnd)
        }
    }

    private static let logger = Logger(subsystem: "DoneYet", category: "Widget")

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
    private func entry(for reminder: Reminder?, at date: Date) -> DoneYetWidgetEntry {
        DoneYetWidgetEntry(
            date: date,
            reminder: reminder.map { WidgetReminder(reminder: $0, at: date) },
            theme: WidgetThemeStore.current,
            usesEmojiColor: WidgetThemeStore.usesEmojiColor,
            pet: WidgetPetStore.current,
            isPetPopped: WidgetPetPop.isPopped(at: date, startedAt: WidgetPetStore.popStartedAt)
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
            theme: .willow,
            usesEmojiColor: false,
            pet: .cat,
            isPetPopped: false
        )
    }
}
