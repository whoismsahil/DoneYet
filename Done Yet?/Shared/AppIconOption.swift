import SwiftUI
import UIKit

/// App icons: a different cat in each colour. Orange is the primary icon; orange and green are
/// free, the rest are Pro. Artwork comes from `Tools/render-app-icons.swift`.
enum AppIconOption: String, CaseIterable, Identifiable, Codable {
    case orange
    case green
    case ink
    case tide
    case blush
    case grape
    case berry
    case lemon
    case mint
    case cocoa

    var id: String { rawValue }

    var title: String {
        switch self {
        case .orange: "Neon Yawn"
        case .green: "Swamp Zoomies"
        case .ink: "Spooky Stare"
        case .tide: "Puddle Pounce"
        case .blush: "Blushy Boop"
        case .grape: "Grape Sulk"
        case .berry: "Tomato Nap"
        case .lemon: "Zesty Squint"
        case .mint: "Mochi Yawn"
        case .cocoa: "Choco Frown"
        }
    }

    var isPremium: Bool {
        switch self {
        case .orange, .green: false
        default: true
        }
    }

    /// The .appiconset name; `nil` uses the primary app icon from `AppIcon`.
    var alternateIconName: String? {
        self == .orange ? nil : rawValue.capitalized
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
            return .orange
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
        guard supportsAlternateIcons else { return .orange }
        let alternate = UIApplication.shared.alternateIconName
        if alternate == nil { return .orange }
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
