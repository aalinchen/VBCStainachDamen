import Foundation

// MARK: - State

/// The eight states of a match. The older `MatchStatus` of the app has four (upcoming, live, finished, postponed);
/// `from(legacyStatus:)` maps them. "satzpause", "abgesagt" and "unterbrochen" need a live source, which does not
/// exist yet, so the app never produces them on its own.
enum MatchState: String, Codable, CaseIterable, Hashable {
    case scheduled
    case soon
    case live
    case setBreak
    case finished
    case postponed
    case cancelled
    case interrupted

    var title: String {
        switch self {
        case .scheduled: return "Geplant"
        case .soon: return "Demnächst"
        case .live: return "Live"
        case .setBreak: return "Satzpause"
        case .finished: return "Beendet"
        case .postponed: return "Verschoben"
        case .cancelled: return "Abgesagt"
        case .interrupted: return "Unterbrochen"
        }
    }

    /// The match is being played right now (or paused).
    var isInProgress: Bool {
        self == .live || self == .setBreak || self == .interrupted
    }

    /// Nothing will change any more.
    var isClosed: Bool {
        self == .finished || self == .cancelled
    }

    /// Maps the raw value of the app's `MatchStatus` ("upcoming", "live", "finished", "postponed").
    /// An announced match counts as "demnächst" when it starts within `soonWindow` (default 24 hours).
    /// A match whose start has passed without a result stays "geplant": the app does not guess that it is live.
    static func from(legacyStatus raw: String, date: Date, now: Date = Date(), soonWindow: TimeInterval = 24 * 3600) -> MatchState {
        switch raw {
        case "live": return .live
        case "finished": return .finished
        case "postponed": return .postponed
        default:
            let ahead = date.timeIntervalSince(now)
            return (ahead > 0 && ahead <= soonWindow) ? .soon : .scheduled
        }
    }
}

// MARK: - Match

struct MatchSet: Codable, Hashable {
    var number: Int
    var home: Int
    var away: Int
}

/// A match from a neutral point of view (home and away team). The app's `TeamMatch` is written from the point of
/// view of one followed team; `fromTeamPerspective` converts it.
struct Match: Codable, Hashable, Identifiable {
    var id: String
    var competitionID: String?
    var competitionName: String
    var seasonID: String?
    var phaseID: String?
    var homeTeamName: String
    var awayTeamName: String
    var homeTeamID: String?
    var awayTeamID: String?
    var date: Date
    var venue: String
    var state: MatchState
    var homeSetsWon: Int
    var awaySetsWon: Int
    var sets: [MatchSet]
    var provenance: Provenance

    var resultText: String {
        String(homeSetsWon) + " : " + String(awaySetsWon)
    }

    var setScoresText: String {
        sets.map { String($0.home) + ":" + String($0.away) }.joined(separator: " · ")
    }

    /// A result or a running score exists.
    var hasScore: Bool {
        state == .finished || state.isInProgress
    }

    func involves(teamName: String) -> Bool {
        homeTeamName == teamName || awayTeamName == teamName
    }
}

extension Match {
    /// Builds a neutral match from the point of view of one team ("own" is the followed team).
    /// `legacyStatus` is the raw value of `MatchStatus`.
    static func fromTeamPerspective(
        matchID: String?,
        teamID: String,
        teamName: String,
        opponent: String,
        isHome: Bool,
        date: Date,
        venue: String,
        legacyStatus: String,
        setsFor: Int,
        setsAgainst: Int,
        setScores: [(own: Int, other: Int)],
        competitionName: String,
        source: String,
        lastUpdated: Date?,
        now: Date = Date()
    ) -> Match {
        let homeName = isHome ? teamName : opponent
        let awayName = isHome ? opponent : teamName
        let id: String
        if let matchID, !matchID.isEmpty {
            id = EntityID(source: source, kind: .match, external: matchID).rawValue
        } else {
            let stamp = String(Int(date.timeIntervalSince1970))
            id = source + ":match:local-" + stamp + "-" + slug(homeName) + "-" + slug(awayName)
        }
        var sets: [MatchSet] = []
        var number = 1
        for score in setScores {
            sets.append(MatchSet(number: number, home: isHome ? score.own : score.other, away: isHome ? score.other : score.own))
            number += 1
        }
        let state = MatchState.from(legacyStatus: legacyStatus, date: date, now: now)
        let provenance = Provenance(
            dataSource: source,
            externalID: matchID,
            lastUpdated: lastUpdated,
            seasonID: Season.containing(date).id,
            dataAvailability: .partial,
            dataStatus: lastUpdated == nil ? .unknown : .current
        )
        return Match(
            id: id,
            competitionID: nil,
            competitionName: competitionName,
            seasonID: Season.containing(date).id,
            phaseID: nil,
            homeTeamName: homeName,
            awayTeamName: awayName,
            homeTeamID: isHome ? teamID : nil,
            awayTeamID: isHome ? nil : teamID,
            date: date,
            venue: venue,
            state: state,
            homeSetsWon: isHome ? setsFor : setsAgainst,
            awaySetsWon: isHome ? setsAgainst : setsFor,
            sets: sets,
            provenance: provenance
        )
    }

    static func slug(_ text: String) -> String {
        var result = ""
        var lastWasDash = false
        for scalar in text.lowercased().unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) {
                result.unicodeScalars.append(scalar)
                lastWasDash = false
            } else if !lastWasDash && !result.isEmpty {
                result.append("-")
                lastWasDash = true
            }
        }
        if result.hasSuffix("-") { result.removeLast() }
        return result
    }
}
