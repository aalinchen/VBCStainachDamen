import SwiftUI

// MARK: - Competitions tab

/// All competitions of the season, grouped by association. Searchable and filterable by category, association and
/// men's/women's. The catalogue comes from the volleynet.at navigation; states without competitions there are listed
/// as "Noch nicht integriert".
struct CompetitionsView: View {
    @Environment(\.palette) private var palette
    @State private var query = ""
    @State private var category: CompetitionCategory? = nil
    @State private var federationID: String? = nil
    @State private var gender: TeamGender = .all
    @State private var followed: [Competition] = FavoritesService.competitions()

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var filtered: [Competition] {
        CompetitionService.filtered(query: trimmed, federationID: federationID, category: category, gender: gender)
    }

    private var groups: [CompetitionService.FederationGroup] {
        CompetitionService.grouped(filtered)
    }

    private var presentFederations: [Federation] {
        CompetitionService.grouped(CompetitionService.all).map { $0.federation }
    }

    private var presentCategories: [CompetitionCategory] {
        let used = Set(CompetitionService.all.map { $0.category })
        return CompetitionCategory.allCases.filter { used.contains($0) }
    }

    private var isFiltering: Bool {
        !trimmed.isEmpty || category != nil || federationID != nil || gender != .all
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AuroraBackground()
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        if !followed.isEmpty, !isFiltering { followedSection }
                        filters
                        if groups.isEmpty {
                            Text("Keine Wettbewerbe gefunden.")
                                .font(.footnote)
                                .foregroundStyle(palette.textSecondary)
                        }
                        ForEach(groups) { group in
                            groupSection(group)
                        }
                        if !isFiltering { missingFederations }
                        sourceNote
                    }
                    .padding()
                }
            }
            .navigationTitle("Wettbewerbe")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Liga, Cup oder Verband suchen")
            .onAppear { followed = FavoritesService.competitions() }
        }
        .tint(palette.primary)
    }

    // Followed ---------------------------------------------------------------------

    private var followedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "MEINE WETTBEWERBE (\(followed.count))")
            ForEach(followed) { competition in
                row(competition)
            }
        }
    }

    // Filters ----------------------------------------------------------------------

    private var filters: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TeamGender.allCases) { option in
                    Button { gender = option } label: {
                        FilterChip(title: option.title, selected: gender == option)
                    }
                    .buttonStyle(.plain)
                }
                Menu {
                    Button("Alle Verbände") { federationID = nil }
                    ForEach(presentFederations) { federation in
                        Button(federation.displayName) { federationID = federation.id }
                    }
                } label: {
                    FilterChip(title: selectedFederationTitle, symbol: "flag", selected: federationID != nil)
                }
                Menu {
                    Button("Alle Arten") { category = nil }
                    ForEach(presentCategories) { option in
                        Button(option.title) { category = option }
                    }
                } label: {
                    FilterChip(title: category?.title ?? "Art", symbol: "line.3.horizontal.decrease", selected: category != nil)
                }
            }
        }
        .scrollClipDisabled()
    }

    private var selectedFederationTitle: String {
        guard let federationID, let federation = FederationCatalog.federation(id: federationID) else { return "Verband" }
        return federation.shortName ?? federation.name
    }

    // Groups -----------------------------------------------------------------------

    private func groupSection(_ group: CompetitionService.FederationGroup) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: group.federation.displayName.uppercased(), trailing: String(group.competitions.count))
            ForEach(group.competitions) { competition in
                row(competition)
            }
        }
    }

    private func row(_ competition: Competition) -> some View {
        NavigationLink {
            CompetitionDetailView(competition: competition)
        } label: {
            CompetitionRowLabel(competition: competition, followed: followed.contains(where: { $0.id == competition.id }))
        }
        .buttonStyle(.plain)
    }

    // States without a source ---------------------------------------------------------

    private var missingFederations: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "NOCH NICHT INTEGRIERT")
            VStack(alignment: .leading, spacing: 8) {
                ForEach(FederationCatalog.withoutSource) { federation in
                    HStack(spacing: 10) {
                        Image(systemName: "hourglass").foregroundStyle(palette.textSecondary)
                        Text(federation.name).font(.subheadline.weight(.semibold))
                        Spacer(minLength: 0)
                    }
                }
                Text(SourceCatalog.regional.termsNote)
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .glassCard(cornerRadius: 22)
        }
    }

    private var sourceNote: some View {
        ProvenanceFooter(
            source: SourceCatalog.volleynet.name,
            updated: nil,
            note: "Katalog der Saison " + CompetitionService.catalogSeason.title
                + ". Wettbewerbs-IDs ändern sich jede Saison, die Liste muss dann erneuert werden."
        )
    }
}

// MARK: - Row of a competition

/// Compact glass row: icon of the kind, name, "Liga · Damen · StVV", heart when followed. Used by the Wettbewerbe tab and by the
/// search of the Entdecken tab.
struct CompetitionRowLabel: View {
    let competition: Competition
    var followed: Bool = false
    @Environment(\.palette) private var palette

    private var subtitle: String {
        var parts: [String] = [competition.category.title]
        if competition.gender != .all { parts.append(competition.gender.title) }
        parts.append(competition.federation.shortName ?? competition.federation.name)
        return parts.joined(separator: " · ")
    }

    var body: some View {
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
                Text(subtitle).font(.caption).foregroundStyle(palette.textSecondary).lineLimit(1)
            }
            Spacer(minLength: 0)
            if followed {
                Image(systemName: "heart.fill").font(.footnote).foregroundStyle(palette.primary)
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(palette.textSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .glassCard(cornerRadius: 18)
    }
}

// MARK: - Competition page

struct CompetitionDetailView: View {
    let competition: Competition
    @Environment(\.palette) private var palette
    @State private var snapshot: CompetitionSnapshot
    @State private var following: Bool
    @State private var teamIndex: [String: Team] = [:]
    @State private var knownEntries: [CompetitionEntry] = []
    @State private var followedMatches: [Match] = []
    @State private var loadingTeams = false
    @State private var loadingFixtures = false
    @State private var progress = (done: 0, total: 0)
    @State private var fixtureTask: Task<Void, Never>? = nil
    @State private var visibleFixtures = 20

    init(competition: Competition) {
        self.competition = competition
        _snapshot = State(initialValue: CompetitionService.storedSnapshot(for: competition))
        _following = State(initialValue: FavoritesService.isFollowing(.competition, id: competition.id))
    }

    private var upcomingFixtures: [Match] {
        let cutoff = Date().addingTimeInterval(-3 * 3600)
        return snapshot.fixtures.filter { $0.date > cutoff }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                banner
                teamsSection
                fixturesSection
                section("TABELLE") {
                    UnavailableCard(capability: .standings, title: "Tabelle", symbol: "list.number")
                }
                section("STATISTIK") {
                    UnavailableCard(capability: .teamStatistics, title: "Statistiken", symbol: "chart.bar.fill")
                }
                ProvenanceFooter(source: competition.providerID == "volleynet" ? SourceCatalog.volleynet.name : competition.providerID,
                                 updated: snapshot.teamsFetchedAt,
                                 note: "Saison " + competition.seasonID)
            }
            .padding()
        }
        .background(ThemedBackground())
        .navigationTitle(competition.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .task { await loadTeams(force: false) }
        .onDisappear { fixtureTask?.cancel() }
    }

    // Banner ------------------------------------------------------------------------

    /// "ÖVV · Nachwuchs · Damen": the short name of the association keeps the line on one row.
    private var bannerSubtitle: String {
        var parts: [String] = [competition.federation.shortName ?? competition.federation.name, competition.category.title]
        if competition.gender != .all {
            parts.append(competition.gender.title)
        }
        return parts.joined(separator: " · ")
    }

    private var banner: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(.white.opacity(0.18))
                Circle().strokeBorder(.white.opacity(0.55), lineWidth: 1.5)
                Image(systemName: competition.category.symbol)
                    .font(.system(size: 26, weight: .semibold))
            }
            .frame(width: 64, height: 64)
            VStack(alignment: .leading, spacing: 4) {
                Text(competition.title)
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .lineLimit(3)
                    .minimumScaleFactor(0.8)
                Text(bannerSubtitle)
                    .font(.subheadline.weight(.semibold))
                    .opacity(0.85)
                    .lineLimit(2)
                Text("Saison " + CompetitionService.catalogSeason.title)
                    .font(.caption.weight(.semibold))
                    .opacity(0.75)
            }
            Spacer(minLength: 0)
            Button {
                following = FavoritesService.toggle(.competition, id: competition.id)
            } label: {
                Image(systemName: following ? "heart.fill" : "heart")
                    .font(.title3.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(.white.opacity(0.2), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(following ? "Nicht mehr folgen" : "Folgen")
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .foregroundStyle(.white)
        .background(HeroBackground(glow: 260))
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: palette.heroStart.opacity(0.3), radius: 18, y: 10)
    }

    // Teams -------------------------------------------------------------------------

    private var teamsSection: some View {
        section("TEAMS" + (snapshot.entries.isEmpty ? "" : " (\(snapshot.entries.count))")) {
            if loadingTeams, snapshot.entries.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Teams werden geladen …").font(.footnote).foregroundStyle(palette.textSecondary)
                }
            } else if snapshot.entries.isEmpty {
                emptyTeams
            } else {
                ForEach(snapshot.entries) { entry in
                    teamRow(entry)
                }
            }
        }
    }

    /// No teams from the competition page. Says why as far as the app knows, lists the teams it knows from other pages
    /// and offers the structure report.
    private var emptyTeams: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(snapshot.lastError ?? "Die App findet auf der Wettbewerbsseite keine Team-Links. Entweder hat die Seite keine Teamliste (bei Cup- und Turnierseiten möglich) oder ihr Aufbau ist der App noch nicht bekannt. Es werden keine Teams geraten.")
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if !knownEntries.isEmpty {
                Text("Bekannte Teams (aus deinen Favoriten und früheren Abrufen)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                ForEach(knownEntries) { entry in
                    teamRow(entry)
                }
            }
            Button {
                Task { await loadTeams(force: true) }
            } label: {
                Label("Erneut laden", systemImage: "arrow.clockwise").font(.subheadline.weight(.semibold))
            }
            NavigationLink {
                PageStructureView(path: "/levels/" + competition.id)
            } label: {
                Label("Seitenaufbau prüfen", systemImage: "stethoscope").font(.subheadline.weight(.semibold))
            }
        }
    }

    private func teamRow(_ entry: CompetitionEntry) -> some View {
        let team = resolvedTeam(entry)
        return NavigationLink {
            TeamDetailView(team: team)
        } label: {
            HStack(spacing: 12) {
                ScoreBadge(name: entry.teamName, size: 38, onGlass: true)
                Text(entry.teamName).font(.subheadline.weight(.bold)).lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(palette.textSecondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .glassCard(cornerRadius: 18)
        }
        .buttonStyle(.plain)
    }

    /// The team from the index, or one rebuilt from the entry (the ID of a volleynet team holds its number).
    private func resolvedTeam(_ entry: CompetitionEntry) -> Team {
        if let known = teamIndex[entry.teamID] { return known }
        var volleynetID: String? = nil
        if let parsed = EntityID(rawValue: entry.teamID), parsed.kind == .team, parsed.source == "volleynet" {
            volleynetID = parsed.external
        }
        return Team(id: entry.teamID, name: entry.teamName, league: competition.name, volleynetTeamID: volleynetID)
    }

    @MainActor
    private func loadTeams(force: Bool) async {
        loadingTeams = true
        snapshot = await CompetitionService.loadTeams(for: competition, force: force)
        var index: [String: Team] = [:]
        for team in TeamIndexStore.all() { index[team.id] = team }
        teamIndex = index
        knownEntries = snapshot.entries.isEmpty ? CompetitionService.knownTeams(in: competition) : []
        followedMatches = CompetitionService.followedMatches(in: competition)
        loadingTeams = false
    }

    // Fixtures ----------------------------------------------------------------------

    private var fixturesSection: some View {
        section("SPIELPLAN") {
            if snapshot.fixtures.isEmpty {
                Text("Der Spielplan eines Wettbewerbs wird aus den Spielplänen seiner Teams zusammengesetzt. Das liest eine Seite pro Team und passiert nur, wenn du es auslöst.")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if upcomingFixtures.isEmpty {
                Text("Keine kommenden Spiele im geladenen Spielplan.")
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            } else {
                ForEach(upcomingFixtures.prefix(visibleFixtures)) { match in
                    FixtureRow(match: match)
                }
                if upcomingFixtures.count > visibleFixtures {
                    Button {
                        visibleFixtures += 20
                    } label: {
                        Text("Weitere Spiele anzeigen (\(upcomingFixtures.count - visibleFixtures))")
                            .font(.subheadline.weight(.semibold))
                    }
                }
            }

            if snapshot.fixtures.isEmpty, !followedMatches.isEmpty {
                Text("Spiele deiner Favoriten in diesem Wettbewerb")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                ForEach(followedMatches.prefix(10)) { match in
                    FixtureRow(match: match)
                }
            }

            fixtureButton

            if let error = snapshot.lastError, !snapshot.fixtures.isEmpty || snapshot.fixturesFetchedAt != nil {
                Text(error).font(.caption).foregroundStyle(palette.textSecondary)
            }
            Text("Nur kommende Spiele: Die Spielpläne enthalten keine Ergebnisse.")
                .font(.caption2)
                .foregroundStyle(palette.textSecondary)
            if let fetched = snapshot.fixturesFetchedAt {
                Text("Spielplan geladen " + fetched.formatted(.dateTime.day().month(.defaultDigits).hour().minute()))
                    .font(.caption2)
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private var fixtureButton: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                startFixtureLoad()
            } label: {
                HStack(spacing: 8) {
                    Label(snapshot.fixtures.isEmpty ? "Spielplan laden" : "Spielplan aktualisieren",
                          systemImage: "arrow.triangle.2.circlepath")
                    if loadingFixtures { ProgressView() }
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(palette.primary, in: Capsule())
                .foregroundStyle(palette.onPrimary)
            }
            .buttonStyle(.plain)
            .disabled(loadingFixtures || snapshot.entries.isEmpty)
            if loadingFixtures {
                Text("Team \(min(progress.done + 1, max(progress.total, 1))) von \(progress.total) …")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }

    private func startFixtureLoad() {
        loadingFixtures = true
        progress = (0, 0)
        fixtureTask = Task { @MainActor in
            let result = await CompetitionService.loadFixtures(for: competition, force: true) { done, total in
                progress = (done, total)
            }
            snapshot = result
            visibleFixtures = 20
            loadingFixtures = false
        }
    }

    // Helper ------------------------------------------------------------------------

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: title)
            content()
        }
    }
}

// MARK: - Fixture row (neutral match)

/// One match of a competition, with home and away team in neutral order.
struct FixtureRow: View {
    let match: Match
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(palette.primary)
                .frame(width: 5)
            VStack(spacing: 0) {
                Text(match.date.formatted(.dateTime.day()))
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                Text(match.date.formatted(.dateTime.month(.abbreviated)).uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(palette.textSecondary)
            }
            .frame(width: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(match.homeTeamName).font(.subheadline.weight(.bold)).lineLimit(1)
                Text("gegen " + match.awayTeamName).font(.caption.weight(.semibold)).lineLimit(1)
                Text(detailLine).font(.caption).foregroundStyle(palette.textSecondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 4) {
                Text(match.date.formatted(.dateTime.hour().minute()))
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                if match.state == .soon || match.state == .postponed {
                    Text(match.state.title).font(.caption2.weight(.bold)).foregroundStyle(palette.accent)
                }
            }
        }
        .padding(12)
        .glassCard(cornerRadius: 18)
        .accessibilityElement(children: .combine)
    }

    private var detailLine: String {
        let day = match.date.formatted(.dateTime.weekday(.abbreviated))
        return [day, match.venue].filter { !$0.isEmpty }.joined(separator: " · ")
    }
}
