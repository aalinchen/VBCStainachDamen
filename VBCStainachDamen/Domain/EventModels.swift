import Foundation

// MARK: - Tournaments (beach volleyball and one-day events)

enum TournamentDiscipline: String, Codable, CaseIterable, Hashable {
    case indoor, beach

    var title: String {
        switch self {
        case .indoor: return "Halle"
        case .beach: return "Beach"
        }
    }
}

/// A tournament. No source for tournaments is integrated yet (see `SourceCatalog`).
struct Tournament: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var discipline: TournamentDiscipline
    var seasonID: String?
    var startDate: Date
    var endDate: Date?
    var venue: String?
    var provenance: Provenance
}

/// A team or pair in a tournament. `participantIDs` refer to players and are subject to `PersonDataPolicy`;
/// `entryName` may contain personal names (beach pairs) and may only be filled when the policy allows names.
struct TournamentEntry: Codable, Hashable, Identifiable {
    var tournamentID: String
    var entryName: String
    var participantIDs: [String]
    var seed: Int?
    var placement: Int?
    var provenance: Provenance

    var id: String { tournamentID + "|" + entryName }
}

// MARK: - News

struct NewsArticle: Codable, Hashable, Identifiable {
    var id: String
    var title: String
    var summary: String?
    var url: String?
    var publishedAt: Date?
    var sourceName: String
    var provenance: Provenance
}
