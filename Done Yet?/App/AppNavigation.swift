import SwiftUI

enum AppTab: Hashable {
    case reminders
    case today
    case history
    case settings
}

/// How the Today tab shows its days.
enum TodayMode {
    case list, calendar
}

enum AppSheet: Identifiable {
    case accent
    case pets
    case appIcon
    case paywall
    case auth

    var id: String {
        switch self {
        case .accent: "accent"
        case .pets: "pets"
        case .appIcon: "appIcon"
        case .paywall: "paywall"
        case .auth: "auth"
        }
    }
}

@Observable
@MainActor
final class AppNavigation {
    var selectedTab: AppTab = .reminders
    var todayMode = TodayMode.list
    var editorMode: ReminderEditorMode?
    var sheet: AppSheet?

    /// Opens the editor for a new reminder, or the paywall once the free limit is reached.
    func addReminder(purchaseService: PurchaseService) {
        let service = ReminderService()
        let count = ((try? service.activeReminders().count) ?? 0) + ((try? service.pausedReminders().count) ?? 0)
        if purchaseService.canCreateReminder(currentCount: count) {
            editorMode = .add
        } else {
            openSheet(.paywall)
        }
    }

    func openSheet(_ sheet: AppSheet) {
        if sheet != .paywall {
            selectedTab = .settings
        }
        self.sheet = sheet
    }
}
