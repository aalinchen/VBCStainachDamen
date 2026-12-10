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
    var heroStart: Color        // deep gradient start for scoreboard surfaces (white text always reads on it)
    var heroEnd: Color          // deep gradient end for scoreboard surfaces
}

/// A theme is just three colours. Every other colour (text, cards, borders, selection, light and dark variants)
/// is derived from them in `ThemeCatalog`.
struct ThemeBase {
    let primary: UInt32      // main colour: buttons, icons, highlights
    let secondary: UInt32    // soft companion colour: gradients and glows
    let background: UInt32   // tone of the background: very light in light mode, very dark in dark mode
}

/// Small colour maths on plain RGB so palettes can be derived without a hand-written table.
private struct ThemeRGB {
    var r: Double
    var g: Double
    var b: Double

    static let white = ThemeRGB(r: 1, g: 1, b: 1)
    static let black = ThemeRGB(r: 0, g: 0, b: 0)

    init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    init(hex: UInt32) {
        self.init(r: Double((hex >> 16) & 0xFF) / 255, g: Double((hex >> 8) & 0xFF) / 255, b: Double(hex & 0xFF) / 255)
    }

    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: 1) }

    /// Relative luminance (WCAG).
    var luminance: Double {
        func linear(_ c: Double) -> Double { c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }

    /// 0 = this colour, 1 = the other colour.
    func mixed(with other: ThemeRGB, _ amount: Double) -> ThemeRGB {
        ThemeRGB(r: r + (other.r - r) * amount, g: g + (other.g - g) * amount, b: b + (other.b - b) * amount)
    }

    /// Lightens until the colour is bright enough to stand out on a dark background.
    func raised(to target: Double) -> ThemeRGB {
        for step in 0...10 {
            let candidate = mixed(with: .white, Double(step) / 10)
            if candidate.luminance >= target { return candidate }
        }
        return .white
    }

    /// Darkens until the colour is dark enough to stand out on a light background.
    func lowered(to target: Double) -> ThemeRGB {
        for step in 0...10 {
            let candidate = mixed(with: .black, Double(step) / 10)
            if candidate.luminance <= target { return candidate }
        }
        return .black
    }

    /// White or the given dark ink, whichever reads better on this colour.
    func readableInk(dark: ThemeRGB) -> ThemeRGB {
        let whiteContrast = 1.05 / (luminance + 0.05)
        let darkContrast = (luminance + 0.05) / (dark.luminance + 0.05)
        return whiteContrast >= darkContrast ? .white : dark
    }
}

enum ThemeCatalog {
    static func base(for id: ThemeID) -> ThemeBase {
        switch id {
        case .blossom:  return ThemeBase(primary: 0xD9487F, secondary: 0xF4A6C4, background: 0xE86A9C)
        case .midnight: return ThemeBase(primary: 0x3A3A3C, secondary: 0x8E8E93, background: 0x48484A)
        case .minimal:  return ThemeBase(primary: 0x4B5563, secondary: 0x9CA3AF, background: 0x9CA3AF)
        case .ocean:    return ThemeBase(primary: 0x0A7AC2, secondary: 0x7CC4F0, background: 0x3A9AE0)
        case .forest:   return ThemeBase(primary: 0x2E8B57, secondary: 0x9AD3B0, background: 0x3CA56B)
        case .lavender: return ThemeBase(primary: 0x7E57C2, secondary: 0xC7B8EA, background: 0x8E6AD6)
        }
    }

    static func palette(_ id: ThemeID, dark: Bool) -> ThemePalette {
        let colors = base(for: id)
        let primary = ThemeRGB(hex: colors.primary)
        let secondary = ThemeRGB(hex: colors.secondary)
        let tone = ThemeRGB(hex: colors.background)
        let white = ThemeRGB.white
        let black = ThemeRGB.black

        let main: ThemeRGB
        let accent: ThemeRGB
        let top: ThemeRGB
        let bottom: ThemeRGB
        let card: ThemeRGB
        let text: ThemeRGB
        let textSecondary: ThemeRGB
        let border: ThemeRGB
        let ink: ThemeRGB

        if dark {
            main = primary.raised(to: 0.30)
            accent = main.mixed(with: white, 0.30)
            top = tone.mixed(with: black, 0.86)
            bottom = tone.mixed(with: black, 0.91)
            card = top.mixed(with: white, 0.10)
            text = tone.mixed(with: white, 0.93)
            textSecondary = text.mixed(with: top, 0.40)
            border = tone.mixed(with: black, 0.65)
            ink = top
        } else {
            main = primary.lowered(to: 0.30)
            accent = main.mixed(with: black, 0.25)
            top = tone.mixed(with: white, 0.90)
            bottom = tone.mixed(with: white, 0.82)
            card = white.mixed(with: tone, 0.05)
            text = tone.mixed(with: black, 0.88)
            textSecondary = text.mixed(with: white, 0.35)
            border = tone.mixed(with: white, 0.72)
            ink = text
        }

        // Scoreboard surfaces: always deep enough for white text, independent of light or dark mode.
        let heroFrom = primary.lowered(to: 0.17).raised(to: 0.05)
        var heroTo = tone.lowered(to: 0.085).raised(to: 0.03)
        if heroFrom.luminance - heroTo.luminance < 0.04 { heroTo = heroFrom.mixed(with: black, 0.4) }

        return ThemePalette(
            primary: main.color,
            secondary: secondary.color,
            accent: accent.color,
            backgroundTop: top.color,
            backgroundBottom: bottom.color,
            card: card.color,
            glassTint: main.color.opacity(0.14),
            text: text.color,
            textSecondary: textSecondary.color,
            border: border.color,
            selection: main.color,
            navigation: main.color,
            onPrimary: main.readableInk(dark: ink).color,
            heroStart: heroFrom.color,
            heroEnd: heroTo.color
        )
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
