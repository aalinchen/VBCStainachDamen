import SwiftUI

extension TeamMatch {
    /// One line for lists: status, opponent and time, or the result.
    var summaryLine: String {
        let versus = "\(isHome ? "vs." : "@") \(opponent)"
        switch status {
        case .finished:
            let sets = setScores.isEmpty ? "" : " (\(setScoresText))"
            return "Beendet \(setsText) \(versus) · \(dateText)\(sets)"
        case .live:
            return "LIVE · Satz \(currentSet) · \(setsText) \(versus)"
        case .postponed:
            return "Verschoben: \(versus) · \(dateText)"
        case .upcoming:
            return "Nächstes Spiel: \(versus) · \(dateText) · \(timeText)"
        }
    }
}

/// Start screen. It does not assume any club: the user picks clubs and teams first.
struct HomeView: View {
    @Environment(\.palette) private var palette
    @State private var favorites: [Team] = FavoritesStore.loadTeams()
    @State private var syncing = false
    @State private var progress = (done: 0, total: 0)
    @State private var tick = 0

    var body: some View {
        NavigationStack {
            ZStack {
                ThemedBackground()
                ScrollView {
                    VStack(spacing: 18) {
                        header
                        if favorites.isEmpty { onboarding } else { teamsSection }
                        browseSection
                    }
                    .padding()
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { favorites = FavoritesStore.loadTeams() }
            .task {
                await MatchService.refreshFavorites()
                tick += 1
            }
        }
        .tint(palette.primary)
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Color.clear.glassCard(cornerRadius: 18)
                Image(systemName: "volleyball.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(palette.primary)
            }
            .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 3) {
                Text("ÖSTERREICH · VOLLEYBALL")
                    .font(.caption.weight(.bold)).tracking(1.8)
                    .foregroundStyle(palette.primary)
                Text("VolleyPulse").font(.largeTitle.bold())
            }
            Spacer()
        }
        .padding(.top, 8)
    }

    // First start ------------------------------------------------------------------

    private var onboarding: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Wähle deinen Verein").font(.title3.bold())
            Text("Folge Vereinen und Mannschaften, um Spielpläne, Ergebnisse und Widgets zu bekommen. Im Widget wählst du ebenfalls aus, welchen Verein es zeigt.")
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
            NavigationLink { ClubDirectoryView(favorites: $favorites) } label: {
                Label("Verein suchen", systemImage: "building.2")
                    .frame(maxWidth: .infinity).padding(12)
                    .background(palette.primary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .foregroundStyle(palette.onPrimary)
            }
            NavigationLink { FavoritesView() } label: {
                Label("Team suchen", systemImage: "magnifyingglass")
                    .frame(maxWidth: .infinity).padding(12)
                    .glassCard(cornerRadius: 14)
            }
            Button {
                Task { await loadDirectory() }
            } label: {
                HStack {
                    Label("Vereinsverzeichnis laden", systemImage: "arrow.triangle.2.circlepath")
                    if syncing { ProgressView() }
                }
            }
            .disabled(syncing)
            .font(.footnote.weight(.semibold))
            if syncing {
                Text("Wettbewerb \(progress.done) von \(progress.total) …")
                    .font(.caption).foregroundStyle(palette.textSecondary)
            }
        }
        .buttonStyle(.plain)
        .padding(16)
        .glassCard(cornerRadius: 22)
    }

    private func loadDirectory() async {
        syncing = true
        _ = await ClubDirectoryService.sync { done, total in progress = (done, total) }
        syncing = false
    }

    // Followed teams ------------------------------------------------------------------

    private var teamsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("MEINE TEAMS")
                .font(.caption.weight(.bold)).tracking(1.1)
                .foregroundStyle(palette.textSecondary)
            ForEach(favorites) { team in
                NavigationLink { TeamDetailView(team: team) } label: {
                    HStack(spacing: 12) {
                        TeamBadge(team: team, size: 40)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(team.name).font(.headline)
                            Text(FavoritesStore.match(for: team)?.summaryLine
                                 ?? (FavoritesStore.lastError(for: team) ?? "Spieldaten werden geladen …"))
                                .font(.caption).foregroundStyle(palette.textSecondary).lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)
                    }
                    .padding(14)
                    .glassCard(cornerRadius: 20)
                }
                .buttonStyle(.plain)
            }
        }
        .id(tick)
    }

    // Navigation ------------------------------------------------------------------------

    private var browseSection: some View {
        VStack(spacing: 10) {
            homeLink("Vereine", "Suchen, nach Bundesland und Kategorie filtern", "building.2") {
                ClubDirectoryView(favorites: $favorites)
            }
            homeLink("Favoriten und Team-Suche", "Teams folgen, sortieren, entfernen", "heart.text.square") {
                FavoritesView()
            }
            homeLink("Darstellung", "Design, Hell/Dunkel, Glas, Widgets", "paintpalette") {
                AppearanceSettingsView()
            }
            homeLink("Datenquelle", "Abruf prüfen und Bericht teilen", "stethoscope") {
                DataSourceView()
            }
        }
    }

    private func homeLink<Destination: View>(_ title: String, _ subtitle: String, _ symbol: String,
                                             @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink(destination: destination()) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.title3).foregroundStyle(palette.primary).frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(subtitle).font(.caption).foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
            }
            .padding(14)
            .glassCard(cornerRadius: 18)
        }
        .buttonStyle(.plain)
    }
}

/// Fixtures, last result and status for one team.
struct TeamDetailView: View {
    let team: Team
    @Environment(\.palette) private var palette
    @State private var feed: TeamFeed?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    TeamBadge(team: team, size: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(team.name).font(.title2.bold())
                        Text(team.league).font(.subheadline).foregroundStyle(palette.textSecondary)
                    }
                }

                if let result = feed?.lastResult {
                    section("Letztes Spiel") { row(result) }
                }
                section("Nächste Spiele") {
                    if let upcoming = feed?.upcoming, !upcoming.isEmpty {
                        ForEach(Array(upcoming.enumerated()), id: \.offset) { _, match in row(match) }
                    } else {
                        Text(feed?.lastError ?? "Keine weiteren Spiele geplant oder noch nicht geladen.")
                            .font(.footnote).foregroundStyle(palette.textSecondary)
                    }
                }

                if let fetched = feed?.fetchedAt {
                    Text("Aktualisiert \(fetched.formatted(.dateTime.day().month(.defaultDigits).hour().minute()))"
                         + (feed?.lastError == nil ? "" : " · letzter Abruf fehlgeschlagen"))
                        .font(.caption).foregroundStyle(palette.textSecondary)
                }

                if team.id == Team.vbcStainach.id {
                    NavigationLink { ContentView() } label: {
                        Label("Live-Erfassung (manuell)", systemImage: "dot.radiowaves.left.and.right")
                            .frame(maxWidth: .infinity).padding(12)
                            .glassCard(cornerRadius: 14)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
        }
        .background(ThemedBackground())
        .navigationTitle(team.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task {
            feed = MatchCache.feed(for: team.id)
            await MatchService.refresh(team, force: false)
            feed = MatchCache.feed(for: team.id)
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased()).font(.caption.weight(.bold)).tracking(1.1)
                .foregroundStyle(palette.textSecondary)
            VStack(alignment: .leading, spacing: 10) { content() }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .glassCard(cornerRadius: 18)
        }
    }

    private func row(_ match: TeamMatch) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(match.summaryLine).font(.subheadline.weight(.semibold))
            if !match.venue.isEmpty || !match.competition.isEmpty {
                Text([match.venue, match.competition].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(palette.textSecondary)
            }
        }
    }
}
