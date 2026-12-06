import Foundation

struct LiveTickerProbeReport: Equatable {
    let statusCode: Int
    let contentType: String
    let bodyPreview: String
    let requestedURL: URL

    var succeeded: Bool { (200..<300).contains(statusCode) }
    var failure: LiveFeedFailure? { LiveFeedFailure(statusCode: statusCode) }
}

enum LiveTickerProbeError: LocalizedError {
    case missingMatchID
    case invalidMatchID
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .missingMatchID:
            return "Bitte zuerst eine ÖVV-Match-ID oder einen Match-Link eintragen."
        case .invalidMatchID:
            return "Die Match-ID konnte nicht aus der Eingabe gelesen werden."
        case .invalidResponse:
            return "Der Server hat keine gültige HTTP-Antwort geliefert."
        }
    }
}

/// Diagnostic client for checking the documented VolleyNet live-ticker route.
/// It deliberately returns a text preview instead of assuming an undocumented JSON schema.
struct LiveTickerProbeClient {
    private let baseURL = URL(string: "https://api.volleynet.cc")!
    /// No credentials are known or configured. Replace only with an authorised scheme documented by the provider.
    var authenticator: RequestAuthenticator = NoAuthentication()

    func inspect(matchIDOrURL rawValue: String) async throws -> LiveTickerProbeReport {
        let matchID = try Self.extractMatchID(from: rawValue)
        let url = baseURL
            .appendingPathComponent("web")
            .appendingPathComponent("matches")
            .appendingPathComponent(matchID)
            .appendingPathComponent("live-ticker")

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        try await authenticator.authenticate(&request)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw LiveTickerProbeError.invalidResponse
        }

        let preview = String(decoding: data.prefix(3_000), as: UTF8.self)
        return LiveTickerProbeReport(
            statusCode: httpResponse.statusCode,
            contentType: httpResponse.value(forHTTPHeaderField: "Content-Type") ?? "Unbekannt",
            bodyPreview: preview.isEmpty ? "(Leere Antwort)" : preview,
            requestedURL: url
        )
    }

    private static func extractMatchID(from rawValue: String) throws -> String {
        let trimmed = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LiveTickerProbeError.missingMatchID }

        let candidate: String
        if let url = URL(string: trimmed), let scheme = url.scheme, ["http", "https"].contains(scheme.lowercased()) {
            candidate = url.pathComponents.last(where: { $0 != "/" }) ?? ""
        } else {
            candidate = trimmed
        }

        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_")
        guard !candidate.isEmpty, candidate.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            throw LiveTickerProbeError.invalidMatchID
        }
        return candidate
    }
}
