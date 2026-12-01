import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppNavigation.self) private var navigation
    @Environment(AppToastBanner.self) private var toast
    @State private var viewModel = HomeViewModel()
    @State private var pendingDelete: Reminder?
    @State private var searchText = ""
    @State private var isSearchVisible = false
    @State private var showingGroups = false

    private var allReminders: [Reminder] {
        viewModel.reminders + viewModel.pausedReminders
    }

    var body: some View {
        NavigationStack {
            // The title stays put; only the list below it scrolls.
            VStack(spacing: 0) {
                ScreenTitle(title: "reminders", count: allReminders.count) {
                    withAnimation(.snappy) { isSearchVisible = true }
                }
                // A system toolbar item here floats alone with nothing else in the nav bar to
                // sit beside, since the title itself is this custom view, not the real one — an
                // inline overlay keeps it level with the title's own text instead.
                .overlay(alignment: .leading) {
                    Button {
                        showingGroups = true
                    } label: {
                        // Same hand-drawn icon as the Today tab's list-mode toggle, so "list" means
                        // the same glyph everywhere in the app. Standalone, no card/circle behind
                        // it — just the icon, at a size that reads clearly next to the title.
                        Image("ModeList")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 26, height: 26)
                            .foregroundStyle(AppColors.textPrimary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .padding(.leading, AppLayout.sideMargin)
                    .accessibilityLabel("Lists")
                }
                reminderList
            }
            .readableColumn()
            .background(AppColors.pageBackground)
            .toolbarTitleDisplayMode(.inline)
            .sheet(isPresented: $showingGroups) {
                GroupListSheet()
                    .onDisappear { reloadReminders() }
            }
            .onAppear {
                reloadReminders()
            }
            .onReceive(NotificationCenter.default.publisher(for: ReminderChangeNotifier.localName)) { _ in
                // Every tab's view is kept alive by the TabView, so without this check a single
                // completion anywhere reloaded all four tabs' data at once, regardless of which
                // one was actually visible — a real contributor to on-device lag. Tabs catch up
                // via the selectedTab change below instead of reloading while off-screen.
                guard navigation.selectedTab == .reminders else { return }
                reloadReminders()
            }
            .onChange(of: navigation.selectedTab) { _, newTab in
                if newTab == .reminders { reloadReminders() }
            }
            .onChange(of: scenePhase) { _, newPhase in
                guard newPhase == .active else { return }
                reloadReminders()
            }
            .alert("Something went wrong", isPresented: errorBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                if let errorMessage = viewModel.errorMessage {
                    Text(errorMessage)
                }
            }
            .deleteReminderConfirmation($pendingDelete) { reminder in
                viewModel.delete(reminder)
                toast.show("Deleted")
            }
        }
    }

    private struct GroupSection: Identifiable {
        let id: UUID?
        let title: String
        let colorHex: UInt32?
        let reminders: [Reminder]
    }

    /// Reminders split into their lists, in list order, with a "Done Yet?" section up front for
    /// anything unassigned. Only computed once at least one list exists — otherwise the view
    /// stays flat, same as before this feature existed.
    private func sections(in matches: [Reminder]) -> [GroupSection] {
        var result: [GroupSection] = []
        let ungrouped = matches.filter { $0.group == nil }
        if !ungrouped.isEmpty {
            result.append(GroupSection(id: nil, title: "Done Yet?", colorHex: nil, reminders: ungrouped))
        }
        result += viewModel.groups.compactMap { group -> GroupSection? in
            let items = matches.filter { $0.group?.id == group.id }
            guard !items.isEmpty else { return nil }
            return GroupSection(id: group.id, title: group.name, colorHex: group.colorHex, reminders: items)
        }
        return result
    }

    private var reminderList: some View {
        List {
            if isSearchVisible {
                HandSearchField(text: $searchText, prompt: "Search reminders")
                    .searchFieldRow()
            }

            let matches = allReminders.filter { $0.title.matchesSearch(searchText) }
            if viewModel.hasAnyReminders, matches.isEmpty {
                NoMatchesRow(text: "No reminders match “\(searchText)”.")
            }

            if viewModel.groups.isEmpty {
                ForEach(matches, id: \.id) { reminder in
                    reminderRow(reminder)
                }
            } else {
                // Plain rows, not a real `Section` — a `List` section header pins to the top
                // while its rows scroll underneath it, which read as a stray floating bar; this
                // way the header scrolls away with its own reminders like everything else.
                ForEach(sections(in: matches)) { section in
                    sectionHeader(section)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 0, leading: AppLayout.sideMargin, bottom: 0, trailing: AppLayout.sideMargin))
                    ForEach(section.reminders, id: \.id) { reminder in
                        reminderRow(reminder)
                    }
                }
            }
        }
        .listStyle(.plain)
        .contentMargins(.top, 0, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, AppLayout.floatingButtonClearance, for: .scrollContent)
        .pullToSearch(isVisible: $isSearchVisible, text: searchText)
        .overlay {
            if !viewModel.hasAnyReminders && !isSearchVisible {
                WindEmptyState()
            }
        }
    }

    private func sectionHeader(_ section: GroupSection) -> some View {
        HStack(spacing: 8) {
            if let colorHex = section.colorHex {
                Circle()
                    .fill(Self.color(colorHex))
                    .frame(width: 10, height: 10)
            }
            Text(section.title.lowercased())
                .font(HandFont.title)
                .foregroundStyle(AppColors.textPrimary)
            Text("(\(section.reminders.count))")
                .font(HandFont.meta)
                .foregroundStyle(AppColors.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(.top, 24)
        // Each row already contributes 8pt of its own top padding below this header, so 8pt
        // here brings the header-to-first-reminder gap to the requested 16pt total.
        .padding(.bottom, 8)
    }

    private static func color(_ hex: UInt32) -> Color {
        Color(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    private func reminderRow(_ reminder: Reminder) -> some View {
        HandReminderRow(
            title: reminder.title,
            subtitle: reminder.scheduleLine(),
            isDone: reminder.state() == .done,
            onComplete: reminder.canComplete() ? { complete(reminder) } : nil
        )
        .handListRow()
        .reminderActions(
            reminder,
            onEdit: { navigation.editorMode = .edit($0) },
            onComplete: reminder.canComplete() ? { complete($0) } : nil,
            onPauseToggle: { reminder in
                // The row itself re-renders paused/active right away, so a toast here would
                // just repeat what's already visible.
                if reminder.isPaused {
                    viewModel.resume(reminder)
                } else {
                    viewModel.pause(reminder)
                }
            },
            onDelete: { pendingDelete = $0 }
        )
    }

    private func complete(_ reminder: Reminder) {
        if let message = viewModel.complete(reminder) {
            toast.show(message)
        }
    }

    private var errorBinding: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.clearError() } }
        )
    }

    private func reloadReminders() {
        viewModel.loadReminders()
    }
}

#Preview {
    HomeView()
        .modelContainer(AppSchema.modelContainer)
        .environment(NotificationService())
        .environment(PurchaseService())
        .environment(AppNavigation())
}
