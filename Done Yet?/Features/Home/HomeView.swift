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
                reminderList
            }
            .background(AppColors.pageBackground)
            .toolbarTitleDisplayMode(.inline)
            .onAppear {
                reloadReminders()
            }
            .onReceive(NotificationCenter.default.publisher(for: ReminderChangeNotifier.localName)) { _ in
                reloadReminders()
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

    private var reminderList: some View {
        List {
            if isSearchVisible {
                HandSearchField(text: $searchText, prompt: "Search reminders")
                    .searchFieldRow()
            }

            if !viewModel.hasAnyReminders {
                Text("Nothing yet. Tap + to add a reminder.")
                    .font(HandFont.callout)
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 48)
                    .handListRow()
            }

            let matches = allReminders.filter { $0.title.matchesSearch(searchText) }
            if viewModel.hasAnyReminders, matches.isEmpty {
                NoMatchesRow(text: "No reminders match “\(searchText)”.")
            }

            ForEach(matches, id: \.id) { reminder in
                reminderRow(reminder)
            }
        }
        .listStyle(.plain)
        .contentMargins(.top, 0, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, AppLayout.floatingButtonClearance, for: .scrollContent)
        .pullToSearch(isVisible: $isSearchVisible, text: searchText)
    }

    private func reminderRow(_ reminder: Reminder) -> some View {
        HandReminderRow(
            title: reminder.title,
            subtitle: reminder.scheduleLine(),
            isDone: reminder.state() == .done,
            onComplete: reminder.canComplete() ? { complete(reminder) } : nil,
            onOpen: { navigation.editorMode = .edit(reminder) }
        )
        .handListRow()
        .reminderActions(
            reminder,
            onEdit: { navigation.editorMode = .edit($0) },
            onComplete: reminder.canComplete() ? { complete($0) } : nil,
            onPauseToggle: { reminder in
                if reminder.isPaused {
                    viewModel.resume(reminder)
                    toast.show("Resumed")
                } else {
                    viewModel.pause(reminder)
                    toast.show("Paused")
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
