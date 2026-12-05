import SwiftUI
import UIKit
import WidgetKit

// MARK: - Options

enum InfoDensity: String, Codable, CaseIterable, Identifiable {
    case compact, standard, detailed
    var id: String { rawValue }
    var title: String {
        switch self {
        case .compact: return "Kompakt"
        case .standard: return "Standard"
        case .detailed: return "Ausführlich"
        }
    }
}

enum WidgetFontDesign: String, Codable, CaseIterable, Identifiable {
    case standard, rounded, serif, monospaced
    var id: String { rawValue }
    var title: String {
        switch self {
        case .standard: return "Standard"
        case .rounded: return "Rund"
        case .serif: return "Serif"
        case .monospaced: return "Monospace"
        }
    }
    var design: Font.Design? {
        switch self {
        case .standard: return nil
        case .rounded: return .rounded
        case .serif: return .serif
        case .monospaced: return .monospaced
        }
    }
}

// MARK: - Appearance model

struct WidgetAppearance: Codable, Equatable {
    var fontDesign: WidgetFontDesign = .standard
    var showLogos: Bool = true
    var density: InfoDensity = .standard
}

// MARK: - Persistence (App Group, shared by app and widgets)

enum AppearanceStore {
    private static let key = "widgetAppearance.v1"

    static func load() -> WidgetAppearance {
        guard let data = AppGroup.defaults.data(forKey: key),
              let appearance = try? JSONDecoder().decode(WidgetAppearance.self, from: data) else {
            return WidgetAppearance()
        }
        return appearance
    }

    static func save(_ appearance: WidgetAppearance) {
        guard let data = try? JSONEncoder().encode(appearance) else { return }
        AppGroup.defaults.set(data, forKey: key)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
