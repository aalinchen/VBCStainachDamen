import Foundation

/// Reads one public page of volleynet.at that the app already uses and describes how it is built: which links and
/// texts the parser can see and what data the page carries in its scripts. Started by the user, one GET request, same
/// headers as every other request of the app. The report holds structure and the visible text, never values from
/// script data. It exists to find out why the parser sees nothing on a page, so that the parser is fixed on the real
/// page structure and not on guesses.
enum PageDiagnostics {
    static let maxReportLength = 16000

    static func report(path rawPath: String) async -> String {
        var lines: [String] = []
        lines.append("Seitenaufbau-Bericht (VolleyPulse)")
        lines.append("Zeit: " + Date.now.formatted(.iso8601))

        guard let path = ProbePath.normalized(rawPath), let url = URL(string: "https://volleynet.at" + path) else {
            lines.append("Seite nicht erlaubt: " + rawPath)
            lines.append("Erlaubt sind nur /levels/<Zahl>, /levels/<Zahl>/<Teil>, /teams/<Zahl>, /teams/<Zahl>/upcoming und /matches/<Zahl>.")
            return lines.joined(separator: "\n")
        }
        lines.append("Seite: " + path)

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("VBCStainachDamen-iOS/1.0 (Vereins-App, nicht kommerziell)", forHTTPHeaderField: "User-Agent")
        request.setValue("text/html", forHTTPHeaderField: "Accept")
        request.setValue("de-AT,de;q=0.9", forHTTPHeaderField: "Accept-Language")

        let result: (Data, URLResponse)
        do {
            result = try await URLSession.shared.data(for: request)
        } catch {
            lines.append("FEHLER beim Abruf: " + error.localizedDescription)
            return lines.joined(separator: "\n")
        }
        let data = result.0
        if let http = result.1 as? HTTPURLResponse {
            let contentType = http.value(forHTTPHeaderField: "Content-Type") ?? "-"
            lines.append("HTTP-Status: \(http.statusCode)")
            lines.append("Inhaltstyp: \(contentType)")
        }
        if let target = result.1.url, target.path != path || target.host != url.host {
            let targetHost = target.host ?? "?"
            lines.append("Weitergeleitet nach: \(targetHost)\(target.path)")
        }

        let raw = String(decoding: data, as: UTF8.self)
        // The parser of the app reads the page without its script and style blocks; the report does the same.
        let visible = String(decoding: VolleynetClient.stripBlocks(data), as: UTF8.self)
        let tokens = HTMLTokenizer.tokens(from: visible)
        lines.append("Größe: \(data.count) Bytes, davon sichtbarer Teil \(visible.utf8.count) Bytes, \(tokens.count) Elemente (Links und Texte)")
        if let title = VolleynetParser.title(fromHTML: visible) {
            lines.append("Titel: " + title)
        }
        lines.append("Tags: " + PageAnalysis.tagCensus(raw))

        // Links by kind ------------------------------------------------------------------
        var teamLinks: [String] = []
        var matchLinks: [String] = []
        var levelLinks: [String] = []
        for token in tokens {
            guard case .link(let linkPath) = token else { continue }
            if linkPath.hasPrefix("/teams/") {
                if !teamLinks.contains(linkPath) { teamLinks.append(linkPath) }
            } else if linkPath.hasPrefix("/matches/") {
                if !matchLinks.contains(linkPath) { matchLinks.append(linkPath) }
            } else if linkPath.hasPrefix("/levels/") {
                if !levelLinks.contains(linkPath) { levelLinks.append(linkPath) }
            }
        }
        lines.append("Verschiedene Links: Teams \(teamLinks.count), Spiele \(matchLinks.count), Wettbewerbe \(levelLinks.count)")
        let ownLevels = levelLinks.filter { $0.hasPrefix(path + "/") }
        if !ownLevels.isEmpty {
            lines.append("Unterseiten dieses Wettbewerbs: " + ownLevels.prefix(12).joined(separator: ", "))
        }
        if !teamLinks.isEmpty {
            lines.append("Erste Team-Links: " + teamLinks.prefix(8).joined(separator: ", "))
        }
        if !matchLinks.isEmpty {
            lines.append("Erste Spiel-Links: " + matchLinks.prefix(8).joined(separator: ", "))
        }

        // The tokenizer drops query parameters and anchors; tabs and stages may hide there.
        let hrefs = hrefValues(in: visible)
        var otherLinks: [String] = []
        for rawHref in hrefs {
            let href = rawHref.replacingOccurrences(of: "https://volleynet.at", with: "")
            if isNoise(href) || href.hasPrefix("/teams/") || href.hasPrefix("/matches/") { continue }
            if !otherLinks.contains(href) { otherLinks.append(href) }
        }
        lines.append("Alle Links im sichtbaren Teil: \(hrefs.count), davon andere interne (ohne Teams und Spiele): \(otherLinks.count)")
        for href in otherLinks.prefix(25) {
            lines.append("  " + String(href.prefix(100)))
        }

        let stubs = VolleynetParser.parseTeamLinks(tokens)
        lines.append("Von der Auswertung erkannte Teams: \(stubs.count)")
        for stub in stubs.prefix(8) {
            lines.append("  \(stub.name) (\(stub.id))")
        }

        // Visible structure ---------------------------------------------------------------
        lines.append("")
        lines.append("Anfang der Seite (erste 30 Elemente):")
        lines.append(contentsOf: excerpt(tokens, from: 0, count: 30))
        if let anchor = tokens.firstIndex(where: { isDataLink($0) }) {
            lines.append("")
            lines.append("Um den ersten Team- oder Spiel-Link (Element \(anchor)):")
            lines.append(contentsOf: excerpt(tokens, from: max(0, anchor - 12), count: 90))
        } else {
            lines.append("")
            lines.append("Ende der Seite (letzte 60 Elemente):")
            lines.append(contentsOf: excerpt(tokens, from: max(0, tokens.count - 60), count: 60))
        }

        // Script data ---------------------------------------------------------------------
        lines.append("")
        lines.append(contentsOf: PageAnalysis.scriptCensus(raw))

        let text = lines.joined(separator: "\n")
        if text.count > maxReportLength {
            return String(text.prefix(maxReportLength)) + "\n... (Bericht gekürzt)"
        }
        return text
    }

    /// Every href="..." value of the page, as written.
    private static func hrefValues(in html: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: "href=\"([^\"]*)\"") else { return [] }
        let ns = NSString(string: html)
        var values: [String] = []
        regex.enumerateMatches(in: html, range: NSRange(location: 0, length: ns.length)) { match, _, _ in
            guard let found = match, found.numberOfRanges > 1 else { return }
            values.append(ns.substring(with: found.range(at: 1)))
        }
        return values
    }

    /// Links that say nothing about the page structure: other sites, mail and phone links, files and assets.
    private static func isNoise(_ href: String) -> Bool {
        if href.isEmpty || href.hasPrefix("mailto:") || href.hasPrefix("tel:") || href.hasPrefix("javascript:") { return true }
        if href.hasPrefix("http") && !href.contains("volleynet.at") { return true }
        if href.hasPrefix("/_next/") || href.hasPrefix("/static/") { return true }
        let lower = href.lowercased()
        for suffix in [".css", ".js", ".png", ".jpg", ".jpeg", ".svg", ".ico", ".webp", ".woff", ".woff2", ".pdf"] {
            if lower.hasSuffix(suffix) { return true }
        }
        return false
    }

    private static func isDataLink(_ token: HTMLToken) -> Bool {
        if case .link(let linkPath) = token {
            return linkPath.hasPrefix("/teams/") || linkPath.hasPrefix("/matches/")
        }
        return false
    }

    private static func excerpt(_ tokens: [HTMLToken], from start: Int, count: Int) -> [String] {
        guard start < tokens.count else { return [] }
        var output: [String] = []
        for token in tokens[start..<min(tokens.count, start + count)] {
            switch token {
            case .link(let linkPath):
                output.append("  L " + linkPath)
            case .text(let text):
                output.append("  T " + String(text.prefix(70)))
            }
        }
        return output
    }
}
