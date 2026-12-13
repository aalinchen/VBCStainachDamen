import Foundation

// MARK: - Competition (catalog entry) extended with the domain view

extension Competition {
    /// The association that runs the competition.
    var federation: Federation {
        FederationCatalog.federation(forCompetitionName: name)
    }

    var category: CompetitionCategory {
        CompetitionCategory.detect(in: name)
    }

    /// The catalog was read for one season. Competition IDs change every season.
    var seasonID: String {
        CompetitionService.catalogSeason.id
    }

    /// Name without the association prefix ("StVV - 2. Gebietsliga Damen" becomes "2. Gebietsliga Damen").
    var title: String {
        if let short = federation.shortName, federation.level == .regional, name.hasPrefix(short + " - ") {
            return String(name.dropFirst(short.count + 3))
        }
        return name
    }

    var provenance: Provenance {
        Provenance(dataSource: providerID, externalID: id, lastUpdated: nil, seasonID: seasonID,
                   dataAvailability: .partial, dataStatus: .unknown)
    }
}

// MARK: - Service

/// Browsing competitions and reading what the app can read about one: its teams (competition page) and its fixtures
/// (put together from the schedules of its teams). Standings and statistics are not available, see `RankingService`.
///
/// Requests are made only when a screen asks for them, one team page at a time with a pause in between, and the
/// result is kept on disk: opening a competition again costs nothing while the data is fresh.
enum CompetitionService {
    /// `LeagueCatalog` was read from volleynet.at for this season.
    static let catalogSeason = Season(startYear: 2026)
    static let teamsLifetime: TimeInterval = 24 * 3600
    static let fixturesLifetime: TimeInterval = 30 * 60
    /// Upper limit of team pages read for one fixture list (keeps the network load small).
    static let maxTeamsPerFixtureLoad = 30

    static var all: [Competition] {
        LeagueCatalog.all
    }

    static func competition(id: String) -> Competition? {
        all.first { $0.id == id }
    }

    static func filtered(query: String, federationID: String?, category: CompetitionCategory?, gender: TeamGender) -> [Competition] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return all.filter { competition in
            let federationMatches = federationID == nil || competition.federation.id == federationID
            let categoryMatches = category == nil || competition.category == category
            let genderMatches = gender == .all || competition.gender == gender
            let textMatches = text.isEmpty || competition.name.localizedCaseInsensitiveContains(text)
            return federationMatches && categoryMatches && genderMatches && textMatches
        }
    }

    struct FederationGroup: Identifiable {
        let federation: Federation
        let competitions: [Competition]
        var id: String { federation.id }
    }

    /// Competitions grouped by association: ÖVV first, then the regional associations.
    static func grouped(_ list: [Competition]) -> [FederationGroup] {
        var groups: [FederationGroup] = []
        for federation in FederationCatalog.all {
            let items = list.filter { $0.federation.id == federation.id }
            if !items.isEmpty {
                groups.append(FederationGroup(federation: federation, competitions: items))
            }
        }
        return groups
    }

    // Stored snapshots ----------------------------------------------------------------

    private static func fileName(_ competitionID: String) -> String {
        "competition-" + competitionID
    }

    static func storedSnapshot(for competition: Competition) -> CompetitionSnapshot {
        if let stored = FileStore.load(CompetitionSnapshot.self, name: fileName(competition.id)) {
            return stored
        }
        return CompetitionSnapshot(competitionID: competition.id, seasonID: catalogSeason.id)
    }

    static func isStale(_ date: Date?, lifetime: TimeInterval, now: Date = Date()) -> Bool {
        guard let date else { return true }
        return now.timeIntervalSince(date) > lifetime
    }

    // Teams ---------------------------------------------------------------------------

    /// The teams of a competition. Uses the stored list while it is fresh, otherwise reads the competition page.
    static func loadTeams(for competition: Competition, force: Bool = false) async -> CompetitionSnapshot {
        var snapshot = storedSnapshot(for: competition)
        if !force, !snapshot.entries.isEmpty, !isStale(snapshot.teamsFetchedAt, lifetime: teamsLifetime) {
            return snapshot
        }
        do {
            let teams = try await TeamService.teams(in: competition)
            let entries = teams.map { CompetitionEntry(teamID: $0.id, teamName: $0.name) }
            snapshot.entries = entries.sorted { $0.teamName.localizedCaseInsensitiveCompare($1.teamName) == .orderedAscending }
            snapshot.teamsFetchedAt = Date()
            snapshot.lastError = nil
        } catch {
            if Task.isCancelled { return snapshot }
            snapshot.lastError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
        FileStore.save(snapshot, name: fileName(competition.id))
        return snapshot
    }

    // What the app already knows ------------------------------------------------------

    /// Teams the app knows for this competition from other pages (followed teams, league tables on team pages): those
    /// whose league text names the competition. Read from the local index, no network, nothing is guessed. Shown when
    /// the competition page itself delivers no team list.
    static func knownTeams(in competition: Competition) -> [CompetitionEntry] {
        var entries: [CompetitionEntry] = []
        var seen = Set<String>()
        let candidates = TeamIndexStore.all() + FavoritesStore.loadTeams()
        for team in candidates {
            if seen.contains(team.id) { continue }
            let fits = CompetitionMatching.rowFits(rowText: team.league, competitionName: competition.name,
                                                   competitionTitle: competition.title)
            if !fits { continue }
            seen.insert(team.id)
            entries.append(CompetitionEntry(teamID: team.id, teamName: team.name))
        }
        return entries.sorted { $0.teamName.localizedCaseInsensitiveCompare($1.teamName) == .orderedAscending }
    }

    /// Upcoming matches of the teams the user follows that belong to this competition, read from the stored schedules of
    /// those teams (no network). The competition text of the schedule row decides, as in `loadFixtures`.
    static func followedMatches(in competition: Competition) -> [Match] {
        let now = Date()
        let cutoff = now.addingTimeInterval(-3 * 3600)
        var merged: [String: Match] = [:]
        for team in FavoritesStore.loadTeams() {
            guard let feed = MatchCache.feed(for: team.id) else { continue }
            for item in feed.upcoming {
                if item.date <= cutoff { continue }
                let fits = CompetitionMatching.rowFits(rowText: item.competition, competitionName: competition.name,
                                                       competitionTitle: competition.title)
                if !fits { continue }
                var match = item.asNeutralMatch(team: team, lastUpdated: feed.fetchedAt, now: now)
                match.competitionID = competition.id
                if merged[match.id] == nil {
                    merged[match.id] = match
                }
            }
        }
        return merged.values.sorted { $0.date < $1.date }
    }

    // Fixtures ------------------------------------------------------------------------

    /// Puts the fixture list of a competition together from the schedules of its teams. Every match appears in the
    /// schedule of both teams, so matches are merged by their ID. Only upcoming matches are listed: the schedule pages
    /// do not carry results. A match counts as part of the competition when the competition text of its schedule row
    /// names the competition (see `CompetitionMatching`); the other rows (cup matches, for example) are left out.
    static func loadFixtures(for competition: Competition, force: Bool = false,
                             onProgress: @escaping @MainActor (Int, Int) -> Void) async -> CompetitionSnapshot {
        var snapshot = await loadTeams(for: competition, force: false)
        if !force, !snapshot.fixtures.isEmpty, !isStale(snapshot.fixturesFetchedAt, lifetime: fixturesLifetime) {
            return snapshot
        }

        let index = Dictionary(TeamIndexStore.all().map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
        var teams: [Team] = []
        for entry in snapshot.entries {
            if let team = index[entry.teamID], team.volleynetTeamID != nil { teams.append(team) }
        }
        let limited = Array(teams.prefix(maxTeamsPerFixtureLoad))
        let entryNames = snapshot.entries.map { $0.teamName }

        var merged: [String: Match] = [:]
        var failures = 0
        var leftOut = 0
        let started = Date()

        for (position, team) in limited.enumerated() {
            if Task.isCancelled { return snapshot }
            await onProgress(position, limited.count)
            do {
                let provider = DataProviders.provider(for: team)
                let matches = try await provider.upcomingMatches(for: team)
                for teamMatch in matches {
                    let belongs = CompetitionMatching.belongs(
                        rowText: teamMatch.competition,
                        competitionName: competition.name,
                        competitionTitle: competition.title,
                        opponent: teamMatch.opponent,
                        competitionTeamNames: entryNames
                    )
                    if !belongs {
                        leftOut += 1
                        continue
                    }
                    var match = teamMatch.asNeutralMatch(team: team, lastUpdated: started, now: started)
                    match.competitionID = competition.id
                    if var existing = merged[match.id] {
                        if existing.homeTeamID == nil { existing.homeTeamID = match.homeTeamID }
                        if existing.awayTeamID == nil { existing.awayTeamID = match.awayTeamID }
                        merged[match.id] = existing
                    } else {
                        merged[match.id] = match
                    }
                }
            } catch {
                failures += 1
            }
            try? await Task.sleep(nanoseconds: 400_000_000)
        }
        await onProgress(limited.count, limited.count)
        if Task.isCancelled { return snapshot }

        if !limited.isEmpty && failures == limited.count {
            // Nothing could be read: keep the old list and report the problem.
            snapshot.lastError = "Die Spielpläne konnten nicht gelesen werden."
        } else {
            snapshot.fixtures = merged.values.sorted { $0.date < $1.date }
            snapshot.fixturesFetchedAt = started
            var notes: [String] = []
            if failures > 0 {
                notes.append(String(failures) + " von " + String(limited.count) + " Spielplänen konnten nicht gelesen werden.")
            }
            if teams.count > limited.count {
                notes.append("Es wurden nur die ersten " + String(limited.count) + " von " + String(teams.count) + " Teams gelesen.")
            }
            if snapshot.fixtures.isEmpty && leftOut > 0 {
                notes.append(String(leftOut) + " Spiele konnten diesem Wettbewerb nicht eindeutig zugeordnet werden und werden nicht angezeigt.")
            }
            snapshot.lastError = notes.isEmpty ? nil : notes.joined(separator: " ")
        }
        FileStore.save(snapshot, name: fileName(competition.id))
        return snapshot
    }
}
