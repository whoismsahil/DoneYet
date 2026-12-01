import SwiftData
import SwiftUI
import UIKit

@main
struct DoneYetApp: App {
    init() {
        AccentOption.migrateFromStandardDefaults()
        AppFont.registerFonts()
        ReminderChangeNotifier.startObserving()
        Self.styleBars()
    }

    /// Bar titles and bar buttons are drawn by UIKit, so they get the handwritten face here.
    private static func styleBars() {
        func hand(_ style: UIFont.TextStyle, plus extra: CGFloat) -> UIFont? {
            UIFont(name: HandFont.name, size: UIFont.preferredFont(forTextStyle: style).pointSize + extra)
                .map { UIFontMetrics(forTextStyle: style).scaledFont(for: $0) }
        }
        guard let title = hand(.headline, plus: 4), let largeTitle = hand(.largeTitle, plus: 6),
              let button = hand(.body, plus: 2) else { return }

        let standard = UINavigationBarAppearance()
        standard.configureWithDefaultBackground()
        let scrollEdge = UINavigationBarAppearance()
        scrollEdge.configureWithTransparentBackground()
        for appearance in [standard, scrollEdge] {
            appearance.titleTextAttributes = [.font: title]
            appearance.largeTitleTextAttributes = [.font: largeTitle]
            appearance.buttonAppearance.normal.titleTextAttributes = [.font: button]
        }
        let bar = UINavigationBar.appearance()
        bar.standardAppearance = standard
        bar.compactAppearance = standard
        bar.scrollEdgeAppearance = scrollEdge
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
        }
        .modelContainer(AppSchema.modelContainer)
    }
}

private struct AppRootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var notificationService = NotificationService()
    @State private var appearanceManager = AppearanceManager()
    @State private var petManager = WidgetPetManager()
    @State private var purchaseService = PurchaseService()
    @State private var navigation = AppNavigation()
    @State private var toast = AppToastBanner()
    @State private var authService = AuthService()

    @AppStorage(AccentOption.storageKey, store: AccentOption.store) private var accent = AccentOption.tangerine.rawValue

    private var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    var body: some View {
        @Bindable var navigation = navigation
        RootView()
            // Colours read the accent when they resolve; a new identity redraws everything with it.
            .id(accent)
            // The real status bar is always drawn above app content, in its own system layer, so
            // FakeStatusBar can only look right once this actually hides it rather than painting
            // over it.
            // Not on iPad: its resizable windows put their controls where the drawn time would go.
            .statusBarHidden(!isPad)
            .overlay(alignment: .top) {
                if !isPad { FakeStatusBar() }
            }
            .environment(notificationService)
            .environment(appearanceManager)
            .environment(petManager)
            .environment(purchaseService)
            .environment(navigation)
            .environment(toast)
            .environment(authService)
            .font(HandFont.body)
            .tint(AppColors.accent)
            .preferredColorScheme(appearanceManager.colorScheme)
            .sheet(item: $navigation.editorMode) { mode in
                // Saving dismisses the sheet and the reminder shows up right in the list, which
                // is confirmation enough — a toast on top of that is noise most apps skip here.
                ReminderEditorView(mode: mode) {}
                    .presentationBackground(AppColors.pageBackground)
                    .presentationDragIndicator(.visible)
                    .environment(purchaseService)
                    .environment(notificationService)
                    .tint(AppColors.accent)
            }
            .sheet(item: $navigation.sheet) { sheet in
                Group {
                switch sheet {
                case .accent:
                    AccentColorSheet()
                        .environment(purchaseService)
                        .presentationDetents([.medium, .large])
                        .presentationBackground(AppColors.pageBackground)
                        .presentationDragIndicator(.visible)
                case .pets:
                    PetPickerSheet(petManager: petManager)
                        .environment(purchaseService)
                case .appIcon:
                    AppIconCustomizationSheet()
                        .environment(purchaseService)
                case .paywall:
                    ProPaywallView(purchaseService: purchaseService)
                case .auth:
                    AuthSheet()
                        .environment(authService)
                }
                }
                .tint(AppColors.accent)
                .presentationBackground(AppColors.pageBackground)
            }
            .onChange(of: scenePhase, initial: true) { _, newPhase in
                // Leaving the app: the badge should match what has been missed by now.
                if newPhase == .background { ReminderService().refreshNotifications() }
                guard newPhase == .active else { return }
                // Catch up on time passing while the app was closed (missed occurrences,
                // permission changes in Settings, History entries past their 24-hour window).
                ReminderService().refreshNotifications()
                try? ReminderService().purgeExpiredHistory()
                Task { await notificationService.refreshAuthorizationStatus() }

                // Set by the Control Center/Lock Screen "New Reminder" control — open straight
                // into the add-reminder sheet, the same path (and Pro limit check) as the
                // in-app "+" button.
                let groupDefaults = UserDefaults(suiteName: AppGroupConstants.identifier)
                if groupDefaults?.bool(forKey: AppGroupConstants.openAddReminderFlagKey) == true {
                    groupDefaults?.removeObject(forKey: AppGroupConstants.openAddReminderFlagKey)
                    navigation.addReminder(purchaseService: purchaseService)
                }
            }
    }
}
