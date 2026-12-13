import SwiftUI

/// Favourites tab: everything the user follows in one place (teams, clubs, competitions) and, as a second view, all
/// matches of the followed teams. Players and tournaments appear as "Noch nicht integriert" until a source exists.
struct FavoritesHubView: View {
    enum Segment: String, CaseIterable, Identifiable {
        case overview
        case games

        var id: String { rawValue }

        var title: String {
            switch self {
            case .overview: return "Übersicht"
            case .games: return "Spiele"
            }
        }
    }

    /// Key of the selected segment. Other screens can set it before they switch to this tab.
    static let segmentKey = "favorites.segment"

    @Environment(\.palette) private var palette
    @Environment(\.switchTab) private var switchTab
    @AppStorage(FavoritesHubView.segmentKey) private var segmentRaw = Segment.overview.rawValue
    @State private var teams: [Team] = FavoritesStore.loadTeams()
    @State private var clubs: [Club] = FavoritesService.clubs()
    @State private var competitions: [Competition] = FavoritesService.competitions()
    @State private var tick = 0

    private var segment: Segment {
        Segment(rawValue: segmentRaw) ?? .overview
    }

    private var subtitle: String {
        var parts: [String] = []
        if !teams.isEmpty { parts.append(teams.count == 1 ? "1 Team" : "\(teams.count) Teams") }
        if !clubs.isEmpty { parts.append(clubs.count == 1 ? "1 Verein" : "\(clubs.count) Vereine") }
        if !competitions.isEmpty { parts.append(competitions.count == 1 ? "1 Wettbewerb" : "\(competitions.count) Wettbewerbe") }
        return parts.isEmpty ? "Was dir wichtig ist" : parts.joined(separator: " · ")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        HStack(alignment: .bottom) {
                            ScreenTitle(title: "Favoriten", subtitle: subtitle)
                            NavigationLink {
                                FavoritesView()
                            } label: {
                                Label("Verwalten", systemImage: "slider.horizontal.3")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .glassCard(cornerRadius: 16)
                            }
                            .buttonStyle(.plain)
                        }
                        Picker("Ansicht", selection: $segmentRaw) {
                            ForEach(Segment.allCases) { option in
                                Text(option.title).tag(option.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)

                        if segment == .games {
                            GamesView(embedded: true, refreshTick: tick)
                        } else {
                            overview
                        }
                    }
                    .padding()
                }
                .refreshable {
                    await MatchService.refreshFavorites(force: true)
                    tick += 1
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { reload() }
        }
        .tint(palette.primary)
    }

    private func reload() {
        teams = FavoritesStore.loadTeams()
        clubs = FavoritesService.clubs()
        competitions = FavoritesService.competitions()
        tick += 1
    }

    // Overview ----------------------------------------------------------------------

    @ViewBuilder
    private var overview: some View {
        if teams.isEmpty && clubs.isEmpty && competitions.isEmpty {
            emptyCard
        }
        if !teams.isEmpty { teamsSection }
        if !clubs.isEmpty { clubsSection }
        if !competitions.isEmpty { competitionsSection }
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "SPIELER:INNEN")
            UnavailableCard(capability: .rosters, title: "Spieler:innen folgen", symbol: "person.fill")
        }
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "TURNIERE")
            UnavailableCard(capability: .beachTournaments, title: "Turniere folgen", symbol: "flag.checkered")
        }
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Noch keine Favoriten").font(.headline)
            Text("Folge Teams, Vereinen und Wettbewerben, dann erscheinen sie hier.")
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
            Button {
                switchTab(.discover)
            } label: {
                Label("Teams und Vereine entdecken", systemImage: "magnifyingglass")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(palette.primary, in: Capsule())
                    .foregroundStyle(palette.onPrimary)
            }
            .buttonStyle(.plain)
            Button {
                switchTab(.competitions)
            } label: {
                Label("Wettbewerbe ansehen", systemImage: "trophy.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .glassCard(cornerRadius: 24)
    }

    // Teams -------------------------------------------------------------------------

    private var teamsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: teams.count == 1 ? "MEIN TEAM" : "MEINE TEAMS (\(teams.count))")
            ForEach(teams) { team in
                teamRow(team)
            }
        }
    }

    private func teamRow(_ team: Team) -> some View {
        let _ = tick
        let match = FavoritesStore.match(for: team)
        let line = match?.summaryLine ?? (FavoritesStore.lastError(for: team) ?? "Spieldaten werden geladen …")
        return NavigationLink {
            TeamDetailView(team: team)
        } label: {
            HStack(spacing: 12) {
                ScoreBadge(name: team.name, size: 42, onGlass: true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(team.name).font(.subheadline.weight(.bold)).lineLimit(1)
                    Text(line).font(.caption).foregroundStyle(palette.textSecondary).lineLimit(2)
                }
                Spacer(minLength: 0)
                if match?.status == .live { LivePulseDot() }
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(palette.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassCard(cornerRadius: 18)
        }
        .buttonStyle(.plain)
    }

    // Clubs -------------------------------------------------------------------------

    private var clubsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: clubs.count == 1 ? "MEIN VEREIN" : "MEINE VEREINE (\(clubs.count))")
            ForEach(clubs) { club in
                clubRow(club)
            }
        }
    }

    private func clubRow(_ club: Club) -> some View {
        let count = ClubDirectoryService.teams(of: club, gender: .all).count
        return NavigationLink {
            ClubDetailView(club: club, favorites: $teams, category: .all)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.primary)
                    Image(systemName: "building.2.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.onPrimary)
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
        .buttonStyle(.plain)
    }

    // Competitions ------------------------------------------------------------------

    private var competitionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: competitions.count == 1 ? "MEIN WETTBEWERB" : "MEINE WETTBEWERBE (\(competitions.count))")
            ForEach(competitions) { competition in
                competitionRow(competition)
            }
        }
    }

    private func competitionRow(_ competition: Competition) -> some View {
        NavigationLink {
            CompetitionDetailView(competition: competition)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous).fill(palette.primary)
                    Image(systemName: competition.category.symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.onPrimary)
                }
                .frame(width: 42, height: 42)
                VStack(alignment: .leading, spacing: 2) {
                    Text(competition.title).font(.subheadline.weight(.bold)).lineLimit(2)
                    Text(competition.federation.shortName ?? competition.federation.name)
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
        .buttonStyle(.plain)
    }
}
