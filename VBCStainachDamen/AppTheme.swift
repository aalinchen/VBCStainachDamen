import SwiftUI
import WidgetKit

// MARK: - Colour helper

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

// MARK: - Theme definitions

enum ThemeID: String, Codable, CaseIterable, Identifiable {
    case blossom, midnight, minimal, ocean, forest, lavender

    var id: String { rawValue }

    var title: String {
        switch self {
        case .blossom: return "Blossom"
        case .midnight: return "Midnight"
        case .minimal: return "Minimal"
        case .ocean: return "Ocean"
        case .forest: return "Forest"
        case .lavender: return "Lavender"
        }
    }

    var subtitle: String {
        switch self {
        case .blossom: return "Zartes Rosa"
        case .midnight: return "Schwarz und Dunkelgrau"
        case .minimal: return "Weiß und Neutralgrau"
        case .ocean: return "Blau"
        case .forest: return "Grün"
        case .lavender: return "Violett"
        }
    }
}

enum DisplayMode: String, Codable, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Hell"
        case .dark: return "Dunkel"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// Semantic colours. Views use these names, never raw colours.
struct ThemePalette: Equatable {
    var primary: Color          // main accent: buttons, icons, active elements
    var secondary: Color        // soft companion colour
    var accent: Color           // emphasised small text and highlights
    var backgroundTop: Color
    var backgroundBottom: Color
    var card: Color             // solid card fill (used when glass is off or Reduce Transparency is on)
    var glassTint: Color        // faint tint mixed into glass
    var text: Color
    var textSecondary: Color
    var border: Color           // borders and separators
    var selection: Color        // selected and active states
    var navigation: Color       // navigation bar items
    var onPrimary: Color        // content on top of `primary`
}

enum ThemeCatalog {
    private static func make(primary: UInt32, secondary: UInt32, accent: UInt32, top: UInt32, bottom: UInt32,
                             card: UInt32, text: UInt32, textSecondary: UInt32, border: UInt32,
                             onPrimary: UInt32) -> ThemePalette {
        ThemePalette(
            primary: Color(hex: primary), secondary: Color(hex: secondary), accent: Color(hex: accent),
            backgroundTop: Color(hex: top), backgroundBottom: Color(hex: bottom), card: Color(hex: card),
            glassTint: Color(hex: primary, opacity: 0.14), text: Color(hex: text),
            textSecondary: Color(hex: textSecondary), border: Color(hex: border),
            selection: Color(hex: primary), navigation: Color(hex: primary), onPrimary: Color(hex: onPrimary)
        )
    }

    static func palette(_ id: ThemeID, dark: Bool) -> ThemePalette {
        switch (id, dark) {
        case (.blossom, false):
            return make(primary: 0xD9487F, secondary: 0xF4A6C4, accent: 0xA82E64, top: 0xFFF3F8, bottom: 0xF6EEFF,
                        card: 0xFFFFFF, text: 0x3D2A38, textSecondary: 0x7A6573, border: 0xE9C9D9, onPrimary: 0xFFFFFF)
        case (.blossom, true):
            return make(primary: 0xFF8FB8, secondary: 0xC66A92, accent: 0xFFB3D0, top: 0x2A1822, bottom: 0x1B1218,
                        card: 0x3A2431, text: 0xFBE9F1, textSecondary: 0xC7A9B8, border: 0x5A3A4B, onPrimary: 0x2A1822)
        case (.midnight, false):
            return make(primary: 0x1C1C1E, secondary: 0x636366, accent: 0x000000, top: 0xE9E9EC, bottom: 0xD1D1D6,
                        card: 0xF2F2F7, text: 0x111113, textSecondary: 0x555559, border: 0xB5B5BA, onPrimary: 0xFFFFFF)
        case (.midnight, true):
            return make(primary: 0xE5E7EB, secondary: 0x9CA3AF, accent: 0xFFFFFF, top: 0x000000, bottom: 0x1C1C1E,
                        card: 0x2C2C2E, text: 0xF5F5F7, textSecondary: 0x9A9AA0, border: 0x3A3A3C, onPrimary: 0x111113)
        case (.minimal, false):
            return make(primary: 0x4B5563, secondary: 0x9CA3AF, accent: 0x111827, top: 0xFFFFFF, bottom: 0xF3F4F6,
                        card: 0xFFFFFF, text: 0x111827, textSecondary: 0x6B7280, border: 0xE5E7EB, onPrimary: 0xFFFFFF)
        case (.minimal, true):
            return make(primary: 0xD1D5DB, secondary: 0x6B7280, accent: 0xF9FAFB, top: 0x111214, bottom: 0x1B1D20,
                        card: 0x25282C, text: 0xF3F4F6, textSecondary: 0x9CA3AF, border: 0x3A3D42, onPrimary: 0x111214)
        case (.ocean, false):
            return make(primary: 0x0A7AC2, secondary: 0x7CC4F0, accent: 0x055A94, top: 0xEAF6FF, bottom: 0xDCEBFA,
                        card: 0xFFFFFF, text: 0x0B2A40, textSecondary: 0x49667C, border: 0xBBD7EA, onPrimary: 0xFFFFFF)
        case (.ocean, true):
            return make(primary: 0x5CB8FF, secondary: 0x2F7FB8, accent: 0xA5D8FF, top: 0x07192A, bottom: 0x0B2236,
                        card: 0x12304A, text: 0xE6F3FF, textSecondary: 0x9BB8CE, border: 0x1F4A6B, onPrimary: 0x07192A)
        case (.forest, false):
            return make(primary: 0x2E8B57, secondary: 0x9AD3B0, accent: 0x1D6B40, top: 0xEEF8F1, bottom: 0xE0F0E6,
                        card: 0xFFFFFF, text: 0x12301F, textSecondary: 0x52705E, border: 0xC3DDCB, onPrimary: 0xFFFFFF)
        case (.forest, true):
            return make(primary: 0x5FD08C, secondary: 0x2F7A4E, accent: 0xA8EBC3, top: 0x0A1B12, bottom: 0x10261A,
                        card: 0x1A3A29, text: 0xE7F7EC, textSecondary: 0x9CBAA8, border: 0x2A5640, onPrimary: 0x0A1B12)
        case (.lavender, false):
            return make(primary: 0x7E57C2, secondary: 0xC7B8EA, accent: 0x5A3C9E, top: 0xF5F0FF, bottom: 0xEAE2FA,
                        card: 0xFFFFFF, text: 0x2A1F40, textSecondary: 0x6A5F82, border: 0xD8CCF0, onPrimary: 0xFFFFFF)
        case (.lavender, true):
            return make(primary: 0xB39DFF, secondary: 0x6B50B0, accent: 0xD8CCFF, top: 0x17102A, bottom: 0x20173A,
                        card: 0x2E2350, text: 0xF1EBFF, textSecondary: 0xB5A9D1, border: 0x45377A, onPrimary: 0x17102A)
        }
    }
}

// MARK: - Persisted settings (App Group, shared with widgets)

struct ThemeSettings: Codable, Equatable {
    var themeID: ThemeID = .blossom
    var displayMode: DisplayMode = .system
    var glass: Bool = true
}

enum ThemeStore {
    private static let key = "themeSettings.v1"

    static func load() -> ThemeSettings {
        guard let data = AppGroup.defaults.data(forKey: key),
              let settings = try? JSONDecoder().decode(ThemeSettings.self, from: data) else { return ThemeSettings() }
        return settings
    }

    static func save(_ settings: ThemeSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        AppGroup.defaults.set(data, forKey: key)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - ThemeManager

@MainActor
final class ThemeManager: ObservableObject {
    @Published var settings: ThemeSettings {
        didSet { if settings != oldValue { ThemeStore.save(settings) } }
    }

    init() { settings = ThemeStore.load() }

    func palette(for scheme: ColorScheme) -> ThemePalette {
        ThemeCatalog.palette(settings.themeID, dark: scheme == .dark)
    }
}

// MARK: - Environment

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = ThemeCatalog.palette(.blossom, dark: false)
}

private struct GlassEnabledKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    var palette: ThemePalette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
    var glassEnabled: Bool {
        get { self[GlassEnabledKey.self] }
        set { self[GlassEnabledKey.self] = newValue }
    }
}

/// Applies the chosen display mode and injects the palette for the resulting colour scheme.
struct ThemeScope<Content: View>: View {
    @ObservedObject var manager: ThemeManager
    let content: Content

    init(manager: ThemeManager, @ViewBuilder content: () -> Content) {
        self.manager = manager
        self.content = content()
    }

    var body: some View {
        ThemeInjector(manager: manager, content: content)
            .preferredColorScheme(manager.settings.displayMode.colorScheme)
    }
}

private struct ThemeInjector<Content: View>: View {
    @ObservedObject var manager: ThemeManager
    let content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let palette = manager.palette(for: scheme)
        content
            .environment(\.palette, palette)
            .environment(\.glassEnabled, manager.settings.glass)
            .tint(palette.primary)
            .foregroundStyle(palette.text)
    }
}

struct ThemedBackground: View {
    @Environment(\.palette) private var palette

    var body: some View {
        LinearGradient(colors: [palette.backgroundTop, palette.backgroundBottom], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

// MARK: - Glass cards (app only; widgets use the system surface)

/// Liquid Glass on iOS 26+, material before. Falls back to a solid themed card when glass is switched off or
/// Reduce Transparency is enabled.
struct GlassCard: ViewModifier {
    var cornerRadius: CGFloat = 20
    @Environment(\.palette) private var palette
    @Environment(\.glassEnabled) private var glassEnabled
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if glassEnabled && !reduceTransparency {
            if #available(iOS 26.0, *) {
                content.glassEffect(Glass.regular.tint(palette.glassTint), in: .rect(cornerRadius: cornerRadius))
            } else {
                content
                    .background(.ultraThinMaterial, in: shape)
                    .overlay(shape.strokeBorder(palette.border.opacity(0.6), lineWidth: 0.5))
            }
        } else {
            content
                .background(palette.card, in: shape)
                .overlay(shape.strokeBorder(palette.border, lineWidth: 0.5))
        }
    }
}

extension View {
    func glassCard(cornerRadius: CGFloat = 20) -> some View {
        modifier(GlassCard(cornerRadius: cornerRadius))
    }
}
