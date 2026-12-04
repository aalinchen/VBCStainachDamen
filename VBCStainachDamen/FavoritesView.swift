import SwiftUI

struct FavoritesView: View {
    @State private var favorites: [Team] = FavoritesStore.loadTeams()
    @State private var query = ""

    private var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var results: [Team] {
        let all = FavoritesStore.catalog()
        guard !trimmedQuery.isEmpty else { return all }
        return all.filter {
            $0.name.localizedCaseInsensitiveContains(trimmedQuery) ||
            $0.league.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    private var canAddCustom: Bool {
        !trimmedQuery.isEmpty && !FavoritesStore.catalog().contains {
            $0.name.compare(trimmedQuery, options: .caseInsensitive) == .orderedSame
        }
    }

    var body: some View {
        List {
            Section("Meine Favoriten") {
                if favorites.isEmpty {
                    Text("Noch keine Favoriten. Suche unten nach einem Team und tippe auf das Herz.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(favorites) { team in
                    HStack(spacing: 12) {
                        TeamBadge(team: team)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(team.name).font(.headline)
                            Text(team.league).font(.caption).foregroundStyle(.secondary)
                        }
                    }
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

            Section("Teams suchen") {
                ForEach(results) { team in
                    Button { toggle(team) } label: {
                        HStack(spacing: 12) {
                            TeamBadge(team: team)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(team.name).font(.headline).foregroundStyle(Theme.ink)
                                Text(team.league).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: isFavorite(team) ? "heart.fill" : "heart")
                                .foregroundStyle(Theme.pink)
                        }
                    }
                }
                if canAddCustom {
                    Button {
                        let team = FavoritesStore.addCustomTeam(name: trimmedQuery)
                        toggle(team)
                        query = ""
                    } label: {
                        Label("„\(trimmedQuery)“ als Team hinzufügen", systemImage: "plus.circle.fill")
                    }
                }
                Text("Eine automatische Suche in allen österreichischen Teams folgt, sobald die ÖVV-Datenquelle angebunden ist.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.backgroundGradient.ignoresSafeArea())
        .searchable(text: $query, prompt: "Team suchen")
        .navigationTitle("Favoriten")
        .toolbar(.visible, for: .navigationBar)
        .toolbar { EditButton() }
        .tint(Theme.pink)
    }

    private func isFavorite(_ team: Team) -> Bool {
        favorites.contains { $0.id == team.id }
    }

    private func toggle(_ team: Team) {
        if let index = favorites.firstIndex(where: { $0.id == team.id }) {
            favorites.remove(at: index)
        } else {
            favorites.append(team)
        }
        FavoritesStore.saveTeams(favorites)
    }
}
