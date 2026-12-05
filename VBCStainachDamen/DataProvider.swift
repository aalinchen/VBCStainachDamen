import Foundation

/// A source of club, team and match data. Each provider decides what it can deliver; the app never assumes that
/// every club has the same data. New sources are added by implementing this protocol and registering them below.
protocol VolleyballDataProvider {
    var id: String { get }
    var displayName: String { get }
    /// Whether this provider is known to deliver live scores. False until verified against real matches.
    var verifiedLiveScores: Bool { get }

    func upcomingMatches(for team: Team) async throws -> [TeamMatch]
    func match(id: String, team: Team) async throws -> TeamMatch?
    func lastMatchID(for team: Team) async throws -> String?
    func teams(in competition: Competition) async throws -> [Team]
}

enum DataProviders {
    static let all: [VolleyballDataProvider] = [VolleynetProvider()]

    static func provider(for team: Team) -> VolleyballDataProvider {
        let id = team.providerID ?? "volleynet"
        return all.first { $0.id == id } ?? all[0]
    }
}

/// volleynet.at (ÖVV). Reads the public team, match and competition pages.
struct VolleynetProvider: VolleyballDataProvider {
    let id = "volleynet"
    let displayName = "ÖVV volleynet.at"
    let verifiedLiveScores = false

    func upcomingMatches(for team: Team) async throws -> [TeamMatch] {
        guard let vid = team.volleynetTeamID else { throw VolleynetError.parse("keine ÖVV-Team-ID") }
        let html = try await VolleynetClient.fetchHTML(path: "/teams/\(vid)/upcoming")
        let tokens = HTMLTokenizer.tokens(from: html)
        guard tokens.contains(.text("Spielplan")) else {
            throw VolleynetError.parse("Spielplan nicht gefunden (Seitenstruktur geändert?)")
        }
        return VolleynetParser.parseUpcoming(tokens, team: team)
    }

    func match(id: String, team: Team) async throws -> TeamMatch? {
        let html = try await VolleynetClient.fetchHTML(path: "/matches/\(id)")
        return VolleynetParser.parseMatch(HTMLTokenizer.tokens(from: html), matchID: id, team: team)
    }

    func lastMatchID(for team: Team) async throws -> String? {
        guard let vid = team.volleynetTeamID else { return nil }
        let html = try await VolleynetClient.fetchHTML(path: "/teams/\(vid)")
        return VolleynetParser.lastMatchID(HTMLTokenizer.tokens(from: html))
    }

    func teams(in competition: Competition) async throws -> [Team] {
        let html = try await VolleynetClient.fetchHTML(path: "/levels/\(competition.id)")
        let tokens = HTMLTokenizer.tokens(from: html)
        var stubs = VolleynetParser.parseTeamLinks(tokens)

        if stubs.isEmpty {
            var subLevels: [String] = []
            let prefix = "/levels/\(competition.id)/"
            for token in tokens {
                if case .link(let path) = token, path.hasPrefix(prefix) {
                    let sub = String(path.dropFirst(prefix.count))
                    if !sub.isEmpty, !subLevels.contains(sub) { subLevels.append(sub) }
                }
            }
            for sub in subLevels.prefix(4) {
                try? await Task.sleep(nanoseconds: 400_000_000)
                if let page = try? await VolleynetClient.fetchHTML(path: "/levels/\(competition.id)/\(sub)") {
                    stubs += VolleynetParser.parseTeamLinks(HTMLTokenizer.tokens(from: page))
                }
            }
        }
        return stubs.map { stub in
            if let builtIn = Team.builtIn.first(where: { $0.volleynetTeamID == stub.id }) { return builtIn }
            return Team(id: "ovv-\(stub.id)", name: stub.name, league: stub.league ?? competition.name,
                        volleynetTeamID: stub.id,
                        clubID: ClubDirectoryService.clubID(forTeamName: stub.name))
        }
    }
}
