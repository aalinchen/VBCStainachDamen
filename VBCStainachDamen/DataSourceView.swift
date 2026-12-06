import SwiftUI

/// Runs the real volleynet.at requests and shows what was read. Use "Teilen" to send the report for debugging.
struct DataSourceView: View {
    @Environment(\.palette) private var palette
    @State private var report = "Noch nicht ausgeführt."
    @State private var running = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Button {
                    Task { await run() }
                } label: {
                    HStack {
                        Label("Abruf testen (VBC Stainach)", systemImage: "play.circle.fill")
                        if running { ProgressView() }
                    }
                }
                .disabled(running)
                .buttonStyle(.borderedProminent)

                ShareLink(item: report) { Label("Bericht teilen", systemImage: "square.and.arrow.up") }

                Text(report)
                    .font(.system(.caption2, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding()
        }
        .background(ThemedBackground())
        .navigationTitle("Datenquelle")
        .toolbar(.visible, for: .navigationBar)
        .tint(palette.primary)
    }

    private func run() async {
        running = true
        defer { running = false }
        let team = Team.vbcStainach
        var lines: [String] = ["Start: \(Date.now.formatted(.iso8601))", "Team: \(team.name) (\(team.volleynetTeamID ?? "-"))"]
        lines.append("Widget zuletzt: \(WidgetDiagnostics.last)")

        do {
            let html = try await VolleynetClient.fetchHTML(path: "/teams/72616/upcoming")
            let tokens = HTMLTokenizer.tokens(from: html)
            let fixtures = VolleynetParser.parseUpcoming(tokens, team: team)
            lines.append("Spielplan-Seite: \(html.count) Zeichen, \(tokens.count) Tokens, Überschrift „Spielplan“: \(tokens.contains(.text("Spielplan")) ? "ja" : "NEIN")")
            lines.append("Erkannte Spiele: \(fixtures.count)")
            for f in fixtures {
                lines.append("• #\(f.matchID ?? "?") \(f.date.formatted(.dateTime.day().month().year().hour().minute())) \(f.isHome ? "Heim" : "Auswärts") vs. \(f.opponent) | \(f.venue) | \(f.competition)")
            }
            if let start = tokens.firstIndex(of: .text("Spielplan")) {
                lines.append("\nTokens ab „Spielplan“ (Auszug):")
                for token in tokens[start...].prefix(45) {
                    switch token {
                    case .link(let p): lines.append("  L \(p)")
                    case .text(let t): lines.append("  T \(t)")
                    }
                }
            }
        } catch {
            lines.append("FEHLER Spielplan: \((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)")
        }

        do {
            let html = try await VolleynetClient.fetchHTML(path: "/matches/36662")
            let match = VolleynetParser.parseMatch(HTMLTokenizer.tokens(from: html), matchID: "36662", team: team)
            if let m = match {
                lines.append("\nTestspiel #36662: vs. \(m.opponent), \(m.status.rawValue), Sätze \(m.setsText), Satzpunkte \(m.setScoresText), Ort \(m.venue), \(m.competition)")
            } else {
                lines.append("\nTestspiel #36662: NICHT lesbar")
            }
        } catch {
            lines.append("\nFEHLER Spielseite: \((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)")
        }

        await MatchService.refresh(team, force: true)
        if let feed = MatchCache.feed(for: team.id) {
            lines.append("\nCache: \(feed.upcoming.count) kommende Spiele, letztes Ergebnis: \(feed.lastResult.map { "\($0.opponent) \($0.setsText)" } ?? "keins")")
            lines.append("Zuletzt erfolgreich: \(feed.fetchedAt?.formatted(.iso8601) ?? "nie"), Fehler: \(feed.lastError ?? "keiner")")
        }
        report = lines.joined(separator: "\n")
    }
}
