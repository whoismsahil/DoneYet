import AppIntents
import Foundation

/// Backs the Control Center / Lock Screen "New Reminder" control. Runs in whichever process the
/// system chooses, so instead of touching navigation directly it just leaves a flag in the shared
/// App Group — the app checks it the moment it becomes active (see `DoneYetApp`) and opens
/// straight into the add-reminder sheet, respecting the same Pro reminder-limit check as the
/// in-app "+" button.
struct OpenAddReminderIntent: AppIntent {
    static let title: LocalizedStringResource = "New Reminder"
    static let description = IntentDescription("Opens Done Yet? ready to add a new reminder.")
    static let openAppWhenRun = true

    init() {}

    func perform() async throws -> some IntentResult {
        UserDefaults(suiteName: AppGroupConstants.identifier)?
            .set(true, forKey: AppGroupConstants.openAddReminderFlagKey)
        return .result()
    }
}
