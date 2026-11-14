import SwiftUI
import WidgetKit

enum WidgetPet: String, CaseIterable, Identifiable, Codable {
    case cat
    case dog
    case bird
    case turtle
    case lion
    case wolf
    case fish

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cat: "Cat"
        case .dog: "Dog"
        case .bird: "Bird"
        case .turtle: "Turtle"
        case .lion: "Lion"
        case .wolf: "Wolf"
        case .fish: "Fish"
        }
    }

    var isPremium: Bool {
        switch self {
        case .fish, .bird: false
        case .cat, .dog, .turtle, .lion, .wolf: true
        }
    }

    /// Single-colour line drawing in Pets.xcassets, tinted at render time.
    var assetName: String {
        "Pet\(title)"
    }

    static var included: [WidgetPet] { allCases.filter { !$0.isPremium } }
    static var premium: [WidgetPet] { allCases.filter(\.isPremium) }
}

/// Tapping the pet, or completing the reminder, makes it pop: it grows with a bounce and then
/// settles back. Widgets can't run free-running animations, so the pop is two timeline entries
/// (popped, then normal) that WidgetKit springs between. The pop starts when the widget redraws
/// after the tap, so none of it is spent waiting for the reload.
enum WidgetPetPop {
    nonisolated static let duration: TimeInterval = 0.22
    nonisolated static let scale: CGFloat = 1.35
    /// A tap older than this is treated as already shown.
    private nonisolated static let freshness: TimeInterval = 1.5

    /// When the pet should settle back, if a tap still needs to be shown at `now`.
    nonisolated static func settleDate(now: Date, tappedAt: Date?) -> Date? {
        guard let tappedAt, now.timeIntervalSince(tappedAt) < freshness else { return nil }
        return now.addingTimeInterval(duration)
    }
}

enum WidgetPetStore {
    static let storageKey = "widget_pet"
    static let popStartKey = "widget_pet_pop_start"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: AppGroupConstants.identifier)
    }

    static var current: WidgetPet {
        guard let raw = defaults?.string(forKey: storageKey) else {
            return .fish
        }
        return WidgetPet(rawValue: raw) ?? .fish
    }

    static var popStartedAt: Date? {
        defaults?.object(forKey: popStartKey) as? Date
    }

    static func set(_ pet: WidgetPet) {
        defaults?.set(pet.rawValue, forKey: storageKey)
        WidgetCenter.shared.reloadTimelines(ofKind: AppGroupConstants.widgetKind)
    }

    /// Makes the pet pop. The caller's widget reload picks it up.
    static func pop(at date: Date = .now) {
        defaults?.set(date, forKey: popStartKey)
    }
}

struct WidgetPetSprite: View {
    let pet: WidgetPet
    let color: Color
    var height: CGFloat = WidgetLayout.petHeight

    var body: some View {
        Image(pet.assetName)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .foregroundStyle(color)
            // Every pet fits the same footprint, so wide ones don't spill across the widget.
            .frame(width: height * 70 / 65, height: height, alignment: .bottom)
    }
}
