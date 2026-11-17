import SwiftUI
import WidgetKit

/// The app's hand-drawn circle with a tick, shown beside a done reminder's title on the widget.
struct CompletedCheckmark: View {
    let foreground: Color
    let size: CGFloat

    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        Image("CheckCircleDone")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(usesVibrantChrome ? Color.primary : foreground)
            .frame(width: size, height: size)
            .widgetAccentable()
            .accessibilityLabel("Completed")
    }

    private var usesVibrantChrome: Bool {
        switch renderingMode {
        case .accented, .vibrant: true
        default: false
        }
    }
}
