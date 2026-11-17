import SwiftUI

/// Schoolbell, the app's handwritten face. Every style scales with Dynamic Type. Schoolbell runs
/// small, so sizes sit a step above the matching system style.
enum HandFont {
    static let name = "Schoolbell"

    static func size(_ size: CGFloat, relativeTo style: Font.TextStyle) -> Font {
        AppFont.registerFonts()
        return .custom(name, size: size, relativeTo: style)
    }

    static let screenTitle = size(44, relativeTo: .largeTitle)
    static let dayTitle = size(40, relativeTo: .largeTitle)
    static let dayOption = size(24, relativeTo: .title2)
    static let title = size(24, relativeTo: .title3)
    static let body = size(20, relativeTo: .body)
    static let callout = size(18, relativeTo: .callout)
    static let meta = size(16, relativeTo: .footnote)
    static let caption = size(14, relativeTo: .caption)
}

enum AppLayout {
    /// Left and right margin for content on every tab.
    static let sideMargin: CGFloat = 20
    /// Height of every tab's title row (see `headerContainer()`).
    static let headerHeight: CGFloat = 64
    /// Bottom space lists keep clear so their last row can scroll above the floating + button.
    static let floatingButtonClearance: CGFloat = 88
}
