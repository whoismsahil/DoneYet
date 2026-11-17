import SwiftUI
import UIKit

/// The system status bar can't use a custom font (same reason the tab bar is hand-drawn — see
/// `RootView`). This paints over it with the app's time and battery percentage in `HandFont`,
/// rather than hiding it, so the window's safe area never has to change.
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
            .font(.custom(HandFont.name, fixedSize: 14))
            .foregroundStyle(AppColors.textPrimary)
            .padding(.horizontal, 20)
            // The real icons sit in a ~20pt row flush to the bottom of the reserved area (the rest
            // is the Dynamic Island / notch's own cutout); centering within that row, not the full
            // height, lines ours up with where they'd be.
            .frame(width: proxy.size.width, height: 20, alignment: .center)
            .frame(height: topInset, alignment: .bottom)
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
    @State private var level: Int?

    var body: some View {
        Group {
            if let level {
                Text("\(level)%")
            }
        }
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: UIDevice.batteryLevelDidChangeNotification)) { _ in
            refresh()
        }
    }

    private func refresh() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let raw = UIDevice.current.batteryLevel
        level = raw >= 0 ? Int((raw * 100).rounded()) : nil
    }
}
