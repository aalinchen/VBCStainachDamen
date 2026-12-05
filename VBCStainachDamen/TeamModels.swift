import Foundation
import SwiftUI
import WidgetKit

// MARK: - App Group

enum AppGroup {
    static let id = "group.com.example.VBCStainachDamen"
    static var defaults: UserDefaults { UserDefaults(suiteName: id) ?? .standard }
}

// MARK: - Theme (shared between app and widgets)

enum Theme {
    static let pink = Color(red: 0.91, green: 0.57, blue: 0.70)
    static let softPink = Color(red: 0.96, green: 0.78, blue: 0.86)
    static let lavender = Color(red: 0.77, green: 0.72, blue: 0.91)
    static let ink = Color(red: 0.28, green: 0.23, blue: 0.34)

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 1.0, green: 0.94, blue: 0.97), Color(red: 0.96, green: 0.94, blue: 1.0)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Team

struct Team: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var league: String
    /// ÖVV / VolleyNet team ID, if known. Used later by the data provider.
    var volleynetTeamID: String?

    var initials: String {
        let letters = name.split(separator: " ").prefix(2).compactMap { $0.first }.map { String($0) }.joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    static let vbcStainach = Team(
        id: "vbc-stainach-damen",
        name: "VBC Stainach",
        league: "2. Gebietsliga Damen",
        volleynetTeamID: "72616" // from the ÖVV team-schedule URL referenced in the README
    )

    static let uvcGraz5 = Team(
        id: "uvc-graz-5",
        name: "UVC Graz 5",
        league: "2. Gebietsliga Damen",
        volleynetTeamID: nil
    )

    /// Teams that ship with the app. Everything else is added by the user until an ÖVV team search is available.
    static let builtIn: [Team] = [.vbcStainach, .uvcGraz5]
}

// MARK: - Match

enum MatchStatus: String, Codable, Hashable {
    case upcoming, live, finished, postponed
}

struct SetScore: Codable, Hashable {
    var own: Int
    var other: Int
}

struct TeamMatch: Codable, Hashable {
    var teamID: String
    var opponent: String
    var date: Date
    var venue: String
    var isHome: Bool
    var status: MatchStatus
    var setsFor: Int
    var setsAgainst: Int
    var currentSet: Int
    var pointsFor: Int
    var pointsAgainst: Int
    var setScores: [SetScore]
    var competition: String

    var statusTitle: String {
        switch status {
        case .upcoming: return "Nächstes Spiel"
        case .live: return "LIVE · Satz \(currentSet)"
        case .finished: return "Beendet"
        case .postponed: return "Verschoben"
        }
    }

    var setsText: String { "\(setsFor) : \(setsAgainst)" }
    var pointsText: String { "\(pointsFor) : \(pointsAgainst)" }

    var setScoresText: String {
        setScores.map { "\($0.own):\($0.other)" }.joined(separator: " · ")
    }

    var dateText: String { date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) }
    var timeText: String { date.formatted(.dateTime.hour().minute()) }

    /// Bridges the existing manually-edited VolleyballMatch (VBC Stainach) into the multi-team model.
    static func from(_ match: VolleyballMatch, now: Date = .now) -> TeamMatch {
        let status: MatchStatus
        if match.isLive {
            status = .live
        } else if match.date > now || (match.vbcSets + match.opponentSets) == 0 {
            status = .upcoming
        } else {
            status = .finished
        }
        return TeamMatch(
            teamID: Team.vbcStainach.id,
            opponent: match.opponent,
            date: match.date,
            venue: match.venue,
            isHome: match.isHome,
            status: status,
            setsFor: match.vbcSets,
            setsAgainst: match.opponentSets,
            currentSet: match.currentSet,
            pointsFor: match.vbcPoints,
            pointsAgainst: match.opponentPoints,
            setScores: [],
            competition: match.competition
        )
    }

    static let sample = TeamMatch(
        teamID: Team.vbcStainach.id,
        opponent: "UVC Graz 5",
        date: Date.now.addingTimeInterval(3 * 24 * 3600),
        venue: "Sporthalle",
        isHome: false,
        status: .upcoming,
        setsFor: 0, setsAgainst: 0, currentSet: 1, pointsFor: 0, pointsAgainst: 0,
        setScores: [],
        competition: "2. Gebietsliga Damen"
    )
}

// MARK: - Shared persistent store (App Group)

enum FavoritesStore {
    private static let teamsKey = "favoriteTeams.v1"
    private static let selectedKey = "selectedTeamID.v1"
    private static let customKey = "customTeams.v1"
    private static let matchesKey = "teamMatches.v1"

    private static var defaults: UserDefaults { AppGroup.defaults }

    // Favourites ------------------------------------------------------------

    static func loadTeams() -> [Team] {
        if let data = defaults.data(forKey: teamsKey),
           let teams = try? JSONDecoder().decode([Team].self, from: data) {
            return teams
        }
        return [.vbcStainach] // first launch: keep the original single-team behaviour
    }

    static func saveTeams(_ teams: [Team]) {
        guard let data = try? JSONEncoder().encode(teams) else { return }
        defaults.set(data, forKey: teamsKey)
        if let selected = defaults.string(forKey: selectedKey), !teams.contains(where: { $0.id == selected }) {
            defaults.removeObject(forKey: selectedKey)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    // Selection (used by the interactive Home Screen widget) ------------------

    static func selectedIndex() -> Int {
        let teams = loadTeams()
        guard !teams.isEmpty else { return 0 }
        if let id = defaults.string(forKey: selectedKey), let index = teams.firstIndex(where: { $0.id == id }) {
            return index
        }
        return 0
    }

    static func select(teamID: String) {
        defaults.set(teamID, forKey: selectedKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func moveSelection(by step: Int) {
        let teams = loadTeams()
        guard teams.count > 1 else { return }
        let count = teams.count
        let next = ((selectedIndex() + step) % count + count) % count
        defaults.set(teams[next].id, forKey: selectedKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // Catalog / custom teams ---------------------------------------------------

    static func loadCustomTeams() -> [Team] {
        guard let data = defaults.data(forKey: customKey),
              let teams = try? JSONDecoder().decode([Team].self, from: data) else { return [] }
        return teams
    }

    static func catalog() -> [Team] {
        var seen = Set<String>()
        return (Team.builtIn + loadCustomTeams()).filter { seen.insert($0.id).inserted }
    }

    @discardableResult
    static func addCustomTeam(name: String, league: String = "Eigenes Team") -> Team {
        let slug = name.lowercased()
            .folding(options: .diacriticInsensitive, locale: .current)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
        let team = Team(id: "custom-\(slug)", name: name, league: league, volleynetTeamID: nil)
        var custom = loadCustomTeams()
        if !custom.contains(where: { $0.id == team.id }) && !Team.builtIn.contains(where: { $0.id == team.id }) {
            custom.append(team)
            if let data = try? JSONEncoder().encode(custom) { defaults.set(data, forKey: customKey) }
        }
        return team
    }

    // Matches -------------------------------------------------------------------

    static func match(for team: Team) -> TeamMatch? {
        if team.id == Team.vbcStainach.id {
            return TeamMatch.from(MatchStorage.load())
        }
        return loadMatches()[team.id]
    }

    /// Entry point for the future ÖVV data provider: stores the latest fetched match per team.
    static func setMatch(_ match: TeamMatch?, for team: Team) {
        var all = loadMatches()
        all[team.id] = match
        if let data = try? JSONEncoder().encode(all) { defaults.set(data, forKey: matchesKey) }
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static func loadMatches() -> [String: TeamMatch] {
        guard let data = defaults.data(forKey: matchesKey),
              let all = try? JSONDecoder().decode([String: TeamMatch].self, from: data) else { return [:] }
        return all
    }
}

// MARK: - Shared view pieces

struct TeamBadge: View {
    let team: Team
    var size: CGFloat = 34
    var tint: Color = Theme.pink
    /// false = outline only (used in widgets, where no filled surfaces are drawn)
    var filled: Bool = true

    var body: some View {
        ZStack {
            if filled {
                Circle().fill(tint.opacity(0.18))
            } else {
                Circle().strokeBorder(tint, lineWidth: max(1.5, size * 0.05))
            }
            Text(team.initials)
                .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
                .foregroundStyle(tint)
        }
        .frame(width: size, height: size)
    }
}
