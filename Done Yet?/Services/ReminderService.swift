import Foundation
import SwiftData
import UserNotifications
import WidgetKit

enum ReminderServiceError: LocalizedError {
    case reminderNotFound

    var errorDescription: String? {
        switch self {
        case .reminderNotFound: "This reminder no longer exists."
        }
    }
}

/// All reminder reads and writes, for both the app and the widget extension.
///
/// SwiftData in the App Group is the single source of truth. The widget can change the store
/// from another process, so callers that display data create a fresh service (and context)
/// when they reload, which always reads the latest saved state.
@MainActor
struct ReminderService {
    let context: ModelContext
    private let recurrence: RecurrenceService

    init(
        context: ModelContext = ModelContext(AppSchema.modelContainer),
        calendar: Calendar = .current
    ) {
        self.context = context
        self.recurrence = RecurrenceService(calendar: calendar)
    }

    // MARK: - Reads

    func activeReminders() throws -> [Reminder] {
        try context.fetch(FetchDescriptor<Reminder>(
            predicate: #Predicate { $0.isActive },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        ))
    }

    func pausedReminders() throws -> [Reminder] {
        let never = RepeatType.never.rawValue
        return try context.fetch(FetchDescriptor<Reminder>(
            predicate: #Predicate { !$0.isActive && $0.repeatTypeRaw != never },
            sortBy: [SortDescriptor(\.updatedAt, order: .reverse)]
        ))
    }

    /// One-off reminders in a list that were completed today. Once a one-off reminder is done it
    /// goes inactive for good (see `complete(_:)`), so `activeReminders`/`pausedReminders` alone
    /// would drop it immediately — this is what lets a grouped-list view (the widget's "Whole
    /// List" mode) keep showing it, checked off, for the rest of the day instead of it just
    /// disappearing.
    func completedTodayOneOffReminders(
        groupID: UUID,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws -> [Reminder] {
        let startOfToday = calendar.startOfDay(for: now)
        let never = RepeatType.never.rawValue
        let candidates = try context.fetch(FetchDescriptor<Reminder>(
            predicate: #Predicate { reminder in
                !reminder.isActive && reminder.repeatTypeRaw == never && reminder.group?.id == groupID
            },
            sortBy: [SortDescriptor(\.lastCompletedAt, order: .reverse)]
        ))
        return candidates.filter { ($0.lastCompletedAt ?? .distantPast) >= startOfToday }
    }

    func reminder(id: UUID) throws -> Reminder? {
        var descriptor = FetchDescriptor<Reminder>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    func completionRecords() throws -> [CompletionRecord] {
        try context.fetch(FetchDescriptor<CompletionRecord>(
            sortBy: [SortDescriptor(\.completedAt, order: .reverse)]
        ))
    }

    func groups() throws -> [ReminderGroup] {
        try context.fetch(FetchDescriptor<ReminderGroup>(
            sortBy: [SortDescriptor(\.sortOrder)]
        ))
    }

    func group(id: UUID?) throws -> ReminderGroup? {
        guard let id else { return nil }
        var descriptor = FetchDescriptor<ReminderGroup>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    // MARK: - Writes

    @discardableResult
    func create(from draft: ReminderDraft) throws -> Reminder {
        let reminder = Reminder(title: draft.title)
        draft.apply(to: reminder, group: try group(id: draft.groupID))
        reminder.nextOccurrence = recurrence.initialOccurrence(for: reminder)
        context.insert(reminder)
        try commit(updatingNotificationsFor: [reminder])
        return reminder
    }

    func update(id: UUID, with draft: ReminderDraft) throws {
        guard let reminder = try reminder(id: id) else { throw ReminderServiceError.reminderNotFound }

        let scheduleChanged = !draft.hasSameSchedule(as: reminder)
        draft.apply(to: reminder, group: try group(id: draft.groupID))
        reminder.updatedAt = .now

        if scheduleChanged {
            if !reminder.repeats, reminder.isActive {
                // A rescheduled one-time reminder is open again.
                reminder.lastCompletedAt = nil
            }
            reminder.nextOccurrence = recurrence.initialOccurrence(for: reminder)
        }
        try commit(updatingNotificationsFor: [reminder])
    }

    /// Marks the reminder complete. Returns false (and changes nothing) when it is
    /// paused or already done, so repeated taps never create duplicate completions.
    @discardableResult
    func complete(_ reminder: Reminder, at now: Date = .now) throws -> Bool {
        guard reminder.isActive, recurrence.state(of: reminder, at: now) != .done else { return false }

        context.insert(CompletionRecord(reminder: reminder, completedAt: now))
        if reminder.repeats {
            reminder.nextOccurrence = recurrence.occurrenceAfterCompletion(of: reminder, at: now)
        } else {
            reminder.isActive = false
        }
        reminder.lastCompletedAt = now
        reminder.updatedAt = now

        ReminderNotifications.cancel(reminderID: reminder.id)
        try commit(updatingNotificationsFor: [reminder])
        return true
    }

    func pause(_ reminder: Reminder) throws {
        reminder.isActive = false
        reminder.updatedAt = .now
        try commit(updatingNotificationsFor: [reminder])
    }

    func resume(_ reminder: Reminder) throws {
        reminder.isActive = true
        reminder.updatedAt = .now
        reminder.nextOccurrence = recurrence.initialOccurrence(for: reminder)
        try commit(updatingNotificationsFor: [reminder])
    }

    /// Deletes the reminder. Its past completions stay in History.
    func delete(_ reminder: Reminder) throws {
        ReminderNotifications.cancel(reminderID: reminder.id)
        context.delete(reminder)
        try commit(updatingNotificationsFor: [])
    }

    /// Brings back the reminder a history entry belongs to: reopens a completed one-time reminder,
    /// resumes a paused one, or recreates it if it was deleted. The entry leaves History, since
    /// the reminder is back in the Reminders list.
    func restore(from record: CompletionRecord) throws {
        let draft = ReminderDraft(record: record)
        let reminderID = record.reminderID
        context.delete(record)

        guard let reminder = try reminder(id: reminderID) else {
            try create(from: draft)
            return
        }
        guard !reminder.isActive else {
            try commit(updatingNotificationsFor: [])
            return
        }
        if !reminder.repeats {
            reminder.lastCompletedAt = nil
        }
        try resume(reminder)
    }

    func deleteRecords(ids: Set<UUID>) throws {
        guard !ids.isEmpty else { return }
        try context.delete(model: CompletionRecord.self, where: #Predicate { ids.contains($0.id) })
        try commit(updatingNotificationsFor: [])
    }

    /// History only ever shows the last 24 hours — called at launch and whenever History loads,
    /// so it stays current even if the person hasn't opened the tab in a while.
    func purgeExpiredHistory(olderThan interval: TimeInterval = 86_400, now: Date = .now) throws {
        let cutoff = now.addingTimeInterval(-interval)
        try context.delete(model: CompletionRecord.self, where: #Predicate { $0.completedAt < cutoff })
        try commit(updatingNotificationsFor: [])
    }

    // MARK: - Groups

    @discardableResult
    func createGroup(name: String, colorHex: UInt32) throws -> ReminderGroup {
        let group = ReminderGroup(name: name, colorHex: colorHex, sortOrder: try groups().count)
        context.insert(group)
        try commit(updatingNotificationsFor: [])
        return group
    }

    func updateGroup(_ group: ReminderGroup, name: String, colorHex: UInt32) throws {
        group.name = name
        group.colorHex = colorHex
        try commit(updatingNotificationsFor: [])
    }

    /// Reorders every group to match `orderedIDs`. Any group not listed keeps its relative order
    /// after the ones that are.
    func reorderGroups(_ orderedIDs: [UUID]) throws {
        let all = try groups()
        let indexByID = Dictionary(uniqueKeysWithValues: orderedIDs.enumerated().map { ($1, $0) })
        for group in all {
            if let index = indexByID[group.id] {
                group.sortOrder = index
            }
        }
        try commit(updatingNotificationsFor: [])
    }

    /// Deletes the list. Its reminders stay, un-assigned (see `Reminder.group`'s delete rule).
    func deleteGroup(_ group: ReminderGroup) throws {
        context.delete(group)
        try commit(updatingNotificationsFor: [])
    }

    /// Reschedules every reminder's notification, e.g. at launch or after permission is granted.
    func refreshNotifications() {
        guard let reminders = try? context.fetch(FetchDescriptor<Reminder>()) else { return }
        reminders.forEach(updateNotification)
        updateBadge()
    }

    /// How many reminders are actually due right now — today or overdue, not yet done. This is
    /// the glanceable "what needs attention" count: a reminder scheduled for next week shouldn't
    /// add noise to the badge before it's actually actionable.
    func dueReminderCount(now: Date = .now) throws -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        return try activeReminders().filter { reminder in
            guard recurrence.state(of: reminder, at: now) != .done else { return false }
            guard reminder.hasScheduledDate, let date = reminder.scheduledDate else { return true }
            return calendar.startOfDay(for: date) <= today
        }.count
    }

    // MARK: - Private

    private func commit(updatingNotificationsFor reminders: [Reminder]) throws {
        try context.save()
        reminders.forEach(updateNotification)
        WidgetCenter.shared.reloadTimelines(ofKind: AppGroupConstants.widgetKind)
        ReminderChangeNotifier.post()
        updateBadge()
    }

    private func updateNotification(for reminder: Reminder) {
        ReminderNotifications.update(for: reminder, fireDate: recurrence.notificationDate(for: reminder))
    }

    private func updateBadge() {
        let count = (try? dueReminderCount()) ?? 0
        Task { try? await UNUserNotificationCenter.current().setBadgeCount(count) }
    }
}
