import AppIntents
import SwiftUI
import WidgetKit

// MARK: - App Intents

/// Interactive Home Screen buttons: step through the favourites list (-1 = previous, +1 = next).
struct SwitchTeamIntent: AppIntent {
    static let title: LocalizedStringResource = "Team wechseln"
    static let isDiscoverable: Bool = false

    @Parameter(title: "Schritt")
    var step: Int

    init() { self.step = 1 }

    init(step: Int) { self.step = step }

    func perform() async throws -> some IntentResult {
        FavoritesStore.moveSelection(by: step)
        return .result()
    }
}

struct TeamEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Team")
    static let defaultQuery = TeamEntityQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

struct TeamEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [TeamEntity] {
        FavoritesStore.loadTeams()
            .filter { identifiers.contains($0.id) }
            .map { TeamEntity(id: $0.id, name: $0.name) }
    }

    func suggestedEntities() async throws -> [TeamEntity] {
        FavoritesStore.loadTeams().map { TeamEntity(id: $0.id, name: $0.name) }
    }
}

/// Per-widget-instance configuration for the Lock Screen widgets.
struct SelectTeamIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Team auswählen"
    static let description: IntentDescription? = IntentDescription("Wähle ein Favoriten-Team für dieses Widget.")

    @Parameter(title: "Team")
    var team: TeamEntity?

    init() {}
}

// MARK: - Timeline entry

struct TeamEntry: TimelineEntry {
    let date: Date
    let team: Team?
    let position: Int
    let total: Int
    let match: TeamMatch?
    /// True when this widget instance was configured for one fixed team (no switch buttons then).
    var isPinned: Bool = false
    var appearance: WidgetAppearance = AppearanceStore.load()
    var lastUpdated: Date? = nil
    var lastError: String? = nil

    static let sample = TeamEntry(date: .now, team: .vbcStainach, position: 1, total: 2, match: .sample,
                                  lastUpdated: .now)
}

enum TeamEntryBuilder {
    /// Resolves the team of a widget instance: configured team (pinned) or the one selected with the buttons.
    static func resolve(teamID: String?) -> (team: Team, position: Int, total: Int, pinned: Bool)? {
        let teams = FavoritesStore.loadTeams()
        guard !teams.isEmpty else { return nil }
        if let teamID, let index = teams.firstIndex(where: { $0.id == teamID }) {
            return (teams[index], index + 1, teams.count, true)
        }
        let index = FavoritesStore.selectedIndex()
        return (teams[index], index + 1, teams.count, false)
    }

    /// Builds the entry from cached data only (no network).
    static func entry(teamID: String?, at date: Date = .now) -> TeamEntry {
        guard let r = resolve(teamID: teamID) else {
            return TeamEntry(date: date, team: nil, position: 0, total: 0, match: nil)
        }
        return TeamEntry(date: date, team: r.team, position: r.position, total: r.total,
                         match: FavoritesStore.match(for: r.team), isPinned: r.pinned,
                         lastUpdated: FavoritesStore.lastUpdated(for: r.team),
                         lastError: FavoritesStore.lastError(for: r.team))
    }

    /// Refreshes the team's data (if the cache is stale) and then builds the entry. Never fails: on errors the
    /// last known data is kept.
    static func refreshedEntry(teamID: String?) async -> TeamEntry {
        if let r = resolve(teamID: teamID) {
            await MatchService.refresh(r.team, force: false, reloadWidgets: false)
        }
        return entry(teamID: teamID)
    }

    static func nextRefresh(for entry: TeamEntry) -> Date {
        let now = entry.date
        var interval: TimeInterval = 30 * 60
        if let match = entry.match {
            let untilStart = match.date.timeIntervalSince(now)
            if match.status == .live || abs(untilStart) < 3 * 3600 { interval = 10 * 60 }
            if match.status == .upcoming, untilStart > 0, untilStart < interval { return match.date }
        }
        return now.addingTimeInterval(interval)
    }
}

// MARK: - Provider (Home Screen and Lock Screen, both configurable per widget instance)

struct TeamIntentProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TeamEntry { .sample }

    func snapshot(for configuration: SelectTeamIntent, in context: Context) async -> TeamEntry {
        if context.isPreview { return .sample }
        return TeamEntryBuilder.entry(teamID: configuration.team?.id)
    }

    func timeline(for configuration: SelectTeamIntent, in context: Context) async -> Timeline<TeamEntry> {
        let entry = await TeamEntryBuilder.refreshedEntry(teamID: configuration.team?.id)
        return Timeline(entries: [entry], policy: .after(TeamEntryBuilder.nextRefresh(for: entry)))
    }
}

/// Colours that adapt to the widget rendering mode. In accented mode (the system's Clear / Tinted Home Screen)
/// iOS tints all content white, so key content is marked with widgetAccentable() and uses neutral colours.
/// No backgrounds are drawn anywhere: iOS supplies the widget surface (Liquid Glass).
struct WidgetPalette {
    let accent: Color        // icons, badges, scores
    let accentText: Color    // small status text, tuned for contrast

    init(_ appearance: WidgetAppearance, mode: WidgetRenderingMode, dark: Bool) {
        if mode == .fullColor {
            accent = appearance.tint
            accentText = appearance.readableTint(onDark: dark)
        } else {
            accent = Color.primary
            accentText = Color.primary
        }
    }
}

// MARK: - Views

struct TeamWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var systemScheme
    let entry: TeamEntry

    private var appearance: WidgetAppearance { entry.appearance }
    private var palette: WidgetPalette {
        WidgetPalette(appearance, mode: renderingMode, dark: systemScheme == .dark)
    }
    private var density: InfoDensity { appearance.density }

    var body: some View {
        content
            .fontDesign(appearance.fontDesign.design)
            .unredacted() // never fall back to grey skeleton lines
            // No custom background: iOS draws the widget surface and applies Liquid Glass in the
            // Clear / Tinted Home Screen looks. A clear container lets the system decide.
            .containerBackground(for: .widget) { Color.clear }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        case .accessoryInline: inline
        case .systemSmall: small
        case .systemLarge: large
        default: medium
        }
    }

    private func statusColor(_ match: TeamMatch) -> Color {
        match.status == .live && renderingMode == .fullColor ? Color.green : palette.accentText
    }

    // MARK: Lock Screen

    private var circular: some View {
        VStack(spacing: 1) {
            if let match = entry.match, match.status == .live || match.status == .finished {
                Text(match.setsText)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(match.status == .live ? "LIVE" : "ENDE")
                    .font(.system(size: 8, weight: .bold))
            } else if let match = entry.match {
                Image(systemName: match.status == .postponed ? "calendar.badge.exclamationmark" : "volleyball.fill")
                    .font(.system(size: 12))
                Text(match.date.formatted(.dateTime.day().month(.defaultDigits)))
                    .font(.system(size: 10, weight: .bold))
            } else {
                Image(systemName: "volleyball.fill")
            }
        }
        .widgetAccentable()
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.team?.name.uppercased() ?? "VBC")
                .font(.system(size: 10, weight: .bold))
                .lineLimit(1)
                .widgetAccentable()
            if let match = entry.match {
                switch match.status {
                case .live:
                    Text("LIVE · Satz \(match.currentSet) · \(match.setsText)")
                        .font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    if density != .compact {
                        Text("\(match.pointsText) vs. \(match.opponent)")
                            .font(.system(size: 10)).lineLimit(1)
                    }
                case .finished:
                    Text("Beendet \(match.setsText)")
                        .font(.system(size: 12, weight: .semibold))
                    if density != .compact {
                        Text("vs. \(match.opponent)").font(.system(size: 10)).lineLimit(1)
                    }
                case .postponed:
                    Text("Verschoben")
                        .font(.system(size: 12, weight: .semibold))
                    if density != .compact {
                        Text("vs. \(match.opponent)").font(.system(size: 10)).lineLimit(1)
                    }
                case .upcoming:
                    Text("vs. \(match.opponent)")
                        .font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    if density != .compact {
                        Text("\(match.dateText) · \(match.timeText)")
                            .font(.system(size: 10)).foregroundStyle(.secondary)
                    }
                }
            } else {
                Text("Keine Spieldaten").font(.system(size: 12, weight: .semibold))
            }
        }
    }

    private var inline: some View {
        Label {
            if let match = entry.match {
                switch match.status {
                case .live: Text("\(entry.team?.initials ?? "") LIVE \(match.setsText) vs. \(match.opponent)")
                case .finished: Text("\(entry.team?.initials ?? "") \(match.setsText) vs. \(match.opponent)")
                case .postponed: Text("\(entry.team?.initials ?? "") verschoben vs. \(match.opponent)")
                case .upcoming: Text("\(entry.team?.initials ?? "") vs. \(match.opponent) · \(match.dateText)")
                }
            } else {
                Text("\(entry.team?.name ?? "Keine Favoriten") · keine Spieldaten")
            }
        } icon: {
            Image(systemName: "volleyball.fill")
        }
    }

    // MARK: Home Screen

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            Spacer(minLength: 0)
            if let match = entry.match {
                statusLabel(match, size: 10)
                Text("vs. \(match.opponent)")
                    .font(.system(size: 13, weight: .semibold)).lineLimit(2)
                if match.status == .live || match.status == .finished {
                    Text(match.setsText)
                        .font(.system(size: 22, weight: .bold, design: .rounded)).monospacedDigit()
                        .widgetAccentable()
                } else {
                    Text("\(match.dateText) · \(match.timeText)")
                        .font(.system(size: 11, weight: .medium))
                }
                if density == .detailed {
                    Text(match.venue).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                }
            } else {
                emptyState
            }
            switcher
        }
        .padding(2)
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            if let match = entry.match {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 3) {
                        statusLabel(match, size: 11)
                        Text("vs. \(match.opponent)")
                            .font(.headline).lineLimit(1)
                        if density != .compact {
                            Label(match.venue, systemImage: "mappin.and.ellipse")
                                .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                        if density == .detailed, !match.competition.isEmpty {
                            Text(match.competition).font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 6)
                    scoreOrDate(match)
                }
            } else {
                emptyState
            }
            Spacer(minLength: 0)
            updatedFooter
            switcher
        }
        .padding(2)
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if let match = entry.match {
                HStack(alignment: .center) {
                    if let team = entry.team {
                        VStack(spacing: 6) {
                            if appearance.showLogos {
                                TeamBadge(team: team, size: 48, tint: palette.accent, filled: false).widgetAccentable()
                            }
                            Text(team.name).font(.caption.weight(.bold)).lineLimit(1)
                        }
                    }
                    Spacer()
                    VStack(spacing: 4) {
                        statusLabel(match, size: 12)
                        if match.status == .upcoming || match.status == .postponed {
                            Text("VS").font(.title.bold()).foregroundStyle(.secondary)
                        } else {
                            Text(match.setsText)
                                .font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                                .widgetAccentable()
                        }
                    }
                    Spacer()
                    VStack(spacing: 6) {
                        if appearance.showLogos {
                            TeamBadge(team: Team(id: "", name: match.opponent, league: "", volleynetTeamID: nil),
                                      size: 48, tint: .secondary, filled: false)
                        }
                        Text(match.opponent).font(.caption.weight(.bold)).lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                }
                Divider()
                HStack {
                    Label(match.dateText, systemImage: "calendar")
                    Spacer()
                    Label(match.timeText, systemImage: "clock")
                }
                .font(.subheadline.weight(.medium))
                if density != .compact {
                    Label(match.venue, systemImage: "mappin.and.ellipse")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                if match.status == .live {
                    HStack {
                        Text("Satz \(match.currentSet)").font(.caption.weight(.semibold))
                        Spacer()
                        Text(match.pointsText)
                            .font(.title3.bold().monospacedDigit())
                            .widgetAccentable()
                    }
                }
                if density != .compact, !match.setScores.isEmpty {
                    Text("Sätze: \(match.setScoresText)")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                if density != .compact, !match.competition.isEmpty {
                    Text(match.competition).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            } else {
                emptyState
            }
            Spacer(minLength: 0)
            updatedFooter
            switcher
        }
        .padding(4)
    }

    // MARK: Pieces

    private var header: some View {
        HStack(spacing: 6) {
            if let team = entry.team {
                if appearance.showLogos {
                    TeamBadge(team: team, size: 24, tint: palette.accent, filled: false).widgetAccentable()
                }
                Text(team.name).font(.caption.weight(.bold)).lineLimit(1)
            } else {
                Text("Keine Favoriten").font(.caption.weight(.bold))
            }
            Spacer(minLength: 4)
            if entry.total > 0 {
                Text("\(entry.position)/\(entry.total)")
                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func statusLabel(_ match: TeamMatch, size: CGFloat) -> some View {
        Text(match.statusTitle)
            .font(.system(size: size, weight: .bold))
            .foregroundStyle(statusColor(match))
            .widgetAccentable()
    }

    @ViewBuilder
    private func scoreOrDate(_ match: TeamMatch) -> some View {
        if match.status == .live || match.status == .finished {
            VStack(alignment: .trailing, spacing: 2) {
                Text(match.setsText)
                    .font(.system(size: 26, weight: .bold, design: .rounded)).monospacedDigit()
                    .widgetAccentable()
                if match.status == .live {
                    Text(match.pointsText).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                } else if density == .detailed, !match.setScores.isEmpty {
                    Text(match.setScoresText).font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
        } else {
            VStack(alignment: .trailing, spacing: 2) {
                Text(match.dateText).font(.subheadline.weight(.semibold))
                Text(match.timeText).font(.caption).foregroundStyle(.secondary)
                if match.date > entry.date {
                    Text(match.date, style: .relative)
                        .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }

    private var emptyState: some View {
        Text(emptyMessage).font(.caption).foregroundStyle(.secondary)
    }

    private var emptyMessage: String {
        if entry.team == nil { return "Öffne die App und wähle Favoriten." }
        if entry.lastError != nil, entry.lastUpdated == nil { return "Keine Verbindung zu volleynet.at." }
        if entry.lastUpdated == nil { return "Spieldaten werden geladen …" }
        return "Kein weiteres Spiel geplant."
    }

    @ViewBuilder
    private var updatedFooter: some View {
        if density != .compact, entry.team != nil, entry.lastUpdated != nil || entry.lastError != nil {
            let stamp = entry.lastUpdated.map { "Stand \($0.formatted(.dateTime.day().month(.defaultDigits).hour().minute()))" }
            Text([stamp, entry.lastError == nil ? nil : "offline"].compactMap { $0 }.joined(separator: " · "))
                .font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
        }
    }

    /// Previous / next team buttons (AppIntents). Hidden when there is nothing to switch between or when
    /// this widget instance is pinned to one team.
    @ViewBuilder
    private var switcher: some View {
        if entry.total > 1 && !entry.isPinned {
            HStack {
                switchButton(step: -1, symbol: "chevron.left")
                Spacer()
                switchButton(step: 1, symbol: "chevron.right")
            }
        }
    }

    private func switchButton(step: Int, symbol: String) -> some View {
        Button(intent: SwitchTeamIntent(step: step)) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .bold))
                .frame(width: 44, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Widgets

struct FavoriteTeamsWidget: Widget {
    let kind = "FavoriteTeamsWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectTeamIntent.self, provider: TeamIntentProvider()) { entry in
            TeamWidgetView(entry: entry)
        }
        .configurationDisplayName("Favoriten-Teams")
        .description("Nächstes Spiel oder Live-Stand. Ohne Auswahl wechselst du das Team mit den Pfeilen; mit Auswahl zeigt dieses Widget immer dasselbe Team.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct TeamLockScreenWidget: Widget {
    let kind = "TeamLockScreenWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectTeamIntent.self, provider: TeamIntentProvider()) { entry in
            TeamWidgetView(entry: entry)
        }
        .configurationDisplayName("Favoriten-Team (Sperrbildschirm)")
        .description("Wähle ein Team für dieses Widget. Zeigt das nächste Spiel oder den Live-Stand.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
