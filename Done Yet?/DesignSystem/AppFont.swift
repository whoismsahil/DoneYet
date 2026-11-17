import CoreText
import SwiftUI

/// Registers the bundled Schoolbell font and gives fixed-size access to it for the widget.
enum AppFont {
    private static var didRegister = false

    /// Info.plist (UIAppFonts) already declares the font; this covers contexts that skip it.
    static func registerFonts() {
        guard !didRegister else { return }
        didRegister = true
        guard let url = Bundle.main.url(forResource: "Schoolbell-Regular", withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }

    /// Schoolbell at a fixed size, for widget layouts measured in points. Schoolbell runs small, so
    /// it's drawn 15% larger to match the system sizes those layouts were tuned for.
    static func hand(_ size: CGFloat) -> Font {
        registerFonts()
        return .custom(HandFont.name, fixedSize: size * 1.15)
    }
}
