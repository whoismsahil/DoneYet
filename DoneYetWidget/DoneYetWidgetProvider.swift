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
            entry(for: loadReminder(configuration), at: .now, isPetPopped: false)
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

            // A fresh tap pops the pet right away, in this first entry.
            let petSettles = WidgetPetPop.settleDate(now: now, tappedAt: WidgetPetStore.popStartedAt)

            // Re-render when the pet settles, when the reminder becomes due, and at midnight
            // (day labels like "Today" change). Reload the timeline after the last entry.
            let changes = [petSettles, reminder?.nextOccurrence].compactMap { $0 }
            let dates = Set(changes.filter { $0 > now && $0 < startOfTomorrow })
                .union([now, startOfTomorrow])
                .sorted()

            let entries = dates.map { date in
                entry(for: reminder, at: date, isPetPopped: petSettles.map { date < $0 } ?? false)
            }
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
    private func entry(for reminder: Reminder?, at date: Date, isPetPopped: Bool) -> DoneYetWidgetEntry {
        DoneYetWidgetEntry(
            date: date,
            reminder: reminder.map { WidgetReminder(reminder: $0, at: date) },
            theme: WidgetThemeStore.current,
            usesEmojiColor: WidgetThemeStore.usesEmojiColor,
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
            theme: .willow,
            usesEmojiColor: false,
            pet: .cat,
            isPetPopped: false
        )
    }
}
