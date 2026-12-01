import AppIntents
import SwiftUI
import WidgetKit

/// A Control Center / Lock Screen control: tapping it opens the app straight into the
/// add-reminder sheet (see `OpenAddReminderIntent`), for the "capture it before it's gone"
/// moment that's harder than actually doing the task.
struct AddReminderControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: AppGroupConstants.addReminderControlKind) {
            ControlWidgetButton(action: OpenAddReminderIntent()) {
                Label("New Reminder", systemImage: "square.and.pencil")
            }
        }
        .displayName("New Reminder")
        .description("Quickly add a reminder.")
    }
}
