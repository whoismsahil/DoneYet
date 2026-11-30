import Foundation

enum AppGroupConstants: Sendable {
    nonisolated static let identifier = "group.DoneYet.Done-Yet-"
    nonisolated static let swiftDataStoreName = "DoneYet.store"
    nonisolated static let widgetKind = "DoneYetReminderWidget"
    nonisolated static let addReminderControlKind = "DoneYet.Done-Yet-.addReminderControl"
    /// Set by `OpenAddReminderIntent` (Control Center/Lock Screen), read by the app the moment it
    /// becomes active, so tapping the control opens straight into the add-reminder sheet.
    nonisolated static let openAddReminderFlagKey = "openAddReminderOnLaunch"
}
