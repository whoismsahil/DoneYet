import SwiftUI
import WidgetKit

enum WidgetPet: String, CaseIterable, Identifiable, Codable {
    case cat
    case dog
    case bird
    case seal
    case lion
    case wolf
    case fish

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cat: "Cat"
        case .dog: "Dog"
        case .bird: "Bird"
        case .seal: "Seal"
        case .lion: "Lion"
        case .wolf: "Wolf"
        case .fish: "Fish"
        }
    }

    var isPremium: Bool {
        switch self {
        case .fish, .bird: false
        case .cat, .dog, .seal, .lion, .wolf: true
        }
    }

    /// Single-colour line drawing in Pets.xcassets, tinted at render time.
    var assetName: String {
        "Pet\(title)"
    }

    static var included: [WidgetPet] { allCases.filter { !$0.isPremium } }
    static var premium: [WidgetPet] { allCases.filter(\.isPremium) }
}

/// After a tap or a completion, the pet hops around the whole widget and then lands back in its
/// spot. Widgets can't run free-running animations, so each hop is its own timeline entry and
/// WidgetKit springs the pet from one position to the next.
enum WidgetPetHop {
    nonisolated static let interval: TimeInterval = 0.55

    /// Where the pet lands on each hop, as a fraction of the widget's size, measured from its
    /// resting spot in the bottom-left corner (positive x is right, negative y is up).
    nonisolated static let path: [CGPoint] = [
        CGPoint(x: 0.50, y: -0.04),
        CGPoint(x: 0.52, y: -0.46),
        CGPoint(x: 0.10, y: -0.52),
        CGPoint(x: 0.28, y: -0.12),
        .zero
    ]

    /// Alternating tilt so each landing reads as a separate jump.
    nonisolated static func tilt(for step: Int?) -> Double {
        guard let step, step < path.count - 1 else { return 0 }
        return step.isMultiple(of: 2) ? -10 : 10
    }

    /// The hop the pet is on at `date`, or nil when it's at rest.
    nonisolated static func step(at date: Date, startedAt: Date?) -> Int? {
        guard let startedAt else { return nil }
        let elapsed = date.timeIntervalSince(startedAt)
        guard elapsed >= 0 else { return nil }
        let index = Int(elapsed / interval)
        return index < path.count ? index : nil
    }

    /// The moments the pet changes position, for the widget timeline.
    nonisolated static func dates(startedAt: Date?) -> [Date] {
        guard let startedAt else { return [] }
        return (0...path.count).map { startedAt.addingTimeInterval(Double($0) * interval) }
    }
}

enum WidgetPetStore {
    static let storageKey = "widget_pet"
    static let hopStartKey = "widget_pet_hop_start"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: AppGroupConstants.identifier)
    }

    static var current: WidgetPet {
        guard let raw = defaults?.string(forKey: storageKey) else {
            return .fish
        }
        return WidgetPet(rawValue: raw) ?? .fish
    }

    static var hopStartedAt: Date? {
        defaults?.object(forKey: hopStartKey) as? Date
    }

    static func set(_ pet: WidgetPet) {
        defaults?.set(pet.rawValue, forKey: storageKey)
        WidgetCenter.shared.reloadTimelines(ofKind: AppGroupConstants.widgetKind)
    }

    /// Starts the pet's hop around the widget. The caller's widget reload picks it up.
    static func startHop(at date: Date = .now) {
        defaults?.set(date, forKey: hopStartKey)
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
            .frame(height: height)
    }
}

struct WidgetPetTapStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.72 : 1)
            .offset(y: configuration.isPressed ? 10 : 0)
            .rotationEffect(.degrees(configuration.isPressed ? -14 : 0))
            .animation(.spring(duration: 0.2, bounce: 0.7), value: configuration.isPressed)
    }
}
