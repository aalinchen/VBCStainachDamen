import SwiftUI

enum FollowActions {
    /// Follows or unfollows a team, saves the list for the widgets and loads the team's matches.
    static func toggle(_ team: Team, in favorites: inout [Team]) {
        if let index = favorites.firstIndex(where: { $0.id == team.id }) {
            favorites.remove(at: index)
        } else {
            favorites.append(team)
            Task { await MatchService.refresh(team, force: true) }
        }
        FavoritesStore.saveTeams(favorites)
    }
}

/// Teams tab: my teams, search over teams and clubs, filters for category and state, directory sync.
struct TeamsHubView: View {
    enum Scope: String, CaseIterable, Identifiable {
        case all = "Alle"
        case teams = "Teams"
        case clubs = "Vereine"
        case players = "Spieler"

        var id: String { rawValue }
    }

    @Environment(\.palette) private var palette
    @State private var favorites: [Team] = FavoritesStore.loadTeams()
    @State private var query = ""
    @State private var scope: Scope = .all
    @State private var category: TeamGender = .all
    @State private var state: AustrianState? = nil
    @State private var syncing = false
    @State private var progress = (done: 0, total: 0)
    @State private var tick = 0

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isSearching: Bool { !trimmed.isEmpty }
    private var directoryIsEmpty: Bool { TeamIndexStore.all().count <= Team.builtIn.count }

    private var teamResults: [Team] {
        let _ = tick
        return TeamService.search(trimmed, gender: category).filter { team in
            guard let state else { return true }
            return AustrianState.from(competition: team.league) == state
        }
    }

    private var clubResults: [Club] {
        let _ = tick
        return ClubDirectoryService.clubs(query: trimmed, state: state, gender: category)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        if !isSearching, !favorites.isEmpty { myTeams }
                        filters
                        if directoryIsEmpty { directoryCard }
                        if scope == .players {
                            playersCard
                        } else {
                            if scope == .all || scope == .teams { teamsSection }
                            if scope == .all || scope == .clubs { clubsSection }
                        }
                    }
                    .padding()
                }
            }
            .navigationTitle("Teams")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Team, Verein oder Spieler suchen")
            .searchScopes($scope) {
                ForEach(Scope.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .onChange(of: query) {
                // The scope picker only exists while searching, so leave "Spieler" etc. when the search is cleared.
                if trimmed.isEmpty { scope = .all }
            }
            .onAppear {
                favorites = FavoritesStore.loadTeams()
                tick += 1
            }
        }
        .tint(palette.primary)
    }

    // My teams -----------------------------------------------------------------------

    private var myTeams: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionHeader(title: favorites.count == 1 ? "MEIN TEAM" : "MEINE TEAMS (\(favorites.count))")
                NavigationLink {
                    FavoritesView()
                } label: {
                    Text("Sortieren").font(.caption.weight(.semibold)).foregroundStyle(palette.accent)
                }
            }
            ForEach(favorites) { team in
                NavigationLink {
                    TeamDetailView(team: team)
                } label: {
                    teamBanner(team)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func teamBanner(_ team: Team) -> some View {
        let color = team.teamColor
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        let _ = tick
        return HStack(spacing: 14) {
            ScoreBadge(name: team.name, size: 54)
            VStack(alignment: .leading, spacing: 3) {
                Text(team.name).font(.headline).lineLimit(1)
                Text(FavoritesStore.match(for: team)?.summaryLine ?? "Spieldaten werden geladen …")
                    .font(.caption)
                    .opacity(0.85)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).opacity(0.7)
        }
        .padding(16)
        .foregroundStyle(.white)
        .background(
            ZStack {
                LinearGradient(colors: [color, color.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
                LinearGradient(colors: [.black.opacity(0.0), .black.opacity(0.3)], startPoint: .top, endPoint: .bottom)
            }
        )
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.25), lineWidth: 1))
        .shadow(color: color.opacity(0.25), radius: 14, y: 8)
    }

    // Filters ------------------------------------------------------------------------

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TeamGender.allCases) { option in
                    chip(option.title, selected: category == option) { category = option }
                }
                Menu {
                    Button("Alle Bundesländer") { state = nil }
                    ForEach(AustrianState.allCases.filter { $0 != .unknown }) { value in
                        Button(value.title) { state = value }
                    }
                } label: {
                    chipLabel(state?.title ?? "Bundesland", selected: state != nil, symbol: "map")
                }
            }
        }
        .scrollClipDisabled()
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            chipLabel(title, selected: selected, symbol: nil)
        }
        .buttonStyle(.plain)
    }

    private func chipLabel(_ title: String, selected: Bool, symbol: String?) -> some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol) }
            Text(title)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(selected ? palette.primary : palette.card.opacity(0.6), in: Capsule())
        .overlay(Capsule().strokeBorder(palette.border.opacity(selected ? 0 : 0.8), lineWidth: 0.5))
        .foregroundStyle(selected ? palette.onPrimary : palette.text)
    }

    // Teams --------------------------------------------------------------------------

    private var teamsSection: some View {
        let list = teamResults
        let limit = isSearching ? 60 : 30
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: isSearching ? "TEAMS (\(list.count))" : "TEAMS ENTDECKEN")
            if list.isEmpty {
                Text("Keine Teams gefunden.").font(.footnote).foregroundStyle(palette.textSecondary)
            }
            ForEach(list.prefix(limit)) { team in
                teamRow(team)
            }
            if list.count > limit {
                Text("… und \(list.count - limit) weitere. Verfeinere die Suche oder den Filter.")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private func teamRow(_ team: Team) -> some View {
        let followed = favorites.contains { $0.id == team.id }
        let color = team.teamColor
        return HStack(spacing: 12) {
            NavigationLink {
                TeamDetailView(team: team)
            } label: {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(LinearGradient(colors: [color, color.opacity(0.6)],
                                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                        Text(team.initials)
                            .font(.system(size: 14, weight: .heavy, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 42, height: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(team.name).font(.subheadline.weight(.bold)).lineLimit(1)
                        Text(team.league).font(.caption).foregroundStyle(palette.textSecondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
            }
            .buttonStyle(.plain)
            Button {
                FollowActions.toggle(team, in: &favorites)
            } label: {
                Image(systemName: followed ? "heart.fill" : "heart")
                    .font(.title3)
                    .foregroundStyle(followed ? palette.primary : palette.textSecondary)
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(followed ? "Nicht mehr folgen" : "Folgen")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .glassCard(cornerRadius: 18)
    }

    // Clubs --------------------------------------------------------------------------

    private var clubsSection: some View {
        let list = clubResults
        let limit = isSearching ? 40 : 12
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: isSearching ? "VEREINE (\(list.count))" : "VEREINE")
            if list.isEmpty {
                Text("Keine Vereine gefunden.").font(.footnote).foregroundStyle(palette.textSecondary)
            }
            ForEach(list.prefix(limit)) { club in
                NavigationLink {
                    ClubDetailView(club: club, favorites: $favorites, category: category)
                } label: {
                    clubRow(club)
                }
                .buttonStyle(.plain)
            }
            if !isSearching, list.count > limit {
                NavigationLink {
                    ClubDirectoryView(favorites: $favorites)
                } label: {
                    HStack {
                        Text("Alle Vereine (\(list.count))").font(.subheadline.weight(.semibold))
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.bold))
                    }
                    .padding(14)
                    .glassCard(cornerRadius: 18)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func clubRow(_ club: Club) -> some View {
        let color = TeamPalette.color(for: club.name)
        let count = ClubDirectoryService.teams(of: club, gender: .all).count
        return HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [color, color.opacity(0.6)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "building.2.fill").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
            }
            .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(club.name).font(.subheadline.weight(.bold)).lineLimit(1)
                Text("\(club.state.title) · \(count) \(count == 1 ? "Team" : "Teams")")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(palette.textSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .glassCard(cornerRadius: 18)
    }

    // Players ------------------------------------------------------------------------

    private var playersCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: "person.crop.circle.badge.questionmark")
                .font(.system(size: 34))
                .foregroundStyle(palette.primary)
            Text("Spielersuche").font(.headline)
            Text("Für Spielerinnen und Spieler ist noch keine Datenquelle angebunden. Sobald eine geprüfte Quelle Kader liefert, erscheinen sie hier und auf den Team-Seiten.")
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .glassCard(cornerRadius: 24)
    }

    // Directory ----------------------------------------------------------------------

    private var directoryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Verzeichnis noch leer").font(.headline)
            Text("Lade die Teams und Vereine von volleynet.at, damit Suche und Filter etwas finden. Das liest rund 50 Wettbewerbe nacheinander und dauert eine Weile.")
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
            Button {
                Task { await syncDirectory() }
            } label: {
                HStack(spacing: 8) {
                    Label("Verzeichnis laden", systemImage: "arrow.triangle.2.circlepath")
                    if syncing { ProgressView() }
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(palette.primary, in: Capsule())
                .foregroundStyle(palette.onPrimary)
            }
            .buttonStyle(.plain)
            .disabled(syncing)
            if syncing {
                Text("Wettbewerb \(progress.done) von \(progress.total) …")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(18)
        .glassCard(cornerRadius: 24)
    }

    private func syncDirectory() async {
        syncing = true
        _ = await ClubDirectoryService.sync { done, total in progress = (done, total) }
        syncing = false
        tick += 1
    }
}
