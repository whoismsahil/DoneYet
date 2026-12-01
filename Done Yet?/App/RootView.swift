import SwiftUI

struct RootView: View {
    @Environment(AppNavigation.self) private var navigation
    @Environment(AppToastBanner.self) private var toast

    private let tabs: [(tab: AppTab, title: String, icon: String)] = [
        (.reminders, "reminders", "TabReminders"),
        (.today, "today", "TabToday"),
        (.history, "history", "TabHistory"),
        (.settings, "settings", "TabSettings")
    ]

    var body: some View {
        @Bindable var navigation = navigation
        // The system tab bar can't use a custom font, so the handwritten bar below replaces it.
        TabView(selection: $navigation.selectedTab) {
            HomeView().tag(AppTab.reminders).toolbarVisibility(.hidden, for: .tabBar)
            TodayView().tag(AppTab.today).toolbarVisibility(.hidden, for: .tabBar)
            HistoryView().tag(AppTab.history).toolbarVisibility(.hidden, for: .tabBar)
            SettingsView().tag(AppTab.settings).toolbarVisibility(.hidden, for: .tabBar)
        }
        .overlay(alignment: .bottomTrailing) {
            // Today has its + in the title row, so its floating spot holds the list/calendar switcher.
            Group {
            if navigation.selectedTab == .today {
                ModeSwitcher(mode: $navigation.todayMode)
                    .padding(.trailing, 16)
                    .padding(.bottom, 16)
                    .transition(.scale.combined(with: .opacity))
            } else if navigation.selectedTab == .reminders {
                AddReminderButton(size: 56)
                    .padding(.trailing, 16)
                    .padding(.bottom, 16)
                    .transition(.scale.combined(with: .opacity))
            }
            }
            // Stays at the edge of the content column rather than the far corner of an iPad.
            .frame(maxWidth: .infinity, alignment: .trailing)
            .readableColumn()
        }
        // One page colour behind every tab, whatever the accent.
        .background(AppColors.pageBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            tabBar
        }
        .overlay(alignment: .bottom) {
            if let message = toast.message {
                ProminentToastBar(message: message)
                    .readableColumn(maxWidth: 500)
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.38, bounce: 0.22), value: toast.message)
        .animation(.snappy, value: navigation.selectedTab)
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.tab) { item in
                let isSelected = navigation.selectedTab == item.tab
                Button {
                    navigation.selectedTab = item.tab
                } label: {
                    VStack(spacing: 4) {
                        Image(item.icon)
                            .frame(width: 28, height: 28)
                            .padding(8)
                            .background {
                                // The glass tab bar's blur makes foreground colour alone an
                                // unreliable contrast cue — a tinted circle behind just the icon
                                // (not the label too, which made the old capsule look stretched
                                // and oddly spaced) keeps the selected tab readable regardless of
                                // accent or what's showing through the glass.
                                if isSelected {
                                    Circle().fill(AppColors.accent.opacity(0.16))
                                }
                            }
                        Text(item.title)
                            .font(HandFont.meta)
                    }
                    .foregroundStyle(isSelected ? AppColors.accent : AppColors.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 8)
        .glassEffect(.regular, in: Capsule())
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
        .readableColumn(maxWidth: 500)
    }
}
