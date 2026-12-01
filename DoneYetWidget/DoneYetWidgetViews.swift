import AppIntents
import SwiftUI
import WidgetKit

struct DoneYetWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family

    let entry: DoneYetWidgetEntry

    var body: some View {
        GeometryReader { proxy in
            DoneYetWidgetContent(entry: entry, family: family, canvas: proxy.size, fit: fit(for: proxy.size))
        }
        .containerBackground(for: .widget) {
            Color(hex: entry.accent.widgetBackgroundHex)
        }
    }

    /// iPhone widgets keep the layout exactly as designed; only iPad's shapes are refitted.
    private func fit(for canvas: CGSize) -> WidgetFit {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return .identity }
        let reference = switch family {
        case .systemSmall: WidgetFit.smallReference
        case .systemMedium: WidgetFit.mediumReference
        default: WidgetFit.largeReference
        }
        return WidgetFit(reference: reference, canvas: canvas)
    }
}

private struct DoneYetWidgetContent: View {
    let entry: DoneYetWidgetEntry
    let family: WidgetFamily
    let canvas: CGSize
    let fit: WidgetFit

    private var scale: CGFloat {
        fit.scale
    }

    private var margin: CGFloat {
        WidgetLayout.margin * scale
    }

    private var pet: WidgetPet {
        entry.pet
    }

    /// A deep shade of the accent, for text, button and pet on its pale tint.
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
                let visible = Array(entry.listReminders.prefix(visibleListRows))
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
        .padding(margin)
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

    /// On iPad, never more rows than the widget is tall enough to show.
    private var visibleListRows: Int {
        guard fit != .identity else { return maxListRows }
        func lineHeight(_ size: CGFloat) -> CGFloat {
            UIFont(name: HandFont.name, size: size * 1.15)?.lineHeight ?? size * 1.5
        }
        return WidgetFit.listRows(
            total: entry.listReminders.count,
            cap: maxListRows,
            // Rows may use half the bottom margin.
            available: canvas.height - margin * 1.5 - lineHeight(titleSize) - 8,
            rowHeight: max(listCheckmarkSize, lineHeight(listRowTitleSize)) + 8,
            moreHeight: lineHeight(nextCaptionSize) + 2
        )
    }

    private var listCheckmarkSize: CGFloat {
        (isLargeFamily ? 22 : 18) * scale
    }

    private var listRowTitleSize: CGFloat {
        (isLargeFamily ? 20 : 16) * scale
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
                .frame(minWidth: 96 * scale, minHeight: actionSize * 2, alignment: .bottomTrailing)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(reminder.showsUpcomingSchedule ? "\(reminder.buttonText), early" : reminder.buttonText)
            .padding(margin)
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
                        .position(circleCenter(width: proxy.size.width))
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
                    .padding(margin)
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
        (isLargeFamily ? WidgetLayout.petHeight * WidgetLayout.petScaleLarge : WidgetLayout.petHeight) * scale
    }

    private var petTop: CGFloat {
        let top = switch family {
        case .systemMedium: WidgetLayout.petTopMedium
        case .systemLarge, .systemExtraLarge, .systemExtraLargePortrait: WidgetLayout.petTopLarge
        default: WidgetLayout.petTopSmall
        }
        return (top + fit.extra.height) * scale
    }

    private var petTrailing: CGFloat {
        let trailing = switch family {
        case .systemSmall: WidgetLayout.petTrailingSmall
        case .systemLarge, .systemExtraLarge, .systemExtraLargePortrait: WidgetLayout.petTrailingLarge
        default: WidgetLayout.petTrailingMedium
        }
        return trailing * scale
    }

    private var titleCheckmarkSpacing: CGFloat {
        (isLargeFamily ? WidgetLayout.titleCheckmarkSpacingLarge : WidgetLayout.titleCheckmarkSpacing) * scale
    }

    private var nextCaptionSize: CGFloat {
        (isLargeFamily ? WidgetLayout.nextCaptionSizeLarge : WidgetLayout.nextCaptionSize) * scale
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
        let size = switch family {
        case .systemSmall: WidgetLayout.checkmarkSize
        case .systemLarge, .systemExtraLarge, .systemExtraLargePortrait: WidgetLayout.largeCheckmarkSize
        default: WidgetLayout.mediumCheckmarkSize
        }
        return size * scale
    }

    private var circleSize: CGFloat {
        (isLargeFamily ? WidgetLayout.largeCircleSize : WidgetLayout.smallCircleSize) * scale
    }

    private var titleSize: CGFloat {
        let size = switch family {
        case .systemLarge, .systemExtraLarge, .systemExtraLargePortrait: WidgetLayout.largeTitleSize
        case .systemMedium: WidgetLayout.mediumTitleSize
        default: WidgetLayout.smallTitleSize
        }
        return size * scale
    }

    /// The DONE YET? text size.
    private var actionSize: CGFloat {
        let base: CGFloat
        switch family {
        case .systemLarge, .systemExtraLarge, .systemExtraLargePortrait: base = WidgetLayout.largeActionSize
        case .systemMedium: base = WidgetLayout.mediumActionSize
        default: base = WidgetLayout.smallActionSize
        }
        return (base + WidgetLayout.doneButtonExtra) * scale
    }

    /// Large, extra large and extra large portrait all share one layout; the latter two are
    /// just differently proportioned (wider, and taller, respectively).
    private var isLargeFamily: Bool {
        family == .systemLarge || family == .systemExtraLarge || family == .systemExtraLargePortrait
    }

    private func circleCenter(width: CGFloat) -> CGPoint {
        // Half the circle's size as designed; `fit.point` applies the scale.
        let radius = (isLargeFamily ? WidgetLayout.largeCircleSize : WidgetLayout.smallCircleSize) / 2
        let largeY = WidgetLayout.largeCircleTop + radius
        switch family {
        case .systemExtraLarge:
            // Same distance from the right edge as on the large widget.
            let fromRight = WidgetFit.largeReference.width - WidgetLayout.largeCircleLeft - radius
            return CGPoint(x: width - fromRight * scale, y: fit.point(x: 0, y: largeY).y)
        case .systemMedium:
            return fit.point(x: WidgetLayout.mediumCircleLeft + radius, y: WidgetLayout.mediumCircleTop + radius)
        case .systemLarge:
            return fit.point(x: WidgetLayout.largeCircleLeft + radius, y: largeY)
        case .systemExtraLargePortrait:
            // Same width as the large widget (extra large portrait is large, just taller), so
            // the circle sits in the same horizontal spot — shifted 200pt further down to use
            // the extra vertical room.
            return fit.point(x: WidgetLayout.largeCircleLeft + radius, y: largeY + 200)
        default:
            return fit.point(x: WidgetLayout.smallCircleLeft + radius, y: WidgetLayout.smallCircleTop + radius)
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
