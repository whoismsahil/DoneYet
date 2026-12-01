import SwiftUI

/// The large centred title at the top of each tab, with an optional count.
struct ScreenTitle: View {
    let title: String
    var count: Int?
    /// Lets VoiceOver open a pull-down search, since it can't pull.
    var onSearch: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 4) {
            // An invisible copy of the count on the left keeps the title centred on screen.
            countLabel.hidden()
            Text(title)
                .font(HandFont.screenTitle)
                .foregroundStyle(AppColors.accent)
                .lineLimit(1)
            countLabel
        }
        .headerContainer()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityAction(named: "Search") { onSearch?() }
    }

    @ViewBuilder
    private var countLabel: some View {
        if let count {
            Text("(\(count))")
                .font(HandFont.meta)
                .foregroundStyle(AppColors.textPrimary)
                .padding(.top, 4)
        }
    }
}

/// The hand-drawn circle; it gains a tick when done. Tapping completes the reminder.
struct ReminderCheckbox: View {
    let isDone: Bool
    /// Fades the circle while it's mid-animation into the done state (the brief pop before the
    /// row fades away). A reminder that's just permanently done — History, mainly — stays at
    /// full opacity instead of looking disabled.
    var dimmed: Bool = false
    var action: (() -> Void)?

    @State private var scale: CGFloat = 1

    var body: some View {
        Button {
            action?()
        } label: {
            Image(isDone ? "CheckCircleDone" : "CheckCircle")
                .foregroundStyle(AppColors.accent)
                .opacity(dimmed ? 0.5 : 1)
                .scaleEffect(scale)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDone || action == nil)
        .accessibilityLabel(isDone ? "Done" : "Mark done")
        .onChange(of: isDone) { _, newValue in
            guard newValue else { return }
            withAnimation(.spring(duration: 0.12, bounce: 0.7)) { scale = 1.35 }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 120_000_000)
                withAnimation(.spring(duration: 0.15)) { scale = 1.0 }
            }
        }
    }
}

/// One reminder: checkbox, handwritten title, and an optional date line in the same colour.
/// Done reminders are struck through and faded. Tapping completes with an animation;
/// edit is available only via long-press context menu.
struct HandReminderRow: View {
    let title: String
    var subtitle: String?
    let isDone: Bool
    var onComplete: (() -> Void)?

    @State private var isCompleting = false
    @State private var rowOpacity: Double = 1
    @State private var strikethroughProgress: CGFloat = 0

    private var showsChecked: Bool { isDone || isCompleting }
    private var canAnimate: Bool { onComplete != nil && !isDone && !isCompleting }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ReminderCheckbox(isDone: showsChecked, dimmed: isCompleting, action: canAnimate ? { triggerCompletion() } : nil)
                .padding(.top, -8)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(HandFont.body)
                    .foregroundStyle(showsChecked ? AppColors.textSecondary : AppColors.textPrimary)
                    .strikethrough(isDone, color: AppColors.textSecondary)
                    .multilineTextAlignment(.leading)
                    // Overlay before the row-filling frame below, so the GeometryReader measures
                    // just the text's own size instead of the full row width.
                    .overlay(alignment: .leading) {
                        if isCompleting {
                            GeometryReader { proxy in
                                Rectangle()
                                    .fill(AppColors.textSecondary.opacity(0.65))
                                    .frame(height: 1.5)
                                    .offset(y: proxy.size.height * 0.52)
                                    // Matches CodePen: transform: scaleX(0→1), transform-origin: left
                                    .scaleEffect(x: strikethroughProgress, y: 1, anchor: .leading)
                            }
                            .allowsHitTesting(false)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let subtitle {
                    Text(subtitle)
                        .font(HandFont.meta)
                        .foregroundStyle(showsChecked ? AppColors.textSecondary : AppColors.accentText)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { if canAnimate { triggerCompletion() } }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(canAnimate ? .isButton : [])
        }
        .padding(.vertical, 8)
        .opacity(rowOpacity)
    }

    private func triggerCompletion() {
        let callback = onComplete
        // 1. Pop the circle
        withAnimation(.spring(duration: 0.2, bounce: 0.4)) {
            isCompleting = true
        }
        // 2. Draw strikethrough: scaleX 0→1 from left, cubic-bezier(.55,0,.1,1) matching CodePen
        withAnimation(.timingCurve(0.55, 0, 0.1, 1, duration: 0.7)) {
            strikethroughProgress = 1.0
        }
        // 3. Fade out as soon as the line finishes — no extra sit time
        withAnimation(Animation.easeIn(duration: 0.2).delay(0.7)) {
            rowOpacity = 0
        }
        // Fire quickly so the rows below collapse without a gap
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 950_000_000)
            callback?()
            // A completed repeating reminder stays in the list (struck through), and a failed
            // save leaves it open: either way the same row is still here and must not stay hidden.
            strikethroughProgress = 0
            withAnimation(.easeOut(duration: 0.2)) {
                isCompleting = false
                rowOpacity = 1
            }
        }
    }
}

/// Centered empty state with animated wind icon, used on every tab that can be empty.
struct WindEmptyState: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var message: String = "it's a bit dry here.\nadd some reminders by tapping the + icon"
    @State private var floatOffset: CGFloat = 0
    @State private var rotation: Double = 0

    var body: some View {
        VStack(spacing: 20) {
            Image("Wind")
                .resizable()
                .scaledToFit()
                .frame(width: 120)
                .foregroundStyle(AppColors.textSecondary.opacity(0.5))
                .offset(y: floatOffset)
                .rotationEffect(.degrees(rotation))
                .onAppear {
                    guard !reduceMotion else { return }
                    withAnimation(.easeInOut(duration: 2.8).repeatForever(autoreverses: true)) {
                        floatOffset = -10
                    }
                    withAnimation(.easeInOut(duration: 3.5).repeatForever(autoreverses: true)) {
                        rotation = 4
                    }
                }

            Text(message)
                .font(HandFont.callout)
                .foregroundStyle(AppColors.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
        }
        .padding(.horizontal, AppLayout.sideMargin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.pageBackground)
    }
}

// Keep the old name as a convenience for the Reminders tab.
typealias RemindersEmptyState = WindEmptyState

extension View {
    /// List row chrome for the handwritten lists: page background (or a given tint), no
    /// separators, shared side margins.
    func handListRow(background: Color = .clear) -> some View {
        listRowBackground(background)
            .listRowSeparator(.hidden)
            // The 44pt checkbox frame centres a 24pt circle, so 10pt here puts the circle 20pt in.
            .listRowInsets(EdgeInsets(top: 0, leading: AppLayout.sideMargin - 10, bottom: 0, trailing: AppLayout.sideMargin))
    }
}

extension Reminder {
    /// The subtitle under a reminder row.
    /// Repeating: "every month on the 11th at 12:00 PM", "every week on Tuesday".
    /// One-time: "Tomorrow - 4:00 PM", "Friday 27, 12:00 PM".
    func scheduleLine(relativeTo now: Date = .now, calendar: Calendar = .current) -> String? {
        let time = scheduleSummary

        if repeats {
            let base = naturalRepeatPhrase(calendar: calendar)
            if isPaused { return "\(base) · paused" }
            guard let time else { return base }
            return "\(base) · \(time)"
        }

        guard let next = nextOccurrence ?? scheduledDate else { return time }
        let day = Self.dayLabel(for: next, relativeTo: now, calendar: calendar)
        guard let time else { return day }
        return day == "Today" || day == "Tomorrow" ? "\(day) - \(time)" : "\(day), \(time)"
    }

    private func naturalRepeatPhrase(calendar: Calendar) -> String {
        // scheduledDate is the saved anchor; nextOccurrence is a good fallback for
        // reminders that were saved without an explicit date anchor.
        let anchor = scheduledDate ?? nextOccurrence
        switch repeatType {
        case .everyDay:
            return "every day"
        case .everyWeek:
            guard let date = anchor else { return "weekly" }
            let name = calendar.weekdaySymbols[calendar.component(.weekday, from: date) - 1]
            return "every \(name)"
        case .everyMonth:
            guard let date = anchor else { return "every month" }
            let day = calendar.component(.day, from: date)
            return "every month · \(NumberFormatter.ordinal(day))"
        case .everyYear:
            guard let date = anchor else { return "every year" }
            let month = date.formatted(.dateTime.month(.abbreviated))
            let day = calendar.component(.day, from: date)
            return "every year · \(month) \(day)"
        case .custom:
            if let interval = repeatInterval, interval > 1 {
                return "every \(interval) days"
            }
            if let weekdays, !weekdays.isEmpty {
                let symbols = calendar.shortWeekdaySymbols
                let names = weekdays.sorted().compactMap { d -> String? in
                    guard d >= 1, d <= 7 else { return nil }
                    return symbols[d - 1]
                }
                return "every \(names.joined(separator: ", "))"
            }
            return "custom repeat"
        case .never:
            return ""
        }
    }

    static func dayLabel(for date: Date, relativeTo now: Date, calendar: Calendar) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "Today" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(date, inSameDayAs: tomorrow) {
            return "Tomorrow"
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return "Yesterday"
        }
        let sameYear = calendar.isDate(date, equalTo: now, toGranularity: .year)
        return date.formatted(sameYear ? .dateTime.weekday(.wide).day() : .dateTime.weekday(.wide).day().month().year())
    }
}

private extension NumberFormatter {
    static func ordinal(_ number: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .ordinal
        return f.string(from: NSNumber(value: number)) ?? "\(number)"
    }
}

extension View {
    /// Long-press menu for a reminder row. Nothing is attached when there's no live reminder.
    @ViewBuilder
    func reminderActions(
        _ reminder: Reminder?,
        onEdit: @escaping (Reminder) -> Void,
        onComplete: ((Reminder) -> Void)?,
        onPauseToggle: @escaping (Reminder) -> Void,
        onDelete: @escaping (Reminder) -> Void
    ) -> some View {
        if let reminder {
            contextMenu {
                Button("Edit", systemImage: "pencil") { onEdit(reminder) }
                if let onComplete {
                    Button("Mark Done", systemImage: "checkmark") { onComplete(reminder) }
                }
                if reminder.repeats {
                    if reminder.isPaused {
                        Button("Resume", systemImage: "play") { onPauseToggle(reminder) }
                    } else {
                        Button("Pause", systemImage: "pause") { onPauseToggle(reminder) }
                    }
                }
                Button("Delete", systemImage: "trash", role: .destructive) { onDelete(reminder) }
            }
        } else {
            self
        }
    }

    /// Asks before deleting; History keeps past completions either way.
    /// On iPad an action sheet hangs off the view it's attached to, which here is the whole screen,
    /// so it asks with a centred alert there instead.
    @ViewBuilder
    func deleteReminderConfirmation(_ reminder: Binding<Reminder?>, onConfirm: @escaping (Reminder) -> Void) -> some View {
        let isPresented = Binding(get: { reminder.wrappedValue != nil }, set: { if !$0 { reminder.wrappedValue = nil } })
        let actions = { (item: Reminder) in
            Group {
                Button("Delete", role: .destructive) {
                    onConfirm(item)
                    reminder.wrappedValue = nil
                }
                Button("Cancel", role: .cancel) { reminder.wrappedValue = nil }
            }
        }
        let message = { (item: Reminder) in
            Text("“\(item.title)” will be deleted. Past completions stay in History.")
        }
        if UIDevice.current.userInterfaceIdiom == .pad {
            alert("Delete this reminder?", isPresented: isPresented, presenting: reminder.wrappedValue,
                  actions: actions, message: message)
        } else {
            confirmationDialog("Delete this reminder?", isPresented: isPresented, titleVisibility: .visible,
                               presenting: reminder.wrappedValue, actions: actions, message: message)
        }
    }
}

/// Keeps content to a centred column when there's room to spare both ways (a full iPad window).
/// iPhone, in either orientation, is untouched.
private struct ReadableColumn: ViewModifier {
    @Environment(\.horizontalSizeClass) private var horizontal
    @Environment(\.verticalSizeClass) private var vertical
    let maxWidth: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: horizontal == .regular && vertical == .regular ? maxWidth : .infinity)
            .frame(maxWidth: .infinity)
    }
}

extension View {
    func readableColumn(maxWidth: CGFloat = 700) -> some View {
        modifier(ReadableColumn(maxWidth: maxWidth))
    }
}

/// Handwritten search field that sits under a screen title.
struct HandSearchField: View {
    @Binding var text: String
    let prompt: String
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image("SearchIcon")
                .foregroundStyle(AppColors.textSecondary)
                .accessibilityHidden(true)
            TextField(prompt, text: $text)
                .font(HandFont.body)
                .foregroundStyle(AppColors.textPrimary)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($isFocused)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AppColors.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, 12)
        .frame(minHeight: 44)
        .background(AppColors.cardBackground, in: Capsule())
    }
}

extension View {
    /// Shows the search field once the list is pulled down past its top, and hides it again as soon
    /// as the list scrolls down, unless it's still filtering.
    func pullToSearch(isVisible: Binding<Bool>, text: String) -> some View {
        onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { _, offset in
            if offset < -56, !isVisible.wrappedValue {
                withAnimation(.snappy) { isVisible.wrappedValue = true }
            } else if offset > 16, isVisible.wrappedValue, text.isEmpty {
                withAnimation(.snappy) { isVisible.wrappedValue = false }
            }
        }
    }

    /// Row chrome for the search field: the shared side margin each side.
    func searchFieldRow() -> some View {
        listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 0, leading: AppLayout.sideMargin, bottom: 8, trailing: AppLayout.sideMargin))
    }
}

/// Shared "nothing matches" line for filtered lists.
struct NoMatchesRow: View {
    let text: String

    var body: some View {
        Text(text)
            .font(HandFont.callout)
            .foregroundStyle(AppColors.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.top, 48)
            .handListRow()
    }
}

extension String {
    /// Whether this title matches what was typed in a search field. An empty query matches everything.
    func matchesSearch(_ query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespaces)
        return query.isEmpty || localizedCaseInsensitiveContains(query)
    }
}

/// The hand-drawn + on a glass circle. Opens a new reminder (or the paywall at the free limit).
struct AddReminderButton: View {
    @Environment(AppNavigation.self) private var navigation
    @Environment(PurchaseService.self) private var purchaseService
    var size: CGFloat = 56

    var body: some View {
        Button {
            navigation.addReminder(purchaseService: purchaseService)
        } label: {
            Image("Plus")
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.56, height: size * 0.56)
                .foregroundStyle(AppColors.accent)
                .frame(width: size, height: size)
                .glassEffect(.regular.interactive(), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add Reminder")
    }
}

/// The hand-drawn cross that closes or cancels a sheet.
struct CancelToolbarButton: View {
    var label = "Cancel"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image("IconCross")
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)
                .foregroundStyle(AppColors.textPrimary)
        }
        .accessibilityLabel(label)
    }
}

/// The hand-drawn tick that confirms a sheet.
struct ConfirmToolbarButton: View {
    var label = "Done"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image("IconTick")
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 16)
                .foregroundStyle(AppColors.accent)
        }
        .accessibilityLabel(label)
    }
}

extension View {
    /// The header block every tab shares: 64pt tall, 8pt above, 16pt below.
    func headerContainer() -> some View {
        frame(maxWidth: .infinity)
            .frame(height: AppLayout.headerHeight)
            .padding(.top, 8)
            .padding(.bottom, 16)
    }
}
