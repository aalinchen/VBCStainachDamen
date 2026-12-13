import SwiftUI

// MARK: - Tab bar

/// Root of the app: Start, Entdecken, Wettbewerbe, Favoriten, Profil. On iOS 26 the tab bar is drawn as Liquid Glass
/// by the system. The intro animation plays once per cold start on top of it.
/// The matches of the followed teams (formerly the "Spiele" tab) are the second view of the Favoriten tab.
struct AppShell: View {
    @Environment(\.palette) private var palette
    @State private var selection: AppTab = .home
    @State private var showSplash = true

    var body: some View {
        ZStack {
            TabView(selection: $selection) {
                HomeView()
                    .tabItem { Label("Start", systemImage: "house.fill") }
                    .tag(AppTab.home)
                TeamsHubView()
                    .tabItem { Label("Entdecken", systemImage: "magnifyingglass") }
                    .tag(AppTab.discover)
                CompetitionsView()
                    .tabItem { Label("Wettbewerbe", systemImage: "trophy.fill") }
                    .tag(AppTab.competitions)
                FavoritesHubView()
                    .tabItem { Label("Favoriten", systemImage: "heart.fill") }
                    .tag(AppTab.favorites)
                ProfileView()
                    .tabItem { Label("Profil", systemImage: "person.crop.circle.fill") }
                    .tag(AppTab.profile)
            }
            .tint(palette.primary)
            .environment(\.switchTab, { selection = $0 })
            .environment(\.introFinished, !showSplash)

            if showSplash {
                LaunchSplashView { showSplash = false }
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
    }
}

/// The club directory needs a binding to the favourites; this host owns it.
struct ClubDirectoryHost: View {
    @State private var favorites: [Team] = FavoritesStore.loadTeams()

    var body: some View {
        ClubDirectoryView(favorites: $favorites)
    }
}

// MARK: - Games (second view of the Favoriten tab)

struct GamesView: View {
    enum Filter: String, CaseIterable, Identifiable {
        case all = "Alle"
        case upcoming = "Kommend"
        case results = "Ergebnisse"

        var id: String { rawValue }
    }

    /// True when the view sits inside another screen (the Favoriten tab): it then draws only its content, the host
    /// provides the title, background, scrolling and pull-to-refresh.
    var embedded: Bool = false
    /// Changes when the host has refreshed, so that the list is read again.
    var refreshTick: Int = 0

    @Environment(\.palette) private var palette
    @State private var favorites: [Team] = FavoritesStore.loadTeams()
    @State private var filter: Filter = .all
    @State private var tick = 0

    private var items: [GameItem] {
        let _ = tick + refreshTick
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
        if embedded {
            content
                .onAppear { reload() }
                .task { await refreshQuietly() }
        } else {
            standalone
        }
    }

    private var standalone: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        ScreenTitle(title: "Spiele", subtitle: "Alle deine Teams")
                        content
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
            .task { await refreshQuietly() }
        }
        .tint(palette.primary)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 18) {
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
    }

    private func reload() {
        favorites = FavoritesStore.loadTeams()
        tick += 1
    }

    private func refreshQuietly() async {
        await MatchService.refreshFavorites()
        tick += 1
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

// MARK: - Profile tab

/// Profil: clubs, favourites, appearance, data sources and rights. What used to be the "Mehr" tab.
struct ProfileView: View {
    @Environment(\.palette) private var palette

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "Version " + version + " (" + build + ")"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    link("Vereine", "Nach Bundesland und Kategorie", "building.2.fill") { ClubDirectoryHost() }
                    link("Favoriten verwalten", "Folgen, suchen, sortieren", "heart.fill") { FavoritesView() }
                }
                Section {
                    link("Darstellung", "Design, Hell/Dunkel, Glas", "paintpalette.fill") { AppearanceSettingsView() }
                }
                Section {
                    link("Datenquellen & Rechte", "Quellen, Nutzungsbedingungen, Umfang", "checkmark.shield.fill") { SourcesView() }
                    link("Datenquelle prüfen", "Abruf prüfen", "antenna.radiowaves.left.and.right") { DataSourceView() }
                }
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("VolleyPulse").font(.footnote.weight(.bold))
                        Text("Spielpläne stammen von den öffentlichen Seiten von volleynet.at. Deren Nutzungsbedingungen für den automatischen Abruf sind nicht geklärt, die Freigabe steht aus. Live-Stände gibt es erst mit einer autorisierten Quelle. Was keine geprüfte Quelle hat, ist als „Noch nicht integriert“ gekennzeichnet.")
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                        Text(versionText)
                            .font(.caption2)
                            .foregroundStyle(palette.textSecondary)
                    }
                    .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ThemedBackground())
            .navigationTitle("Profil")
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
