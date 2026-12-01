import SwiftUI
import UIKit
import WidgetKit

enum AppColors {
    /// The same neutral page (#FAFAFA) for every screen and sheet, whatever the accent.
    static let pageBackground = Color(uiColor: UIColor { traits in
        UIColor(hex: traits.userInterfaceStyle == .dark ? AccentOption.darkPageHex : AccentOption.pageHex)
    })

    static let cardBackground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: AccentOption.darkCardHex) : .white
    })

    static let hover = Color(uiColor: UIColor { traits in
        UIColor(hex: traits.userInterfaceStyle == .dark ? AccentOption.darkHoverHex : AccentOption.hoverHex)
    })

    static let textPrimary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0xED / 255, green: 0xED / 255, blue: 0xED / 255, alpha: 1)
            : UIColor(red: 0x1A / 255, green: 0x1A / 255, blue: 0x1A / 255, alpha: 1)
    })

    static let textSecondary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x9A / 255, green: 0x9A / 255, blue: 0x9A / 255, alpha: 1)
            : UIColor(red: 0x6E / 255, green: 0x6E / 255, blue: 0x6E / 255, alpha: 1)
    })

    /// The chosen accent (see `AccentOption`): titles, icons, checkboxes, the selected tab.
    static let accent = Color(uiColor: UIColor { traits in
        let option = AccentOption.current
        return UIColor(hex: traits.userInterfaceStyle == .dark ? option.darkHex : option.hex)
    })

    /// Small accent-coloured text (dates). Darker than `accent` so it stays readable: 4.8:1 or
    /// better on the page for every option.
    static let accentText = Color(uiColor: UIColor { traits in
        let option = AccentOption.current
        return UIColor(hex: traits.userInterfaceStyle == .dark ? option.darkHex : option.textHex)
    })

    /// Text on an `accentText` fill (the selected calendar day).
    static let onAccent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0x12 / 255, green: 0x12 / 255, blue: 0x12 / 255, alpha: 1)
            : UIColor.white
    })

    static let background = pageBackground
    static let foreground = textPrimary
    static let secondary = textSecondary
    static let tertiary = textSecondary.opacity(0.8)
    static let divider = textPrimary.opacity(0.08)
    static let buttonBackground = textPrimary
    static let buttonForeground = pageBackground
    static let grid = textPrimary.opacity(0.08)
    static let pixel = textPrimary.opacity(0.35)
    static let widgetCircle = Color.white.opacity(0.24)
}

/// Accent colours from around the wheel. Tangerine and Ocean are free; the rest are Pro.
/// `textHex` is darkened for 4.6:1+ on the page and on white; `darkHex` reads at 4.6:1+ on the
/// dark page and card.
enum AccentOption: String, CaseIterable, Identifiable {
    case tangerine, ocean, coral, sunflower, fern, teal, lavender, berry, slate, cocoa
    case cherry, sky, indigo, olive, mint, plum

    static let storageKey = "accent_color"

    /// Shared with the widget, which colours itself from the accent.
    /// Every accent colour reads this as it draws, so it's opened once rather than per lookup.
    static let store = UserDefaults(suiteName: AppGroupConstants.identifier) ?? .standard

    /// The saved choice. Read when colours resolve, so a change shows on the next redraw.
    static var current: AccentOption {
        store.string(forKey: storageKey).flatMap(AccentOption.init(rawValue:)) ?? .tangerine
    }

    /// Saves the choice and redraws the widget in it.
    static func set(_ option: AccentOption) {
        store.set(option.rawValue, forKey: storageKey)
        WidgetCenter.shared.reloadTimelines(ofKind: AppGroupConstants.widgetKind)
    }

    /// Early builds saved the accent where only the app could see it; move it across once.
    static func migrateFromStandardDefaults() {
        let standard = UserDefaults.standard
        guard let old = standard.string(forKey: storageKey) else { return }
        if store.string(forKey: storageKey) == nil { store.set(old, forKey: storageKey) }
        standard.removeObject(forKey: storageKey)
    }

    /// Backgrounds shared by every accent.
    static let pageHex: UInt32 = 0xFAFAFA
    static let hoverHex: UInt32 = 0xF0EEEC
    static let darkPageHex: UInt32 = 0x121212
    static let darkCardHex: UInt32 = 0x1C1C1C
    static let darkHoverHex: UInt32 = 0x2A2A2A

    var id: String { rawValue }
    var title: String {
        switch self {
        case .tangerine: "Mango Mood"
        case .ocean: "Deep Dive"
        case .coral: "Lobster Hug"
        case .sunflower: "Honey Drip"
        case .fern: "Leafy Boi"
        case .teal: "Mermaid Tail"
        case .lavender: "Grape Soda"
        case .berry: "Jam Session"
        case .slate: "Rainy Day"
        case .cocoa: "Toasted Bun"
        case .cherry: "Cherry Bomb"
        case .sky: "Cloud Nine"
        case .indigo: "Night Owl"
        case .olive: "Pickle Party"
        case .mint: "Minty Fresh"
        case .plum: "Plum Pudding"
        }
    }
    var isPremium: Bool { self != .tangerine && self != .ocean }

    var hex: UInt32 {
        switch self {
        case .tangerine: 0xE87446
        case .ocean: 0x3E7BDB
        case .coral: 0xEE6B5E
        case .sunflower: 0xC98712
        case .fern: 0x4C9A5B
        case .teal: 0x2A9D8F
        case .lavender: 0x8B6FD6
        case .berry: 0xC2457A
        case .slate: 0x5B6B7F
        case .cocoa: 0x9A6B4F
        case .cherry: 0xD63A4A
        case .sky: 0x3AA0D8
        case .indigo: 0x5056C8
        case .olive: 0x8A9435
        case .mint: 0x2E9E76
        case .plum: 0x8E4A8C
        }
    }

    var textHex: UInt32 {
        switch self {
        case .tangerine: 0xBF4718
        case .ocean: 0x296CD7
        case .coral: 0xD52816
        case .sunflower: 0x96640D
        case .fern: 0x3D7B49
        case .teal: 0x217D72
        case .lavender: 0x7B5BD0
        case .berry: 0xBE3E75
        case .slate: 0x5B6B7F
        case .cocoa: 0x93664C
        case .cherry: 0xD43242
        case .sky: 0x2179A9
        case .indigo: 0x5056C8
        case .olive: 0x6E762A
        case .mint: 0x257E5E
        case .plum: 0x8E4A8C
        }
    }

    var darkHex: UInt32 {
        switch self {
        case .tangerine: 0xE87446
        case .ocean: 0x4F87DE
        case .coral: 0xEE6B5E
        case .sunflower: 0xC98712
        case .fern: 0x4C9A5B
        case .teal: 0x2A9D8F
        case .lavender: 0x9177D8
        case .berry: 0xCC6490
        case .slate: 0x76879D
        case .cocoa: 0xAD7D60
        case .cherry: 0xDD5C69
        case .sky: 0x3AA0D8
        case .indigo: 0x7B7FD5
        case .olive: 0x8A9435
        case .mint: 0x2E9E76
        case .plum: 0xB36DB1
        }
    }


    /// Widget background: a pale tint of the accent.
    var widgetBackgroundHex: UInt32 {
        switch self {
        case .tangerine: 0xF2D5C9
        case .ocean: 0xC9D9F2
        case .coral: 0xF2CDC9
        case .sunflower: 0xF2E4C9
        case .fern: 0xD3E9D7
        case .teal: 0xCBF1EC
        case .lavender: 0xD5CBF0
        case .berry: 0xEFCDDB
        case .slate: 0xD8DDE3
        case .cocoa: 0xE9DBD3
        case .cherry: 0xF2C9CE
        case .sky: 0xC9E4F2
        case .indigo: 0xCDCEEF
        case .olive: 0xEAEECE
        case .mint: 0xCCF0E3
        case .plum: 0xE8D3E8
        }
    }

    /// Widget text, button and pet: a deep shade, 4.6:1+ on the tint.
    var widgetTextHex: UInt32 {
        switch self {
        case .tangerine: 0xA43D14
        case .ocean: 0x2159B1
        case .coral: 0xB02113
        case .sunflower: 0x875B0C
        case .fern: 0x366E41
        case .teal: 0x1E7167
        case .lavender: 0x613BC7
        case .berry: 0x9C335F
        case .slate: 0x526173
        case .cocoa: 0x7F5841
        case .cherry: 0xAA2331
        case .sky: 0x1C6790
        case .indigo: 0x4047C3
        case .olive: 0x636B26
        case .mint: 0x217356
        case .plum: 0x844582
        }
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}
