import AppIntents
import SwiftUI
import WidgetKit

struct DoneYetReminderWidget: Widget {
    static let kind = AppGroupConstants.widgetKind

    var body: some WidgetConfiguration {
        AppIntentConfiguration(
            kind: Self.kind,
            intent: SelectReminderIntent.self,
            provider: DoneYetWidgetProvider()
        ) { entry in
            DoneYetWidgetEntryView(entry: entry)
                .id(entry.reminder?.id)
        }
        .configurationDisplayName("Reminder")
        .description("Shows one reminder. Tap Done Yet? when you’re finished.")
        // Extra large appears where the system offers it (iPad and Mac today); extra large
        // portrait is iOS 27's new, taller iPhone-sized family.
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge, .systemExtraLargePortrait])
        .contentMarginsDisabled()
    }
}
