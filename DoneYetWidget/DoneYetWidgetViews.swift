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
            if let reminder = displayedReminder {
                reminderContent(reminder)
            } else {
                emptyState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottomTrailing) {
            doneYetButtonOverlay
        }
        .containerBackground(for: .widget) {
            canvasBackground
        }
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
                Button(intent: PokeWidgetPetIntent()) {
                    WidgetPetSprite(pet: pet, color: canvasForeground, height: petHeight)
                        .scaleEffect(isPetPopped ? WidgetPetPop.scale : 1, anchor: .bottom)
                        .animation(.spring(duration: 0.2, bounce: 0.6), value: isPetPopped)
                }
                .buttonStyle(.plain)
                .padding(.top, petTop)
                .padding(.trailing, petTrailing)
                .accessibilityLabel("\(pet.title). Tap to play.")
            }
        }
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
        case .systemLarge, .systemExtraLarge: WidgetLayout.petTopLarge
        default: WidgetLayout.petTopSmall
        }
    }

    private var petTrailing: CGFloat {
        switch family {
        case .systemSmall: WidgetLayout.petTrailingSmall
        case .systemLarge, .systemExtraLarge: WidgetLayout.petTrailingLarge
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
        case .systemLarge, .systemExtraLarge: 4
        default: 2
        }
    }

    private var completedCheckmarkSize: CGFloat {
        switch family {
        case .systemSmall: WidgetLayout.checkmarkSize
        case .systemLarge, .systemExtraLarge: WidgetLayout.largeCheckmarkSize
        default: WidgetLayout.mediumCheckmarkSize
        }
    }

    private var circleSize: CGFloat {
        isLargeFamily ? WidgetLayout.largeCircleSize : WidgetLayout.smallCircleSize
    }

    private var titleSize: CGFloat {
        switch family {
        case .systemLarge, .systemExtraLarge: WidgetLayout.largeTitleSize
        case .systemMedium: WidgetLayout.mediumTitleSize
        default: WidgetLayout.smallTitleSize
        }
    }

    /// The DONE YET? text size.
    private var actionSize: CGFloat {
        let base: CGFloat
        switch family {
        case .systemLarge, .systemExtraLarge: base = WidgetLayout.largeActionSize
        case .systemMedium: base = WidgetLayout.mediumActionSize
        default: base = WidgetLayout.smallActionSize
        }
        return base + WidgetLayout.doneButtonExtra
    }

    /// Large and extra large share one layout; extra large is just wider.
    private var isLargeFamily: Bool {
        family == .systemLarge || family == .systemExtraLarge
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
