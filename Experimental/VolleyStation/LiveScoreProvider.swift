import Foundation

// Experimental. Not part of any target. Promote into DataProvider.swift once an authorised source is confirmed.

enum LiveMatchStatus: String, Codable {
    case upcoming, live, finished, postponed
}

struct LiveSetScore: Codable, Hashable {
    var own: Int
    var opponent: Int
}

/// What a live source must be able to tell the app about one match. All fields except the status are optional
/// because sources differ in what they provide.
struct LiveMatchSnapshot: Codable, Hashable {
    var status: LiveMatchStatus
    var setsFor: Int?
    var setsAgainst: Int?
    var currentSet: Int?
    var pointsFor: Int?
    var pointsAgainst: Int?
    var completedSets: [LiveSetScore]
    var updatedAt: Date
}

enum LiveScoreError: Error {
    case notConfigured
    case unavailable(String)
}

/// A source of live match state. Fixtures stay with `VolleyballDataProvider` (Volleynet).
protocol LiveScoreProvider {
    var id: String { get }
    /// `matchID` is the identifier the provider uses; mapping from Volleynet IDs is the provider's job.
    func snapshot(forVolleynetMatch matchID: String, team: Team) async throws -> LiveMatchSnapshot
}
