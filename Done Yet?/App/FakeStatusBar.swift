import SwiftUI
import UIKit

/// The system status bar can't use a custom font (same reason the tab bar is hand-drawn — see
/// `RootView`). This hides the real one and draws the time and battery percentage in `HandFont`
/// instead, 40pt in from each edge, in the strip between the Dynamic Island and the screen edge.
struct FakeStatusBar: View {
    var body: some View {
        // A GeometryReader that ignores safe area on itself spans the true screen bounds, so
        // `.position()` inside it can place the bar at the real top edge — an alignment-based
        // overlay instead anchors to the safe (post-inset) edge and ends up just below it.
        GeometryReader { proxy in
            HStack {
                TimeLabel()
                Spacer(minLength: 0)
                BatteryLabel()
            }
            // Fixed size, like the real status bar's own text: it never scales with Dynamic Type.
            .font(.custom(HandFont.name, fixedSize: 24))
            // Follows the chosen accent, like the rest of the app's small accent-coloured text.
            .foregroundStyle(AppColors.accentText)
            .padding(.horizontal, 40)
            .frame(width: proxy.size.width, height: topInset, alignment: .center)
            .background(AppColors.pageBackground)
            .position(x: proxy.size.width / 2, y: topInset / 2)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The real status bar's height, read from the key window. Static per device/orientation, so
    /// this is accurate enough without observing changes.
    private var topInset: CGFloat {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first?.safeAreaInsets.top ?? 59
    }
}

private struct TimeLabel: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { context in
            Text(Self.formatter.string(from: context.date))
        }
    }

    /// Matches the real status bar's own format: no leading zero on the hour, and never an AM/PM
    /// suffix, whichever of 12- or 24-hour the device is set to (e.g. "9:23", not "9:23 AM").
    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = is24Hour ? "HH:mm" : "h:mm"
        return formatter
    }()

    private static var is24Hour: Bool {
        let probe = DateFormatter()
        probe.locale = .current
        probe.dateStyle = .none
        probe.timeStyle = .short
        let sample = probe.string(from: Date())
        return !sample.contains(probe.amSymbol) && !sample.contains(probe.pmSymbol)
    }
}

private struct BatteryLabel: View {
    // Non-optional with a placeholder default: an `Int?` starting nil, shown only via
    // `if let`, never recovered once this view's initial (empty) layout had already been
    // positioned by FakeStatusBar's absolute `.position()` — the real device value, once read,
    // simply overwrites this placeholder instead.
    @State private var level = 100

    var body: some View {
        Text("\(level)%")
            .onAppear(perform: refresh)
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in
                refresh()
            }
    }

    private func refresh() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        // The Simulator always reports -1 (unknown) here, so this stays at the placeholder
        // there; a real device returns a valid reading almost immediately.
        let raw = UIDevice.current.batteryLevel
        if raw >= 0 {
            level = Int((raw * 100).rounded())
        }
    }
}
