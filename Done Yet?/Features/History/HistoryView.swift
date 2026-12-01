import SwiftData
import SwiftUI

struct HistoryView: View {
    @Environment(AppNavigation.self) private var navigation
    @Environment(AppToastBanner.self) private var toast
    @State private var viewModel = HistoryViewModel()
    @State private var pendingDelete: HistoryViewModel.Item?
    @State private var searchText = ""
    @State private var isSearchVisible = false

    /// Sections with only the items matching the search, dropping any left empty.
    private var visibleSections: [HistoryViewModel.Section] {
        viewModel.sections.compactMap { section in
            let items = section.items.filter { $0.title.matchesSearch(searchText) }
            return items.isEmpty ? nil : HistoryViewModel.Section(id: section.id, title: section.title, items: items)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
            // The title stays put; only the list below it scrolls.
            ScreenTitle(title: "history") {
                withAnimation(.snappy) { isSearchVisible = true }
            }
            Group {
                if !viewModel.hasItems {
                    WindEmptyState(message: "nothing here yet.\ncompleted reminders show up here")
                } else {
                    List {

                        if isSearchVisible {
                            HandSearchField(text: $searchText, prompt: "Search history")
                                .searchFieldRow()
                        }

                        if visibleSections.isEmpty {
                            NoMatchesRow(text: "Nothing in history matches “\(searchText)”.")
                        }

                        ForEach(visibleSections) { section in
                            Section {
                                ForEach(section.items) { item in
                                    historyRow(item)
                                        .handListRow()
                                        .contextMenu {
                                            Button("Restore", systemImage: "arrow.uturn.backward") {
                                                addAgain(item)
                                            }
                                            Button("Delete", systemImage: "trash", role: .destructive) {
                                                pendingDelete = item
                                            }
                                        }
                                }
                            } header: {
                                Text(section.title.lowercased())
                                    .font(HandFont.callout)
                                    .foregroundStyle(AppColors.textSecondary)
                                    .padding(.leading, 8)
                            }
                        }

                        if !visibleSections.isEmpty {
                            Text("History is cleared automatically after 24 hours.")
                                .font(HandFont.meta)
                                .foregroundStyle(AppColors.textSecondary)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity)
                                .padding(.top, 24)
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                        }
                    }
                    .listStyle(.plain)
                    .contentMargins(.top, 0, for: .scrollContent)
                    .pullToSearch(isVisible: $isSearchVisible, text: searchText)
                    .scrollContentBackground(.hidden)
                    .background(AppColors.pageBackground)
                }
            }
            }
            .readableColumn()
            .background(AppColors.pageBackground)
            .toolbarTitleDisplayMode(.inline)
            .toolbarBackground(AppColors.pageBackground, for: .navigationBar)
            .alert(
                "Delete this reminder?",
                isPresented: pendingDeleteBinding,
                presenting: pendingDelete
            ) { item in
                Button("Yes", role: .destructive) {
                    viewModel.delete(id: item.id)
                    pendingDelete = nil
                    toast.show("Deleted")
                }
                Button("Cancel", role: .cancel) {
                    pendingDelete = nil
                }
            } message: { item in
                Text("“\(item.title)” will be permanently deleted.")
            }
            .onAppear {
                viewModel.load()
            }
            .onReceive(NotificationCenter.default.publisher(for: ReminderChangeNotifier.localName)) { _ in
                // Every tab's view is kept alive by the TabView, so without this check a single
                // completion anywhere reloaded all four tabs' data at once, regardless of which
                // one was actually visible — a real contributor to on-device lag. Tabs catch up
                // via the selectedTab change below instead of reloading while off-screen.
                guard navigation.selectedTab == .history else { return }
                viewModel.load()
            }
            .onChange(of: navigation.selectedTab) { _, newTab in
                if newTab == .history { viewModel.load() }
            }
            .alert(
                "Something went wrong",
                isPresented: Binding(
                    get: { viewModel.errorMessage != nil },
                    set: { if !$0 { viewModel.clearError() } }
                )
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
    }

    private var pendingDeleteBinding: Binding<Bool> {
        Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )
    }

    private func historyRow(_ item: HistoryViewModel.Item) -> some View {
        HandReminderRow(title: item.title, subtitle: item.time, isDone: true)
    }

    private func addAgain(_ item: HistoryViewModel.Item) {
        if viewModel.restore(id: item.id) {
            toast.show("Reminder Restored")
        }
    }
}
