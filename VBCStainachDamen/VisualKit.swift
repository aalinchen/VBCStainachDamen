import SwiftUI

// MARK: - Tab switching

enum AppTab: Hashable {
    case home, games, teams, more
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

/// Themed gradient with three soft colour blobs that drift slowly. Glass cards have something to refract.
/// Stands still when "Reduce Motion" is on.
struct AuroraBackground: View {
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        ZStack {
            ThemedBackground()
            GeometryReader { proxy in
                let w = proxy.size.width
                let h = proxy.size.height
                ZStack {
                    Circle()
                        .fill(palette.primary.opacity(0.30))
                        .frame(width: w * 0.85, height: w * 0.85)
                        .blur(radius: 70)
                        .offset(x: drift ? -w * 0.28 : w * 0.18, y: drift ? -h * 0.30 : -h * 0.16)
                    Circle()
                        .fill(palette.secondary.opacity(0.32))
                        .frame(width: w * 0.75, height: w * 0.75)
                        .blur(radius: 70)
                        .offset(x: drift ? w * 0.30 : -w * 0.20, y: drift ? h * 0.18 : h * 0.30)
                    Circle()
                        .fill(palette.accent.opacity(0.16))
                        .frame(width: w * 0.6, height: w * 0.6)
                        .blur(radius: 80)
                        .offset(x: drift ? w * 0.2 : -w * 0.3, y: drift ? -h * 0.02 : h * 0.08)
                }
                .frame(width: w, height: h)
            }
            .allowsHitTesting(false)
        }
        .ignoresSafeArea()
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 11).repeatForever(autoreverses: true)) { drift = true }
        }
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

struct RevealModifier: ViewModifier {
    let delay: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.introFinished) private var introFinished
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 24)
            .scaleEffect(shown ? 1 : 0.97, anchor: .top)
            .onAppear { if introFinished { play() } }
            .onChange(of: introFinished) { if introFinished { play() } }
    }

    private func play() {
        guard !shown else { return }
        if reduceMotion {
            shown = true
        } else {
            withAnimation(.spring(response: 0.65, dampingFraction: 0.82).delay(delay)) { shown = true }
        }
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
                .lineLimit(2)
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

/// Small card for an upcoming match, in the team's colour.
struct TicketCard: View {
    let item: GameItem

    var body: some View {
        let color = item.team.teamColor
        let match = item.match
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(match.date.formatted(.dateTime.day()))
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                VStack(alignment: .leading, spacing: 0) {
                    Text(match.date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                        .font(.caption2.weight(.heavy))
                    Text(match.date.formatted(.dateTime.month(.abbreviated)).uppercased())
                        .font(.caption2.weight(.bold))
                        .opacity(0.8)
                }
                Spacer(minLength: 0)
            }
            Spacer(minLength: 0)
            Text("\(match.isHome ? "vs." : "@") \(match.opponent)")
                .font(.subheadline.weight(.bold))
                .lineLimit(2)
            Text("\(match.timeText) · \(item.team.name)")
                .font(.caption)
                .opacity(0.85)
                .lineLimit(1)
        }
        .padding(14)
        .frame(width: 160, height: 140, alignment: .topLeading)
        .foregroundStyle(.white)
        .background(
            ZStack {
                LinearGradient(colors: [color, color.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
                LinearGradient(colors: [.black.opacity(0.0), .black.opacity(0.32)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [.white.opacity(0.25), .clear], center: .topLeading, startRadius: 0, endRadius: 150)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(.white.opacity(0.25), lineWidth: 1))
        .shadow(color: color.opacity(0.3), radius: 12, y: 8)
    }
}

/// Wide team card in the team colour (start page strip).
struct TeamTile: View {
    let team: Team

    var body: some View {
        let color = team.teamColor
        let match = FavoritesStore.match(for: team)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                ScoreBadge(name: team.name, size: 42)
                Spacer()
                if match?.status == .live { LivePulseDot() }
            }
            Spacer(minLength: 0)
            Text(team.name).font(.headline).lineLimit(1)
            Text(match?.summaryLine ?? (FavoritesStore.lastError(for: team) ?? "Spieldaten werden geladen …"))
                .font(.caption)
                .opacity(0.85)
                .lineLimit(2)
        }
        .padding(14)
        .frame(width: 210, height: 150, alignment: .topLeading)
        .foregroundStyle(.white)
        .background(
            ZStack {
                LinearGradient(colors: [color, color.opacity(0.5)], startPoint: .topLeading, endPoint: .bottomTrailing)
                LinearGradient(colors: [.black.opacity(0.0), .black.opacity(0.3)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [.white.opacity(0.22), .clear], center: .topLeading, startRadius: 0, endRadius: 170)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(.white.opacity(0.25), lineWidth: 1))
        .shadow(color: color.opacity(0.3), radius: 12, y: 8)
    }
}
