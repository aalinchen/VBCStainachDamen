import SwiftUI
import UIKit
import WidgetKit

// MARK: - Options

enum WidgetStyle: String, Codable, CaseIterable, Identifiable {
    case system, clear, pink, frosted, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System-Standard"
        case .clear: return "Klares Glas"
        case .pink: return "Rosa Glas"
        case .frosted: return "Mattes Glas"
        case .dark: return "Dunkles Glas"
        }
    }

    var detail: String {
        switch self {
        case .system: return "Folgt dem Hell-/Dunkelmodus von iOS."
        case .clear: return "Durchscheinend, nur ein Hauch von Spiegelung."
        case .pink: return "Dezent rosa getöntes Glas."
        case .frosted: return "Stärker milchig mit mehr Unschärfe."
        case .dark: return "Dunkles, durchscheinendes Glas."
        }
    }

    /// How strongly the preferred tint colour is mixed into the glass.
    var tintStrength: Double {
        switch self {
        case .system: return 0
        case .clear: return 0.05
        case .pink: return 0.20
        case .frosted: return 0.08
        case .dark: return 0.10
        }
    }
}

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

enum WidgetBackgroundKind: String, Codable, CaseIterable, Identifiable {
    case glass, gradient, none
    var id: String { rawValue }
    var title: String {
        switch self {
        case .glass: return "Glas"
        case .gradient: return "Verlauf"
        case .none: return "Ohne"
        }
    }
}

// MARK: - Appearance model

struct WidgetAppearance: Codable, Equatable {
    var style: WidgetStyle = .pink
    var tintRed: Double = 0.91
    var tintGreen: Double = 0.57
    var tintBlue: Double = 0.70
    var fontDesign: WidgetFontDesign = .standard
    var showLogos: Bool = true
    var density: InfoDensity = .standard
    var background: WidgetBackgroundKind = .glass

    var tint: Color { Color(red: tintRed, green: tintGreen, blue: tintBlue) }

    mutating func setTint(_ color: Color) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        if UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a) {
            tintRed = Double(r); tintGreen = Double(g); tintBlue = Double(b)
        }
    }

    /// Tint adjusted so small text stays readable on light or dark glass.
    func readableTint(onDark: Bool) -> Color {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(tint).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        if onDark {
            return Color(hue: Double(h), saturation: Double(s) * 0.85, brightness: min(1, Double(b) * 1.05 + 0.08))
        }
        return Color(hue: Double(h), saturation: min(1, Double(s) * 1.1), brightness: Double(b) * 0.62)
    }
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
