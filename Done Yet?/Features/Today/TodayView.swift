import SwiftUI

/// One day at a time, as a list (drag the day strip to look ahead) or as a month calendar.
struct TodayView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppNavigation.self) private var navigation
    @Environment(AppToastBanner.self) private var toast
    @State private var viewModel = TodayViewModel()
    @State private var selectedDay: Date? = Calendar.current.startOfDay(for: .now)
    @State private var month = Calendar.current.startOfDay(for: .now)
    @State private var pendingDelete: Reminder?
    @State private var searchText = ""
    @State private var isSearchVisible = false

    private var day: Date {
        selectedDay ?? Calendar.current.startOfDay(for: .now)
    }

    /// In the calendar, no selected day means "the whole month" (another month, before a date is tapped).
    private var showsWholeMonth: Bool {
        navigation.todayMode == .calendar && selectedDay == nil
    }

    /// What the list shows: the selected day, or every day of the month.
    private var entries: [Entry] {
        if showsWholeMonth {
            return viewModel.rows(inMonth: month).map { item in
                let date = item.day.formatted(.dateTime.weekday(.abbreviated).day()).lowercased()
                return Entry(day: item.day, row: item.row, subtitle: [date, item.row.time].compactMap { $0 }.joined(separator: " - "))
            }
        }
        return viewModel.rows(on: day).map { Entry(day: day, row: $0, subtitle: $0.time) }
    }

    private var heading: String {
        if showsWholeMonth {
            let sameYear = Calendar.current.isDate(month, equalTo: .now, toGranularity: .year)
            return month.formatted(sameYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year()).lowercased()
        }
        return Self.dayHeading(for: day)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                titleRow
                    .headerContainer()

                dayList {
                    if navigation.todayMode == .calendar {
                        // One row, so List row padding can't stretch the gaps: 16pt either side of the divider.
                        VStack(alignment: .leading, spacing: 16) {
                            MonthGrid(
                                selection: $selectedDay,
                                grid: viewModel.monthGrid(for: month),
                                summary: viewModel.summary(on:)
                            )

                            Rectangle()
                                .fill(AppColors.divider)
                                .frame(height: 1)
                                .accessibilityHidden(true)

                            HStack(alignment: .top, spacing: 4) {
                                Text(heading)
                                    .font(HandFont.title)
                                    .foregroundStyle(AppColors.accent)
                                Text("(\(entries.count))")
                                    .font(HandFont.meta)
                                    .foregroundStyle(AppColors.textPrimary)
                                    .padding(.top, 2)
                            }
                            .padding(.leading, 8)
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("\(heading), \(entries.count) reminder\(entries.count == 1 ? "" : "s")")
                            .accessibilityAddTraits(.isHeader)
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 0, leading: AppLayout.sideMargin, bottom: 8, trailing: AppLayout.sideMargin))
                    }
                }
            }
            .readableColumn()
            .background(AppColors.pageBackground)
            .toolbarTitleDisplayMode(.inline)
            .onChange(of: navigation.todayMode) { _, newMode in
                // Back in the list, the strip only offers days with reminders.
                if newMode == .list, selectedDay == nil || !viewModel.days.contains(day) {
                    selectedDay = Calendar.current.startOfDay(for: .now)
                }
                if newMode == .calendar {
                    isSearchVisible = false
                    searchText = ""
                }
            }
            .onChange(of: month) { _, newMonth in
                // This month opens on today; any other month on all of its reminders.
                let isThisMonth = Calendar.current.isDate(newMonth, equalTo: .now, toGranularity: .month)
                selectedDay = isThisMonth ? Calendar.current.startOfDay(for: .now) : nil
            }
            .onAppear { viewModel.load() }
            .onReceive(NotificationCenter.default.publisher(for: ReminderChangeNotifier.localName)) { _ in
                // Every tab's view is kept alive by the TabView, so without this check a single
                // completion anywhere reloaded all four tabs' data at once, regardless of which
                // one was actually visible — a real contributor to on-device lag. Tabs catch up
                // via the selectedTab change below instead of reloading while off-screen.
                guard navigation.selectedTab == .today else { return }
                viewModel.load()
            }
            .onChange(of: navigation.selectedTab) { _, newTab in
                if newTab == .today { viewModel.load() }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { viewModel.load() }
            }
            .deleteReminderConfirmation($pendingDelete) { reminder in
                viewModel.delete(reminder)
                toast.show("Deleted")
            }
            .alert("Something went wrong", isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.clearError() } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
    }

    /// The title line: the day strip, or the month with its arrows. It stays put above the list.
    private var titleRow: some View {
        Group {
            switch navigation.todayMode {
            case .list:
                DayStrip(days: viewModel.days, selection: $selectedDay)
            case .calendar:
                MonthTitle(month: $month, canGoBack: viewModel.canShowMonth(before: month))
            }
        }

    }

    /// The selected day's (or month's) reminders, with an optional header (the month grid) above them.
    private func dayList(@ViewBuilder header: () -> some View) -> some View {
        let allEntries = entries
        let shown = allEntries.filter { $0.row.title.matchesSearch(searchText) }
        return List {
            header()

            if isSearchVisible, navigation.todayMode == .list {
                HandSearchField(text: $searchText, prompt: "Search today")
                    .searchFieldRow()
            }

            if allEntries.isEmpty && navigation.todayMode == .calendar {
                NoMatchesRow(text: showsWholeMonth ? "Nothing this month." : "Nothing on this day.")
            } else if !searchText.isEmpty && shown.isEmpty {
                // Only when a search actually turned up nothing — `shown` is also empty whenever
                // the day itself has no reminders, which isn't a search miss (the list-mode
                // overlay below already covers that with its own, less confusing message).
                NoMatchesRow(text: "Nothing matches “\(searchText)”.")
            }

            ForEach(shown) { entry in
                let row = entry.row
                let canComplete = viewModel.canComplete(row, on: entry.day)
                HandReminderRow(
                    title: row.title,
                    subtitle: entry.subtitle,
                    isDone: row.isDone,
                    onComplete: canComplete ? { complete(row) } : nil
                )
                .handListRow()
                .reminderActions(
                    row.reminder,
                    onEdit: { navigation.editorMode = .edit($0) },
                    onComplete: canComplete ? { _ in complete(row) } : nil,
                    onPauseToggle: { reminder in
                        viewModel.togglePause(reminder)
                    },
                    onDelete: { pendingDelete = $0 }
                )
            }
        }
        .listStyle(.plain)
        .contentMargins(.top, 0, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, AppLayout.floatingButtonClearance, for: .scrollContent)
        .pullToSearch(isVisible: navigation.todayMode == .list ? $isSearchVisible : .constant(false), text: searchText)
        .overlay {
            if allEntries.isEmpty && navigation.todayMode == .list {
                WindEmptyState(message: "nothing on this day.")
            }
        }
        // Swiping sideways moves a day (list) or a month (calendar); vertical scrolling is untouched.
        .simultaneousGesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    let dx = value.translation.width, dy = value.translation.height
                    guard abs(dx) > 60, abs(dx) > abs(dy) * 1.5 else { return }
                    step(dx < 0 ? 1 : -1)
                }
        )
        .accessibilityAction(named: "Search") {
            withAnimation(.snappy) { isSearchVisible = true }
        }
        .animation(.default, value: selectedDay)
    }

    /// One line in the list: a reminder on a given day (the same reminder can repeat across a month).
    private struct Entry: Identifiable {
        let day: Date
        let row: TodayViewModel.Row
        let subtitle: String?
        var id: String { "\(day.timeIntervalSince1970)-\(row.id)" }
    }

    /// One day forward or back in the list, or one month in the calendar.
    private func step(_ direction: Int) {
        switch navigation.todayMode {
        case .list:
            let days = viewModel.days
            let index = days.firstIndex { Calendar.current.isDate($0, inSameDayAs: day) } ?? 0
            let target = index + direction
            guard days.indices.contains(target) else { return }
            withAnimation(.snappy) { selectedDay = days[target] }
        case .calendar:
            if direction < 0, !viewModel.canShowMonth(before: month) { return }
            guard let next = Calendar.current.date(byAdding: .month, value: direction, to: month) else { return }
            withAnimation(.snappy) { month = next }
        }
    }

    private func complete(_ row: TodayViewModel.Row) {
        guard let reminder = row.reminder, let message = viewModel.complete(reminder) else { return }
        toast.show(message)
    }

    /// "today", "tomorrow", "yesterday", or "monday, 14 december".
    static func dayHeading(for day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "today" }
        if calendar.isDateInTomorrow(day) { return "tomorrow" }
        if calendar.isDateInYesterday(day) { return "yesterday" }
        let weekday = day.formatted(.dateTime.weekday(.wide))
        let date = day.formatted(.dateTime.day().month(.wide))
        return "\(weekday), \(date)".lowercased()
    }
}

/// List or calendar, as two icons, floating at the bottom right.
struct ModeSwitcher: View {
    @Binding var mode: TodayMode

    var body: some View {
        HStack(spacing: 0) {
            option(.list, icon: "ModeList", label: "List")
            option(.calendar, icon: "ModeCalendar", label: "Calendar")
        }
        .glassEffect(.regular, in: Capsule())
    }

    private func option(_ value: TodayMode, icon: String, label: String) -> some View {
        let isSelected = mode == value
        return Button {
            withAnimation(.snappy) { mode = value }
        } label: {
            // Both icons in the same 22pt box, so they read as one size.
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)
                .foregroundStyle(isSelected ? AppColors.accent : AppColors.textSecondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }
}

/// The month, short ("nov, 2026"), centred on the screen like the other titles, with the previous
/// arrow in the left corner and the next arrow in the right.
private struct MonthTitle: View {
    @Binding var month: Date
    /// False when there's nothing earlier to see; the left arrow is then hidden.
    let canGoBack: Bool

    private var title: String {
        let name = month.formatted(.dateTime.month(.abbreviated)).lowercased()
        return "\(name), \(month.formatted(.dateTime.year()))"
    }

    var body: some View {
        Text(title)
            .font(HandFont.dayTitle)
            .foregroundStyle(AppColors.accent)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 112)
            .frame(maxWidth: .infinity)
            .accessibilityLabel(month.formatted(.dateTime.month(.wide).year()))
            .accessibilityAddTraits(.isHeader)
            .overlay(alignment: .leading) {
                if canGoBack {
                    monthButton("ArrowLeft", label: "Previous month", by: -1)
                        .padding(.leading, 8)
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .trailing) {
                monthButton("ArrowRight", label: "Next month", by: 1)
                    .padding(.trailing, 8)
            }
    }

    private func monthButton(_ symbol: String, label: String, by offset: Int) -> some View {
        Button {
            guard let next = Calendar.current.date(byAdding: .month, value: offset, to: month) else { return }
            // Validate at action time — fast taps can fire before the button hides
            if offset < 0,
               let nextStart = Calendar.current.dateInterval(of: .month, for: next)?.start,
               let currentStart = Calendar.current.dateInterval(of: .month, for: .now)?.start,
               nextStart < currentStart { return }
            withAnimation(.snappy) { month = next }
        } label: {
            Image(symbol)
                .foregroundStyle(AppColors.accent)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// A month grid. Days with reminders get a dot per reminder (up to three): orange while any are
/// open, grey once they're all done. Tapping a day selects it.
private struct MonthGrid: View {
    /// Nil when the whole month is shown and no day is picked.
    @Binding var selection: Date?
    let grid: [Date?]
    let summary: (Date) -> (count: Int, allDone: Bool)

    private let calendar = Calendar.current
    var body: some View {
        // A plain Grid, not a lazy one: lazy grids can't size themselves inside a List row.
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                ForEach(weekdaySymbols.indices, id: \.self) { index in
                    Text(weekdaySymbols[index])
                        .font(HandFont.meta)
                        .foregroundStyle(AppColors.textSecondary)
                        .frame(maxWidth: .infinity)
                        .accessibilityHidden(true)
                }
            }

            ForEach(weeks.indices, id: \.self) { week in
                GridRow {
                    ForEach(0..<7, id: \.self) { column in
                        if let day = weeks[week][column] {
                            dayCell(day)
                        } else {
                            Color.clear.frame(maxWidth: .infinity, minHeight: 48)
                        }
                    }
                }
            }
        }
    }

    /// The grid cut into weeks of seven, padded at the end.
    private var weeks: [[Date?]] {
        let padded = grid + Array(repeating: nil, count: (7 - grid.count % 7) % 7)
        return stride(from: 0, to: padded.count, by: 7).map { Array(padded[$0..<($0 + 7)]) }
    }

    private func dayCell(_ day: Date) -> some View {
        let isSelected = selection.map { calendar.isDate(day, inSameDayAs: $0) } ?? false
        let isToday = calendar.isDateInToday(day)
        // Everything starts from today: earlier days are greyed out and can't be picked.
        let isPast = day < calendar.startOfDay(for: .now)
        let info = summary(day)

        return Button {
            selection = day
        } label: {
            VStack(spacing: 4) {
                Text("\(calendar.component(.day, from: day))")
                    .font(HandFont.callout)
                    .foregroundStyle(isSelected ? AppColors.onAccent : isPast ? AppColors.textSecondary.opacity(0.5) : AppColors.textPrimary)
                    .frame(width: 32, height: 32)
                    .background {
                        if isSelected {
                            Circle().fill(AppColors.accentText)
                        } else if isToday {
                            Circle().strokeBorder(AppColors.accent, lineWidth: 1.5)
                        }
                    }
                HStack(spacing: 2) {
                    ForEach(0..<min(info.count, 3), id: \.self) { _ in
                        Circle()
                            .fill(info.allDone ? AppColors.textSecondary : AppColors.accent)
                            .frame(width: 4, height: 4)
                    }
                }
                .frame(height: 4)
            }
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isPast)
        .accessibilityLabel(day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityValue(info.count == 0 ? "No reminders" : "\(info.count) reminder\(info.count == 1 ? "" : "s")\(info.allDone ? ", all done" : "")")
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : .isButton)
    }

    /// Very short weekday names, starting from the user's first weekday.
    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }
}

/// "today · tmrw · thu 20 …" on a strip that follows the finger and settles with the chosen
/// day in the centre. Every slot is the same width, so snapping a slot's edge centres its day;
/// labels grow and turn the accent colour as they reach the middle.
private struct DayStrip: View {
    let days: [Date]
    @Binding var selection: Date?

    private let slotWidth: CGFloat = 152

    var body: some View {
        GeometryReader { proxy in
            let viewport = proxy.size.width
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 0) {
                    ForEach(Array(days.enumerated()), id: \.element) { index, day in
                        slot(for: day, isFirst: index == 0)
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, (viewport - slotWidth) / 2, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            // No anchor: with these margins the leading-aligned slot is the centred one.
            .scrollPosition(id: $selection)
        }
        .frame(height: AppLayout.headerHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Day")
        .accessibilityValue(selection.map { $0.formatted(.dateTime.weekday(.wide).day().month(.wide)) } ?? "")
        .accessibilityAdjustableAction { direction in
            move(by: direction == .increment ? 1 : -1)
        }
    }

    private func slot(for day: Date, isFirst: Bool) -> some View {
        let isSelected = selection.map { Calendar.current.isDate($0, inSameDayAs: day) } ?? false
        return Button {
            withAnimation(.snappy) { selection = day }
        } label: {
            Text(Self.label(for: day))
                .font(HandFont.dayTitle)
                .foregroundStyle(isSelected ? AppColors.accent : AppColors.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: slotWidth, height: AppLayout.headerHeight)
                .contentShape(Rectangle())
                // Scroll-view coordinates start inside the side margins, so the centre slot's midX
                // is half a slot in. Full size in the centre, 60% one slot away.
                .visualEffect { [slotWidth] content, geometry in
                    let distance = abs(geometry.frame(in: .scrollView(axis: .horizontal)).midX - slotWidth / 2)
                    let progress = min(distance / slotWidth, 1)
                    return content.scaleEffect(1 - 0.4 * progress)
                }
        }
        .buttonStyle(.plain)
        .overlay(alignment: .leading) {
            if !isFirst {
                Circle()
                    .fill(AppColors.textSecondary.opacity(0.4))
                    .frame(width: 4, height: 4)
                    .offset(x: -2)
            }
        }
        .animation(.easeOut(duration: 0.15), value: isSelected)
    }

    private func move(by offset: Int) {
        let index = days.firstIndex { day in selection.map { Calendar.current.isDate($0, inSameDayAs: day) } ?? false } ?? 0
        let target = index + offset
        guard days.indices.contains(target) else { return }
        withAnimation(.snappy) { selection = days[target] }
    }

    static func label(for day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "today" }
        if calendar.isDateInTomorrow(day) { return "tmrw" }
        return day.formatted(.dateTime.weekday(.abbreviated).day()).lowercased()
    }
}
