import Foundation

enum RepeatType: String, Codable, CaseIterable, Identifiable {
    case never
    case everyDay
    case everyWeek
    case everyMonth
    case everyYear
    case custom

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .never: "Never"
        case .everyDay: "Daily"
        case .everyWeek: "Weekly"
        case .everyMonth: "Monthly"
        case .everyYear: "Yearly"
        case .custom: "Custom"
        }
    }

    var isRepeating: Bool {
        self != .never
    }
}
