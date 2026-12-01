import AppIntents
import SwiftUI
import WidgetKit

@main
struct DoneYetWidgetBundle: WidgetBundle {
    var body: some Widget {
        DoneYetReminderWidget()
        AddReminderControl()
    }
}
