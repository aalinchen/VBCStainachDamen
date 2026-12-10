import SwiftUI

// MARK: - Helpers

func scoreboardInitials(_ name: String) -> String {
    Team(id: "", name: name, league: "", volleynetTeamID: nil).initials
}

// MARK: - Games (one match of one followed team)

struct GameItem: Identifiable, Hashable {
    let team: Team
    let match: TeamMatch

    var id: String { "\(team.id)|\(match.date.timeIntervalSince1970)|\(match.opponent)" }

    /// All known matches (upcoming, last result, manual live score) of the given teams, from the cache only.
    static func all(for favorites: [Team]) -> [GameItem] {
        var items: [GameItem] = []
        for team in favorites {
            var matches: [TeamMatch] = []
            if let feed = MatchCache.feed(for: team.id) {
                matches.append(contentsOf: feed.upcoming)
                if let result = feed.lastResult { matches.append(result) }
            }
            if let current = FavoritesStore.match(for: team), current.status == .live {
                matches.removeAll { $0.opponent == current.opponent && $0.status != .finished }
                matches.append(current)
            }
            var seen = Set<String>()
            for match in matches {
                let item = GameItem(team: team, match: match)
                if seen.insert(item.id).inserted { items.append(item) }
            }
        }
        return items
    }
}

// MARK: - Building blocks

struct ScreenTitle: View {
    let title: String
    var subtitle: String? = nil
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let subtitle {
                Text(subtitle.uppercased())
                    .font(.caption.weight(.bold)).tracking(1.4).foregroundStyle(palette.accent)
            }
            Text(title).font(.system(size: 36, weight: .heavy, design: .rounded))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Round crest with the team's initials. On scoreboard surfaces it is white on colour; on glass it uses the theme colour.
struct ScoreBadge: View {
    let name: String
    var size: CGFloat = 64
    var onGlass: Bool = false
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            if onGlass {
                Circle().fill(palette.primary)
                Text(scoreboardInitials(name))
                    .font(.system(size: size * 0.36, weight: .heavy, design: .rounded))
                    .foregroundStyle(palette.onPrimary)
            } else {
                Circle().fill(.white.opacity(0.18))
                Circle().strokeBorder(.white.opacity(0.55), lineWidth: 1.5)
                Text(scoreboardInitials(name))
                    .font(.system(size: size * 0.36, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Deep theme gradient used behind scoreboard cards and banners. White text always reads on it.
struct HeroBackground: View {
    var glow: CGFloat = 240
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            LinearGradient(colors: [palette.heroStart, palette.heroEnd], startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [.white.opacity(0.20), .clear], center: .topLeading, startRadius: 0, endRadius: glow)
        }
    }
}

/// Blinking "live" dot. Driven by the clock (TimelineView) instead of a repeating animation, so it cannot leak an
/// endless animation transaction into neighbouring views.
struct LivePulseDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: reduceMotion)) { context in
            let t: Double = context.date.timeIntervalSinceReferenceDate
            let level: Double = reduceMotion ? 1.0 : 0.65 + 0.35 * cos(t * 2.0 * Double.pi / 1.8)
            Circle()
                .fill(Color.red)
                .frame(width: 8, height: 8)
                .opacity(level)
        }
        .frame(width: 8, height: 8)
    }
}

// MARK: - Scoreboard card

/// Big scoreboard for one match: both teams in their colours, the score in the middle, set scores underneath.
struct ScoreboardCard: View {
    let team: Team
    let match: TeamMatch
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)
        VStack(spacing: 18) {
            topRow
            HStack(alignment: .center, spacing: 6) {
                side(name: team.name)
                center
                side(name: match.opponent)
            }
            bottom
        }
        .padding(20)
        .foregroundStyle(.white)
        .background(HeroBackground())
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.05), .white.opacity(0.25)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 1)
        )
        .shadow(color: palette.heroStart.opacity(0.35), radius: 22, y: 12)
    }

    private var statusLabel: String {
        switch match.status {
        case .live: return "LIVE · SATZ \(match.currentSet)"
        case .upcoming: return "NÄCHSTES SPIEL"
        case .finished: return "ENDERGEBNIS"
        case .postponed: return "VERSCHOBEN"
        }
    }

    private var topRow: some View {
        HStack {
            HStack(spacing: 6) {
                if match.status == .live { LivePulseDot() }
                Text(statusLabel).font(.caption.weight(.heavy)).tracking(1.3)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.black.opacity(0.28), in: Capsule())
            Spacer()
            Text(match.competition).font(.caption.weight(.semibold)).opacity(0.85).lineLimit(1)
        }
    }

    private func side(name: String) -> some View {
        VStack(spacing: 8) {
            ScoreBadge(name: name, size: 60)
            Text(name)
                .font(.footnote.weight(.bold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var center: some View {
        switch match.status {
        case .upcoming, .postponed:
            VStack(spacing: 2) {
                Text(match.timeText)
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                Text(match.dateText).font(.caption.weight(.semibold)).opacity(0.85)
            }
            .frame(minWidth: 90)
        case .live, .finished:
            VStack(spacing: 2) {
                Text(match.setsText)
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if match.status == .live {
                    Text(match.pointsText)
                        .font(.system(.callout, design: .rounded).weight(.heavy))
                        .monospacedDigit()
                }
            }
            .frame(minWidth: 100)
        }
    }

    @ViewBuilder
    private var bottom: some View {
        switch match.status {
        case .live, .finished:
            if match.setScores.isEmpty {
                infoLine
            } else {
                HStack(spacing: 6) {
                    ForEach(Array(match.setScores.enumerated()), id: \.offset) { _, set in
                        Text("\(set.own):\(set.other)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.white.opacity(0.18), in: Capsule())
                    }
                }
            }
        case .upcoming, .postponed:
            infoLine
        }
    }

    private var infoLine: some View {
        VStack(spacing: 4) {
            HStack {
                Label(match.isHome ? "Heimspiel" : "Auswärts", systemImage: match.isHome ? "house.fill" : "car.fill")
                Spacer()
                if match.status == .upcoming, match.date > .now {
                    (Text("in ") + Text(match.date, style: .relative)).fontWeight(.bold)
                }
            }
            .font(.footnote.weight(.semibold))
            if !match.venue.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse")
                    Text(match.venue).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .font(.caption)
                .opacity(0.85)
            }
        }
    }
}

// MARK: - Compact match row

struct MatchRow: View {
    let item: GameItem
    var showSets: Bool = false
    @Environment(\.palette) private var palette

    var body: some View {
        let match = item.match
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(palette.primary)
                .frame(width: 5)
            VStack(spacing: 0) {
                Text(match.date.formatted(.dateTime.day()))
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                Text(match.date.formatted(.dateTime.month(.abbreviated)).uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(palette.textSecondary)
            }
            .frame(width: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text("\(match.isHome ? "vs." : "@") \(match.opponent)")
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                Text(detailLine)
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                if showSets, !match.setScores.isEmpty {
                    Text(match.setScoresText)
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.textSecondary)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(12)
        .glassCard(cornerRadius: 18)
    }

    private var detailLine: String {
        [item.team.name, item.match.timeText, item.match.venue].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder
    private var trailing: some View {
        let match = item.match
        switch match.status {
        case .finished:
            VStack(alignment: .trailing, spacing: 4) {
                Text(match.setsText)
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                let won = match.setsFor > match.setsAgainst
                Text(won ? "SIEG" : "NIEDERLAGE")
                    .font(.system(size: 9, weight: .heavy))
                    .tracking(0.8)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background((won ? Color.green : Color.red).opacity(0.2), in: Capsule())
                    .foregroundStyle(won ? Color.green : Color.red)
            }
        case .live:
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 4) {
                    LivePulseDot()
                    Text("LIVE").font(.system(size: 10, weight: .heavy)).tracking(0.8)
                }
                Text(match.setsText)
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .monospacedDigit()
            }
        case .upcoming:
            Text(match.timeText)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .monospacedDigit()
        case .postponed:
            Text("Verschoben").font(.caption.weight(.bold)).foregroundStyle(palette.accent)
        }
    }
}
