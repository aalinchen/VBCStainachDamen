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

    static let sample = TeamEntry(date: .now, team: .vbcStainach, position: 1, total: 2, match: .sample)
}

enum TeamEntryBuilder {
    /// Entry for the team currently selected through the interactive buttons.
    static func selected(at date: Date = .now) -> TeamEntry {
        let teams = FavoritesStore.loadTeams()
        guard !teams.isEmpty else { return TeamEntry(date: date, team: nil, position: 0, total: 0, match: nil) }
        let index = FavoritesStore.selectedIndex()
        return entry(for: teams[index], position: index + 1, total: teams.count, date: date, pinned: false)
    }

    /// Entry for a team chosen in the widget configuration; without a choice it follows the selected team.
    static func configured(teamID: String?, at date: Date = .now) -> TeamEntry {
        let teams = FavoritesStore.loadTeams()
        if let teamID, let index = teams.firstIndex(where: { $0.id == teamID }) {
            return entry(for: teams[index], position: index + 1, total: teams.count, date: date, pinned: true)
        }
        return selected(at: date)
    }

    private static func entry(for team: Team, position: Int, total: Int, date: Date, pinned: Bool) -> TeamEntry {
        TeamEntry(date: date, team: team, position: position, total: total,
                  match: FavoritesStore.match(for: team), isPinned: pinned)
    }

    static func nextRefresh(for entry: TeamEntry) -> Date {
        let regular = entry.date.addingTimeInterval(15 * 60)
        if let match = entry.match, match.status == .upcoming, match.date > entry.date, match.date < regular {
            return match.date
        }
        return regular
    }
}

// MARK: - Provider (Home Screen and Lock Screen, both configurable per widget instance)

struct TeamIntentProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TeamEntry { .sample }

    func snapshot(for configuration: SelectTeamIntent, in context: Context) async -> TeamEntry {
        TeamEntryBuilder.configured(teamID: configuration.team?.id)
    }

    func timeline(for configuration: SelectTeamIntent, in context: Context) async -> Timeline<TeamEntry> {
        let entry = TeamEntryBuilder.configured(teamID: configuration.team?.id)
        return Timeline(entries: [entry], policy: .after(TeamEntryBuilder.nextRefresh(for: entry)))
    }
}

// MARK: - Glass styling

/// Colours that adapt to the widget rendering mode. In accented (Clear / Tinted Home Screen) mode the system
/// tints all content white and replaces the background, so we use neutral colours and mark key content
/// with widgetAccentable().
struct WidgetPalette {
    let accent: Color        // icons, badges, scores
    let accentText: Color    // small status text, tuned for contrast
    let chip: Color          // small capsules and buttons

    init(_ appearance: WidgetAppearance, mode: WidgetRenderingMode, dark: Bool) {
        if mode == .fullColor {
            accent = appearance.tint
            accentText = appearance.readableTint(onDark: dark)
            chip = dark ? Color.white.opacity(0.14) : Color.primary.opacity(0.08)
        } else {
            accent = Color.primary
            accentText = Color.primary
            chip = Color.primary.opacity(0.14)
        }
    }
}

/// Container background. Only drawn in full-colour mode and never for Lock Screen widgets: in the system's
/// Clear / Tinted appearances (accented mode) iOS removes it and applies its own Liquid Glass, so we return
/// clear there instead of covering it. Materials are translucent; no wallpaper image is simulated.
struct WidgetGlassBackground: View {
    let appearance: WidgetAppearance

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode

    private var isAccessory: Bool {
        switch family {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline: return true
        default: return false
        }
    }

    private var isDark: Bool { appearance.style == .dark }

    var body: some View {
        if isAccessory || mode != .fullColor {
            Color.clear
        } else {
            styled
        }
    }

    @ViewBuilder
    private var styled: some View {
        switch appearance.background {
        case .none:
            Color.clear
        case .gradient:
            LinearGradient(colors: [appearance.tint.opacity(0.55), Theme.lavender.opacity(0.45)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        case .glass:
            glass
        }
    }

    @ViewBuilder
    private var glass: some View {
        let strength = appearance.style.tintStrength
        ZStack {
            switch appearance.style {
            case .system: Rectangle().fill(.background)
            case .clear: Rectangle().fill(.ultraThinMaterial)
            case .pink: Rectangle().fill(.thinMaterial)
            case .frosted: Rectangle().fill(.thickMaterial)
            case .dark: Rectangle().fill(.ultraThinMaterial)
            }
            if isDark { Color.black.opacity(0.38) }
            if strength > 0 { appearance.tint.opacity(strength) }
            // Soft top-left highlight as a subtle reflection.
            LinearGradient(colors: [Color.white.opacity(isDark ? 0.12 : 0.22), Color.clear],
                           startPoint: .topLeading, endPoint: .center)
        }
        .environment(\.colorScheme, isDark ? .dark : colorSchemeFallback)
    }

    @Environment(\.colorScheme) private var colorSchemeFallback
}

// MARK: - Views

struct TeamWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.colorScheme) private var systemScheme
    let entry: TeamEntry

    private var appearance: WidgetAppearance { entry.appearance }
    private var forceDark: Bool { appearance.style == .dark && renderingMode == .fullColor }
    private var palette: WidgetPalette {
        WidgetPalette(appearance, mode: renderingMode, dark: forceDark || systemScheme == .dark)
    }
    private var density: InfoDensity { appearance.density }

    var body: some View {
        content
            .fontDesign(appearance.fontDesign.design)
            .environment(\.colorScheme, forceDark ? .dark : systemScheme)
            .containerBackground(for: .widget) { WidgetGlassBackground(appearance: appearance) }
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
                    }
                    Spacer(minLength: 6)
                    scoreOrDate(match)
                }
            } else {
                emptyState
            }
            Spacer(minLength: 0)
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
                                TeamBadge(team: team, size: 48, tint: palette.accent).widgetAccentable()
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
                            ZStack {
                                Circle().fill(palette.chip)
                                Text(Team(id: "", name: match.opponent, league: "", volleynetTeamID: nil).initials)
                                    .font(.system(size: 18, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }
                            .frame(width: 48, height: 48)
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
                if density == .detailed {
                    if !match.setScores.isEmpty {
                        Text("Sätze: \(match.setScoresText)")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Text(match.competition).font(.caption2).foregroundStyle(.secondary)
                }
            } else {
                emptyState
            }
            Spacer(minLength: 0)
            switcher
        }
        .padding(4)
    }

    // MARK: Pieces

    private var header: some View {
        HStack(spacing: 6) {
            if let team = entry.team {
                if appearance.showLogos {
                    TeamBadge(team: team, size: 24, tint: palette.accent).widgetAccentable()
                }
                Text(team.name).font(.caption.weight(.bold)).lineLimit(1)
            } else {
                Text("Keine Favoriten").font(.caption.weight(.bold))
            }
            Spacer(minLength: 4)
            if entry.total > 0 {
                Text("\(entry.position)/\(entry.total)")
                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                    .padding(.horizontal, 7).padding(.vertical, 4)
                    .background(palette.chip, in: Capsule())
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
            }
        }
    }

    private var emptyState: some View {
        Text(entry.team == nil ? "Öffne die App und wähle Favoriten." : "Noch keine Spieldaten für dieses Team.")
            .font(.caption).foregroundStyle(.secondary)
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
                .frame(width: 34, height: 26)
                .background(palette.chip, in: Capsule())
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
