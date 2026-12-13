import Foundation

// MARK: - Which pages may be probed

/// The pages of volleynet.at that the structure report may read: only the page types the app already reads
/// (competition, team, team schedule, match). Nothing else, so the report can never turn into a crawler.
enum ProbePath {
    private static let patterns = [
        "^/levels/[0-9]+(/[A-Za-z0-9_-]+)?$",
        "^/teams/[0-9]+(/upcoming)?$",
        "^/matches/[0-9]+$"
    ]

    static func isAllowed(_ path: String) -> Bool {
        patterns.contains { path.range(of: $0, options: .regularExpression) != nil }
    }

    /// Accepts "/levels/62835", "levels/62835" and "https://volleynet.at/levels/62835?tab=1" and returns the plain path.
    /// Returns nil when the page is not one of the allowed kinds.
    static func normalized(_ input: String) -> String? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["https://www.volleynet.at", "https://volleynet.at"] where text.hasPrefix(prefix) {
            text = String(text.dropFirst(prefix.count))
        }
        if let cut = text.firstIndex(where: { $0 == "?" || $0 == "#" }) {
            text = String(text[..<cut])
        }
        while text.count > 1 && text.hasSuffix("/") {
            text = String(text.dropLast())
        }
        if !text.hasPrefix("/") {
            text = "/" + text
        }
        return isAllowed(text) ? text : nil
    }
}

// MARK: - Shape of JSON

/// Describes the shape of a JSON document without any of its values: object keys, list lengths and kinds of values.
/// The structure report uses it to show what data a page carries without copying the data itself.
enum JSONShape {
    static func lines(from data: Data, maxDepth: Int = 6, maxLines: Int = 120) -> [String] {
        guard let root = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            return ["(kein lesbares JSON)"]
        }
        var output: [String] = []
        describe(root, label: "Wurzel", depth: 0, maxDepth: maxDepth, maxLines: maxLines, into: &output)
        if output.count >= maxLines {
            output.append("... (gekürzt)")
        }
        return output
    }

    private static func describe(_ value: Any, label: String, depth: Int, maxDepth: Int, maxLines: Int,
                                 into output: inout [String]) {
        guard output.count < maxLines else { return }
        let pad = String(repeating: "  ", count: depth)
        if let object = value as? [String: Any] {
            output.append("\(pad)\(label): Objekt (\(object.count) Schlüssel)")
            guard depth < maxDepth else { return }
            for key in object.keys.sorted().prefix(30) {
                if let child = object[key] {
                    describe(child, label: key, depth: depth + 1, maxDepth: maxDepth, maxLines: maxLines, into: &output)
                }
            }
        } else if let array = value as? [Any] {
            output.append("\(pad)\(label): Liste (Länge \(array.count))")
            guard depth < maxDepth, let first = array.first else { return }
            describe(first, label: "[0]", depth: depth + 1, maxDepth: maxDepth, maxLines: maxLines, into: &output)
        } else if value is NSNull {
            output.append("\(pad)\(label): null")
        } else if value is String {
            output.append("\(pad)\(label): Text")
        } else if value is NSNumber || value is Bool || value is Int || value is Double {
            output.append("\(pad)\(label): Zahl oder Wahrheitswert")
        } else {
            output.append("\(pad)\(label): anderer Typ")
        }
    }
}

// MARK: - Keys in script data

/// Counts the JSON-style keys ("name":) in a text, most frequent first. Shows which data a page carries without
/// copying any value. Keys inside escaped JSON strings (\"name\":) are counted too.
enum KeyCensus {
    static func top(in text: String, limit: Int = 40) -> [String] {
        let pattern = "\\\\?\"([A-Za-z_][A-Za-z0-9_]{1,30})\\\\?\":"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = NSString(string: text)
        var counts: [String: Int] = [:]
        regex.enumerateMatches(in: text, range: NSRange(location: 0, length: ns.length)) { match, _, _ in
            guard let found = match, found.numberOfRanges > 1 else { return }
            let key = ns.substring(with: found.range(at: 1))
            counts[key, default: 0] += 1
        }
        let ordered = counts.sorted { left, right in
            if left.value != right.value { return left.value > right.value }
            return left.key < right.key
        }
        return ordered.prefix(limit).map { "\($0.key) ×\($0.value)" }
    }
}

// MARK: - Analysis of raw HTML

/// Structure facts about a raw HTML page: which tags occur, what the scripts carry. Pure text analysis.
enum PageAnalysis {
    private static let tags = ["table", "tr", "li", "a", "h1", "h2", "h3", "img", "button", "select", "option", "nav",
                               "section", "script"]

    /// "table 1, tr 20, ..." for the structural tags of the page.
    static func tagCensus(_ html: String) -> String {
        let ns = NSString(string: html)
        var parts: [String] = []
        for tag in tags {
            var found = 0
            let pattern = "<\(tag)[\\s>/]"
            if let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) {
                found = regex.numberOfMatches(in: html, range: NSRange(location: 0, length: ns.length))
            }
            parts.append("\(tag) \(found)")
        }
        return parts.joined(separator: ", ")
    }

    /// The text of every <script> block, including its tags.
    static func scriptBlocks(in html: String) -> [String] {
        let ns = NSString(string: html)
        var blocks: [String] = []
        var location = 0
        while location < ns.length {
            let searchRange = NSRange(location: location, length: ns.length - location)
            let open = ns.range(of: "<script", options: .caseInsensitive, range: searchRange)
            if open.location == NSNotFound { break }
            let afterOpen = NSRange(location: open.location, length: ns.length - open.location)
            let close = ns.range(of: "</script>", options: .caseInsensitive, range: afterOpen)
            if close.location == NSNotFound { break }
            let end = close.location + close.length
            blocks.append(ns.substring(with: NSRange(location: open.location, length: end - open.location)))
            location = end
        }
        return blocks
    }

    /// Lines that describe the script data of a page: size, markers of embedded data, the most frequent keys and the
    /// shape of `__NEXT_DATA__` when present. Never contains values from the scripts.
    static func scriptCensus(_ html: String) -> [String] {
        let blocks = scriptBlocks(in: html)
        let joined = blocks.joined(separator: "\n")
        var lines: [String] = []
        lines.append("Skript-Blöcke: \(blocks.count), zusammen \(joined.utf8.count) Bytes")

        var markers: [String] = []
        let candidates = ["__NEXT_DATA__", "self.__next_f", "application/json", "application/ld+json",
                          "__NUXT__", "api.volleynet.cc", "window.__"]
        for marker in candidates {
            let found = joined.components(separatedBy: marker).count - 1
            if found > 0 {
                markers.append("\(marker) ×\(found)")
            }
        }
        let markerText = markers.isEmpty ? "keine" : markers.joined(separator: ", ")
        lines.append("Hinweise auf eingebettete Daten: \(markerText)")

        let keys = KeyCensus.top(in: joined, limit: 40)
        if !keys.isEmpty {
            lines.append("Häufigste Schlüssel in Skripten: " + keys.joined(separator: ", "))
        }

        if let block = blocks.first(where: { $0.contains("__NEXT_DATA__") }), let json = jsonBody(of: block) {
            lines.append("")
            lines.append("Aufbau von __NEXT_DATA__ (nur die Form, keine Werte):")
            for line in JSONShape.lines(from: Data(json.utf8)) {
                lines.append("  " + line)
            }
        }
        return lines
    }

    /// The text between the opening tag and the closing </script> of one block.
    private static func jsonBody(of block: String) -> String? {
        guard let tagEnd = block.firstIndex(of: ">"),
              let close = block.range(of: "</script>", options: [.caseInsensitive, .backwards]) else { return nil }
        let bodyStart = block.index(after: tagEnd)
        guard bodyStart <= close.lowerBound else { return nil }
        return String(block[bodyStart..<close.lowerBound])
    }
}
