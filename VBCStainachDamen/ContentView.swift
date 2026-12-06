import SwiftUI
import ActivityKit

struct ContentView: View {
    @State private var match = MatchStorage.load()
    @State private var showingEdit = false
    @State private var activityMessage: String?
    @State private var activitiesEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
    @State private var probeReport: LiveTickerProbeReport?
    @State private var probeError: String?
    @State private var isTestingTicker = false

    @Environment(\.palette) private var palette
    private var pink: Color { palette.primary }
    private var lavender: Color { palette.secondary }
    private var ink: Color { palette.text }

    var body: some View {
        NavigationStack {
            ZStack {
                ThemedBackground()

                ScrollView {
                    VStack(spacing: 18) {
                        header
                        favoritesLink
                        appearanceLink
                        clubSectionLabel
                        liveActivityHint
                        nextMatchCard
                        liveScoreCard
                        dataConnectionCard
                        controls
                        sourceNote
                    }
                    .padding()
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingEdit) {
                EditMatchView(match: match) { updated in
                    match = updated
                    MatchStorage.save(updated)
                    Task {
                        if updated.isLive {
                            do {
                                try await LiveActivityManager.startOrUpdate(for: updated)
                                activityMessage = "Live Activity mit dem gespeicherten Spielstand aktualisiert."
                            } catch {
                                activityMessage = error.localizedDescription
                            }
                        } else {
                            await LiveActivityManager.updateExisting(for: updated)
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
            .onAppear { match = MatchStorage.load() }
            .task {
                for await enabled in ActivityAuthorizationInfo().activityEnablementUpdates {
                    activitiesEnabled = enabled
                }
            }
            .task {
                await MatchService.refreshFavorites()
                match = MatchStorage.load()
            }
        }
        .tint(pink)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Color.clear.glassCard(cornerRadius: 18)
                Image(systemName: "volleyball.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(pink)
            }
            .frame(width: 58, height: 58)

            VStack(alignment: .leading, spacing: 3) {
                Text("ÖSTERREICH · VOLLEYBALL")
                    .font(.caption.weight(.bold))
                    .tracking(1.8)
                    .foregroundStyle(pink)
                Text("VolleyPulse")
                    .font(.largeTitle.bold())
                    .foregroundStyle(ink)
            }
            Spacer()
            Image(systemName: "heart.fill")
                .foregroundStyle(lavender)
                .font(.title2)
        }
        .padding(.top, 8)
    }

    private var favoritesLink: some View {
        NavigationLink {
            FavoritesView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "heart.text.square.fill")
                    .font(.title2)
                    .foregroundStyle(pink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Favoriten").font(.headline).foregroundStyle(ink)
                    Text("\(FavoritesStore.loadTeams().count) Teams · Suchen, folgen, sortieren")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .glassCard()
        }
        .buttonStyle(.plain)
    }

    private var appearanceLink: some View {
        NavigationLink {
            AppearanceSettingsView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .font(.title2)
                    .foregroundStyle(pink)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Darstellung").font(.headline).foregroundStyle(ink)
                    Text("Design, Hell/Dunkel, Glas, Widgets")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .glassCard()
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var liveActivityHint: some View {
        if !activitiesEnabled {
            VStack(alignment: .leading, spacing: 8) {
                Label("Live Activities sind ausgeschaltet", systemImage: "exclamationmark.circle")
                    .font(.subheadline.weight(.semibold))
                Text("Aktiviere sie unter Einstellungen → VolleyPulse → Live Activities, damit der Spielstand auf dem Sperrbildschirm erscheint.")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                Button("Einstellungen öffnen") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .font(.caption.weight(.semibold))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard(cornerRadius: 18)
        }
    }

    private var clubSectionLabel: some View {
        Text("VBC STAINACH · DAMEN  —  Live-Erfassung (erster unterstützter Verein)")
            .font(.caption2.weight(.bold))
            .foregroundStyle(palette.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }

    private var nextMatchCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Label("NÄCHSTES SPIEL", systemImage: "calendar")
                    .font(.caption.weight(.bold))
                    .tracking(1.1)
                Spacer()
                Text("DAMEN")
                    .font(.system(size: 9, weight: .bold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(pink.opacity(0.14), in: Capsule())
            }

            HStack(alignment: .center, spacing: 8) {
                teamColumn(name: match.homeTeamName, isVBC: match.isHome)
                VStack(spacing: 4) {
                    Text("VS")
                        .font(.title2.bold())
                        .foregroundStyle(lavender)
                    Text(match.date.formatted(.dateTime.day().month(.abbreviated)))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                teamColumn(name: match.awayTeamName, isVBC: !match.isHome)
            }

            Divider().overlay(palette.border)
            HStack {
                Label(match.date.formatted(.dateTime.weekday(.wide).day().month(.wide)), systemImage: "calendar")
                Spacer(minLength: 8)
                Label(match.date.formatted(.dateTime.hour().minute()), systemImage: "clock")
            }
            .font(.subheadline.weight(.medium))

            Label(match.venue, systemImage: "mappin.and.ellipse")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            HStack {
                Image(systemName: "hourglass")
                Text(countdownText)
                Spacer()
            }
            .font(.headline)
            .foregroundStyle(pink)

            Text(match.competition)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .glassCard(cornerRadius: 26)
    }

    private func teamColumn(name: String, isVBC: Bool) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(isVBC ? pink.opacity(0.16) : lavender.opacity(0.20))
                Image(systemName: "volleyball.fill")
                    .font(.title2)
                    .foregroundStyle(isVBC ? pink : lavender)
            }
            .frame(width: 58, height: 58)
            Text(name)
                .font(.subheadline.weight(.bold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    private var liveScoreCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("SPIELSTAND")
                    .font(.caption.weight(.bold))
                    .tracking(1.1)
                Spacer()
                Circle()
                    .fill(match.isLive ? .green : .gray.opacity(0.35))
                    .frame(width: 7, height: 7)
                Text(match.isLive ? "LIVE · MANUELL / TEST" : "NICHT LIVE")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(match.isLive ? .green : .secondary)
            }

            scoreRow(team: "VBC Stainach", score: match.vbcSets, accent: true)
            scoreRow(team: match.opponent, score: match.opponentSets, accent: false)

            Divider()
            HStack {
                Text("Satz \(match.currentSet)")
                Spacer()
                Text("\(match.vbcPoints) : \(match.opponentPoints)")
                    .font(.title3.bold().monospacedDigit())
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            Text("Noch keine bestätigte automatische Live-Datenverbindung.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .glassCard(cornerRadius: 24)
    }

    private func scoreRow(team: String, score: Int, accent: Bool) -> some View {
        HStack {
            Text(team).font(.headline)
            Spacer()
            Text("\(score)")
                .font(.system(size: 29, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accent ? pink : ink)
        }
    }

    private var dataConnectionCard: some View {
        VStack(alignment: .leading, spacing: 11) {
            Label("ÖVV-DATENVERBINDUNG", systemImage: "antenna.radiowaves.left.and.right")
                .font(.caption.weight(.bold))
                .tracking(1.0)

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: match.matchID.isEmpty ? "info.circle" : "checkmark.circle")
                    .foregroundStyle(match.matchID.isEmpty ? .orange : .green)
                VStack(alignment: .leading, spacing: 3) {
                    Text(match.matchID.isEmpty ? "Match-ID fehlt noch" : "Match-ID hinterlegt")
                        .font(.subheadline.weight(.semibold))
                    Text("Trage im Bearbeiten-Menü die ID aus dem ÖVV-Match-Link ein. Danach kann die Live-Ticker-Route getestet werden.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Button(action: testLiveTicker) {
                HStack {
                    if isTestingTicker {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "network")
                    }
                    Text(isTestingTicker ? "ÖVV wird geprüft …" : "ÖVV-Live-Ticker testen")
                }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(lavender.opacity(0.30), in: RoundedRectangle(cornerRadius: 14))
                .foregroundStyle(ink)
            }
            .disabled(isTestingTicker || match.matchID.isEmpty)

            if let probeError {
                Text(probeError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            if let report = probeReport {
                VStack(alignment: .leading, spacing: 6) {
                    Text("HTTP \(report.statusCode) · \(report.contentType)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(report.succeeded ? .green : .orange)
                    Text(report.requestedURL.absoluteString)
                        .font(.system(size: 9, design: .monospaced))
                        .textSelection(.enabled)
                    ScrollView {
                        Text(report.bodyPreview)
                            .font(.system(size: 10, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 130)
                    .padding(8)
                    .background(.black.opacity(0.045), in: RoundedRectangle(cornerRadius: 9))
                }
            }
        }
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    private var controls: some View {
        VStack(spacing: 10) {
            Button { showingEdit = true } label: {
                Label("Spiel & Match-ID bearbeiten", systemImage: "slider.horizontal.3")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(pink, in: RoundedRectangle(cornerRadius: 16))
                    .foregroundStyle(palette.onPrimary)
            }

            Button(action: startLiveActivity) {
                Label("Live Activity starten / aktualisieren", systemImage: "dot.radiowaves.left.and.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(lavender.opacity(0.24), in: RoundedRectangle(cornerRadius: 16))
                    .foregroundStyle(ink)
            }

            Button(action: endLiveActivity) {
                Label("Live Activity beenden", systemImage: "xmark.circle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            if let activityMessage {
                Text(activityMessage)
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var sourceNote: some View {
        VStack(spacing: 5) {
            Text("SPIELPLAN-QUELLE")
                .font(.caption.weight(.bold))
            Link("ÖVV · VBC Stainach Spielplan", destination: URL(string: "https://volleynet.at/teams/72616/upcoming?seasonId=10")!)
                .font(.caption)
            Text(match.sourceLabel)
                .font(.caption2)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Text("Widgets aktualisieren nach Apples Zeitplan. Live Activities benötigen für echte automatische Push-Updates später eine Server-Anbindung.")
                .font(.caption2)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
    }

    private var countdownText: String {
        if match.date < .now { return "Termin liegt in der Vergangenheit – Spielplan prüfen" }
        return "Noch " + match.date.formatted(.relative(presentation: .named))
    }

    private func startLiveActivity() {
        Task {
            do {
                try await LiveActivityManager.startOrUpdate(for: match)
                activityMessage = "Live Activity gestartet bzw. aktualisiert. Automatische ÖVV-Push-Daten sind noch nicht verbunden."
            } catch {
                activityMessage = error.localizedDescription
            }
        }
    }

    private func endLiveActivity() {
        Task {
            await LiveActivityManager.endAll()
            activityMessage = "Alle VBC Stainach Live Activities wurden beendet."
        }
    }

    private func testLiveTicker() {
        Task {
            isTestingTicker = true
            probeError = nil
            probeReport = nil
            defer { isTestingTicker = false }
            do {
                probeReport = try await LiveTickerProbeClient().inspect(matchIDOrURL: match.matchID)
            } catch {
                probeError = error.localizedDescription
            }
        }
    }
}

struct EditMatchView: View {
    @Environment(\.dismiss) private var dismiss
    @State var match: VolleyballMatch
    let onSave: (VolleyballMatch) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Spiel") {
                    TextField("Gegner", text: $match.opponent)
                    DatePicker("Datum und Uhrzeit", selection: $match.date)
                    TextField("Spielort", text: $match.venue)
                    TextField("Liga / Bewerb", text: $match.competition)
                    TextField("Matchnummer (optional)", text: $match.matchNumber)
                    TextField("ÖVV-Match-ID oder Match-Link", text: $match.matchID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Toggle("VBC Stainach spielt zuhause", isOn: $match.isHome)
                }

                Section {
                    Toggle("Spiel läuft", isOn: $match.isLive)
                    Stepper("VBC-Sätze: \(match.vbcSets)", value: $match.vbcSets, in: 0...5)
                    Stepper("Gegner-Sätze: \(match.opponentSets)", value: $match.opponentSets, in: 0...5)
                    Stepper("Aktueller Satz: \(match.currentSet)", value: $match.currentSet, in: 1...5)
                    Stepper("VBC-Punkte: \(match.vbcPoints)", value: $match.vbcPoints, in: 0...50)
                    Stepper("Gegner-Punkte: \(match.opponentPoints)", value: $match.opponentPoints, in: 0...50)
                } header: {
                    Text("Spielstand · manuelle Testeingabe")
                } footer: {
                    Text("Diese Werte sind noch keine automatisch synchronisierten ÖVV-Livedaten.")
                }
            }
            .navigationTitle("Match bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        onSave(match)
                        dismiss()
                    }
                }
            }
        }
    }
}
