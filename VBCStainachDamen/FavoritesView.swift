import SwiftUI

struct FavoritesView: View {
    @Environment(\.palette) private var palette
    @State private var favorites: [Team] = FavoritesStore.loadTeams()
    @State private var query = ""
    @State private var gender: TeamGender = .all
    @State private var refreshing = false
    @State private var statusTick = 0

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var results: [Team] {
        TeamService.search(trimmedQuery, gender: gender).filter { team in
            !favorites.contains { $0.id == team.id }
        }
    }

    var body: some View {
        List {
            Section("Meine Favoriten") {
                if favorites.isEmpty {
                    Text("Noch keine Favoriten. Suche unten nach einem Team oder durchsuche eine Liga.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(favorites) { team in
                    favoriteRow(team)
                }
                .onMove { source, destination in
                    favorites.move(fromOffsets: source, toOffset: destination)
                    FavoritesStore.saveTeams(favorites)
                }
                .onDelete { offsets in
                    favorites.remove(atOffsets: offsets)
                    FavoritesStore.saveTeams(favorites)
                }
            }
            .listRowBackground(Color.clear)

            Section("Teams suchen") {
                Picker("Mannschaft", selection: $gender) {
                    ForEach(TeamGender.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                ForEach(results.prefix(40)) { team in
                    Button { toggle(team) } label: { teamLabel(team, trailing: "heart") }
                }
                if results.isEmpty {
                    Text(TeamIndexStore.isEmpty
                         ? "Die Teamliste wird aus den Ligen auf volleynet.at aufgebaut. Öffne „Ligen durchsuchen“."
                         : "Kein Team gefunden. Ligen durchsuchen zeigt weitere Teams.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                NavigationLink {
                    ClubDirectoryView(favorites: $favorites)
                } label: {
                    Label("Vereine durchsuchen", systemImage: "building.2")
                }
                NavigationLink {
                    LeagueListView(favorites: $favorites, gender: gender)
                } label: {
                    Label("Ligen durchsuchen", systemImage: "list.bullet.rectangle")
                }
            }
            .listRowBackground(Color.clear)

            Section("Datenquelle") {
                Toggle("Letztes Ergebnis anzeigen (Test)", isOn: Binding(
                    get: { DebugOptions.showLastResult },
                    set: { newValue in
                        DebugOptions.showLastResult = newValue
                        statusTick += 1
                        if newValue { Task { await refresh(force: true) } }
                    }
                ))
                Button {
                    Task { await refresh(force: true) }
                } label: {
                    HStack {
                        Label("Jetzt aktualisieren", systemImage: "arrow.clockwise")
                        if refreshing { Spacer(); ProgressView() }
                    }
                }
                .disabled(refreshing)
                NavigationLink {
                    DataSourceView()
                } label: {
                    Label("Datenquelle prüfen", systemImage: "stethoscope")
                }
                Text("Daten: öffentliche Seiten von volleynet.at (ÖVV). Der Abruf erfolgt höchstens alle 10–30 Minuten.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .listRowBackground(Color.clear)
        }
        .id(statusTick)
        .scrollContentBackground(.hidden)
        .background(ThemedBackground())
        .searchable(text: $query, prompt: "Team suchen")
        .navigationTitle("Favoriten")
        .toolbar(.visible, for: .navigationBar)
        .toolbar { EditButton() }
        .tint(palette.primary)
        .refreshable { await refresh(force: true) }
        .task {
            let needsSeed = TeamIndexStore.isEmpty || ClubDirectoryStore.all().contains { $0.state == .unknown }
            if needsSeed, let first = favorites.first { await TeamService.seedIndex(from: first) }
            await refresh(force: false)
        }
    }

    // Rows ------------------------------------------------------------------------

    private func teamLabel(_ team: Team, trailing: String?) -> some View {
        HStack(spacing: 12) {
            TeamBadge(team: team)
            VStack(alignment: .leading, spacing: 2) {
                Text(team.name).font(.headline).foregroundStyle(palette.text)
                Text(team.league).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let trailing { Image(systemName: trailing).foregroundStyle(palette.primary) }
        }
    }

    private func favoriteRow(_ team: Team) -> some View {
        HStack(spacing: 12) {
            TeamBadge(team: team)
            VStack(alignment: .leading, spacing: 2) {
                Text(team.name).font(.headline)
                if let match = FavoritesStore.match(for: team) {
                    Text(matchLine(match))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(3)
                } else if let error = FavoritesStore.lastError(for: team) {
                    Text(error).font(.caption).foregroundStyle(.red)
                } else {
                    Text("Spieldaten werden geladen …").font(.caption).foregroundStyle(.secondary)
                }
                if let updated = FavoritesStore.lastUpdated(for: team) {
                    Text("Aktualisiert \(updated.formatted(.dateTime.day().month(.defaultDigits).hour().minute()))"
                         + (FavoritesStore.lastError(for: team) == nil ? "" : " · letzter Abruf fehlgeschlagen"))
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func matchLine(_ match: TeamMatch) -> String {
        let versus = "\(match.isHome ? "vs." : "@") \(match.opponent)"
        switch match.status {
        case .finished:
            let sets = match.setScores.isEmpty ? "" : " (\(match.setScoresText))"
            return "Beendet \(match.setsText) \(versus) · \(match.dateText)\(sets)"
        case .live:
            return "LIVE · Satz \(match.currentSet) · \(match.setsText) \(versus)"
        default:
            return "\(match.statusTitle): \(versus) · \(match.dateText) · \(match.timeText)"
        }
    }

    // Actions ---------------------------------------------------------------------

    private func toggle(_ team: Team) {
        if let index = favorites.firstIndex(where: { $0.id == team.id }) {
            favorites.remove(at: index)
            FavoritesStore.saveTeams(favorites)
        } else {
            favorites.append(team)
            FavoritesStore.saveTeams(favorites)
            Task {
                await MatchService.refresh(team, force: true)
                statusTick += 1
            }
        }
    }

    private func refresh(force: Bool) async {
        refreshing = true
        await MatchService.refreshFavorites(force: force)
        refreshing = false
        statusTick += 1
    }
}

// MARK: - Browse leagues

struct LeagueListView: View {
    @Environment(\.palette) private var palette
    @Binding var favorites: [Team]
    let gender: TeamGender

    private var leagues: [Competition] {
        LeagueCatalog.all.filter { gender == .all || $0.gender == gender }
    }

    var body: some View {
        List(leagues) { league in
            NavigationLink {
                LeagueTeamsView(league: league, favorites: $favorites)
            } label: {
                Text(league.name)
            }
            .listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(ThemedBackground())
        .navigationTitle("Ligen")
        .toolbar(.visible, for: .navigationBar)
    }
}

struct LeagueTeamsView: View {
    @Environment(\.palette) private var palette
    let league: Competition
    @Binding var favorites: [Team]
    @State private var teams: [Team] = []
    @State private var loading = true
    @State private var error: String?

    var body: some View {
        List {
            Group {
            if loading {
                HStack { ProgressView(); Text("Lade Teams …") }
            } else if let error {
                Text(error).font(.footnote).foregroundStyle(.red)
            } else if teams.isEmpty {
                Text("Auf der Seite dieser Liga wurden keine Teams gefunden. Bitte unter „Datenquelle prüfen“ melden.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(teams) { team in
                Button { toggle(team) } label: {
                    HStack(spacing: 12) {
                        TeamBadge(team: team)
                        Text(team.name).font(.headline).foregroundStyle(palette.text)
                        Spacer()
                        Image(systemName: isFavorite(team) ? "heart.fill" : "heart").foregroundStyle(palette.primary)
                    }
                }
            }
            }
            .listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(ThemedBackground())
        .navigationTitle(league.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task {
            do { teams = try await TeamService.teams(in: league) }
            catch { self.error = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription }
            loading = false
        }
    }

    private func isFavorite(_ team: Team) -> Bool { favorites.contains { $0.id == team.id } }

    private func toggle(_ team: Team) {
        if let index = favorites.firstIndex(where: { $0.id == team.id }) {
            favorites.remove(at: index)
        } else {
            favorites.append(team)
            Task { await MatchService.refresh(team, force: true) }
        }
        FavoritesStore.saveTeams(favorites)
    }
}
