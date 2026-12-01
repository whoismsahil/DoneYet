import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.openURL) private var openURL
    @Environment(NotificationService.self) private var notificationService
    @Environment(AppearanceManager.self) private var appearanceManager
    @Environment(WidgetPetManager.self) private var petManager
    @Environment(PurchaseService.self) private var purchaseService
    @Environment(AppNavigation.self) private var navigation
    @Environment(AuthService.self) private var authService
    /// The icon the system is showing. Re-read whenever a sheet closes, since the icon sheet can change it.
    @State private var appIcon = AppIconManager.resolvedCurrent()
    @State private var showingDeleteConfirmation = false
    @AppStorage(AccentOption.storageKey, store: AccentOption.store) private var accent = AccentOption.tangerine.rawValue

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Above the scroll, so it sits where the other tabs' titles do.
                ScreenTitle(title: "settings")
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {

                        SettingsHeader(title: "Preferences")
                        SettingsCard {
                            HStack(spacing: 12) {
                                Text("Notifications")
                                    .foregroundStyle(AppColors.textPrimary)
                                Spacer()
                                NotionValueLabel(text: notificationStatusText)
                            }
                            .settingsRow()

                            if !notificationsOn {
                                SettingsInnerDivider()
                                VStack(alignment: .leading, spacing: 8) {
                                    Text("Done Yet? needs notifications to remind you when a reminder is due.")
                                        .font(HandFont.callout)
                                        .foregroundStyle(AppColors.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Button {
                                        turnOnNotifications()
                                    } label: {
                                        Text(notificationService.authorizationStatus == .notDetermined
                                             ? "Turn on notifications" : "Open Settings")
                                            .font(HandFont.callout)
                                            .foregroundStyle(AppColors.accentText)
                                            .frame(minHeight: 44)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.horizontal, AppLayout.sideMargin)
                                .padding(.vertical, 12)
                            }
                        }

                        SettingsCard {
                            HStack(spacing: 12) {
                                Text("Appearance")
                                    .foregroundStyle(AppColors.textPrimary)
                                Spacer()
                                AppearanceSwitch(selection: Bindable(appearanceManager).selection)
                            }
                            .settingsRow()

                            SettingsInnerDivider()

                            Button {
                                navigation.sheet = .accent
                            } label: {
                                HStack(spacing: 12) {
                                    Text("Accent color")
                                        .foregroundStyle(AppColors.textPrimary)
                                    Spacer()
                                    Circle()
                                        .fill(AppColors.accent)
                                        .frame(width: 16, height: 16)
                                    NotionValueLabel(text: AccentOption(rawValue: accent)?.title ?? "")
                                    Image(systemName: "chevron.right")
                                        .font(HandFont.caption)
                                        .foregroundStyle(AppColors.textSecondary.opacity(0.6))
                                }
                                .settingsRow()
                            }
                            .buttonStyle(.plain)
                        }

                        SettingsHeader(title: "Home Screen")
                        SettingsCard {
                            Button {
                                navigation.sheet = .pets
                            } label: {
                                HStack(spacing: 12) {
                                    Text("Pet")
                                        .foregroundStyle(AppColors.textPrimary)
                                    Spacer()
                                    WidgetPetSprite(
                                        pet: petManager.pet,
                                        color: AppColors.textSecondary,
                                        height: 18
                                    )
                                    NotionValueLabel(text: petManager.pet.title)
                                    Image(systemName: "chevron.right")
                                        .font(HandFont.caption)
                                        .foregroundStyle(AppColors.textSecondary.opacity(0.6))
                                }
                                .settingsRow()
                            }
                            .buttonStyle(.plain)

                            SettingsInnerDivider()

                            Button {
                                navigation.sheet = .appIcon
                            } label: {
                                HStack(spacing: 12) {
                                    Text("App icon")
                                        .foregroundStyle(AppColors.textPrimary)
                                    Spacer()
                                    Image(appIcon.previewImageName)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 22, height: 22)
                                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                    NotionValueLabel(text: appIcon.title)
                                    Image(systemName: "chevron.right")
                                        .font(HandFont.caption)
                                        .foregroundStyle(AppColors.textSecondary.opacity(0.6))
                                }
                                .settingsRow()
                            }
                            .buttonStyle(.plain)
                        }

                        SettingsHeader(title: "About")
                        SettingsCard {
                            Link(destination: URL(string: "https://example.com/privacy")!) {
                                HStack(spacing: 12) {
                                    Text("Privacy")
                                        .foregroundStyle(AppColors.textPrimary)
                                    Spacer()
                                    Image(systemName: "arrow.up.right")
                                        .font(HandFont.caption)
                                        .foregroundStyle(AppColors.textSecondary.opacity(0.6))
                                }
                                .settingsRow()
                            }

                            SettingsInnerDivider()

                            Link(destination: URL(string: "https://example.com/terms")!) {
                                HStack(spacing: 12) {
                                    Text("Terms")
                                        .foregroundStyle(AppColors.textPrimary)
                                    Spacer()
                                    Image(systemName: "arrow.up.right")
                                        .font(HandFont.caption)
                                        .foregroundStyle(AppColors.textSecondary.opacity(0.6))
                                }
                                .settingsRow()
                            }

                            SettingsInnerDivider()

                            HStack(spacing: 12) {
                                Text("Version")
                                    .foregroundStyle(AppColors.textPrimary)
                                Spacer()
                                NotionValueLabel(text: appVersion)
                            }
                            .settingsRow()
                        }

                        SettingsHeader(title: "Account")
                        SettingsCard {
                            Button {
                                navigation.sheet = .paywall
                            } label: {
                                HStack(spacing: 12) {
                                    Text("Done Yet? Pro")
                                        .foregroundStyle(AppColors.textPrimary)
                                    Spacer()
                                    NotionValueLabel(text: purchaseService.settingsStatusText)
                                    Image(systemName: "chevron.right")
                                        .font(HandFont.caption)
                                        .foregroundStyle(AppColors.textSecondary.opacity(0.6))
                                }
                                .settingsRow()
                            }
                            .buttonStyle(.plain)

                            SettingsInnerDivider()

                            if authService.isSignedIn {
                                HStack(spacing: 12) {
                                    Text("Account")
                                        .foregroundStyle(AppColors.textPrimary)
                                    Spacer()
                                    NotionValueLabel(text: authService.displayName ?? "Signed in")
                                }
                                .settingsRow()

                                SettingsInnerDivider()

                                Button {
                                    Task { await authService.signOut() }
                                } label: {
                                    Text("Sign Out")
                                        .foregroundStyle(AppColors.textPrimary)
                                        .settingsRow()
                                }
                                .buttonStyle(.plain)

                                SettingsInnerDivider()

                                Button {
                                    showingDeleteConfirmation = true
                                } label: {
                                    Text("Delete Account")
                                        .foregroundStyle(.red)
                                        .settingsRow()
                                }
                                .buttonStyle(.plain)
                            } else {
                                Button {
                                    navigation.sheet = .auth
                                } label: {
                                    HStack(spacing: 12) {
                                        Text("Account")
                                            .foregroundStyle(AppColors.textPrimary)
                                        Spacer()
                                        NotionValueLabel(text: "Sign in")
                                        Image(systemName: "chevron.right")
                                            .font(HandFont.caption)
                                            .foregroundStyle(AppColors.textSecondary.opacity(0.6))
                                    }
                                    .settingsRow()
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, AppLayout.sideMargin)
                    .padding(.bottom, AppLayout.floatingButtonClearance)
                }
            }
            .readableColumn()
            .background(AppColors.pageBackground)
            .toolbarTitleDisplayMode(.inline)
            .toolbarBackground(AppColors.pageBackground, for: .navigationBar)
            .scrollContentBackground(.hidden)
            .background(AppColors.pageBackground)
            .tint(AppColors.accent)
            .onChange(of: navigation.sheet == nil) { _, closed in
                if closed { appIcon = AppIconManager.resolvedCurrent() }
            }
            .alert(
                "Something went wrong",
                isPresented: Binding(
                    get: { authService.errorMessage != nil },
                    set: { if !$0 { authService.clearError() } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(authService.errorMessage ?? "")
            }
            .alert(
                "Delete your account?",
                isPresented: $showingDeleteConfirmation
            ) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    Task { await authService.deleteAccount() }
                }
            } message: {
                Text("This permanently deletes your account. It can't be undone. Your reminders stay on this device either way — this only removes the signed-in account and sync.")
            }
        }
    }

    private var notificationsOn: Bool {
        switch notificationService.authorizationStatus {
        case .authorized, .provisional, .ephemeral: true
        default: false
        }
    }

    /// Asks once; after that iOS only lets people change it in its own Settings app.
    private func turnOnNotifications() {
        if notificationService.authorizationStatus == .notDetermined {
            Task { await notificationService.requestPermission() }
        } else if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            openURL(url)
        }
    }

    private var notificationStatusText: String {
        switch notificationService.authorizationStatus {
        case .authorized:
            return "On"
        case .denied:
            return "Off"
        case .notDetermined:
            return "Not set"
        case .provisional, .ephemeral:
            return "Limited"
        @unknown default:
            return "Unknown"
        }
    }

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }
}

/// Match system (the default), light or dark, as three hand-drawn icons.
private struct AppearanceSwitch: View {
    @Binding var selection: AppAppearance

    var body: some View {
        HStack(spacing: 0) {
            option(.system, label: "Match system") { Image("AppearanceSystem") }
            option(.light, label: "Light") { Image("AppearanceLight") }
            option(.dark, label: "Dark") { Image("AppearanceDark") }
        }
        // `pageBackground` reads reliably darker than `cardBackground` (the selected pill) in
        // both modes; `hover` doesn't — in dark mode it's lighter than the card, so the pill
        // read as recessed instead of raised.
        .background(AppColors.pageBackground, in: Capsule())
    }

    private func option(_ value: AppAppearance, label: String, @ViewBuilder icon: () -> some View) -> some View {
        let isSelected = selection == value
        return Button {
            withAnimation(.snappy) { selection = value }
        } label: {
            icon()
                .foregroundStyle(isSelected ? AppColors.accent : AppColors.textSecondary)
                .frame(width: 44, height: 36)
                .background {
                    if isSelected {
                        Capsule().fill(AppColors.cardBackground).padding(2)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

/// Section label above a card group.
private struct SettingsHeader: View {
    let title: String

    var body: some View {
        Text(title.lowercased())
            .font(HandFont.callout)
            .foregroundStyle(AppColors.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 20)
            .padding(.bottom, 6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Rounded white card that groups related settings rows.
private struct SettingsCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .background(AppColors.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.bottom, 8)
    }
}

/// 1-pt separator between rows inside a card — much subtler than a full-width list divider.
private struct SettingsInnerDivider: View {
    var body: some View {
        Rectangle()
            .fill(AppColors.divider)
            .frame(height: 1)
            .padding(.leading, AppLayout.sideMargin)
    }
}

private extension View {
    /// Standard row padding inside a settings card.
    func settingsRow() -> some View {
        self
            .padding(.horizontal, AppLayout.sideMargin)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
    }
}
