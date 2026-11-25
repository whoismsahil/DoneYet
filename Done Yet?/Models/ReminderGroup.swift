import Foundation
import SwiftData

/// A named, coloured list reminders can belong to (Apple Reminders calls these "Lists",
/// Todoist "Projects"). A reminder with no group shows in its own "Other" section.
@Model
final class ReminderGroup {
    var id: UUID
    var name: String
    var colorHex: UInt32
    /// Lower sorts first; set to the previous count on creation, so new groups land last.
    var sortOrder: Int
    var createdAt: Date

    init(id: UUID = UUID(), name: String, colorHex: UInt32, sortOrder: Int) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
        self.createdAt = .now
    }
}

extension ReminderGroup: Identifiable {}

/// The colour choices offered when creating or editing a group: the same palette as the app's
/// accent colours, so a group's dot always reads consistently with the rest of the UI.
enum GroupColor {
    static let choices: [UInt32] = [
        0xE87446, 0x3E7BDB, 0xEE6B5E, 0xC98712, 0x4C9A5B, 0x2A9D8F, 0x8B6FD6, 0xC2457A,
        0x5B6B7F, 0x9A6B4F, 0xD63A4A, 0x3AA0D8, 0x5056C8, 0x8A9435, 0x2E9E76, 0x8E4A8C
    ]
}
