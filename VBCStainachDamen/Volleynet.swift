import Foundation

// MARK: - Errors

enum VolleynetError: LocalizedError {
    case http(Int)
    case network(String)
    case parse(String)

    var errorDescription: String? {
        switch self {
        case .http(let code):
            switch code {
            case 401: return "Anmeldung erforderlich oder ungültig (HTTP 401)"
            case 403: return "Zugriff nicht erlaubt (HTTP 403)"
            case 404: return "Seite oder Spiel nicht gefunden (HTTP 404)"
            case 429: return "Zu viele Anfragen, bitte später erneut versuchen (HTTP 429)"
            case 500...599: return "Serverfehler bei volleynet.at (HTTP \(code))"
            default: return "volleynet.at antwortet mit Fehler \(code)"
            }
        case .network(let message): return "Keine Verbindung zu volleynet.at (\(message))"
        case .parse(let message): return "Daten nicht lesbar: \(message)"
        }
    }
}

/// Pluggable authentication for API requests. Credentials never live in source code: an implementation reads them
/// from the Keychain or obtains short-lived tokens from your own backend. Only add one once the provider has
/// documented which scheme it requires.
protocol RequestAuthenticator {
    func authenticate(_ request: inout URLRequest) async throws
}

struct NoAuthentication: RequestAuthenticator {
    func authenticate(_ request: inout URLRequest) async throws {}
}

/// What a failed live-data request means, independent of the source.
enum LiveFeedFailure: Equatable {
    case authenticationRequired   // 401
    case forbidden                // 403
    case notFound                 // 404
    case rateLimited              // 429
    case server(Int)              // 5xx
    case other(Int)

    init?(statusCode: Int) {
        switch statusCode {
        case 200..<300: return nil
        case 401: self = .authenticationRequired
        case 403: self = .forbidden
        case 404: self = .notFound
        case 429: self = .rateLimited
        case 500...599: self = .server(statusCode)
        default: self = .other(statusCode)
        }
    }

    /// Only these are worth a limited retry; 401/403/404 will not fix themselves.
    var isRetryable: Bool {
        switch self {
        case .rateLimited, .server: return true
        default: return false
        }
    }
}

// MARK: - HTTP client (read-only, public pages of volleynet.at)

enum VolleynetClient {
    /// Fetches a public page. Only GET requests to volleynet.at, identifiable User-Agent, short timeout.
    static func fetchHTML(path: String) async throws -> String {
        guard path.hasPrefix("/"), let url = URL(string: "https://volleynet.at" + path) else {
            throw VolleynetError.network("ungültiger Pfad")
        }
        var request = URLRequest(url: url, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 12)
        request.setValue("VBCStainachDamen-iOS/1.0 (Vereins-App, nicht kommerziell)", forHTTPHeaderField: "User-Agent")
        request.setValue("text/html", forHTTPHeaderField: "Accept")
        request.setValue("de-AT,de;q=0.9", forHTTPHeaderField: "Accept-Language")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                throw VolleynetError.http(http.statusCode)
            }
            return String(decoding: stripBlocks(data), as: UTF8.self)
        } catch let error as VolleynetError {
            throw error
        } catch {
            throw VolleynetError.network(error.localizedDescription)
        }
    }
}

extension VolleynetClient {
    /// The team pages are ~870 KB, almost all of it <script> data. Removing those blocks on the raw bytes keeps the
    /// memory use small enough for a widget extension.
    static func stripBlocks(_ data: Data) -> Data {
        let bytes = [UInt8](data)
        let opens: [[UInt8]] = [Array("<script".utf8), Array("<style".utf8)]
        let closes: [[UInt8]] = [Array("</script>".utf8), Array("</style>".utf8)]

        func matches(_ pattern: [UInt8], at index: Int) -> Bool {
            guard index + pattern.count <= bytes.count else { return false }
            for offset in 0..<pattern.count where bytes[index + offset] != pattern[offset] { return false }
            return true
        }
        func find(_ pattern: [UInt8], from start: Int) -> Int? {
            var index = start
            while index + pattern.count <= bytes.count {
                if bytes[index] == pattern[0], matches(pattern, at: index) { return index }
                index += 1
            }
            return nil
        }

        var output = [UInt8]()
        output.reserveCapacity(bytes.count / 4)
        var index = 0
        while index < bytes.count {
            if bytes[index] == 0x3C {
                var skipped = false
                for kind in 0..<opens.count where matches(opens[kind], at: index) {
                    if let end = find(closes[kind], from: index) { index = end + closes[kind].count } else { index = bytes.count }
                    output.append(0x20)
                    skipped = true
                    break
                }
                if skipped { continue }
            }
            output.append(bytes[index])
            index += 1
        }
        return Data(output)
    }
}

// MARK: - Tokenizer: HTML -> ordered text and link tokens

enum HTMLToken: Equatable {
    case link(String) // path of an <a href> into /matches/, /teams/ or /levels/
    case text(String)
}

enum HTMLTokenizer {
    private static let tagRegex = try! NSRegularExpression(pattern: "<(/?)([a-zA-Z][a-zA-Z0-9]*)([^>]*)>")
    private static let hrefRegex = try! NSRegularExpression(pattern: "href=\"([^\"]*)\"")

    static func tokens(from html: String) -> [HTMLToken] {
        var source = html
        for pattern in ["<script[\\s\\S]*?</script>", "<style[\\s\\S]*?</style>"] {
            source = source.replacingOccurrences(of: pattern, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        // React inserts comments between adjacent text nodes: treat them as boundaries.
        source = source.replacingOccurrences(of: "<!--[\\s\\S]*?-->", with: "<br>", options: .regularExpression)

        let ns = source as NSString
        var result: [HTMLToken] = []
        var cursor = 0

        func appendText(_ raw: String) {
            let words = decode(raw).components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
            if !words.isEmpty { result.append(.text(words.joined(separator: " "))) }
        }

        for match in tagRegex.matches(in: source, range: NSRange(location: 0, length: ns.length)) {
            if match.range.location > cursor {
                appendText(ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor)))
            }
            cursor = match.range.location + match.range.length

            let closing = ns.substring(with: match.range(at: 1)) == "/"
            let name = ns.substring(with: match.range(at: 2)).lowercased()
            let attributes = ns.substring(with: match.range(at: 3))
            if name == "a", !closing,
               let hrefMatch = hrefRegex.firstMatch(in: attributes, range: NSRange(location: 0, length: (attributes as NSString).length)) {
                let href = (attributes as NSString).substring(with: hrefMatch.range(at: 1))
                if let path = normalizedPath(href) { result.append(.link(path)) }
            }
        }
        if cursor < ns.length { appendText(ns.substring(from: cursor)) }
        return result
    }

    private static func normalizedPath(_ href: String) -> String? {
        var path = href.replacingOccurrences(of: "https://volleynet.at", with: "")
        if let q = path.firstIndex(where: { $0 == "?" || $0 == "#" }) { path = String(path[..<q]) }
        let allowed = ["/matches/", "/teams/", "/levels/"]
        return allowed.contains(where: { path.hasPrefix($0) }) ? path : nil
    }

    static func decode(_ text: String) -> String {
        var result = text
        let named = ["&nbsp;": " ", "&quot;": "\"", "&#x27;": "'", "&#39;": "'", "&apos;": "'", "&lt;": "<", "&gt;": ">"]
        for (entity, value) in named { result = result.replacingOccurrences(of: entity, with: value) }
        if let regex = try? NSRegularExpression(pattern: "&#(x?)([0-9a-fA-F]+);") {
            let ns = result as NSString
            var output = ""
            var cursor = 0
            for match in regex.matches(in: result, range: NSRange(location: 0, length: ns.length)) {
                output += ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
                let isHex = ns.substring(with: match.range(at: 1)) == "x"
                let digits = ns.substring(with: match.range(at: 2))
                if let value = UInt32(digits, radix: isHex ? 16 : 10), let scalar = Unicode.Scalar(value) {
                    output.unicodeScalars.append(scalar)
                }
                cursor = match.range.location + match.range.length
            }
            output += ns.substring(from: cursor)
            result = output
        }
        return result.replacingOccurrences(of: "&amp;", with: "&")
    }
}

// MARK: - Parser (structure observed on volleynet.at on 5 Dec 2026; see DataSourceView for diagnostics)

enum VolleynetParser {
    private static let zone = TimeZone(identifier: "Europe/Vienna") ?? .current
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = zone
        f.dateFormat = "dd.MM.yyyy HH:mm"
        return f
    }()

    // Small helpers ------------------------------------------------------------

    static func matches(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }
    static func isDate(_ s: String) -> Bool { matches(s, "^\\d{2}\\.\\d{2}\\.\\d{4}$") }
    static func isTime(_ s: String) -> Bool { matches(s, "^\\d{1,2}:\\d{2}$") }
    static func isNumber(_ s: String) -> Bool { matches(s, "^[0-9]+([.,][0-9]+)?$") }

    static func date(_ day: String, _ time: String) -> Date? {
        formatter.date(from: "\(day) \(time.count == 4 ? "0" + time : time)")
    }

    private static func capture(_ path: String, _ pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = path as NSString
        guard let m = regex.firstMatch(in: path, range: NSRange(location: 0, length: ns.length)), m.numberOfRanges > 1 else { return nil }
        return ns.substring(with: m.range(at: 1))
    }
    static func matchID(from path: String) -> String? { capture(path, "^/matches/(\\d+)") }
    static func teamID(from path: String) -> String? { capture(path, "^/teams/(\\d+)") }

    static func initials(of text: String) -> String {
        text.split(separator: " ").compactMap { $0.first }.map { String($0) }.joined().uppercased()
    }

    /// ÖVV shows a short code before the team name ("UG5 UVC Graz 5"). The code is the initials of the name.
    static func cleanTeam(_ tokens: [String]) -> (name: String, league: String?)? {
        var parts: [String] = []
        for token in tokens where parts.last != token { parts.append(token) }
        guard var name = parts.first else { return nil }
        var league: String? = nil
        if parts.count >= 2, name.uppercased() == initials(of: parts[1]) {
            name = parts[1]
            if parts.count >= 3 { league = parts.last }
        } else {
            if let space = name.firstIndex(of: " ") {
                let prefix = String(name[..<space])
                let rest = String(name[name.index(after: space)...])
                if !rest.isEmpty, prefix.uppercased() == initials(of: rest) { name = rest }
            }
            if parts.count >= 2 { league = parts.last }
        }
        return (name, league)
    }

    static func normalized(_ text: String) -> String {
        text.lowercased().folding(options: .diacriticInsensitive, locale: .current)
            .filter { $0.isLetter || $0.isNumber }
    }

    static func sameTeam(_ a: String, _ b: String) -> Bool {
        let x = normalized(a), y = normalized(b)
        return !x.isEmpty && !y.isEmpty && (x == y || x.contains(y) || y.contains(x))
    }

    static func title(fromHTML html: String) -> String? {
        guard let t = capture(html, "<title>([^<]*)</title>") else { return nil }
        let cleaned = HTMLTokenizer.decode(t).replacingOccurrences(of: " | ÖVV", with: "").trimmingCharacters(in: .whitespaces)
        return cleaned.isEmpty ? nil : cleaned
    }

    // Team lists (standings tables, league pages, search results) -------------------

    struct TeamStub: Hashable {
        let id: String
        let name: String
        let league: String?
    }

    static func parseTeamLinks(_ tokens: [HTMLToken]) -> [TeamStub] {
        var stubs: [TeamStub] = []
        var seen = Set<String>()
        var i = 0
        while i < tokens.count {
            if case .link(let path) = tokens[i], let id = teamID(from: path), !seen.contains(id) {
                var texts: [String] = []
                var j = i + 1
                while j < tokens.count, texts.count < 4, case .text(let t) = tokens[j] {
                    if isNumber(t) || isDate(t) || isTime(t) { break }
                    texts.append(t)
                    j += 1
                }
                if let cleaned = cleanTeam(texts) {
                    seen.insert(id)
                    stubs.append(TeamStub(id: id, name: cleaned.name, league: cleaned.league))
                }
            }
            i += 1
        }
        return stubs
    }

    // Upcoming fixtures: /teams/{id}/upcoming ------------------------------------------

    static func parseUpcoming(_ tokens: [HTMLToken], team: Team) -> [TeamMatch] {
        var segments: [(id: String, texts: [String])] = []
        for token in tokens {
            switch token {
            case .link(let path):
                if let id = matchID(from: path), segments.last?.id != id { segments.append((id, [])) }
            case .text(let text):
                if !segments.isEmpty { segments[segments.count - 1].texts.append(text) }
            }
        }
        return segments.compactMap { fixture(from: $0.texts, id: $0.id, team: team) }
    }

    private static func fixture(from t: [String], id: String, team: Team) -> TeamMatch? {
        guard let d1 = t.firstIndex(where: isDate), d1 + 1 < t.count, isTime(t[d1 + 1]),
              let start = date(t[d1], t[d1 + 1]) else { return nil }
        let league = d1 > 0 ? t[d1 - 1] : ""

        var venue = ""
        var cursor = d1 + 2
        if let r = t[cursor...].firstIndex(where: { matches($0, "^\\d+\\.\\s*Round") }) {
            let remainder = t[r].replacingOccurrences(of: "^\\d+\\.\\s*Round", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            if remainder.isEmpty, r + 1 < t.count, !isDate(t[r + 1]) {
                venue = t[r + 1]; cursor = r + 2
            } else {
                venue = remainder; cursor = r + 1
            }
        }
        guard cursor < t.count, let d2 = t[cursor...].firstIndex(where: isDate), d2 > cursor else { return nil }
        guard let home = t[cursor..<d2].last else { return nil }

        var awayIndex = d2 + 2
        guard awayIndex < t.count else { return nil }
        // Skip the short code in front of the name ("UB UVC Bruck").
        if awayIndex + 1 < t.count, t[awayIndex].uppercased() == initials(of: t[awayIndex + 1]) { awayIndex += 1 }
        let away = t[awayIndex]

        let isHome: Bool
        let opponent: String
        if sameTeam(home, team.name) { isHome = true; opponent = away }
        else if sameTeam(away, team.name) { isHome = false; opponent = home }
        else { return nil }

        return TeamMatch(
            teamID: team.id, opponent: opponent, date: start, venue: venue, isHome: isHome,
            status: .upcoming, setsFor: 0, setsAgainst: 0, currentSet: 1, pointsFor: 0, pointsAgainst: 0,
            setScores: [], competition: league, matchID: id
        )
    }

    // Last match id from the team page ("Letztes Spiel") ------------------------------

    static func lastMatchID(_ tokens: [HTMLToken]) -> String? {
        guard let heading = tokens.firstIndex(of: .text("Letztes Spiel")) else { return nil }
        for index in stride(from: heading - 1, through: 0, by: -1) {
            if case .link(let path) = tokens[index], let id = matchID(from: path) { return id }
        }
        return nil
    }

    // Match page: /matches/{id} -----------------------------------------------------------

    static func parseMatch(_ tokens: [HTMLToken], matchID id: String, team: Team, now: Date = .now) -> TeamMatch? {
        let texts: [String] = tokens.compactMap { if case .text(let t) = $0 { return t } else { return nil } }

        func value(after label: String) -> String? {
            guard let i = texts.firstIndex(of: label), i + 1 < texts.count else { return nil }
            return texts[i + 1]
        }
        guard let begin = value(after: "Beginn:") else { return nil }
        let parts = begin.split(separator: " ").map(String.init)
        guard parts.count == 2, let start = date(parts[0], parts[1]) else { return nil }
        let venue = value(after: "Ort:") ?? ""

        // Home / away ids in header order, competition = text of the level link before the first team link.
        var teamIDs: [String] = []
        var firstTeamIndex: Int?
        for (index, token) in tokens.enumerated() {
            if case .link(let path) = token, let tid = teamID(from: path) {
                if firstTeamIndex == nil { firstTeamIndex = index }
                if !teamIDs.contains(tid) { teamIDs.append(tid) }
            }
        }
        var competition = ""
        if let first = firstTeamIndex {
            for index in stride(from: first - 1, through: 0, by: -1) {
                if case .link(let path) = tokens[index], path.hasPrefix("/levels/"),
                   index + 1 < tokens.count, case .text(let t) = tokens[index + 1] {
                    competition = t
                    break
                }
            }
        }

        // Set table: "Teams", S1 ... Sn, home name, n numbers, away name, n numbers.
        var homeScores: [Int] = [], awayScores: [Int] = []
        var homeName = "", awayName = ""
        if let t = texts.indices.first(where: { texts[$0] == "Teams" && $0 + 1 < texts.count && matches(texts[$0 + 1], "^S\\d+$") }) {
            var p = t + 1
            var n = 0
            while p < texts.count, matches(texts[p], "^S\\d+$") { n += 1; p += 1 }
            if n > 0 {
                func row() -> (String, [Int])? {
                    var name: [String] = []
                    while p < texts.count, Int(texts[p]) == nil { name.append(texts[p]); p += 1 }
                    var numbers: [Int] = []
                    while p < texts.count, numbers.count < n, let v = Int(texts[p]) { numbers.append(v); p += 1 }
                    guard let cleaned = cleanTeam(name)?.name, numbers.count == n else { return nil }
                    return (cleaned, numbers)
                }
                if let h = row(), let a = row() {
                    homeName = h.0; homeScores = h.1
                    awayName = a.0; awayScores = a.1
                }
            }
        }

        let isHome: Bool
        if let vid = team.volleynetTeamID, let first = teamIDs.first {
            isHome = (first == vid)
        } else {
            isHome = sameTeam(homeName, team.name)
        }
        let opponent = isHome ? awayName : homeName
        guard !opponent.isEmpty else { return nil }

        let own = isHome ? homeScores : awayScores
        let other = isHome ? awayScores : homeScores
        let played = zip(own, other).filter { $0 + $1 > 0 }
        let setScores = played.map { SetScore(own: $0, other: $1) }
        let setsFor = played.filter { $0 > $1 }.count
        let setsAgainst = played.filter { $0 < $1 }.count
        let hasFinal = texts.contains { matches($0, "^[0-5]:[0-5]$") }

        var status: MatchStatus = .upcoming
        if hasFinal {
            status = .finished
        } else if !played.isEmpty {
            // Sets filled in but no final result yet: only treat as live shortly after the start (unverified heuristic).
            status = abs(now.timeIntervalSince(start)) < 5 * 3600 ? .live : .finished
        }
        let last = played.last

        return TeamMatch(
            teamID: team.id, opponent: opponent, date: start, venue: venue, isHome: isHome, status: status,
            setsFor: setsFor, setsAgainst: setsAgainst, currentSet: max(1, played.count),
            pointsFor: status == .live ? (last?.0 ?? 0) : 0, pointsAgainst: status == .live ? (last?.1 ?? 0) : 0,
            setScores: setScores, competition: competition, matchID: id
        )
    }
}
