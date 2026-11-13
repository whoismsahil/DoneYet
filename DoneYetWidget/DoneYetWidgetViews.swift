import AppIntents
import SwiftUI
import WidgetKit

struct DoneYetWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family

    let entry: DoneYetWidgetEntry

    private var theme: WidgetTheme {
        entry.theme
    }

    private var pet: WidgetPet {
        entry.pet
    }

    private var usesEmojiColor: Bool {
        entry.usesEmojiColor
    }

    private var emojiPalette: ReminderEmojiStyle.Palette? {
        guard usesEmojiColor else { return nil }
        if let palette = ReminderEmojiStyle.palette(for: displayedReminder?.iconEmoji) {
            return palette
        }
        if let backgroundHex = displayedReminder?.accentHex,
           let textHex = displayedReminder?.textHex {
            return ReminderEmojiStyle.Palette(backgroundHex: backgroundHex, textHex: textHex)
        }
        return nil
    }

    private var canvasBackground: Color {
        if let hex = emojiPalette?.backgroundHex {
            return Color(hex: hex)
        }
        return theme.background
    }

    private var canvasForeground: Color {
        if let hex = emojiPalette?.textHex {
            return Color(hex: hex)
        }
        return theme.text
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
                .frame(minWidth: 96, minHeight: 56, alignment: .bottomTrailing)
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
            iconEmoji: reminder.iconEmoji,
            showsIconOnWidget: reminder.showsIconOnWidget,
            petHopStep: entry.petHopStep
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
            iconEmoji: nil,
            showsIconOnWidget: false,
            petHopStep: nil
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
        iconEmoji: String?,
        showsIconOnWidget: Bool,
        petHopStep: Int?
    ) -> some View {
        ZStack(alignment: .topLeading) {
            GeometryReader { _ in
                ZStack(alignment: .topLeading) {
                    Circle()
                        .fill(AppColors.widgetCircle)
                        .frame(width: circleSize, height: circleSize)
                        .position(circleCenter(for: family))
                        .opacity((!isCompleted && !showsUpcomingSchedule) ? 1 : 0)
                        .allowsHitTesting(false)

                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top, spacing: titleCheckmarkSpacing) {
                            if showsIconOnWidget, let iconEmoji, ReminderEmojiStyle.normalized(iconEmoji) != nil {
                                ReminderEmojiGlyph(
                                    emoji: iconEmoji,
                                    size: family == .systemLarge ? 36 : 22,
                                    white: false
                                )
                                .padding(.top, 1)
                            }

                            WidgetTitleText(title: title, size: titleSize, color: canvasForeground, lineLimit: titleLineLimit)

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
        .overlay {
            if isCompleted {
                GeometryReader { proxy in
                    let hop = petHopStep.map { WidgetPetHop.path[$0] } ?? .zero
                    Button(intent: PokeWidgetPetIntent()) {
                        WidgetPetSprite(pet: pet, color: canvasForeground, height: petHeight)
                    }
                    .buttonStyle(WidgetPetTapStyle())
                    .accessibilityLabel("\(pet.title). Tap to play.")
                    .rotationEffect(.degrees(WidgetPetHop.tilt(for: petHopStep)))
                    .padding(.top, petTop)
                    .padding(.trailing, petTrailing)
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topTrailing)
                    .offset(x: hop.x * proxy.size.width, y: hop.y * proxy.size.height)
                }
                .animation(.spring(duration: 0.45, bounce: 0.5), value: petHopStep)
            }
        }
    }

    private func actionLabel(for buttonText: String) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            ForEach(Array(actionLines(for: buttonText).enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(AppFont.sfMono(actionSize, weight: .regular))
                    .foregroundStyle(canvasForeground)
                    .frame(height: actionSize, alignment: .center)
            }
        }
        .multilineTextAlignment(.trailing)
    }

    private var petHeight: CGFloat {
        family == .systemLarge ? WidgetLayout.petHeight * WidgetLayout.petScaleLarge : WidgetLayout.petHeight
    }

    private var petTop: CGFloat {
        switch family {
        case .systemSmall: WidgetLayout.petTopSmall
        case .systemMedium: WidgetLayout.petTopMedium
        case .systemLarge: WidgetLayout.petTopLarge
        default: WidgetLayout.petTopSmall
        }
    }

    private var petTrailing: CGFloat {
        switch family {
        case .systemSmall: WidgetLayout.petTrailingSmall
        case .systemLarge: WidgetLayout.petTrailingLarge
        default: WidgetLayout.petTrailingMedium
        }
    }

    private var titleCheckmarkSpacing: CGFloat {
        family == .systemLarge ? WidgetLayout.titleCheckmarkSpacingLarge : WidgetLayout.titleCheckmarkSpacing
    }

    private var nextCaptionSize: CGFloat {
        family == .systemLarge ? WidgetLayout.nextCaptionSizeLarge : WidgetLayout.nextCaptionSize
    }

    private var nextTimeSize: CGFloat {
        family == .systemLarge ? WidgetLayout.largeActionSize : WidgetLayout.smallActionSize
    }

    private var titleLineLimit: Int {
        switch family {
        case .systemSmall, .systemMedium: 3
        case .systemLarge: 4
        default: 2
        }
    }

    private var completedCheckmarkSize: CGFloat {
        switch family {
        case .systemSmall: WidgetLayout.checkmarkSize
        case .systemLarge: WidgetLayout.largeCheckmarkSize
        default: WidgetLayout.mediumCheckmarkSize
        }
    }

    private var circleSize: CGFloat {
        family == .systemLarge ? WidgetLayout.largeCircleSize : WidgetLayout.smallCircleSize
    }

    private var titleSize: CGFloat {
        switch family {
        case .systemLarge: WidgetLayout.largeTitleSize
        case .systemMedium: WidgetLayout.mediumTitleSize
        default: WidgetLayout.smallTitleSize
        }
    }

    private var actionSize: CGFloat {
        family == .systemLarge ? WidgetLayout.largeActionSize : WidgetLayout.smallActionSize
    }

    private func circleCenter(for family: WidgetFamily) -> CGPoint {
        switch family {
        case .systemMedium:
            return CGPoint(
                x: WidgetLayout.mediumCircleLeft + circleSize / 2,
                y: WidgetLayout.smallCircleTop + circleSize / 2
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
