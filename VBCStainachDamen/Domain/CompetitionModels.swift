import Foundation

// MARK: - Federations

enum FederationLevel: String, Codable, Hashable {
    case national
    case regional
}

/// The ÖVV and the regional associations. Kept as data, not as code branches, so a new association or a renamed one
/// does not touch the app logic.
struct Federation: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    /// Abbreviation as it appears in competition names ("StVV"). nil when it was not read from a source.
    var shortName: String?
    var level: FederationLevel
    /// Raw value of the state (`AustrianState`) for regional associations.
    var stateKey: String?
    /// How much of this association's competitions the app can reach.
    var availability: DataAvailability

    var displayName: String {
        if let shortName { return name + " (" + shortName + ")" }
        return name
    }
}

enum FederationCatalog {
    static let national = Federation(id: "oevv", name: "Österreichischer Volleyball Verband", shortName: "ÖVV",
                                     level: .national, stateKey: nil, availability: .partial)

    /// Associations whose competitions appear in the volleynet.at navigation. The abbreviations are the prefixes of
    /// the competition names there ("StVV - 2. Gebietsliga Damen").
    static let regional: [Federation] = [
        Federation(id: "noevv", name: "Landesverband Niederösterreich", shortName: "NÖVV", level: .regional,
                   stateKey: "niederoesterreich", availability: .partial),
        Federation(id: "ooevv", name: "Landesverband Oberösterreich", shortName: "OÖVV", level: .regional,
                   stateKey: "oberoesterreich", availability: .partial),
        Federation(id: "svv", name: "Landesverband Salzburg", shortName: "SVV", level: .regional,
                   stateKey: "salzburg", availability: .partial),
        Federation(id: "stvv", name: "Landesverband Steiermark", shortName: "StVV", level: .regional,
                   stateKey: "steiermark", availability: .partial),
        Federation(id: "vvv", name: "Landesverband Vorarlberg", shortName: "VVV", level: .regional,
                   stateKey: "vorarlberg", availability: .partial),
        Federation(id: "wvv", name: "Landesverband Wien", shortName: "WVV", level: .regional,
                   stateKey: "wien", availability: .partial)
    ]

    /// States without competitions in the volleynet.at navigation. No source is integrated for them.
    static let withoutSource: [Federation] = [
        Federation(id: "lv-burgenland", name: "Landesverband Burgenland", shortName: nil, level: .regional,
                   stateKey: "burgenland", availability: .notIntegrated),
        Federation(id: "lv-kaernten", name: "Landesverband Kärnten", shortName: nil, level: .regional,
                   stateKey: "kaernten", availability: .notIntegrated),
        Federation(id: "lv-tirol", name: "Landesverband Tirol", shortName: nil, level: .regional,
                   stateKey: "tirol", availability: .notIntegrated)
    ]

    static var all: [Federation] {
        [national] + regional + withoutSource
    }

    static func federation(id: String) -> Federation? {
        all.first { $0.id == id }
    }

    /// Competition-name prefix -> association id.
    private static let prefixes: [(prefix: String, id: String)] = [
        ("NÖVV", "noevv"), ("OÖVV", "ooevv"), ("SVV", "svv"), ("StVV", "stvv"), ("VVV", "vvv"), ("WVV", "wvv")
    ]

    /// The association of a competition. Names without a regional prefix belong to the national navigation of
    /// volleynet.at and are assigned to the ÖVV.
    static func federation(forCompetitionName name: String) -> Federation {
        for entry in prefixes where name.hasPrefix(entry.prefix) {
            if let found = federation(id: entry.id) { return found }
        }
        return national
    }
}

// MARK: - Category

/// Type of a competition.
enum CompetitionCategory: String, Codable, CaseIterable, Hashable, Identifiable {
    case league, cup, youth, beach, tournament, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .league: return "Liga"
        case .cup: return "Cup"
        case .youth: return "Nachwuchs"
        case .beach: return "Beach"
        case .tournament: return "Turnier"
        case .other: return "Sonstige"
        }
    }

    /// Reads the category from a competition name ("StVV - Styrian Cup Damen" is a cup, "U20 weiblich" is youth).
    static func detect(in name: String) -> CompetitionCategory {
        let lower = name.lowercased()
        if name.range(of: "\\bU\\d{2}\\b", options: .regularExpression) != nil
            || lower.contains("jugend") || lower.contains("nachwuchs") { return .youth }
        if lower.contains("cup") { return .cup }
        if lower.contains("beach") { return .beach }
        if lower.contains("turnier") || lower.contains("tournament") { return .tournament }
        if lower.contains("liga") || lower.contains("league") || lower.contains("klasse") { return .league }
        for entry in ["NÖVV", "OÖVV", "SVV", "StVV", "VVV", "WVV"] where name.hasPrefix(entry) { return .league }
        return .other
    }
}

// MARK: - Entries

/// A team that plays in a competition (in one season).
struct CompetitionEntry: Codable, Hashable, Identifiable {
    var teamID: String
    var teamName: String

    var id: String { teamID }
}

/// What the app has read about one competition: its teams and the fixtures built from the teams' schedules.
/// Stored per competition so that opening the screen again costs no request while the data is fresh.
struct CompetitionSnapshot: Codable, Hashable {
    var competitionID: String
    var seasonID: String
    var entries: [CompetitionEntry] = []
    var teamsFetchedAt: Date?
    var fixtures: [Match] = []
    var fixturesFetchedAt: Date?
    var lastError: String?
}

// MARK: - Assigning fixtures to a competition

/// Decides whether a match from a team's schedule belongs to a given competition. A team's schedule mixes league
/// and cup matches, and the opponent of a cup match can be a team of the same league, so the opponent alone is not
/// enough. The competition text of the schedule row decides; only a row without any text falls back to the opponent.
/// When in doubt a match is left out: a missing match is better than a match under the wrong competition.
enum CompetitionMatching {
    /// The shortest text (after normalising) that may be compared by containment. Keeps "Damen" from matching everything.
    static let minimumLength = 8

    static func normalized(_ text: String) -> String {
        text.lowercased().folding(options: .diacriticInsensitive, locale: nil).filter { $0.isLetter || $0.isNumber }
    }

    /// Equal, or one contains the other (both not empty).
    static func sameName(_ a: String, _ b: String) -> Bool {
        let x = normalized(a)
        let y = normalized(b)
        return !x.isEmpty && !y.isEmpty && (x == y || x.contains(y) || y.contains(x))
    }

    /// Whether the competition text of a schedule row names this competition (with or without the association prefix).
    static func rowFits(rowText: String, competitionName: String, competitionTitle: String) -> Bool {
        let row = normalized(rowText)
        guard !row.isEmpty else { return false }
        for candidate in [normalized(competitionName), normalized(competitionTitle)] where !candidate.isEmpty {
            if row == candidate { return true }
            let shorter = min(row.count, candidate.count)
            if shorter >= minimumLength && (row.contains(candidate) || candidate.contains(row)) { return true }
        }
        return false
    }

    static func belongs(rowText: String, competitionName: String, competitionTitle: String,
                        opponent: String, competitionTeamNames: [String]) -> Bool {
        if !normalized(rowText).isEmpty {
            return rowFits(rowText: rowText, competitionName: competitionName, competitionTitle: competitionTitle)
        }
        return competitionTeamNames.contains { sameName($0, opponent) }
    }
}
