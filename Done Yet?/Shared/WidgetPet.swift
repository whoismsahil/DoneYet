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

/// After a tap or a completion the pet is "thrown": it flies off in a random direction, bounces
/// off the widget's edges while tumbling, loses energy with each landing, then settles back in
/// its spot. Widgets can't run free-running animations, so each landing is a timeline entry and
/// WidgetKit springs the pet between them. The throw is seeded so every entry agrees on the path.
enum WidgetPetThrow {
    nonisolated struct Pose: Equatable {
        /// Offset from the resting spot (bottom-left), as a fraction of the widget's size.
        var offset: CGPoint
        var rotation: Double

        static let rest = Pose(offset: .zero, rotation: 0)
    }

    nonisolated static let interval: TimeInterval = 0.42
    /// Landings per throw; the last one is back in the resting spot.
    nonisolated static let landings = 6

    /// How far the pet may travel from its spot before bouncing off an edge.
    private nonisolated static let maxRight: CGFloat = 0.58
    private nonisolated static let maxUp: CGFloat = 0.58

    nonisolated static func pose(at date: Date, startedAt: Date?, seed: UInt64) -> Pose {
        guard let startedAt else { return .rest }
        let elapsed = date.timeIntervalSince(startedAt)
        guard elapsed >= 0 else { return .rest }
        let landing = Int(elapsed / interval)
        return landing < landings - 1 ? pose(landing: landing, seed: seed) : .rest
    }

    /// The moments the pet lands somewhere new, for the widget timeline.
    nonisolated static func dates(startedAt: Date?) -> [Date] {
        guard let startedAt else { return [] }
        return (0..<landings).map { startedAt.addingTimeInterval(Double($0) * interval) }
    }

    private nonisolated static func pose(landing: Int, seed: UInt64) -> Pose {
        var random = SeededRandom(seed: seed)
        var position = CGPoint.zero
        // Thrown up and to the right, at a random angle and strength (y is negative upwards).
        var velocity = CGPoint(x: random.next(in: 0.25...0.75), y: -random.next(in: 0.35...0.8))
        var rotation = 0.0

        for _ in 0...landing {
            position.x += velocity.x
            position.y += velocity.y
            if position.x > maxRight { position.x = 2 * maxRight - position.x; velocity.x = -velocity.x }
            if position.x < 0 { position.x = -position.x; velocity.x = -velocity.x }
            if position.y < -maxUp { position.y = -2 * maxUp - position.y; velocity.y = -velocity.y }
            if position.y > 0 { position.y = -position.y; velocity.y = -velocity.y }
            position.x = min(max(position.x, 0), maxRight)
            position.y = min(max(position.y, -maxUp), 0)

            // Each bounce loses energy, and gravity pulls the pet back down.
            velocity.x *= 0.6
            velocity.y = velocity.y * 0.6 + 0.12
            rotation += random.next(in: 70...170) * (random.nextBool() ? 1 : -1)
        }
        return Pose(offset: position, rotation: rotation.truncatingRemainder(dividingBy: 360))
    }
}

/// Small deterministic generator (SplitMix64) so a throw replays identically for every entry.
private struct SeededRandom {
    private var state: UInt64

    nonisolated init(seed: UInt64) {
        state = seed
    }

    nonisolated mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    nonisolated mutating func next(in range: ClosedRange<Double>) -> Double {
        range.lowerBound + Double(next() >> 11) / Double(1 << 53) * (range.upperBound - range.lowerBound)
    }

    nonisolated mutating func nextBool() -> Bool {
        next() & 1 == 0
    }
}

enum WidgetPetStore {
    static let storageKey = "widget_pet"
    static let throwStartKey = "widget_pet_throw_start"
    static let throwSeedKey = "widget_pet_throw_seed"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: AppGroupConstants.identifier)
    }

    static var current: WidgetPet {
        guard let raw = defaults?.string(forKey: storageKey) else {
            return .fish
        }
        return WidgetPet(rawValue: raw) ?? .fish
    }

    static var throwStartedAt: Date? {
        defaults?.object(forKey: throwStartKey) as? Date
    }

    static var throwSeed: UInt64 {
        UInt64(bitPattern: Int64(defaults?.integer(forKey: throwSeedKey) ?? 0))
    }

    static func set(_ pet: WidgetPet) {
        defaults?.set(pet.rawValue, forKey: storageKey)
        WidgetCenter.shared.reloadTimelines(ofKind: AppGroupConstants.widgetKind)
    }

    /// Throws the pet in a new random direction. The caller's widget reload picks it up.
    static func startThrow(at date: Date = .now) {
        defaults?.set(date, forKey: throwStartKey)
        defaults?.set(Int.random(in: .min ... .max), forKey: throwSeedKey)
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
