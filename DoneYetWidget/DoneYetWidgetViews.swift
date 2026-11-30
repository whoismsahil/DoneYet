import AppIntents
import SwiftUI
import WidgetKit

struct DoneYetWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family

    let entry: DoneYetWidgetEntry

    private var pet: WidgetPet {
        entry.pet
    }

    /// A pale tint of the accent, with a deep shade of it for text, button and pet.
    private var canvasBackground: Color {
        Color(hex: entry.accent.widgetBackgroundHex)
    }

    private var canvasForeground: Color {
        Color(hex: entry.accent.widgetTextHex)
    }

    private var displayedReminder: WidgetReminder? {
        entry.reminder
    }

    var body: some View {
        Group {
            if entry.isListMode, entry.isListComplete {
                listCompleteContent
            } else if entry.isListMode {
                listContent
            } else if let reminder = displayedReminder {
                reminderContent(reminder)
            } else {
                emptyState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottomTrailing) {
            // A single "DONE YET?" button doesn't make sense once a whole list is shown — each
            // reminder gets its own checkmark instead.
            if !entry.isListMode {
                doneYetButtonOverlay
            }
        }
        .containerBackground(for: .widget) {
            canvasBackground
        }
    }

    // MARK: - Whole list

    /// Every reminder in the list is checked off — shown exactly like a finished single
    /// reminder: the list's own name struck through, with the pet.
    private var listCompleteContent: some View {
        widgetCanvas(
            title: entry.listTitle ?? "List",
            buttonText: "",
            isCompleted: true,
            reminderID: nil,
            nextOccurrence: nil,
            repeatType: .never,
            hasScheduledDate: false,
            showsUpcomingSchedule: false,
            isPetPopped: entry.isPetPopped
        )
    }

    /// A list's reminders, each with its own checkmark — no "DONE YET?" button, no completed
    /// rows (those drop out of `entry.listReminders` entirely; see `DoneYetWidgetProvider`), and
    /// no pet, since that only shows once the whole list is done (`listCompleteContent`).
    private var listContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(entry.listTitle ?? "List")
                .font(AppFont.hand(titleSize))
                .foregroundStyle(canvasForeground)
                .lineLimit(1)
                .padding(.bottom, 8)

            if entry.listReminders.isEmpty {
                Text("Nothing here yet.")
                    .font(AppFont.hand(nextCaptionSize))
                    .foregroundStyle(canvasForeground.opacity(0.7))
            } else {
                let visible = Array(entry.listReminders.prefix(maxListRows))
                ForEach(visible) { reminder in
                    listRow(reminder)
                        .transition(.opacity.combined(with: .scale(scale: 0.85, anchor: .leading)))
                }
                let remaining = entry.listReminders.count - visible.count
                if remaining > 0 {
                    Text("+\(remaining) more")
                        .font(AppFont.hand(nextCaptionSize))
                        .foregroundStyle(canvasForeground.opacity(0.6))
                        .padding(.top, 2)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(WidgetLayout.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // A completed one-off reminder drops out of the list entirely on the next timeline entry
        // (see `DoneYetWidgetProvider`), so without this the row would just snap out of existence
        // and the rest would instantly jump up to fill the gap. Keying the animation on the
        // entry's date — which changes on every reload, including the one a tap triggers — makes
        // WidgetKit animate that diff: the tapped row fades/shrinks out and the rest slide up.
        .animation(.easeInOut(duration: 0.35), value: entry.date)
    }

    private func listRow(_ reminder: WidgetReminder) -> some View {
        let isDone = reminder.status == .completed
        return Button(intent: CompleteReminderIntent(reminderID: reminder.id.uuidString)) {
            HStack(spacing: 8) {
                if isDone {
                    CompletedCheckmark(foreground: canvasForeground, size: listCheckmarkSize)
                } else {
                    Circle()
                        .strokeBorder(canvasForeground.opacity(0.6), lineWidth: 1.5)
                        .frame(width: listCheckmarkSize, height: listCheckmarkSize)
                }
                Text(reminder.pickerLabel)
                    .font(AppFont.hand(listRowTitleSize))
                    .foregroundStyle(canvasForeground.opacity(isDone ? 0.5 : 1))
                    .strikethrough(isDone, color: canvasForeground.opacity(0.5))
                    .lineLimit(1)
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDone)
        .accessibilityLabel(reminder.pickerLabel)
        .accessibilityAddTraits(isDone ? [.isSelected] : [])
    }

    private var maxListRows: Int {
        switch family {
        case .systemSmall: 3
        case .systemMedium: 4
        case .systemLarge, .systemExtraLarge: 7
        case .systemExtraLargePortrait: 11
        default: 3
        }
    }

    private var listCheckmarkSize: CGFloat {
        isLargeFamily ? 22 : 18
    }

    private var listRowTitleSize: CGFloat {
        isLargeFamily ? 20 : 16
    }

    /// The completion control. When the reminder is upcoming the scheduled time sits in this
    /// corner instead of the label, and tapping it completes the reminder early, as in the app.
    /// Without a button here, a tap would fall through to the widget and open the app.
    @ViewBuilder
    private var doneYetButtonOverlay: some View {
        if let reminder = displayedReminder,
           reminder.status != .completed,
           !reminder.isPaused {
            Button(intent: CompleteReminderIntent(reminderID: reminder.id.uuidString)) {
                Group {
                    if reminder.showsUpcomingSchedule {
                        Color.clear
                    } else {
                        actionLabel(for: reminder.buttonText)
                    }
                }
                // Matches the `actionSize * 2` empty space the title column reserves below
                // itself (see `widgetCanvas`) exactly, so this button's actual tap region can
                // never grow taller than that and encroach on the title — which is what let a
                // tap on a long, wrapped title complete the reminder instead.
                .frame(minWidth: 96, minHeight: actionSize * 2, alignment: .bottomTrailing)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(reminder.showsUpcomingSchedule ? "\(reminder.buttonText), early" : reminder.buttonText)
            .padding(WidgetLayout.margin)
        }
    }

    private func reminderContent(_ reminder: WidgetReminder) -> some View {
        widgetCanvas(
            title: reminder.pickerLabel,
            buttonText: reminder.buttonText,
            isCompleted: reminder.status == .completed,
            reminderID: reminder.id.uuidString,
            nextOccurrence: reminder.nextOccurrence,
            repeatType: reminder.repeatType,
            hasScheduledDate: reminder.hasScheduledDate,
            showsUpcomingSchedule: reminder.showsUpcomingSchedule,
            isPetPopped: entry.isPetPopped
        )
    }

    private var emptyState: some View {
        widgetCanvas(
            title: "Choose a reminder.",
            buttonText: "DONE YET?",
            isCompleted: false,
            reminderID: nil,
            nextOccurrence: nil,
            repeatType: .never,
            hasScheduledDate: false,
            showsUpcomingSchedule: false,
            isPetPopped: false
        )
    }

    private func widgetCanvas(
        title: String,
        buttonText: String,
        isCompleted: Bool,
        reminderID: String?,
        nextOccurrence: Date?,
        repeatType: RepeatType,
        hasScheduledDate: Bool,
        showsUpcomingSchedule: Bool,
        isPetPopped: Bool
    ) -> some View {
        ZStack(alignment: .topLeading) {
            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    Circle()
                        .fill(AppColors.widgetCircle)
                        .frame(width: circleSize, height: circleSize)
                        .position(circleCenter(for: family, width: proxy.size.width))
                        .opacity((!isCompleted && !showsUpcomingSchedule) ? 1 : 0)
                        .allowsHitTesting(false)

                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top, spacing: titleCheckmarkSpacing) {

                            WidgetTitleText(title: title, size: titleSize, color: canvasForeground, lineLimit: titleLineLimit, isDone: isCompleted)

                            if isCompleted {
                                CompletedCheckmark(foreground: canvasForeground, size: completedCheckmarkSize)
                            }
                        }

                        Spacer(minLength: 0)

                        if showsUpcomingSchedule,
                           let nextOccurrence,
                           let nextCopy = WidgetNextOccurrenceCopy.make(
                                repeatType: .never,
                                nextOccurrence: nextOccurrence,
                                hasScheduledDate: hasScheduledDate
                           ) {
                            HStack {
                                Spacer(minLength: 0)
                                WidgetRepeatingNextOccurrenceView(
                                    copy: nextCopy,
                                    textColor: canvasForeground,
                                    captionSize: nextCaptionSize,
                                    timeSize: nextTimeSize
                                )
                            }
                        } else if isCompleted,
                                  let nextOccurrence,
                                  let nextCopy = WidgetNextOccurrenceCopy.make(
                                    repeatType: repeatType,
                                    nextOccurrence: nextOccurrence
                                  ) {
                            HStack {
                                Spacer(minLength: 0)
                                WidgetRepeatingNextOccurrenceView(
                                    copy: nextCopy,
                                    textColor: canvasForeground,
                                    captionSize: nextCaptionSize,
                                    timeSize: nextTimeSize
                                )
                            }
                        } else if !isCompleted {
                            Color.clear
                                .frame(height: actionSize * 2)
                        }
                    }
                    .padding(WidgetLayout.margin)
                    .allowsHitTesting(false)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            if isCompleted {
                petOverlay(isPopped: isPetPopped)
            }
        }
    }

    private func petOverlay(isPopped: Bool) -> some View {
        Button(intent: PokeWidgetPetIntent()) {
            WidgetPetSprite(pet: pet, color: canvasForeground, height: petHeight)
                .scaleEffect(isPopped ? WidgetPetPop.scale : 1, anchor: .bottom)
                .animation(.spring(duration: 0.2, bounce: 0.6), value: isPopped)
        }
        .buttonStyle(.plain)
        .padding(.top, petTop)
        .padding(.trailing, petTrailing)
        .accessibilityLabel("\(pet.title). Tap to play.")
    }

    private func actionLabel(for buttonText: String) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            ForEach(Array(actionLines(for: buttonText).enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(AppFont.hand(actionSize))
                    .foregroundStyle(canvasForeground)
                    .frame(height: actionSize, alignment: .center)
            }
        }
        .multilineTextAlignment(.trailing)
    }

    private var petHeight: CGFloat {
        isLargeFamily ? WidgetLayout.petHeight * WidgetLayout.petScaleLarge : WidgetLayout.petHeight
    }

    private var petTop: CGFloat {
        switch family {
        case .systemSmall: WidgetLayout.petTopSmall
        case .systemMedium: WidgetLayout.petTopMedium
        case .systemLarge, .systemExtraLarge, .systemExtraLargePortrait: WidgetLayout.petTopLarge
        default: WidgetLayout.petTopSmall
        }
    }

    private var petTrailing: CGFloat {
        switch family {
        case .systemSmall: WidgetLayout.petTrailingSmall
        case .systemLarge, .systemExtraLarge, .systemExtraLargePortrait: WidgetLayout.petTrailingLarge
        default: WidgetLayout.petTrailingMedium
        }
    }

    private var titleCheckmarkSpacing: CGFloat {
        isLargeFamily ? WidgetLayout.titleCheckmarkSpacingLarge : WidgetLayout.titleCheckmarkSpacing
    }

    private var nextCaptionSize: CGFloat {
        isLargeFamily ? WidgetLayout.nextCaptionSizeLarge : WidgetLayout.nextCaptionSize
    }

    /// The scheduled time's digits, sized to match the DONE YET? text.
    private var nextTimeSize: CGFloat {
        actionSize
    }

    private var titleLineLimit: Int {
        switch family {
        case .systemSmall, .systemMedium: 3
        case .systemLarge, .systemExtraLarge, .systemExtraLargePortrait: 4
        default: 2
        }
    }

    private var completedCheckmarkSize: CGFloat {
        switch family {
        case .systemSmall: WidgetLayout.checkmarkSize
        case .systemLarge, .systemExtraLarge, .systemExtraLargePortrait: WidgetLayout.largeCheckmarkSize
        default: WidgetLayout.mediumCheckmarkSize
        }
    }

    private var circleSize: CGFloat {
        isLargeFamily ? WidgetLayout.largeCircleSize : WidgetLayout.smallCircleSize
    }

    private var titleSize: CGFloat {
        switch family {
        case .systemLarge, .systemExtraLarge, .systemExtraLargePortrait: WidgetLayout.largeTitleSize
        case .systemMedium: WidgetLayout.mediumTitleSize
        default: WidgetLayout.smallTitleSize
        }
    }

    /// The DONE YET? text size.
    private var actionSize: CGFloat {
        let base: CGFloat
        switch family {
        case .systemLarge, .systemExtraLarge, .systemExtraLargePortrait: base = WidgetLayout.largeActionSize
        case .systemMedium: base = WidgetLayout.mediumActionSize
        default: base = WidgetLayout.smallActionSize
        }
        return base + WidgetLayout.doneButtonExtra
    }

    /// Large, extra large and extra large portrait all share one layout; the latter two are
    /// just differently proportioned (wider, and taller, respectively).
    private var isLargeFamily: Bool {
        family == .systemLarge || family == .systemExtraLarge || family == .systemExtraLargePortrait
    }

    private func circleCenter(for family: WidgetFamily, width: CGFloat) -> CGPoint {
        switch family {
        case .systemExtraLarge:
            // Same distance from the right edge as on the large widget.
            let largeWidth: CGFloat = 364
            return CGPoint(
                x: width - (largeWidth - WidgetLayout.largeCircleLeft - circleSize / 2),
                y: WidgetLayout.largeCircleTop + circleSize / 2
            )
        case .systemMedium:
            return CGPoint(
                x: WidgetLayout.mediumCircleLeft + circleSize / 2,
                y: WidgetLayout.mediumCircleTop + circleSize / 2
            )
        case .systemLarge:
            return CGPoint(
                x: WidgetLayout.largeCircleLeft + circleSize / 2,
                y: WidgetLayout.largeCircleTop + circleSize / 2
            )
        case .systemExtraLargePortrait:
            // Same width as the large widget (extra large portrait is large, just taller), so
            // the circle sits in the same horizontal spot — shifted 200pt further down to use
            // the extra vertical room.
            return CGPoint(
                x: WidgetLayout.largeCircleLeft + circleSize / 2,
                y: WidgetLayout.largeCircleTop + circleSize / 2 + 200
            )
        default:
            return CGPoint(
                x: WidgetLayout.smallCircleLeft + circleSize / 2,
                y: WidgetLayout.smallCircleTop + circleSize / 2
            )
        }
    }

    private func actionLines(for buttonText: String) -> [String] {
        let normalized = buttonText.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        if normalized == "DONE YET?" {
            return ["DONE", "YET?"]
        }

        let words = normalized.split(separator: " ").map(String.init)
        guard words.count > 1 else {
            return [normalized]
        }

        let midpoint = words.count / 2
        return [
            words[..<midpoint].joined(separator: " "),
            words[midpoint...].joined(separator: " ")
        ]
    }
}
