import Foundation
import WidgetKit

// MARK: - Cached data per team

struct TeamFeed: Codable, Equatable {
    var teamID: String
    var upcoming: [TeamMatch] = []
    var lastResult: TeamMatch?
    var fetchedAt: Date?     // last successful refresh
    var lastAttempt: Date?   // last attempt, successful or not
    var lastError: String?

    /// What widgets and the app show: a fresh result for 12 hours, otherwise the next fixture, otherwise the last result.
    func display(now: Date = .now) -> TeamMatch? {
        if DebugOptions.showLastResult, let result = lastResult { return result } // test switch
        if let result = lastResult, now > result.date, now.timeIntervalSince(result.date) < 12 * 3600 { return result }
        if let next = upcoming.first(where: { $0.date.addingTimeInterval(3 * 3600) > now }) { return next }
        return lastResult
    }
}

/// Written by widget providers so the app can show whether a widget timeline was ever requested.
enum WidgetDiagnostics {
    private static let key = "widget.heartbeat"
    static func record(_ text: String) {
        AppGroup.defaults.set("\(Date.now.formatted(.iso8601)) \(text)", forKey: key)
    }
    static var last: String { AppGroup.defaults.string(forKey: key) ?? "nie (oder App Group nicht geteilt)" }
}

/// Test switches stored in the App Group.
enum DebugOptions {
    private static let showLastResultKey = "debug.showLastResult"

    /// Shows the last played match (result and set scores) instead of the next fixture.
    static var showLastResult: Bool {
        get { AppGroup.defaults.bool(forKey: showLastResultKey) }
        set {
            AppGroup.defaults.set(newValue, forKey: showLastResultKey)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

enum MatchCache {
    private static let key = "matchFeeds.v1"

    private static func loadAll() -> [String: TeamFeed] {
        guard let data = AppGroup.defaults.data(forKey: key),
              let all = try? JSONDecoder().decode([String: TeamFeed].self, from: data) else { return [:] }
        return all
    }

    static func feed(for teamID: String) -> TeamFeed? { loadAll()[teamID] }

    static func save(_ feed: TeamFeed) {
        var all = loadAll()
        all[feed.teamID] = feed
        if let data = try? JSONEncoder().encode(all) { AppGroup.defaults.set(data, forKey: key) }
    }
}

enum TeamIndexStore {
    private static let key = "teamIndex.v1"

    static func all() -> [Team] {
        guard let data = AppGroup.defaults.data(forKey: key),
              let teams = try? JSONDecoder().decode([Team].self, from: data) else { return Team.builtIn }
        return teams
    }

    static func add(_ teams: [Team]) {
        var byID = Dictionary(all().map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
        for team in teams { byID[team.id] = team }
        let merged = byID.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        if let data = try? JSONEncoder().encode(merged) { AppGroup.defaults.set(data, forKey: key) }
    }

    static var isEmpty: Bool { all().count <= Team.builtIn.count }
}

// MARK: - Match service

enum MatchService {
    /// Normal cache lifetime; shorter around match time. Keeps requests to volleynet.at low.
    static func isStale(_ feed: TeamFeed?, now: Date = .now) -> Bool {
        guard let feed, let fetched = feed.fetchedAt else { return true }
        var lifetime: TimeInterval = 30 * 60
        if let next = feed.upcoming.first, abs(next.date.timeIntervalSince(now)) < 3 * 3600 { lifetime = 10 * 60 }
        return now.timeIntervalSince(fetched) > lifetime
    }

    /// Refreshes one team: upcoming fixtures from /teams/{id}/upcoming, plus the result of a match that just dropped off.
    /// `reloadWidgets` must be false when called from inside a widget timeline provider.
    /// `light` skips the extra requests for results (used by widgets, which must finish quickly).
    static func refresh(_ team: Team, force: Bool = false, reloadWidgets: Bool = true, light: Bool = false) async {
        guard team.volleynetTeamID != nil else { return }
        let provider = DataProviders.provider(for: team)
        var feed = MatchCache.feed(for: team.id) ?? TeamFeed(teamID: team.id)
        let now = Date.now
        if !force {
            guard isStale(feed, now: now) else { return }
            if let attempt = feed.lastAttempt, now.timeIntervalSince(attempt) < 120 { return }
        }
        feed.lastAttempt = now

        do {
            let fixtures = try await provider.upcomingMatches(for: team)
            let previousNext = feed.upcoming.first
            feed.upcoming = fixtures

            if !light, let previous = previousNext, let id = previous.matchID,
               !fixtures.contains(where: { $0.matchID == id }),
               let result = try? await provider.match(id: id, team: team) {
                feed.lastResult = result
            }
            if !light, feed.lastResult == nil,
               let lastID = try? await provider.lastMatchID(for: team),
               let result = try? await provider.match(id: lastID, team: team) {
                feed.lastResult = result
            }
            feed.fetchedAt = .now
            feed.lastError = nil
        } catch {
            if Task.isCancelled { return } // cancelled because a widget ran out of time: keep the old state
            feed.lastError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }

        MatchCache.save(feed)
        if reloadWidgets {
            if team.id == Team.vbcStainach.id { syncLegacyMatch(from: feed) }
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    static func refreshFavorites(force: Bool = false, reloadWidgets: Bool = true) async {
        for team in FavoritesStore.loadTeams() {
            await refresh(team, force: force, reloadWidgets: reloadWidgets)
            try? await Task.sleep(nanoseconds: 400_000_000)
        }
    }

    /// Keeps the original single-team screen and Live Activity on automatic data (unless a live score is being entered).
    private static func syncLegacyMatch(from feed: TeamFeed) {
        let current = MatchStorage.load()
        guard !current.isLive,
              let next = feed.upcoming.first(where: { $0.date.addingTimeInterval(3 * 3600) > .now }) else { return }
        let stamp = (feed.fetchedAt ?? .now).formatted(.dateTime.day().month(.defaultDigits).hour().minute())
        let updated = VolleyballMatch(
            opponent: next.opponent, date: next.date, venue: next.venue, isHome: next.isHome, isLive: false,
            vbcSets: 0, opponentSets: 0, currentSet: 1, vbcPoints: 0, opponentPoints: 0,
            matchID: next.matchID ?? "", competition: next.competition, matchNumber: "",
            sourceLabel: "volleynet.at · Stand \(stamp)"
        )
        if updated != current { MatchStorage.save(updated) }
    }
}

// MARK: - Team discovery

enum TeamGender: String, CaseIterable, Identifiable {
    case all, women, men, youth
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: return "Alle"
        case .women: return "Damen"
        case .men: return "Herren"
        case .youth: return "Jugend"
        }
    }

    /// Category from a competition or team name. Youth competitions are matched first ("U20 weiblich").
    static func detect(in text: String) -> TeamGender {
        let lower = text.lowercased()
        if text.range(of: "\\bU\\d{2}\\b", options: .regularExpression) != nil
            || lower.contains("jugend") || lower.contains("nachwuchs") { return .youth }
        if lower.contains("damen") || lower.contains("weiblich") || lower.contains("women") { return .women }
        if lower.contains("herren") || lower.contains("männlich") || lower.contains(" men") || lower.hasSuffix("men") { return .men }
        return .all
    }
}

extension Team {
    var gender: TeamGender { TeamGender.detect(in: league + " " + name) }
}

enum LeagueCatalog {
    /// Volleyball competitions from the volleynet.at navigation (season 2026/27, read on 5 Dec 2026).
    /// Competition IDs change every season; the list has to be refreshed then.
    private static let raw = """
    Austrian Volley League Men|39838
    Austrian Volley League Women|39839
    2. Bundesliga Herren|39837
    2. Bundesliga Damen|39836
    Österreichischer Cup Herren|39841
    Österreichischer Cup Damen|39840
    U20 männlich|62834
    U20 weiblich|62835
    NÖVV - 1. Landesliga Herren|64612
    NÖVV - 1. Landesliga Damen|60183
    NÖVV - 2. Landesliga Damen|60185
    NÖVV - 1. Klasse Herren|58214
    NÖVV - 1. Klasse Damen|60182
    NÖVV - 2. Klasse Damen|60184
    NÖVV - Cup Herren|58216
    NÖVV - Cup Damen|60186
    OÖVV - 1.Landesliga Herren|55710
    OÖVV - 1.Landesliga Damen|55709
    OÖVV - 2.Landesliga Herren|55713
    OÖVV - 2.Landesliga Damen|55712
    OÖVV - 3.Landesliga Herren|55716
    OÖVV - 3.Landesliga Damen|55715
    OÖVV - Harald Rößler Cup Herren|55719
    OÖVV - Harald Rößler Cup Damen|55718
    SVV - 1. Landesliga Herren|59781
    SVV - 1. Landesliga Damen|59780
    SVV - 2. Landesliga Damen|59782
    SVV - 3. Landesliga Damen|59783
    SVV - LCUP Herren|59785
    SVV - LCUP Damen|59784
    StVV - 1. Landesliga Herren|58227
    StVV - 1. Landesliga Damen|58226
    StVV - 2. Landesliga Herren|58231
    StVV - 2. Landesliga Damen|58230
    StVV - 1. Gebietsliga Herren|58225
    StVV - 1. Gebietsliga Damen|58224
    StVV - 2. Gebietsliga Herren|58229
    StVV - 2. Gebietsliga Damen|58228
    StVV - Styrian Cup Herren|58233
    StVV - Styrian Cup Damen|58232
    VVV - 1. Landesliga Herren|60188
    VVV - 1. Landesliga Damen|60187
    VVV - 2. Landesliga Herren|60190
    VVV - 2. Landesliga Damen|60189
    VVV - 3. Landesliga Damen|60191
    VVV - Vorarlberg Cup Herren|60193
    VVV - Vorarlberg Cup Damen|60192
    WVV - Herren|58237
    WVV - Damen|58236
    WVV - Cup Herren|58235
    WVV - Cup Damen|58234
    """

    static let all: [Competition] = raw.split(separator: "\n").compactMap { line in
        let parts = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2 else { return nil }
        return Competition(id: parts[1], name: parts[0])
    }
}

enum TeamService {
    static func search(_ query: String, gender: TeamGender) -> [Team] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return TeamIndexStore.all().filter { team in
            (gender == .all || team.gender == gender) &&
            (q.isEmpty || team.name.localizedCaseInsensitiveContains(q) || team.league.localizedCaseInsensitiveContains(q))
        }
    }

    /// Loads the teams of one competition through the competition's data provider and records them in the
    /// team index and club directory.
    static func teams(in competition: Competition) async throws -> [Team] {
        let provider = DataProviders.all.first { $0.id == competition.providerID } ?? DataProviders.all[0]
        let teams = try await provider.teams(in: competition)
        TeamIndexStore.add(teams)
        ClubDirectoryService.registerClubs(from: teams, competition: competition.name)
        return teams
    }

    /// Adds the teams of a favourite's league (standings table on its team page) to the search index.
    static func seedIndex(from favourite: Team) async {
        guard let vid = favourite.volleynetTeamID,
              let html = try? await VolleynetClient.fetchHTML(path: "/teams/\(vid)") else { return }
        let stubs = VolleynetParser.parseTeamLinks(HTMLTokenizer.tokens(from: html))
        let teams: [Team] = stubs.map { stub in
            if let builtIn = Team.builtIn.first(where: { $0.volleynetTeamID == stub.id }) { return builtIn }
            return Team(id: "ovv-\(stub.id)", name: stub.name, league: stub.league ?? favourite.league,
                        volleynetTeamID: stub.id, clubID: ClubDirectoryService.clubID(forTeamName: stub.name))
        }
        TeamIndexStore.add(teams)
        ClubDirectoryService.registerClubs(from: teams, competition: favourite.league)
    }
}
