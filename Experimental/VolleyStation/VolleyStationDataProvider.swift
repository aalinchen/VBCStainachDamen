import Foundation

// Experimental skeleton. No endpoints are known or assumed.

/// Where the backend that talks to VolleyStation lives. Supplied at build or run time, never hardcoded, and never
/// carrying VolleyStation credentials: those stay on the server.
struct LiveScoreBackendConfiguration {
    var baseURL: URL?
}

struct VolleyStationDataProvider: LiveScoreProvider {
    let id = "volleystation"
    var backend: LiveScoreBackendConfiguration = .init(baseURL: nil)

    func snapshot(forVolleynetMatch matchID: String, team: Team) async throws -> LiveMatchSnapshot {
        guard backend.baseURL != nil else { throw LiveScoreError.notConfigured }
        // To be implemented against the backend's documented contract once VolleyStation access is confirmed.
        throw LiveScoreError.notConfigured
    }
}
