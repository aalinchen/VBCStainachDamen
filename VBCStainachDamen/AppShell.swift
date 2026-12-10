import SwiftUI

// MARK: - Tab bar

/// Root of the app: Start, Spiele, Teams, Mehr. On iOS 26 the tab bar is drawn as Liquid Glass by the system.
struct AppShell: View {
    @Environment(\.palette) private var palette

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Start", systemImage: "house.fill") }
            GamesView()
                .tabItem { Label("Spiele", systemImage: "sportscourt.fill") }
            TeamsHubView()
                .tabItem { Label("Teams", systemImage: "person.3.fill") }
            MoreView()
                .tabItem { Label("Mehr", systemImage: "ellipsis.circle.fill") }
        }
        .tint(palette.primary)
    }
}

/// The club directory needs a binding to the favourites; this host owns it.
struct ClubDirectoryHost: View {
    @State private var favorites: [Team] = FavoritesStore.loadTeams()

    var body: some View {
        ClubDirectoryView(favorites: $favorites)
    }
}

// MARK: - Games tab

struct GamesView: View {
    enum Filter: String, CaseIterable, Identifiable {
        case all = "Alle"
        case upcoming = "Kommend"
        case results = "Ergebnisse"

        var id: String { rawValue }
    }

    @Environment(\.palette) private var palette
    @State private var favorites: [Team] = FavoritesStore.loadTeams()
    @State private var filter: Filter = .all
    @State private var tick = 0

    private var items: [GameItem] {
        let _ = tick
        return GameItem.all(for: favorites)
    }

    private var live: [GameItem] {
        items.filter { $0.match.status == .live }
    }

    private var upcoming: [GameItem] {
        items
            .filter { $0.match.status == .upcoming || $0.match.status == .postponed }
            .sorted { $0.match.date < $1.match.date }
    }

    private var results: [GameItem] {
        items
            .filter { $0.match.status == .finished }
            .sorted { $0.match.date > $1.match.date }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ThemedBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        ScreenTitle(title: "Spiele", subtitle: "Alle deine Teams")
                        if favorites.isEmpty {
                            emptyState
                        } else {
                            Picker("Filter", selection: $filter) {
                                ForEach(Filter.allCases) { option in
                                    Text(option.rawValue).tag(option)
                                }
                            }
                            .pickerStyle(.segmented)

                            if filter != .results, !live.isEmpty { group("LIVE", live) }
                            if filter != .results, !upcoming.isEmpty { group("KOMMEND", upcoming) }
                            if filter != .upcoming, !results.isEmpty { group("ERGEBNISSE", results, showSets: true) }
                            if items.isEmpty {
                                Text("Noch keine Spieldaten geladen. Zum Aktualisieren nach unten ziehen.")
                                    .font(.footnote)
                                    .foregroundStyle(palette.textSecondary)
                            }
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
            .onAppear {
                favorites = FavoritesStore.loadTeams()
                tick += 1
            }
            .task {
                await MatchService.refreshFavorites()
                tick += 1
            }
        }
        .tint(palette.primary)
    }

    private func group(_ title: String, _ list: [GameItem], showSets: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(palette.textSecondary)
            ForEach(list) { item in
                NavigationLink {
                    TeamDetailView(team: item.team)
                } label: {
                    MatchRow(item: item, showSets: showSets)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Noch keine Teams").font(.headline)
            Text("Folge einem Team, dann erscheinen hier alle Spiele und Ergebnisse.")
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
            NavigationLink {
                ClubDirectoryHost()
            } label: {
                Label("Verein finden", systemImage: "building.2.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(palette.primary, in: Capsule())
                    .foregroundStyle(palette.onPrimary)
            }
        }
        .padding(18)
        .glassCard(cornerRadius: 24)
    }
}

// MARK: - Teams tab

struct TeamsHubView: View {
    @Environment(\.palette) private var palette
    @State private var favorites: [Team] = FavoritesStore.loadTeams()
    @State private var tick = 0

    private var subtitle: String {
        favorites.count == 1 ? "Du folgst 1 Team" : "Du folgst \(favorites.count) Teams"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ThemedBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ScreenTitle(title: "Teams", subtitle: subtitle)
                        if favorites.isEmpty {
                            Text("Du folgst noch keinem Team. Such deinen Verein und tippe bei einem Team auf das Herz.")
                                .font(.subheadline)
                                .foregroundStyle(palette.textSecondary)
                        } else {
                            ForEach(favorites) { team in
                                NavigationLink {
                                    TeamDetailView(team: team)
                                } label: {
                                    teamBanner(team)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        actions
                    }
                    .padding()
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                favorites = FavoritesStore.loadTeams()
                tick += 1
            }
        }
        .tint(palette.primary)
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

    private var actions: some View {
        VStack(spacing: 10) {
            NavigationLink {
                ClubDirectoryHost()
            } label: {
                actionRow("Team hinzufügen", "plus.circle.fill")
            }
            NavigationLink {
                FavoritesView()
            } label: {
                actionRow("Suchen und sortieren", "arrow.up.arrow.down.circle.fill")
            }
        }
        .buttonStyle(.plain)
        .padding(.top, 6)
    }

    private func actionRow(_ title: String, _ symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.title3).foregroundStyle(palette.primary)
            Text(title).font(.subheadline.weight(.semibold))
            Spacer()
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(palette.textSecondary)
        }
        .padding(14)
        .glassCard(cornerRadius: 18)
    }
}

// MARK: - More tab

struct MoreView: View {
    @Environment(\.palette) private var palette

    var body: some View {
        NavigationStack {
            List {
                Section {
                    link("Vereine", "Nach Bundesland und Kategorie", "building.2.fill") { ClubDirectoryHost() }
                    link("Favoriten", "Folgen, suchen, sortieren", "heart.fill") { FavoritesView() }
                }
                Section {
                    link("Darstellung", "Design, Hell/Dunkel, Glas", "paintpalette.fill") { AppearanceSettingsView() }
                    link("Datenquelle", "Abruf prüfen", "antenna.radiowaves.left.and.right") { DataSourceView() }
                }
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("VolleyPulse").font(.footnote.weight(.bold))
                        Text("Spielpläne und Ergebnisse stammen von den öffentlichen Seiten von volleynet.at. Live-Stände gibt es erst mit einer autorisierten Quelle.")
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                    .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ThemedBackground())
            .navigationTitle("Mehr")
        }
        .tint(palette.primary)
    }

    private func link<Destination: View>(_ title: String, _ subtitle: String, _ symbol: String,
                                         @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink(destination: destination()) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(LinearGradient(colors: [palette.primary, palette.secondary],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 36, height: 36)
                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.onPrimary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold))
                    Text(subtitle).font(.caption).foregroundStyle(palette.textSecondary)
                }
            }
            .padding(.vertical, 2)
        }
        .listRowBackground(palette.card.opacity(0.55))
    }
}
