import SwiftUI

/// The widget's pet, observable so Settings updates when it changes. The widget's colours come
/// from the accent (`AccentOption.widgetBackgroundHex` / `widgetTextHex`).
@Observable
@MainActor
final class WidgetPetManager {
    var pet: WidgetPet {
        didSet {
            guard oldValue != pet else { return }
            WidgetPetStore.set(pet)
        }
    }

    init() {
        pet = WidgetPetStore.current
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}
