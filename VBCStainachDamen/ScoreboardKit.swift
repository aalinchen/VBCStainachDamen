import SwiftUI

// MARK: - Team colours

/// Stable team colours. There is no logo source, so each team gets a colour derived from its name.
/// The colours are independent of the app theme (like club colours on a real scoreboard).
enum TeamPalette {
    private static let colors: [UInt32] = [
        0xE63977, 0x2F80ED, 0x1FA463, 0xF2994A, 0x8E5CE6, 0x0BA5A5, 0xE5483D, 0x3F5BD8
    ]

    /// Deterministic hash. `String.hashValue` is randomised per launch and would change colours on every start.
    static func index(for name: String) -> Int {
        var hash: UInt64 = 5381
        for byte in name.lowercased().utf8 { hash = (hash &* 33) &+ UInt64(byte) }
        return Int(hash % UInt64(colors.count))
    }

    static func color(for name: String) -> Color { Color(hex: colors[index(for: name)]) }

    /// Colours for both sides of a match; the opponent never gets the same colour as the own team.
    static func pair(own: String, opponent: String) -> (own: Color, other: Color) {
        let a = index(for: own)
        var b = index(for: opponent)
        if b == a { b = (b + 3) % colors.count }
        return (Color(hex: colors[a]), Color(hex: colors[b]))
    }
}

extension Team {
    var teamColor: Color { TeamPalette.color(for: name) }
}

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

/// Round crest with the team's initials, drawn on coloured scoreboard surfaces (white on colour).
struct ScoreBadge: View {
    let name: String
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            Circle().fill(.white.opacity(0.18))
            Circle().strokeBorder(.white.opacity(0.55), lineWidth: 1.5)
            Text(scoreboardInitials(name))
                .font(.system(size: size * 0.36, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

struct LivePulseDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    var body: some View {
        Circle()
            .fill(Color.red)
            .frame(width: 8, height: 8)
            .opacity(dim ? 0.3 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { dim = true }
            }
    }
}

// MARK: - Scoreboard card

/// Big scoreboard for one match: both teams in their colours, the score in the middle, set scores underneath.
struct ScoreboardCard: View {
    let team: Team
    let match: TeamMatch

    var body: some View {
        let colors = TeamPalette.pair(own: team.name, opponent: match.opponent)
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
        .background(cardBackground(colors.own, colors.other))
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.05), .white.opacity(0.25)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 1)
        )
        .shadow(color: colors.own.opacity(0.35), radius: 22, y: 12)
    }

    private func cardBackground(_ own: Color, _ other: Color) -> some View {
        ZStack {
            LinearGradient(colors: [own, other], startPoint: .topLeading, endPoint: .bottomTrailing)
            LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.38)], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [.white.opacity(0.28), .clear], center: .topLeading, startRadius: 0, endRadius: 240)
        }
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
                .fill(item.team.teamColor)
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
