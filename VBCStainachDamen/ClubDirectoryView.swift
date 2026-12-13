import SwiftUI

/// Browse and search clubs, filter by state and category, and follow teams.
struct ClubDirectoryView: View {
    @Binding var favorites: [Team]
    @Environment(\.palette) private var palette

    @State private var query = ""
    @State private var state: AustrianState? = nil
    @State private var category: TeamGender = .all
    @State private var syncing = false
    @State private var progress = (done: 0, total: 0)
    @State private var syncMessage: String?
    @State private var tick = 0

    private var clubs: [Club] {
        ClubDirectoryService.clubs(query: query, state: state, gender: category)
    }

    var body: some View {
        List {
            Section {
                Picker("Kategorie", selection: $category) {
                    ForEach(TeamGender.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                Picker("Bundesland", selection: $state) {
                    Text("Alle Bundesländer").tag(AustrianState?.none)
                    ForEach(AustrianState.allCases.filter { $0 != .unknown }) { value in
                        Text(value.title).tag(AustrianState?.some(value))
                    }
                }
            }
            .listRowBackground(Color.clear)

            Section("Vereine (\(clubs.count))") {
                ForEach(clubs) { club in
                    NavigationLink {
                        ClubDetailView(club: club, favorites: $favorites, category: category)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(club.name).font(.headline)
                            let count = ClubDirectoryService.teams(of: club, gender: .all).count
                            Text("\(club.state.title) · \(count) \(count == 1 ? "Team" : "Teams")")
                                .font(.caption).foregroundStyle(palette.textSecondary)
                        }
                    }
                }
                if clubs.isEmpty {
                    Text("Keine Vereine gefunden. Das Verzeichnis wird aus den Wettbewerben auf volleynet.at aufgebaut: unten synchronisieren.")
                        .font(.footnote).foregroundStyle(palette.textSecondary)
                }
            }
            .listRowBackground(Color.clear)

            Section("Verzeichnis") {
                Button {
                    Task { await sync() }
                } label: {
                    HStack {
                        Label("Mit volleynet.at synchronisieren", systemImage: "arrow.triangle.2.circlepath")
                        if syncing { Spacer(); ProgressView() }
                    }
                }
                .disabled(syncing)
                if syncing {
                    Text("Wettbewerb \(progress.done) von \(progress.total) …")
                        .font(.caption).foregroundStyle(palette.textSecondary)
                }
                if let syncMessage {
                    Text(syncMessage).font(.caption).foregroundStyle(palette.textSecondary)
                }
                Text("Vereine werden aus den Teamnamen der ÖVV-Wettbewerbe abgeleitet (volleynet.at führt Teams, keine Vereinsliste). Bundesländer ohne regionale Wettbewerbe in der ÖVV-Navigation (z. B. Tirol, Kärnten, Burgenland) erscheinen nur, wenn ihre Teams in einem gelesenen Wettbewerb spielen.")
                    .font(.caption2).foregroundStyle(palette.textSecondary)
            }
            .listRowBackground(Color.clear)
        }
        .id(tick)
        .scrollContentBackground(.hidden)
        .background(ThemedBackground())
        .searchable(text: $query, prompt: "Verein suchen")
        .navigationTitle("Vereine")
        .toolbar(.visible, for: .navigationBar)
    }

    private func sync() async {
        syncing = true
        syncMessage = nil
        let failed = await ClubDirectoryService.sync { done, total in
            progress = (done, total)
        }
        syncing = false
        syncMessage = failed == 0
            ? "Synchronisiert: \(ClubDirectoryStore.all().count) Vereine, \(TeamIndexStore.all().count) Teams."
            : "\(failed) Wettbewerbe konnten nicht gelesen werden. Stand: \(ClubDirectoryStore.all().count) Vereine, \(TeamIndexStore.all().count) Teams."
        tick += 1
    }
}

struct ClubDetailView: View {
    let club: Club
    @Binding var favorites: [Team]
    @State var category: TeamGender
    @State private var followingClub = false
    @Environment(\.palette) private var palette

    private var teams: [Team] { ClubDirectoryService.teams(of: club, gender: category) }

    var body: some View {
        List {
            Section {
                Picker("Kategorie", selection: $category) {
                    ForEach(TeamGender.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.clear)
            Section("Teams") {
                ForEach(teams) { team in
                    Button { toggle(team) } label: {
                        HStack(spacing: 12) {
                            TeamBadge(team: team)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(team.name).font(.headline).foregroundStyle(palette.text)
                                Text(team.league).font(.caption).foregroundStyle(palette.textSecondary)
                            }
                            Spacer()
                            Image(systemName: isFavorite(team) ? "heart.fill" : "heart")
                                .foregroundStyle(palette.selection)
                        }
                    }
                }
                if teams.isEmpty {
                    Text("Keine Teams in dieser Kategorie.")
                        .font(.footnote).foregroundStyle(palette.textSecondary)
                }
            }
            .listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(ThemedBackground())
        .navigationTitle(club.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    followingClub = FavoritesService.toggle(.club, id: club.id)
                } label: {
                    Image(systemName: followingClub ? "heart.fill" : "heart")
                }
                .accessibilityLabel(followingClub ? "Verein nicht mehr folgen" : "Verein folgen")
            }
        }
        .onAppear { followingClub = FavoritesService.isFollowing(.club, id: club.id) }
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
