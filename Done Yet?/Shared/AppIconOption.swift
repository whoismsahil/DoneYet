import SwiftUI
import UIKit

enum AppIconOption: String, CaseIterable, Identifiable, Codable {
    case ink
    case sage
    case tide
    case blush
    case sand
    case grape

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ink: "Ink"
        case .sage: "Sage"
        case .tide: "Tide"
        case .blush: "Blush"
        case .sand: "Sand"
        case .grape: "Grape"
        }
    }

    var isPremium: Bool {
        switch self {
        case .ink, .sage: false
        case .tide, .blush, .sand, .grape: true
        }
    }

    /// `nil` uses the primary app icon from `AppIcon`.
    var alternateIconName: String? {
        switch self {
        case .ink: nil
        case .sage: "Sage"
        case .tide: "Tide"
        case .blush: "Blush"
        case .sand: "Sand"
        case .grape: "Grape"
        }
    }

    var previewImageName: String {
        "AppIconPreview-\(rawValue)"
    }

    static var included: [AppIconOption] { allCases.filter { !$0.isPremium } }
    static var premium: [AppIconOption] { allCases.filter(\.isPremium) }
}

enum AppIconStore {
    static let storageKey = "app_icon_selection"

    static var current: AppIconOption {
        guard let raw = UserDefaults.standard.string(forKey: storageKey),
              let option = AppIconOption(rawValue: raw) else {
            return .ink
        }
        return option
    }

    static func set(_ option: AppIconOption) {
        UserDefaults.standard.set(option.rawValue, forKey: storageKey)
    }
}

@MainActor
enum AppIconManager {
    static var supportsAlternateIcons: Bool {
        UIApplication.shared.supportsAlternateIcons
    }

    static func resolvedCurrent() -> AppIconOption {
        guard supportsAlternateIcons else { return .ink }
        let alternate = UIApplication.shared.alternateIconName
        if alternate == nil { return .ink }
        return AppIconOption.allCases.first { $0.alternateIconName == alternate } ?? AppIconStore.current
    }

    static func apply(_ option: AppIconOption) async throws {
        guard supportsAlternateIcons else {
            AppIconStore.set(option)
            return
        }

        let target = option.alternateIconName
        if UIApplication.shared.alternateIconName == target {
            AppIconStore.set(option)
            return
        }

        try await UIApplication.shared.setAlternateIconName(target)
        AppIconStore.set(option)
    }
}
