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

/// Start page: an overview of everything. Live or next match, key numbers, the coming week, my teams, latest
/// results and shortcuts. It does not assume any club: the user picks clubs and teams first.
struct HomeView: View {
    @Environment(\.palette) private var palette
    @Environment(\.switchTab) private var switchTab
    @State private var favorites: [Team] = FavoritesStore.loadTeams()
    @State private var competitions: [Competition] = FavoritesService.competitions()
    @State private var syncing = false
    @State private var progress = (done: 0, total: 0)
    @State private var tick = 0

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        header.reveal(0)
                        if favorites.isEmpty {
                            onboarding.reveal(0.1)
                        } else {
                            dashboard
                        }
                        footer.reveal(0.7)
                    }
                    .padding(.horizontal)
                    .padding(.top)
                    .padding(.bottom, 24)
                }
                .refreshable {
                    await MatchService.refreshFavorites(force: true)
                    tick += 1
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                favorites = FavoritesStore.loadTeams()
                competitions = FavoritesService.competitions()
                tick += 1
            }
            .task {
                await MatchService.refreshFavorites()
                tick += 1
            }
        }
        .tint(palette.primary)
    }

    // Data ---------------------------------------------------------------------------

    private var items: [GameItem] {
        let _ = tick
        return GameItem.all(for: favorites)
    }

    /// Live match first, otherwise the soonest upcoming one, otherwise any known match.
    private var heroEntry: (team: Team, match: TeamMatch)? {
        let _ = tick
        let pairs = favorites.compactMap { team in
            FavoritesStore.match(for: team).map { (team: team, match: $0) }
        }
        if let live = pairs.first(where: { $0.match.status == .live }) { return live }
        let cutoff = Date.now.addingTimeInterval(-3 * 3600)
        let upcoming = pairs
            .filter { $0.match.status == .upcoming && $0.match.date > cutoff }
            .sorted { $0.match.date < $1.match.date }
        return upcoming.first ?? pairs.first
    }

    private var futureItems: [GameItem] {
        items
            .filter { $0.match.status == .upcoming && $0.match.date > .now }
            .sorted { $0.match.date < $1.match.date }
    }

    /// The next matches without the one shown in the hero card.
    private var upNext: [GameItem] {
        let hero = heroEntry
        let others = futureItems.filter { item in
            !(item.team.id == hero?.team.id && item.match.date == hero?.match.date)
        }
        return Array(others.prefix(6))
    }

    private var weekCount: Int {
        let limit = Date.now.addingTimeInterval(7 * 24 * 3600)
        return futureItems.filter { $0.match.date <= limit }.count
    }

    private var recentResults: [GameItem] {
        let finished = items.filter { $0.match.status == .finished }
        return Array(finished.sorted { $0.match.date > $1.match.date }.prefix(3))
    }

    private var record: (wins: Int, losses: Int) {
        let finished = items.filter { $0.match.status == .finished }
        let wins = finished.filter { $0.match.setsFor > $0.match.setsAgainst }.count
        return (wins, finished.count - wins)
    }

    private var lastUpdated: Date? {
        let _ = tick
        return favorites.compactMap { FavoritesStore.lastUpdated(for: $0) }.max()
    }

    // Header -------------------------------------------------------------------------

    private var greeting: String {
        switch Calendar.current.component(.hour, from: .now) {
        case 5..<11: return "Guten Morgen"
        case 11..<18: return "Hallo"
        default: return "Guten Abend"
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(greeting).font(.subheadline.weight(.semibold)).foregroundStyle(palette.textSecondary)
                Text("VolleyPulse").font(.system(size: 38, weight: .heavy, design: .rounded))
            }
            Spacer()
            ZStack {
                PulseRing(color: palette.primary, size: 58)
                ZStack {
                    Color.clear.glassCard(cornerRadius: 29)
                    Image(systemName: "volleyball.fill")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(palette.primary)
                }
                .frame(width: 58, height: 58)
            }
            .frame(width: 70, height: 70)
        }
    }

    // Dashboard ----------------------------------------------------------------------

    @ViewBuilder
    private var dashboard: some View {
        if let hero = heroEntry {
            heroCard(team: hero.team, match: hero.match).reveal(0.1)
        }
        statsRow.reveal(0.2)
        if !upNext.isEmpty { upNextStrip.reveal(0.3) }
        teamsStrip.reveal(0.4)
        if !competitions.isEmpty { competitionsStrip.reveal(0.45) }
        if !recentResults.isEmpty { resultsSection.reveal(0.5) }
        discover.reveal(0.6)
    }

    private func heroCard(team: Team, match: TeamMatch) -> some View {
        NavigationLink {
            TeamDetailView(team: team)
        } label: {
            ScoreboardCard(team: team, match: match)
        }
        .buttonStyle(.plain)
    }

    private var statsRow: some View {
        let result = record
        return HStack(spacing: 12) {
            StatTile(value: "\(favorites.count)", label: favorites.count == 1 ? "Team" : "Teams",
                     symbol: "person.3.fill", tint: palette.primary)
            StatTile(value: "\(weekCount)", label: "Spiele in 7 Tagen",
                     symbol: "calendar", tint: palette.primary)
            StatTile(value: "\(result.wins):\(result.losses)", label: "Letzte Spiele (S:N)",
                     symbol: "trophy.fill", tint: palette.primary)
        }
    }

    private var upNextStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "ALS NÄCHSTES")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(upNext) { item in
                        NavigationLink {
                            TeamDetailView(team: item.team)
                        } label: {
                            TicketCard(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    private var teamsStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "MEINE TEAMS")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(favorites) { team in
                        NavigationLink {
                            TeamDetailView(team: team)
                        } label: {
                            TeamTile(team: team)
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        switchTab(.discover)
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "plus.circle.fill").font(.largeTitle).foregroundStyle(palette.primary)
                            Text("Team hinzufügen").font(.footnote.weight(.semibold))
                        }
                        .frame(width: 130, height: 150)
                        .glassCard(cornerRadius: 26)
                    }
                    .buttonStyle(.plain)
                }
            }
            .scrollClipDisabled()
        }
    }

    private var competitionsStrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "MEINE WETTBEWERBE")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(competitions) { competition in
                        NavigationLink {
                            CompetitionDetailView(competition: competition)
                        } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                ZStack {
                                    Circle().fill(palette.primary.opacity(0.18)).frame(width: 38, height: 38)
                                    Image(systemName: competition.category.symbol)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(palette.primary)
                                }
                                Spacer(minLength: 0)
                                Text(competition.title).font(.subheadline.weight(.bold)).lineLimit(2)
                                Text(competition.federation.shortName ?? competition.federation.name)
                                    .font(.caption)
                                    .foregroundStyle(palette.textSecondary)
                                    .lineLimit(1)
                            }
                            .padding(14)
                            .frame(width: 170, height: 130, alignment: .topLeading)
                            .glassCard(cornerRadius: 24)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "LETZTE ERGEBNISSE")
            ForEach(recentResults) { item in
                NavigationLink {
                    TeamDetailView(team: item.team)
                } label: {
                    MatchRow(item: item, showSets: true)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var discover: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "ENTDECKEN")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                Button { switchTab(.discover) } label: {
                    tile("Teams und Vereine", "Suchen und folgen", "magnifyingglass")
                }
                Button { switchTab(.competitions) } label: {
                    tile("Wettbewerbe", "Ligen, Cups, Spielpläne", "trophy.fill")
                }
                Button {
                    UserDefaults.standard.set(FavoritesHubView.Segment.games.rawValue, forKey: FavoritesHubView.segmentKey)
                    switchTab(.favorites)
                } label: {
                    tile("Alle Spiele", "Kommend und Ergebnisse", "sportscourt.fill")
                }
                Button {
                    UserDefaults.standard.set(FavoritesHubView.Segment.overview.rawValue, forKey: FavoritesHubView.segmentKey)
                    switchTab(.favorites)
                } label: {
                    tile("Favoriten", "Teams, Vereine, Wettbewerbe", "heart.fill")
                }
                NavigationLink { AppearanceSettingsView() } label: {
                    tile("Darstellung", "Design, Hell/Dunkel, Glas", "paintpalette.fill")
                }
                NavigationLink { SourcesView() } label: {
                    tile("Datenquellen", "Quellen und Rechte", "checkmark.shield.fill")
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func tile(_ title: String, _ subtitle: String, _ symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [palette.primary, palette.secondary],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 42, height: 42)
                Image(systemName: symbol).font(.system(size: 18, weight: .semibold)).foregroundStyle(palette.onPrimary)
            }
            Text(title).font(.headline)
            Text(subtitle).font(.caption).foregroundStyle(palette.textSecondary).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassCard(cornerRadius: 22)
    }

    @ViewBuilder
    private var footer: some View {
        if let lastUpdated {
            Text("Daten von volleynet.at · aktualisiert \(lastUpdated.formatted(.dateTime.day().month(.defaultDigits).hour().minute()))")
                .font(.caption2)
                .foregroundStyle(palette.textSecondary)
                .frame(maxWidth: .infinity)
        }
    }

    // First start --------------------------------------------------------------------

    private var onboarding: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("FÜR ALLE VOLLEYBALL-FANS")
                    .font(.caption.weight(.heavy)).tracking(1.4).foregroundStyle(palette.accent)
                Text("Bleib am Ball.").font(.system(size: 34, weight: .heavy, design: .rounded))
                Text("Such dein Lieblingsteam, folge ihm und behalte Spiele, Ergebnisse und Widgets immer im Blick.")
                    .font(.subheadline).foregroundStyle(palette.textSecondary)
            }
            HStack(spacing: 10) {
                stepCard("magnifyingglass", "Team suchen")
                stepCard("heart", "Folgen")
                stepCard("sportscourt", "Spiele im Blick")
            }
            Button {
                switchTab(.discover)
            } label: {
                Label("Lieblingsteam finden", systemImage: "magnifyingglass")
                    .font(.headline)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(palette.primary, in: Capsule())
                    .foregroundStyle(palette.onPrimary)
            }
            Button {
                Task { await loadDirectory() }
            } label: {
                HStack(spacing: 6) {
                    Label("Verzeichnis laden", systemImage: "arrow.triangle.2.circlepath")
                    if syncing { ProgressView() }
                }
                .font(.footnote.weight(.semibold))
            }
            .disabled(syncing)
            if syncing {
                Text("Wettbewerb \(progress.done) von \(progress.total) …")
                    .font(.caption).foregroundStyle(palette.textSecondary)
            }
        }
        .buttonStyle(.plain)
        .padding(20)
        .glassCard(cornerRadius: 30)
    }

    private func stepCard(_ symbol: String, _ title: String) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().fill(palette.primary.opacity(0.18)).frame(width: 42, height: 42)
                Image(systemName: symbol).font(.system(size: 18, weight: .semibold)).foregroundStyle(palette.primary)
            }
            Text(title).font(.caption.weight(.semibold)).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .glassCard(cornerRadius: 18)
    }

    private func loadDirectory() async {
        syncing = true
        _ = await ClubDirectoryService.sync { done, total in progress = (done, total) }
        syncing = false
    }
}
