import Foundation

/// The answer of a service for an area. `value` is nil when the area has no data; `availability` and `reason`
/// then say why, so the screen can show "Noch nicht integriert" with an explanation instead of an empty list.
struct DataResult<Value> {
    var value: Value?
    var availability: DataAvailability
    var reason: String

    static func unavailable(_ capability: DataCapability) -> DataResult<Value> {
        DataResult<Value>(
            value: nil,
            availability: SourceCatalog.availability(of: capability),
            reason: SourceCatalog.volleynet.note(for: capability) ?? "Keine geprüfte Quelle."
        )
    }
}

// MARK: - Areas without a source
//
// These services exist so that every screen asks the same place. They return real data as soon as a source for the area
// is integrated; until then they answer honestly that there is none. Nothing here invents players, tables or numbers.

enum RankingService {
    static func ranking(for competition: Competition) -> DataResult<Ranking> {
        DataResult<Ranking>.unavailable(.standings)
    }
}

enum StatisticsService {
    static func teamStatistics(for team: Team) -> DataResult<TeamStatistics> {
        DataResult<TeamStatistics>.unavailable(.teamStatistics)
    }

    static func matchStatistics(for match: Match) -> DataResult<MatchStatistics> {
        DataResult<MatchStatistics>.unavailable(.teamStatistics)
    }
}

enum PlayerService {
    static func roster(for team: Team) -> DataResult<[RosterEntry]> {
        DataResult<[RosterEntry]>.unavailable(.rosters)
    }

    static func statistics(for playerID: String) -> DataResult<PlayerStatistics> {
        DataResult<PlayerStatistics>.unavailable(.playerStatistics)
    }
}

enum NewsService {
    static func articles() -> DataResult<[NewsArticle]> {
        DataResult<[NewsArticle]>.unavailable(.news)
    }
}

enum TournamentService {
    static func tournaments() -> DataResult<[Tournament]> {
        DataResult<[Tournament]>.unavailable(.beachTournaments)
    }
}

// MARK: - Live scores

enum LiveScoreStatus: Equatable {
    /// The user scores the match by hand ("Live-Erfassung").
    case manualEntry
    /// No live source is approved for this team.
    case unavailable(reason: String)
}

enum LiveScoreService {
    /// Manual scoring exists for one team only; for all others no live score is shown, because the only live source
    /// found (the volleynet live ticker) answers 401 and is not used.
    static func status(for team: Team) -> LiveScoreStatus {
        if team.id == Team.vbcStainach.id { return .manualEntry }
        return .unavailable(reason: SourceCatalog.volleynetLiveTicker.termsNote)
    }
}
