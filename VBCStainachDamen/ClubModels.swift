import Foundation

// MARK: - States

enum AustrianState: String, Codable, CaseIterable, Identifiable {
    case burgenland, kaernten, niederoesterreich, oberoesterreich, salzburg, steiermark, tirol, vorarlberg, wien
    case national   // plays in a nationwide competition; the state is not known from the data
    case unknown

    var id: String { rawValue }

    var title: String {
        switch self {
        case .burgenland: return "Burgenland"
        case .kaernten: return "Kärnten"
        case .niederoesterreich: return "Niederösterreich"
        case .oberoesterreich: return "Oberösterreich"
        case .salzburg: return "Salzburg"
        case .steiermark: return "Steiermark"
        case .tirol: return "Tirol"
        case .vorarlberg: return "Vorarlberg"
        case .wien: return "Wien"
        case .national: return "Österreichweit"
        case .unknown: return "Ohne Zuordnung"
        }
    }

    /// Competition names on volleynet.at start with the regional association ("StVV - 2. Gebietsliga Damen").
    static func from(competition name: String) -> AustrianState {
        let prefixes: [(String, AustrianState)] = [
            ("NÖVV", .niederoesterreich), ("OÖVV", .oberoesterreich), ("SVV", .salzburg),
            ("StVV", .steiermark), ("VVV", .vorarlberg), ("WVV", .wien)
        ]
        for (prefix, state) in prefixes where name.hasPrefix(prefix) { return state }
        if name.hasPrefix("Austrian") || name.contains("Bundesliga") || name.contains("Österreichischer Cup") { return .national }
        return .unknown
    }
}

// MARK: - Club, competition

struct Club: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var state: AustrianState = .unknown
    var location: String? = nil
    var logoURL: String? = nil
    var providerID: String = "volleynet"
    /// "manifest" = listed in ClubManifest, "derived" = derived from team names found in competitions.
    var origin: String = "derived"
}

struct Competition: Identifiable, Hashable {
    let id: String
    let name: String
    var providerID: String = "volleynet"
    var state: AustrianState { AustrianState.from(competition: name) }
    var gender: TeamGender { TeamGender.detect(in: name) }
}

typealias LeagueInfo = Competition

// MARK: - Manifest (data only: add clubs here or in a synced file without touching app logic)

enum ClubManifest {
    static let json = """
    [
      {"id": "club-vbc-stainach", "name": "VBC Stainach", "state": "steiermark",
       "providerID": "volleynet", "origin": "manifest"}
    ]
    """

    static func load() -> [Club] {
        (try? JSONDecoder().decode([Club].self, from: Data(json.utf8))) ?? []
    }
}

// MARK: - Persistence

enum ClubDirectoryStore {
    private static let key = "clubDirectory.v1"

    static func all() -> [Club] {
        let stored: [Club]
        if let data = AppGroup.defaults.data(forKey: key), let clubs = try? JSONDecoder().decode([Club].self, from: data) {
            stored = clubs
        } else {
            stored = []
        }
        var byID = Dictionary(stored.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
        for club in ClubManifest.load() { byID[club.id] = club }
        return byID.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func upsert(_ clubs: [Club]) {
        var byID = Dictionary(all().map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
        for club in clubs {
            if var existing = byID[club.id] {
                if existing.state == .unknown || existing.state == .national, club.state != .unknown, club.state != .national {
                    existing.state = club.state
                } else if existing.state == .unknown, club.state == .national {
                    existing.state = .national
                }
                byID[club.id] = existing
            } else {
                byID[club.id] = club
            }
        }
        if let data = try? JSONEncoder().encode(Array(byID.values)) { AppGroup.defaults.set(data, forKey: key) }
    }
}

// MARK: - Club directory service

enum ClubDirectoryService {
    /// ÖVV lists teams ("UVC Graz 5"), not clubs. The club name is the team name without a trailing number,
    /// Roman numeral or category suffix. This is a heuristic: verify before treating a club as official.
    static func clubName(fromTeamName name: String) -> String {
        var tokens = name.split(separator: " ").map(String.init)
        let roman: Set<String> = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
        let suffixes: Set<String> = ["Damen", "Herren", "Juniors", "Junioren", "Jugend", "Youth", "Nachwuchs"]
        while tokens.count > 1, let last = tokens.last,
              Int(last) != nil || roman.contains(last) || suffixes.contains(last)
                || last.range(of: "^U\\d{2}[mwMW]?$", options: .regularExpression) != nil {
            tokens.removeLast()
        }
        return tokens.joined(separator: " ")
    }

    static func slug(_ text: String) -> String {
        text.lowercased()
            .folding(options: .diacriticInsensitive, locale: .current)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
    }

    static func clubID(forTeamName name: String) -> String {
        "club-" + slug(clubName(fromTeamName: name))
    }

    /// Registers the clubs of newly discovered teams (state from the competition's regional association).
    static func registerClubs(from teams: [Team], competition: String) {
        let state = AustrianState.from(competition: competition)
        let clubs = teams.compactMap { team -> Club? in
            guard let id = team.clubID else { return nil }
            return Club(id: id, name: clubName(fromTeamName: team.name), state: state)
        }
        ClubDirectoryStore.upsert(clubs)
    }

    static func clubs(query: String, state: AustrianState?, gender: TeamGender) -> [Club] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let teams = TeamIndexStore.all()
        return ClubDirectoryStore.all().filter { club in
            (state == nil || club.state == state!)
            && (q.isEmpty || club.name.localizedCaseInsensitiveContains(q))
            && (gender == .all || teams.contains { $0.clubID == club.id && $0.gender == gender })
        }
    }

    static func teams(of club: Club, gender: TeamGender) -> [Team] {
        TeamIndexStore.all().filter { $0.clubID == club.id && (gender == .all || $0.gender == gender) }
    }

    /// Every team a widget may show: favourites plus everything in the team index.
    static func selectableTeams() -> [Team] {
        var seen = Set<String>()
        return (FavoritesStore.loadTeams() + TeamIndexStore.all())
            .filter { seen.insert($0.id).inserted }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    static func teams(ofClubID id: String) -> [Team] {
        selectableTeams().filter { $0.clubID == id }
    }

    static func club(withID id: String) -> Club? {
        ClubDirectoryStore.all().first { $0.id == id }
    }

    /// Reads every known competition from the data provider and fills the team index and club directory.
    /// Sequential and rate-limited. Returns the number of competitions that could not be read.
    static func sync(onProgress: @escaping @MainActor (Int, Int) -> Void) async -> Int {
        let competitions = LeagueCatalog.all
        var failed = 0
        for (index, competition) in competitions.enumerated() {
            await onProgress(index, competitions.count)
            do { _ = try await TeamService.teams(in: competition) } catch { failed += 1 }
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
        await onProgress(competitions.count, competitions.count)
        return failed
    }
}
