import Foundation

/// Connects the app's team-based match (`TeamMatch`) to the neutral domain match (`Match`).
extension TeamMatch {
    /// The match from a neutral point of view (home and away team). `team` is the team the match was read for.
    func asNeutralMatch(team: Team, lastUpdated: Date?, now: Date = Date()) -> Match {
        var scores: [(own: Int, other: Int)] = []
        for score in setScores {
            scores.append((own: score.own, other: score.other))
        }
        return Match.fromTeamPerspective(
            matchID: matchID,
            teamID: team.id,
            teamName: team.name,
            opponent: opponent,
            isHome: isHome,
            date: date,
            venue: venue,
            legacyStatus: status.rawValue,
            setsFor: setsFor,
            setsAgainst: setsAgainst,
            setScores: scores,
            competitionName: competition,
            source: team.providerID ?? "volleynet",
            lastUpdated: lastUpdated,
            now: now
        )
    }

    /// The eight-state version of `status`.
    var matchState: MatchState {
        MatchState.from(legacyStatus: status.rawValue, date: date)
    }
}
