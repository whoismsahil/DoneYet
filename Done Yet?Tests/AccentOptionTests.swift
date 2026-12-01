import Foundation
import Testing

@testable import Done_Yet_

/// Every accent must keep its small text readable (WCAG AA, 4.5:1) in both appearances.
struct AccentOptionTests {
    private func luminance(_ hex: UInt32) -> Double {
        func channel(_ value: UInt32) -> Double {
            let c = Double(value & 0xFF) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(hex >> 16) + 0.7152 * channel(hex >> 8) + 0.0722 * channel(hex)
    }

    private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let (la, lb) = (luminance(a), luminance(b))
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    @Test(arguments: AccentOption.allCases)
    func textIsReadableOnItsOwnBackgrounds(_ option: AccentOption) {
        #expect(contrast(option.textHex, AccentOption.pageHex) >= 4.5, "\(option) accent text on its page")
        #expect(contrast(option.textHex, 0xFFFFFF) >= 4.5, "\(option) white on the selected-day fill")
        #expect(contrast(option.darkHex, AccentOption.darkPageHex) >= 4.5, "\(option) on its dark page")
        #expect(contrast(option.darkHex, AccentOption.darkCardHex) >= 4.5, "\(option) on its dark card")
        #expect(contrast(0x1A1A1A, AccentOption.pageHex) >= 7, "\(option) body text on its page")
        #expect(contrast(0x6E6E6E, AccentOption.pageHex) >= 4.5, "\(option) secondary text on its page")
        #expect(contrast(0xEDEDED, AccentOption.darkPageHex) >= 7, "\(option) body text on its dark page")
    }

    @Test(arguments: AccentOption.allCases)
    func widgetTextIsReadableOnItsTint(_ option: AccentOption) {
        #expect(contrast(option.widgetTextHex, option.widgetBackgroundHex) >= 4.5, "\(option) widget")
    }

    @Test func twoAreFree() {
        #expect(AccentOption.allCases.filter { !$0.isPremium } == [.tangerine, .ocean])
    }
}
