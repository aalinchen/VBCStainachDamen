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
        if !upNext.isEmpty { upNextSection }
        teamsCarousel
    }

    private func heroCard(team: Team, match: TeamMatch) -> some View {
        NavigationLink {
            TeamDetailView(team: team)
        } label: {
            ScoreboardCard(team: team, match: match)
        }
        .buttonStyle(.plain)
        .id(tick)
    }

    /// The next few matches of all followed teams, without the one shown in the hero card.
    private var upNext: [GameItem] {
        let hero = heroEntry
        let all = GameItem.all(for: favorites)
        let future = all.filter { $0.match.status == .upcoming && $0.match.date > .now }
        let others = future.filter { item in
            !(item.team.id == hero?.team.id && item.match.date == hero?.match.date)
        }
        return Array(others.sorted { $0.match.date < $1.match.date }.prefix(3))
    }

    @ViewBuilder
    private var upNextSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("ALS NÄCHSTES")
            ForEach(upNext) { item in
                NavigationLink {
                    TeamDetailView(team: item.team)
                } label: {
                    MatchRow(item: item)
                }
                .buttonStyle(.plain)
            }
        }
        .id(tick)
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
                TeamBadge(team: team, size: 44, tint: team.teamColor)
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
}
