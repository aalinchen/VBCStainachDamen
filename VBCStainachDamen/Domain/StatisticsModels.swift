import Foundation

// MARK: - Statistics
//
// Statistics are flexible lists of named values, so a new source can bring new values without a new type.
// No source delivers statistics yet (see `SourceCatalog`); these types only fix the shape of the data.

struct StatLine: Codable, Hashable, Identifiable {
    var key: String
    var label: String
    var value: Double

    var id: String { key }
}

struct MatchStatistics: Codable, Hashable, Identifiable {
    var matchID: String
    var home: [StatLine]
    var away: [StatLine]
    var provenance: Provenance

    var id: String { matchID }
}

struct TeamStatistics: Codable, Hashable, Identifiable {
    var teamID: String
    var seasonID: String
    var competitionID: String?
    var lines: [StatLine]
    var provenance: Provenance

    var id: String { teamID + "|" + seasonID + "|" + (competitionID ?? "-") }
}

/// Statistics of a person. Only allowed when `PersonDataPolicy` permits `.statistics`.
struct PlayerStatistics: Codable, Hashable, Identifiable {
    var playerID: String
    var seasonID: String
    var competitionID: String?
    var lines: [StatLine]
    var provenance: Provenance

    var id: String { playerID + "|" + seasonID + "|" + (competitionID ?? "-") }
}

// MARK: - Ranking

struct RankingEntry: Codable, Hashable, Identifiable {
    var rank: Int
    var teamID: String?
    var teamName: String
    var played: Int
    var wins: Int
    var losses: Int
    var setsWon: Int
    var setsLost: Int
    var points: Int

    var id: String { String(rank) + "|" + teamName }
}

/// A league table. The table pages of the source are not evaluated yet, so nothing creates rankings.
struct Ranking: Codable, Hashable, Identifiable {
    var competitionID: String
    var seasonID: String
    var phaseID: String?
    var entries: [RankingEntry]
    var provenance: Provenance

    var id: String { competitionID + "|" + seasonID + "|" + (phaseID ?? "-") }
}
