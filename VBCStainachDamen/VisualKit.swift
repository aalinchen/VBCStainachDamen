import SwiftUI

// MARK: - Tab switching

/// The five tabs: Start, Entdecken (teams, clubs, areas), Wettbewerbe, Favoriten (with the matches of followed teams)
/// and Profil (settings, sources).
enum AppTab: Hashable {
    case home, discover, competitions, favorites, profile
}

private struct SwitchTabKey: EnvironmentKey {
    static let defaultValue: (AppTab) -> Void = { _ in }
}

extension EnvironmentValues {
    /// Lets any screen jump to another tab (for example "Teams suchen" on the start page).
    var switchTab: (AppTab) -> Void {
        get { self[SwitchTabKey.self] }
        set { self[SwitchTabKey.self] = newValue }
    }
}

// MARK: - Aurora background

/// Themed gradient with three soft colour glows that drift slowly, so glass cards have something to refract.
///
/// The motion is driven by the clock (TimelineView), not by a repeating `withAnimation`. A repeat-forever animation
/// started in `onAppear` leaks its transaction into every other layout change of the same update, which made the
/// glass cards on the start page jump around endlessly. This view holds no animated state at all.
/// Stands still when "Reduce Motion" is on.
struct AuroraBackground: View {
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ThemedBackground()
            TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: reduceMotion)) { context in
                glows(phase: reduceMotion ? 0.5 : phase(at: context.date))
            }
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }

    /// 0...1, one full back-and-forth every 24 seconds.
    private func phase(at date: Date) -> Double {
        let t = date.timeIntervalSinceReferenceDate
        return 0.5 + 0.5 * sin(t * 2.0 * Double.pi / 24.0)
    }

    private func lerp(_ from: CGFloat, _ to: CGFloat, _ t: Double) -> CGFloat {
        from + (to - from) * CGFloat(t)
    }

    private func glow(_ color: Color, size: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(colors: [color, color.opacity(0)], center: .center,
                                 startRadius: 0, endRadius: size / 2))
            .frame(width: size, height: size)
    }

    private func glows(phase t: Double) -> some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack {
                glow(palette.primary.opacity(0.40), size: w * 1.2)
                    .offset(x: lerp(w * 0.18, -w * 0.28, t), y: lerp(-h * 0.16, -h * 0.30, t))
                glow(palette.secondary.opacity(0.40), size: w * 1.1)
                    .offset(x: lerp(-w * 0.20, w * 0.30, t), y: lerp(h * 0.30, h * 0.18, t))
                glow(palette.accent.opacity(0.22), size: w * 0.9)
                    .offset(x: lerp(-w * 0.30, w * 0.20, t), y: lerp(h * 0.08, -h * 0.02, t))
            }
            .frame(width: w, height: h)
        }
    }
}

// MARK: - Pulse ring (start page header)

/// Expanding ring behind the header ball. Clock-driven for the same reason as the aurora background.
struct PulseRing: View {
    var color: Color
    var size: CGFloat = 58
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion)) { context in
            let seconds: Double = context.date.timeIntervalSinceReferenceDate
            let p: CGFloat = reduceMotion ? 0 : CGFloat(seconds.truncatingRemainder(dividingBy: 2.4) / 2.4)
            Circle()
                .strokeBorder(color.opacity(0.45), lineWidth: 2)
                .frame(width: size, height: size)
                .scaleEffect(1 + 0.45 * p)
                .opacity(reduceMotion ? 0 : Double(0.9 * (1 - p)))
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Staggered entrance

private struct IntroFinishedKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// False while the launch animation is on screen. Entrance animations wait for it so they are actually seen.
    var introFinished: Bool {
        get { self[IntroFinishedKey.self] }
        set { self[IntroFinishedKey.self] = newValue }
    }
}

/// Fade and lift. The animation is bound to the `shown` value only (`.animation(_, value:)`), so it affects nothing
/// else on screen. No scale: scaling Liquid Glass surfaces makes them blur and shift while they animate.
struct RevealModifier: ViewModifier {
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.introFinished) private var introFinished
    @State private var shown = false

    private var entrance: Animation? {
        reduceMotion ? nil : Animation.spring(response: 0.6, dampingFraction: 0.85).delay(delay)
    }

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 16)
            .animation(entrance, value: shown)
            .onAppear { if introFinished { shown = true } }
            .onChange(of: introFinished) { if introFinished { shown = true } }
    }
}

extension View {
    /// Fades and lifts the view in when it first appears. Use increasing delays for a staggered entrance.
    func reveal(_ delay: Double = 0) -> some View {
        modifier(RevealModifier(delay: delay))
    }
}

// MARK: - Small building blocks

struct StatTile: View {
    let value: String
    let label: String
    let symbol: String
    let tint: Color
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                Circle().fill(tint.opacity(0.2)).frame(width: 34, height: 34)
                Image(systemName: symbol).font(.system(size: 15, weight: .semibold)).foregroundStyle(tint)
            }
            Text(value)
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.textSecondary)
                .lineLimit(2, reservesSpace: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassCard(cornerRadius: 22)
    }
}

struct SectionHeader: View {
    let title: String
    var trailing: String? = nil
    @Environment(\.palette) private var palette

    var body: some View {
        HStack {
            Text(title).font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(palette.textSecondary)
            Spacer()
            if let trailing {
                Text(trailing).font(.caption.weight(.semibold)).foregroundStyle(palette.accent)
            }
        }
    }
}

/// Small card for an upcoming match. Glass surface, the theme colour only on the date and the accent bar.
struct TicketCard: View {
    let item: GameItem
    @Environment(\.palette) private var palette

    var body: some View {
        let match = item.match
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(match.date.formatted(.dateTime.day()))
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(palette.primary)
                VStack(alignment: .leading, spacing: 0) {
                    Text(match.date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                        .font(.caption2.weight(.heavy))
                    Text(match.date.formatted(.dateTime.month(.abbreviated)).uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            Text("\(match.isHome ? "vs." : "@") \(match.opponent)")
                .font(.subheadline.weight(.bold))
                .lineLimit(2)
            Text("\(match.timeText) · \(item.team.name)")
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
        }
        .padding(14)
        .frame(width: 160, height: 140, alignment: .topLeading)
        .glassCard(cornerRadius: 24)
    }
}

/// Wide team card (start page strip). Glass surface with a themed crest.
struct TeamTile: View {
    let team: Team
    @Environment(\.palette) private var palette

    var body: some View {
        let match = FavoritesStore.match(for: team)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                ScoreBadge(name: team.name, size: 42, onGlass: true)
                Spacer()
                if match?.status == .live { LivePulseDot() }
            }
            Spacer(minLength: 0)
            Text(team.name).font(.headline).lineLimit(1)
            Text(match?.summaryLine ?? (FavoritesStore.lastError(for: team) ?? "Spieldaten werden geladen …"))
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
                .lineLimit(2)
        }
        .padding(14)
        .frame(width: 210, height: 150, alignment: .topLeading)
        .glassCard(cornerRadius: 26)
    }
}
