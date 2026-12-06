import Foundation
import SwiftUI
import WidgetKit

// MARK: - App Group

enum AppGroup {
    static let id = "group.com.example.VBCStainachDamen"
    static var defaults: UserDefaults { UserDefaults(suiteName: id) ?? .standard }
}

// MARK: - Team

struct Team: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var league: String
    /// ÖVV / VolleyNet team ID, if known. Used later by the data provider.
    var volleynetTeamID: String?
    /// Club this team belongs to (separate from the competition the team plays in).
    var clubID: String? = nil
    /// Data provider that delivers this team's matches; nil means "volleynet".
    var providerID: String? = nil

    var initials: String {
        let letters = name.split(separator: " ").prefix(2).compactMap { $0.first }.map { String($0) }.joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    static let vbcStainach = Team(
        id: "vbc-stainach-damen",
        name: "VBC Stainach",
        league: "StVV - 2. Gebietsliga Damen",
        volleynetTeamID: "72616", // from the ÖVV team-schedule URL referenced in the README
        clubID: "club-vbc-stainach"
    )

    /// Seed for the search index only (not a favourite). All other teams come from volleynet.at (see TeamService).
    static let builtIn: [Team] = [.vbcStainach]

    /// Neutral team for previews and placeholders.
    static let sample = Team(id: "sample", name: "Mein Team", league: "Beispiel-Liga", volleynetTeamID: nil)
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
    var matchID: String? = nil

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
        teamID: "sample",
        opponent: "Beispiel-Team",
        date: Date.now.addingTimeInterval(3 * 24 * 3600),
        venue: "Beispielhalle (Vorschau)",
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
            return teams.filter { $0.volleynetTeamID != nil }.map { team in
                var migrated = team
                if migrated.clubID == nil { migrated.clubID = ClubDirectoryService.clubID(forTeamName: team.name) }
                if migrated.id == Team.vbcStainach.id { migrated.league = Team.vbcStainach.league }
                return migrated
            }
        }
        return [] // first launch: the user chooses clubs and teams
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

    /// Steps through all favourites, or only through the favourites of one club (`clubID`).
    static func moveSelection(by step: Int, clubID: String? = nil) {
        let all = loadTeams()
        let teams = clubID.map { ClubDirectoryService.teams(ofClubID: $0) } ?? all
        guard teams.count > 1 else { return }
        let selectedID = defaults.string(forKey: selectedKey)
        let current = teams.firstIndex { $0.id == selectedID } ?? 0
        let next = ((current + step) % teams.count + teams.count) % teams.count
        defaults.set(teams[next].id, forKey: selectedKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static var selectedID: String? { defaults.string(forKey: selectedKey) }

    // Matches (from the cache filled by MatchService) ------------------------------

    static func match(for team: Team) -> TeamMatch? {
        // A live score entered by hand in the app (VBC Stainach) takes precedence while it is live.
        if team.id == Team.vbcStainach.id {
            let manual = MatchStorage.load()
            if manual.isLive { return TeamMatch.from(manual) }
        }
        return MatchCache.feed(for: team.id)?.display()
    }

    static func lastUpdated(for team: Team) -> Date? { MatchCache.feed(for: team.id)?.fetchedAt }
    static func lastError(for team: Team) -> String? { MatchCache.feed(for: team.id)?.lastError }
}

// MARK: - Shared view pieces

struct TeamBadge: View {
    let team: Team
    var size: CGFloat = 34
    var tint: Color? = nil
    /// false = outline only (used in widgets, where no filled surfaces are drawn)
    var filled: Bool = true
    @Environment(\.palette) private var palette

    var body: some View {
        let color = tint ?? palette.primary
        ZStack {
            if filled {
                Circle().fill(color.opacity(0.18))
            } else {
                Circle().strokeBorder(color, lineWidth: max(1.5, size * 0.05))
            }
            Text(team.initials)
                .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
                .foregroundStyle(color)
        }
        .frame(width: size, height: size)
    }
}
