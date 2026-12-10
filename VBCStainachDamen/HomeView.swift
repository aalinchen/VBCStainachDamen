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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var favorites: [Team] = FavoritesStore.loadTeams()
    @State private var syncing = false
    @State private var progress = (done: 0, total: 0)
    @State private var tick = 0
    @State private var drift = false
    @State private var pulse = false

    var body: some View {
        NavigationStack {
            ZStack {
                ThemedBackground()
                backdrop
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        header
                        if favorites.isEmpty { onboarding } else { content }
                        discover
                    }
                    .padding()
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                favorites = FavoritesStore.loadTeams()
                startAnimations()
            }
            .task {
                await MatchService.refreshFavorites()
                tick += 1
            }
        }
        .tint(palette.primary)
    }

    // Atmosphere -------------------------------------------------------------------

    /// Two soft colour blobs in the theme colours drift behind the glass cards, so the glass has something to refract.
    private var backdrop: some View {
        ZStack {
            Circle().fill(palette.primary.opacity(0.28)).frame(width: 300, height: 300).blur(radius: 70)
                .offset(x: drift ? -110 : 90, y: drift ? -260 : -170)
            Circle().fill(palette.secondary.opacity(0.30)).frame(width: 260, height: 260).blur(radius: 70)
                .offset(x: drift ? 120 : -80, y: drift ? 120 : 220)
        }
        .allowsHitTesting(false)
        .ignoresSafeArea()
    }

    private func startAnimations() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 10).repeatForever(autoreverses: true)) { drift = true }
        withAnimation(.easeOut(duration: 2).repeatForever(autoreverses: false)) { pulse = true }
    }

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
                Circle().strokeBorder(palette.primary.opacity(0.4), lineWidth: 2)
                    .frame(width: 58, height: 58)
                    .scaleEffect(pulse ? 1.45 : 1.0)
                    .opacity(pulse ? 0 : 0.9)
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
        .padding(.top, 6)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text).font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(palette.textSecondary)
    }

    // First start ------------------------------------------------------------------

    private var onboarding: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Wo spielst du?").font(.system(size: 32, weight: .heavy, design: .rounded))
                Text("Such deinen Verein, folge deinen Teams und lass dir Spiele, Ergebnisse und Widgets automatisch anzeigen.")
                    .font(.subheadline).foregroundStyle(palette.textSecondary)
            }
            HStack(spacing: 10) {
                stepCard("magnifyingglass", "Verein finden")
                stepCard("heart", "Team folgen")
                stepCard("rectangle.on.rectangle", "Widget wählen")
            }
            NavigationLink { ClubDirectoryView(favorites: $favorites) } label: {
                Label("Verein finden", systemImage: "building.2.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(palette.primary, in: Capsule())
                    .foregroundStyle(palette.onPrimary)
            }
            HStack {
                NavigationLink { FavoritesView() } label: {
                    Label("Team suchen", systemImage: "magnifyingglass").font(.footnote.weight(.semibold))
                }
                Spacer()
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
            }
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

    // With followed teams -----------------------------------------------------------

    /// Live match first, otherwise the soonest upcoming one, otherwise any known match.
    private var heroEntry: (team: Team, match: TeamMatch)? {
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

    @ViewBuilder
    private var content: some View {
        if let hero = heroEntry { heroCard(team: hero.team, match: hero.match) }
        teamsCarousel
    }

    private func heroLabel(_ match: TeamMatch) -> String {
        switch match.status {
        case .live: return "LIVE JETZT"
        case .upcoming: return "DEIN NÄCHSTES SPIEL"
        case .finished: return "LETZTES ERGEBNIS"
        case .postponed: return "VERSCHOBEN"
        }
    }

    private func heroCard(team: Team, match: TeamMatch) -> some View {
        let opponent = Team(id: "", name: match.opponent, league: "", volleynetTeamID: nil)
        return NavigationLink { TeamDetailView(team: team) } label: {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text(heroLabel(match)).font(.caption.weight(.bold)).tracking(1.4).foregroundStyle(palette.accent)
                    Spacer()
                    if match.status == .live { Circle().fill(Color.green).frame(width: 8, height: 8) }
                }
                HStack(alignment: .center) {
                    VStack(spacing: 8) {
                        TeamBadge(team: team, size: 60)
                        Text(team.name).font(.footnote.weight(.bold)).multilineTextAlignment(.center).lineLimit(2)
                    }
                    .frame(maxWidth: .infinity)
                    heroCenter(match)
                    VStack(spacing: 8) {
                        TeamBadge(team: opponent, size: 60, tint: palette.secondary)
                        Text(match.opponent).font(.footnote.weight(.bold)).multilineTextAlignment(.center).lineLimit(2)
                    }
                    .frame(maxWidth: .infinity)
                }
                LinearGradient(colors: [palette.border.opacity(0), palette.border, palette.border.opacity(0)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(height: 1)
                HStack {
                    Label("\(match.dateText) · \(match.timeText)", systemImage: "calendar")
                        .font(.callout.weight(.semibold))
                    Spacer()
                    if match.status == .upcoming, match.date > .now {
                        (Text("in ") + Text(match.date, style: .relative))
                            .font(.footnote.weight(.semibold)).foregroundStyle(palette.accent)
                    }
                }
                if !match.venue.isEmpty {
                    Label(match.venue, systemImage: "mappin.and.ellipse")
                        .font(.footnote).foregroundStyle(palette.textSecondary).lineLimit(1)
                }
            }
            .padding(20)
            .glassCard(cornerRadius: 30)
        }
        .buttonStyle(.plain)
        .id(tick)
    }

    @ViewBuilder
    private func heroCenter(_ match: TeamMatch) -> some View {
        switch match.status {
        case .upcoming, .postponed:
            Text("VS").font(.system(size: 30, weight: .black, design: .rounded)).foregroundStyle(palette.accent)
        default:
            VStack(spacing: 2) {
                Text(match.setsText).font(.system(size: 36, weight: .heavy, design: .rounded)).monospacedDigit()
                if match.status == .live {
                    Text("Satz \(match.currentSet)").font(.caption.weight(.bold)).foregroundStyle(palette.accent)
                }
            }
        }
    }

    private var teamsCarousel: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("MEINE TEAMS")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(favorites) { team in
                        NavigationLink { TeamDetailView(team: team) } label: { teamCard(team) }
                            .buttonStyle(.plain)
                    }
                    NavigationLink { ClubDirectoryView(favorites: $favorites) } label: { addCard }
                        .buttonStyle(.plain)
                }
            }
            .scrollClipDisabled()
        }
        .id(tick)
    }

    private func teamCard(_ team: Team) -> some View {
        let match = FavoritesStore.match(for: team)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                TeamBadge(team: team, size: 44)
                Spacer()
                if match?.status == .live { Circle().fill(Color.green).frame(width: 8, height: 8) }
            }
            Text(team.name).font(.headline).lineLimit(2)
            Text(match?.summaryLine ?? (FavoritesStore.lastError(for: team) ?? "Spieldaten werden geladen …"))
                .font(.caption).foregroundStyle(palette.textSecondary).lineLimit(3)
        }
        .padding(14)
        .frame(width: 200, height: 150, alignment: .topLeading)
        .glassCard(cornerRadius: 22)
    }

    private var addCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "plus.circle.fill").font(.largeTitle).foregroundStyle(palette.primary)
            Text("Team hinzufügen").font(.footnote.weight(.semibold))
        }
        .frame(width: 130, height: 150)
        .glassCard(cornerRadius: 22)
    }

    // Discover ------------------------------------------------------------------------

    private var discover: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("ENTDECKEN")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                tile("Vereine", "Nach Bundesland und Kategorie", "building.2.fill") {
                    ClubDirectoryView(favorites: $favorites)
                }
                tile("Favoriten", "Teams folgen und sortieren", "heart.fill") {
                    FavoritesView()
                }
                tile("Darstellung", "Design, Hell/Dunkel, Glas", "paintpalette.fill") {
                    AppearanceSettingsView()
                }
                tile("Datenquelle", "Abruf prüfen", "antenna.radiowaves.left.and.right") {
                    DataSourceView()
                }
            }
        }
    }

    private func tile<Destination: View>(_ title: String, _ subtitle: String, _ symbol: String,
                                         @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink(destination: destination()) {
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
