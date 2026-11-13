import SwiftUI

@Observable
@MainActor
final class HistoryViewModel {
    struct Section: Identifiable {
        let id: Date
        let title: String
        let items: [Item]
    }

    struct Item: Identifiable {
        let id: UUID
        let title: String
        let time: String
        let repeatType: RepeatType
        let iconEmoji: String
    }

    private(set) var sections: [Section] = []
    private(set) var errorMessage: String?
    var isSelecting = false
    var selectedIDs: Set<UUID> = []

    var hasItems: Bool { !sections.isEmpty }
    var selectedCount: Int { selectedIDs.count }
    var itemCount: Int { sections.reduce(0) { $0 + $1.items.count } }

    /// Recreated on every load so History reflects completions made from the widget.
    private var service = ReminderService()

    func load() {
        service = ReminderService()
        do {
            sections = makeSections(from: try service.completionRecords())
            errorMessage = nil
        } catch {
            sections = []
            errorMessage = error.localizedDescription
        }

        let validIDs = Set(sections.flatMap(\.items).map(\.id))
        selectedIDs.formIntersection(validIDs)
        if sections.isEmpty {
            isSelecting = false
        }
    }

    func toggleSelection(_ id: UUID) {
        if selectedIDs.contains(id) {
            selectedIDs.remove(id)
        } else {
            selectedIDs.insert(id)
        }
    }

    func isSelected(_ id: UUID) -> Bool {
        selectedIDs.contains(id)
    }

    func selectAll() {
        selectedIDs = Set(sections.flatMap(\.items).map(\.id))
    }

    func clearSelection() {
        selectedIDs = []
        isSelecting = false
    }

    func delete(id: UUID) {
        perform { try service.deleteRecords(ids: [id]) }
    }

    func deleteSelected() {
        let ids = selectedIDs
        clearSelection()
        perform { try service.deleteRecords(ids: ids) }
    }

    /// Brings the item's reminder back to the Reminders list. Returns false on failure.
    func restore(id: UUID) -> Bool {
        var restored = false
        perform {
            guard let record = try service.completionRecords().first(where: { $0.id == id }) else { return }
            try service.restore(from: record)
            restored = true
        }
        return restored
    }

    func clearError() {
        errorMessage = nil
    }

    private func perform(_ action: () throws -> Void) {
        var actionError: Error?
        do {
            try action()
        } catch {
            actionError = error
        }
        load()
        if let actionError {
            errorMessage = actionError.localizedDescription
        }
    }

    private func makeSections(from records: [CompletionRecord]) -> [Section] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: records) { calendar.startOfDay(for: $0.completedAt) }

        return grouped.keys.sorted(by: >).map { day in
            Section(
                id: day,
                title: sectionTitle(for: day, calendar: calendar),
                items: (grouped[day] ?? []).map { record in
                    Item(
                        id: record.id,
                        title: record.title,
                        time: record.completedAt.formatted(date: .omitted, time: .shortened),
                        repeatType: record.repeatType,
                        iconEmoji: record.iconEmoji
                    )
                }
            )
        }
    }

    private func sectionTitle(for day: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(day) { return "Today" }
        if calendar.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(date: .abbreviated, time: .omitted)
    }
}
