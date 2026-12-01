import SwiftUI
import UIKit

enum WidgetLayout {
    static let margin: CGFloat = 16

    static let smallCircleSize: CGFloat = 124
    static let smallCircleTop: CGFloat = 70
    static let smallCircleLeft: CGFloat = 64
    static let smallTitleSize: CGFloat = 20
    static let smallActionSize: CGFloat = 20

    static let mediumCircleLeft: CGFloat = 234
    static let mediumCircleTop: CGFloat = 58
    static let mediumTitleSize: CGFloat = 24
    static let mediumActionSize: CGFloat = 24

    static let largeCircleSize: CGFloat = 220
    static let largeCircleTop: CGFloat = 194
    static let largeCircleLeft: CGFloat = 168
    static let largeTitleSize: CGFloat = 40
    static let largeActionSize: CGFloat = 44
    /// Makes the DONE YET? text and time digits 8pt larger as drawn (`AppFont.hand` scales sizes by 1.15).
    static let doneButtonExtra: CGFloat = 8 / 1.15

    static let checkmarkSize: CGFloat = 24
    static let mediumCheckmarkSize: CGFloat = 32
    static let largeCheckmarkSize: CGFloat = 44
    static let smallPreviewSize: CGFloat = 158

    static let titleCheckmarkSpacing: CGFloat = 12
    static let titleCheckmarkSpacingLarge: CGFloat = 20
    static let petTopSmall: CGFloat = 102
    static let petTopMedium: CGFloat = 100
    static let petTrailingSmall: CGFloat = 104
    static let petTrailingMedium: CGFloat = 273
    static let petTopLarge: CGFloat = 224
    static let petTrailingLarge: CGFloat = 203
    static let petHeight: CGFloat = 65
    static let petScaleLarge: CGFloat = 2.2

    static let nextCaptionSize: CGFloat = 12
    static let nextCaptionSizeLarge: CGFloat = 14
    static let nextCaptionOpacity: Double = 0.7
}

/// Fits the iPhone-tuned widget layout onto iPad's smaller and squarer widgets: everything is
/// scaled down to fit, and whatever room is left over goes above and to the left, so the circle,
/// button text and pet stay together in the bottom-right.
struct WidgetFit: Equatable {
    var scale: CGFloat = 1
    /// Room beyond the iPhone-shaped layout, in unscaled points.
    var extra: CGSize = .zero

    static let identity = WidgetFit()

    static let smallReference = CGSize(width: 170, height: 170)
    static let mediumReference = CGSize(width: 364, height: 170)
    static let largeReference = CGSize(width: 364, height: 382)

    init() {}

    init(reference: CGSize, canvas: CGSize) {
        guard canvas.width > 0, canvas.height > 0 else { return }
        scale = min(canvas.width / reference.width, canvas.height / reference.height)
        extra = CGSize(
            width: canvas.width / scale - reference.width,
            height: canvas.height / scale - reference.height
        )
    }

    /// A position in the iPhone-shaped layout, moved onto this canvas.
    func point(x: CGFloat, y: CGFloat) -> CGPoint {
        CGPoint(x: (x + extra.width) * scale, y: (y + extra.height) * scale)
    }

    /// How many list rows fit, keeping room for "+N more" only when something is left out.
    static func listRows(total: Int, cap: Int, available: CGFloat, rowHeight: CGFloat, moreHeight: CGFloat) -> Int {
        let all = min(total, cap)
        if all == total, CGFloat(all) * rowHeight <= available { return all }
        let fitting = Int((available - moreHeight) / rowHeight)
        return max(1, min(cap, fitting))
    }
}

struct WidgetFace: View {
    enum Style {
        case small
        case medium
        case large
    }

    let title: String
    let buttonText: String
    let isCompleted: Bool
    var accent: AccentOption = .current
    var pet: WidgetPet = WidgetPetStore.current
    var style: Style = .small
    var showsInteractiveButton: Bool = false
    var onComplete: (() -> Void)? = nil
    var nextOccurrence: Date? = nil
    var repeatType: RepeatType = .never
    var hasScheduledDate: Bool = false
    var showsUpcomingSchedule: Bool = false


    /// Matches the real widget: a pale tint of the accent with a deep shade for text.
    private var canvasBackground: Color {
        Color(hex: accent.widgetBackgroundHex)
    }

    private var canvasForeground: Color {
        Color(hex: accent.widgetTextHex)
    }

    private var showsDoneYetButton: Bool {
        !isCompleted && !showsUpcomingSchedule
    }

    private var titleSize: CGFloat {
        switch style {
        case .small: WidgetLayout.smallTitleSize
        case .medium: WidgetLayout.mediumTitleSize
        case .large: WidgetLayout.largeTitleSize
        }
    }

    private var completedCheckmarkSize: CGFloat {
        switch style {
        case .small: WidgetLayout.checkmarkSize
        case .medium: WidgetLayout.mediumCheckmarkSize
        case .large: WidgetLayout.largeCheckmarkSize
        }
    }

    private var actionSize: CGFloat {
        switch style {
        case .small: WidgetLayout.smallActionSize + WidgetLayout.doneButtonExtra
        case .medium: WidgetLayout.mediumActionSize + WidgetLayout.doneButtonExtra
        case .large: WidgetLayout.largeActionSize + WidgetLayout.doneButtonExtra
        }
    }

    private var circleSize: CGFloat {
        style == .large ? WidgetLayout.largeCircleSize : WidgetLayout.smallCircleSize
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                canvasBackground

                if showsDoneYetButton {
                    Circle()
                        .fill(AppColors.widgetCircle)
                        .frame(width: circleSize, height: circleSize)
                        .position(circleCenter)
                        .allowsHitTesting(false)
                }

                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: titleCheckmarkSpacing) {

                        WidgetTitleText(title: title, size: titleSize, color: canvasForeground, lineLimit: titleLineLimit, isDone: isCompleted)

                        if isCompleted {
                            CompletedCheckmark(foreground: canvasForeground, size: completedCheckmarkSize)
                        }
                    }

                    Spacer(minLength: 0)

                    if showsUpcomingSchedule, let nextCopy {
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
                        HStack {
                            Spacer(minLength: 0)
                            action
                        }
                    } else if let nextCopy {
                        HStack {
                            Spacer(minLength: 0)
                            WidgetRepeatingNextOccurrenceView(
                                copy: nextCopy,
                                textColor: canvasForeground,
                                captionSize: nextCaptionSize,
                                timeSize: nextTimeSize
                            )
                        }
                    }
                }
                .padding(WidgetLayout.margin)

                if isCompleted {
                    WidgetPetSprite(
                        pet: pet,
                        color: canvasForeground,
                        height: petHeight
                    )
                    .padding(.top, petTop)
                    .padding(.trailing, petTrailing)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .topTrailing)
                    .accessibilityLabel(pet.title)
                }
            }
        }
        .clipped()
    }

    private var titleCheckmarkSpacing: CGFloat {
        style == .large ? WidgetLayout.titleCheckmarkSpacingLarge : WidgetLayout.titleCheckmarkSpacing
    }

    private var titleLineLimit: Int {
        switch style {
        case .small, .medium: 3
        case .large: 4
        }
    }

    private var petHeight: CGFloat {
        style == .large ? WidgetLayout.petHeight * WidgetLayout.petScaleLarge : WidgetLayout.petHeight
    }

    private var petTop: CGFloat {
        switch style {
        case .small: WidgetLayout.petTopSmall
        case .medium: WidgetLayout.petTopMedium
        case .large: WidgetLayout.petTopLarge
        }
    }

    private var petTrailing: CGFloat {
        switch style {
        case .small: WidgetLayout.petTrailingSmall
        case .medium: WidgetLayout.petTrailingMedium
        case .large: WidgetLayout.petTrailingLarge
        }
    }

    private var nextCaptionSize: CGFloat {
        style == .large ? WidgetLayout.nextCaptionSizeLarge : WidgetLayout.nextCaptionSize
    }

    /// The scheduled time's digits, sized to match the DONE YET? text.
    private var nextTimeSize: CGFloat {
        switch style {
        case .small: WidgetLayout.smallActionSize + WidgetLayout.doneButtonExtra
        case .medium: WidgetLayout.mediumActionSize + WidgetLayout.doneButtonExtra
        case .large: WidgetLayout.largeActionSize + WidgetLayout.doneButtonExtra
        }
    }

    private var nextCopy: WidgetNextOccurrenceCopy? {
        guard let nextOccurrence else { return nil }
        if showsUpcomingSchedule {
            return WidgetNextOccurrenceCopy.make(
                repeatType: .never,
                nextOccurrence: nextOccurrence,
                hasScheduledDate: hasScheduledDate
            )
        }
        guard isCompleted else { return nil }
        return WidgetNextOccurrenceCopy.make(repeatType: repeatType, nextOccurrence: nextOccurrence)
    }

    @ViewBuilder
    private var action: some View {
        if showsInteractiveButton {
            Button {
                onComplete?()
            } label: {
                actionLabel
            }
            .buttonStyle(.plain)
        } else {
            actionLabel
        }
    }

    private var actionLabel: some View {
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

    private var circleCenter: CGPoint {
        switch style {
        case .small:
            return CGPoint(
                x: WidgetLayout.smallCircleLeft + circleSize / 2,
                y: WidgetLayout.smallCircleTop + circleSize / 2
            )
        case .medium:
            return CGPoint(
                x: WidgetLayout.mediumCircleLeft + circleSize / 2,
                y: WidgetLayout.mediumCircleTop + circleSize / 2
            )
        case .large:
            return CGPoint(
                x: WidgetLayout.largeCircleLeft + circleSize / 2,
                y: WidgetLayout.largeCircleTop + circleSize / 2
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

struct WidgetRepeatingNextOccurrenceView: View {
    let copy: WidgetNextOccurrenceCopy
    let textColor: Color
    var captionSize: CGFloat = WidgetLayout.nextCaptionSize
    let timeSize: CGFloat

    var body: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(copy.dayLabel)
                .font(AppFont.hand(captionSize))
                .foregroundStyle(textColor.opacity(WidgetLayout.nextCaptionOpacity))

            Text(copy.timeDigits)
                .font(AppFont.hand(timeSize))
                .foregroundStyle(textColor)
                .frame(height: timeSize, alignment: .center)

            Text(copy.meridiem)
                .font(AppFont.hand(captionSize))
                .foregroundStyle(textColor.opacity(WidgetLayout.nextCaptionOpacity))
        }
        .multilineTextAlignment(.trailing)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Next reminder \(copy.dayLabel) \(copy.timeDigits) \(copy.meridiem)")
    }
}

/// A reminder title that wraps between words, never inside one: if the longest word doesn't fit
/// on a line at full size, the title steps down in size until it does.
struct WidgetTitleText: View {
    let title: String
    let size: CGFloat
    let color: Color
    let lineLimit: Int
    /// Done reminders are struck through, like in the app.
    var isDone = false

    private static let scales: [CGFloat] = [1, 0.88, 0.76, 0.64]

    private var longestWord: String {
        title.split(separator: " ").map(String.init).max { $0.count < $1.count } ?? title
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            ForEach(Self.scales, id: \.self) { scale in
                ZStack(alignment: .topLeading) {
                    // Sizes the candidate by its longest word, so ViewThatFits picks the first
                    // size at which every word fits on one line.
                    Text(longestWord)
                        .font(font(scale))
                        .fixedSize()
                        .hidden()
                    // The strike is part of the text itself: widgets drop the .strikethrough modifier.
                    Text(styledTitle)
                        .font(font(scale))
                        .foregroundStyle(color)
                        .multilineTextAlignment(.leading)
                        .lineLimit(lineLimit)
                        .truncationMode(.tail)
                        .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .topLeading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func font(_ scale: CGFloat) -> Font {
        AppFont.hand(size * scale)
    }

    private var styledTitle: AttributedString {
        var text = AttributedString(title)
        if isDone {
            text.strikethroughStyle = .single
            text.strikethroughColor = UIColor(color)
        }
        return text
    }
}
