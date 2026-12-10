import SwiftUI

/// Team page: banner in the team colour, scoreboard for the current match, last result and the fixture list.
struct TeamDetailView: View {
    let team: Team
    @Environment(\.palette) private var palette
    @State private var feed: TeamFeed?
    @State private var following = false

    var body: some View {
        let spotlight = FavoritesStore.match(for: team)
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                banner

                if let spotlight {
                    ScoreboardCard(team: team, match: spotlight)
                }

                if let result = feed?.lastResult, result != spotlight {
                    section("LETZTES ERGEBNIS") {
                        MatchRow(item: GameItem(team: team, match: result), showSets: true)
                    }
                }

                section("SPIELPLAN") {
                    let rest = (feed?.upcoming ?? []).filter { $0 != spotlight }
                    if rest.isEmpty {
                        Text(feed?.lastError ?? "Keine weiteren Spiele geplant oder noch nicht geladen.")
                            .font(.footnote)
                            .foregroundStyle(palette.textSecondary)
                    } else {
                        ForEach(Array(rest.enumerated()), id: \.offset) { _, match in
                            MatchRow(item: GameItem(team: team, match: match))
                        }
                    }
                }

                footer

                if team.id == Team.vbcStainach.id {
                    NavigationLink {
                        ContentView()
                    } label: {
                        Label("Live-Erfassung (manuell)", systemImage: "dot.radiowaves.left.and.right")
                            .frame(maxWidth: .infinity)
                            .padding(12)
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
        .onAppear { following = FavoritesStore.loadTeams().contains { $0.id == team.id } }
        .task {
            feed = MatchCache.feed(for: team.id)
            await MatchService.refresh(team, force: false)
            feed = MatchCache.feed(for: team.id)
        }
    }

    // Banner ------------------------------------------------------------------------

    private var banner: some View {
        let color = team.teamColor
        return HStack(spacing: 14) {
            ScoreBadge(name: team.name, size: 70)
            VStack(alignment: .leading, spacing: 4) {
                Text(team.name)
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(team.league)
                    .font(.subheadline.weight(.semibold))
                    .opacity(0.85)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Button {
                toggleFollow()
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
        .background(bannerBackground(color))
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .shadow(color: color.opacity(0.3), radius: 18, y: 10)
    }

    private func bannerBackground(_ color: Color) -> some View {
        ZStack {
            LinearGradient(colors: [color, color.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
            LinearGradient(colors: [.black.opacity(0.0), .black.opacity(0.3)], startPoint: .top, endPoint: .bottom)
            Image(systemName: "volleyball.fill")
                .font(.system(size: 170))
                .foregroundStyle(.white.opacity(0.1))
                .offset(x: 120, y: -20)
        }
    }

    private func toggleFollow() {
        var teams = FavoritesStore.loadTeams()
        if let index = teams.firstIndex(where: { $0.id == team.id }) {
            teams.remove(at: index)
            following = false
        } else {
            teams.append(team)
            following = true
        }
        FavoritesStore.saveTeams(teams)
    }

    // Pieces -------------------------------------------------------------------------

    @ViewBuilder
    private var footer: some View {
        if let fetched = feed?.fetchedAt {
            Text("Aktualisiert \(fetched.formatted(.dateTime.day().month(.defaultDigits).hour().minute()))"
                 + (feed?.lastError == nil ? "" : " · letzter Abruf fehlgeschlagen"))
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.caption.weight(.bold)).tracking(1.2).foregroundStyle(palette.textSecondary)
            content()
        }
    }
}
