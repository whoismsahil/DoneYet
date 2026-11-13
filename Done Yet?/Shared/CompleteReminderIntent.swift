import AppIntents
import Foundation

/// The widget's "DONE YET?" button. Runs in the widget extension and writes straight to the shared store.
struct CompleteReminderIntent: AppIntent {
    static let title: LocalizedStringResource = "Mark Complete"
    static let description = IntentDescription("Mark this reminder as done.")
    static let openAppWhenRun = false
    static let isDiscoverable = false
    static let authenticationPolicy: IntentAuthenticationPolicy = .alwaysAllowed

    @Parameter(title: "Reminder ID")
    var reminderID: String

    init() {
        self.reminderID = ""
    }

    init(reminderID: String) {
        self.reminderID = reminderID
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        guard let id = UUID(uuidString: reminderID) else { return .result() }

        let service = ReminderService()
        // Saving reloads the widget timeline and notifies the app.
        if let reminder = try service.reminder(id: id), try service.complete(reminder) {
            WidgetCelebrationStore.record()
        }
        return .result()
    }
}
