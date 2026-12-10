import AppIntents
import SwiftUI
import WidgetKit

// MARK: - App Intents

/// Interactive Home Screen buttons: step through the favourites (or through one club's favourites).
struct SwitchTeamIntent: AppIntent {
    static let title: LocalizedStringResource = "Team wechseln"
    static let isDiscoverable: Bool = false

    @Parameter(title: "Schritt")
    var step: Int

    @Parameter(title: "Verein")
    var clubID: String

    init() {
        self.step = 1
        self.clubID = ""
    }

    init(step: Int, clubID: String = "") {
        self.step = step
        self.clubID = clubID
    }

    func perform() async throws -> some IntentResult {
        FavoritesStore.moveSelection(by: step, clubID: clubID.isEmpty ? nil : clubID)
        return .result()
    }
}

struct TeamEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Team")
    static let defaultQuery = TeamEntityQuery()

    var id: String
    var name: String
    var league: String = ""

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(league)")
    }
}

/// Any known team can be chosen, not only favourites.
struct TeamEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [TeamEntity] {
        ClubDirectoryService.selectableTeams()
            .filter { identifiers.contains($0.id) }
            .map { TeamEntity(id: $0.id, name: $0.name, league: $0.league) }
    }

    func suggestedEntities() async throws -> [TeamEntity] {
        ClubDirectoryService.selectableTeams().map { TeamEntity(id: $0.id, name: $0.name, league: $0.league) }
    }
}

struct ClubEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Verein")
    static let defaultQuery = ClubEntityQuery()

    var id: String
    var name: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)")
    }
}

/// Offers every club of the directory.
struct ClubEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [ClubEntity] {
        ClubDirectoryStore.all()
            .filter { identifiers.contains($0.id) }
            .map { ClubEntity(id: $0.id, name: $0.name) }
    }

    func suggestedEntities() async throws -> [ClubEntity] {
        ClubDirectoryStore.all().map { ClubEntity(id: $0.id, name: $0.name) }
    }
}

enum WidgetScope: String, AppEnum {
    case club, team, favorites

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Anzeige")
    static let caseDisplayRepresentations: [WidgetScope: DisplayRepresentation] = [
        .favorites: DisplayRepresentation(title: "Alle Favoriten"),
        .team: DisplayRepresentation(title: "Ein Team"),
        .club: DisplayRepresentation(title: "Ein Verein")
    ]
}

enum ThemeChoice: String, AppEnum {
    case appDefault, blossom, midnight, minimal, ocean, forest, lavender

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Design")
    static let caseDisplayRepresentations: [ThemeChoice: DisplayRepresentation] = [
        .appDefault: DisplayRepresentation(title: "Wie in der App"),
        .blossom: DisplayRepresentation(title: "Blossom"),
        .midnight: DisplayRepresentation(title: "Midnight"),
        .minimal: DisplayRepresentation(title: "Minimal"),
        .ocean: DisplayRepresentation(title: "Ocean"),
        .forest: DisplayRepresentation(title: "Forest"),
        .lavender: DisplayRepresentation(title: "Lavender")
    ]

    var themeID: ThemeID? { ThemeID(rawValue: rawValue) }
}

enum AppearanceChoice: String, AppEnum {
    case appDefault, system, light, dark

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Hell/Dunkel")
    static let caseDisplayRepresentations: [AppearanceChoice: DisplayRepresentation] = [
        .appDefault: DisplayRepresentation(title: "Wie in der App"),
        .system: DisplayRepresentation(title: "System"),
        .light: DisplayRepresentation(title: "Hell"),
        .dark: DisplayRepresentation(title: "Dunkel")
    ]
}

enum GlassChoice: String, AppEnum {
    case appDefault, on, off

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Glas")
    static let caseDisplayRepresentations: [GlassChoice: DisplayRepresentation] = [
        .appDefault: DisplayRepresentation(title: "Wie in der App"),
        .on: DisplayRepresentation(title: "Transparent (Glas)"),
        .off: DisplayRepresentation(title: "Farbiger Hintergrund")
    ]
}

enum LayoutChoice: String, AppEnum {
    case appDefault, compact, expanded

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Layout")
    static let caseDisplayRepresentations: [LayoutChoice: DisplayRepresentation] = [
        .appDefault: DisplayRepresentation(title: "Wie in der App"),
        .compact: DisplayRepresentation(title: "Kompakt"),
        .expanded: DisplayRepresentation(title: "Erweitert")
    ]
}

/// Per-widget-instance configuration (Home Screen and Lock Screen).
struct SelectTeamIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Widget einrichten"
    static let description: IntentDescription? = IntentDescription("Wähle einen Verein (oder ein Team oder deine Favoriten) und das Design.")

    @Parameter(title: "Anzeige", default: WidgetScope.club)
    var scope: WidgetScope

    @Parameter(title: "Team")
    var team: TeamEntity?

    @Parameter(title: "Verein")
    var club: ClubEntity?

    @Parameter(title: "Design", default: ThemeChoice.appDefault)
    var theme: ThemeChoice

    @Parameter(title: "Hell/Dunkel", default: AppearanceChoice.appDefault)
    var appearance: AppearanceChoice

    @Parameter(title: "Glas", default: GlassChoice.appDefault)
    var glass: GlassChoice

    @Parameter(title: "Layout", default: LayoutChoice.appDefault)
    var layout: LayoutChoice

    init() {}

    var config: WidgetConfig {
        WidgetConfig(scope: scope, teamID: team?.id, clubID: club?.id, theme: theme,
                     appearance: appearance, glass: glass, layout: layout)
    }
}

struct WidgetConfig {
    var scope: WidgetScope = .club
    var teamID: String? = nil
    var clubID: String? = nil
    var theme: ThemeChoice = .appDefault
    var appearance: AppearanceChoice = .appDefault
    var glass: GlassChoice = .appDefault
    var layout: LayoutChoice = .appDefault
}

// MARK: - Timeline entry

struct TeamEntry: TimelineEntry {
    let date: Date
    let team: Team?
    let position: Int
    let total: Int
    let match: TeamMatch?
    /// True when this widget instance shows one fixed team (no switch buttons then).
    var isPinned: Bool = false
    var appearance: WidgetAppearance = AppearanceStore.load()
    var lastUpdated: Date? = nil
    var lastError: String? = nil
    var themeID: ThemeID = ThemeStore.load().themeID
    var forcedScheme: ColorScheme? = nil
    var glass: Bool = true
    /// Club whose favourites the switch buttons step through ("" = all favourites).
    var switchClubID: String = ""
    /// Shown when the widget has no team yet: what the user has to choose.
    var setupHint: String? = nil

    static let sample = TeamEntry(date: .now, team: .sample, position: 1, total: 2, match: .sample,
                                  lastUpdated: .now)
}

enum TeamEntryBuilder {
    struct Resolved {
        let team: Team
        let position: Int
        let total: Int
        let pinned: Bool
        let clubID: String
    }

    /// One team, one club's teams, or all favourites. There is no fallback team: without a choice the widget asks for one.
    static func resolve(_ config: WidgetConfig) -> Resolved? {
        switch config.scope {
        case .team:
            guard let id = config.teamID,
                  let team = ClubDirectoryService.selectableTeams().first(where: { $0.id == id }) else { return nil }
            return Resolved(team: team, position: 1, total: 1, pinned: true, clubID: "")
        case .club:
            guard let clubID = config.clubID else { return nil }
            let subset = ClubDirectoryService.teams(ofClubID: clubID)
            guard !subset.isEmpty else { return nil }
            let index = subset.firstIndex { $0.id == FavoritesStore.selectedID } ?? 0
            return Resolved(team: subset[index], position: index + 1, total: subset.count, pinned: false, clubID: clubID)
        case .favorites:
            let favourites = FavoritesStore.loadTeams()
            guard !favourites.isEmpty else { return nil }
            let index = FavoritesStore.selectedIndex()
            return Resolved(team: favourites[index], position: index + 1, total: favourites.count, pinned: false, clubID: "")
        }
    }

    static func setupHint(for config: WidgetConfig) -> String {
        switch config.scope {
        case .club:
            return config.clubID == nil
                ? "Widget lange drücken → „Widget bearbeiten“ → Verein wählen."
                : "Für diesen Verein sind noch keine Teams geladen. In der App „Vereine“ synchronisieren."
        case .team: return "Widget lange drücken → „Widget bearbeiten“ → Team wählen."
        case .favorites: return "Wähle zuerst Favoriten in der App."
        }
    }

    private static func scheme(for choice: AppearanceChoice, global: ThemeSettings) -> ColorScheme? {
        switch choice {
        case .appDefault: return global.displayMode.colorScheme
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    private static func glass(for choice: GlassChoice, global: ThemeSettings) -> Bool {
        switch choice {
        case .appDefault: return global.glass
        case .on: return true
        case .off: return false
        }
    }

    /// Builds the entry from cached data only (no network).
    static func entry(_ config: WidgetConfig, at date: Date = .now) -> TeamEntry {
        let global = ThemeStore.load()
        var appearance = AppearanceStore.load()
        switch config.layout {
        case .compact: appearance.density = .compact
        case .expanded: appearance.density = .detailed
        case .appDefault: break
        }
        let themeID = config.theme.themeID ?? global.themeID
        let forced = scheme(for: config.appearance, global: global)
        let useGlass = glass(for: config.glass, global: global)

        guard let r = resolve(config) else {
            return TeamEntry(date: date, team: nil, position: 0, total: 0, match: nil, appearance: appearance,
                             themeID: themeID, forcedScheme: forced, glass: useGlass,
                             setupHint: setupHint(for: config))
        }
        return TeamEntry(date: date, team: r.team, position: r.position, total: r.total,
                         match: FavoritesStore.match(for: r.team), isPinned: r.pinned, appearance: appearance,
                         lastUpdated: FavoritesStore.lastUpdated(for: r.team),
                         lastError: FavoritesStore.lastError(for: r.team),
                         themeID: themeID, forcedScheme: forced, glass: useGlass, switchClubID: r.clubID)
    }

    /// Refreshes the team's data (if the cache is stale) and then builds the entry. Never fails: on errors the
    /// last known data is kept.
    static func refreshedEntry(_ config: WidgetConfig) async -> TeamEntry {
        if let r = resolve(config) {
            // Widgets must finish quickly: race the refresh against a timer and fall back to cached data.
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await MatchService.refresh(r.team, force: false, reloadWidgets: false, light: true) }
                group.addTask { try? await Task.sleep(nanoseconds: 5_000_000_000) }
                await group.next()
                group.cancelAll()
            }
        }
        return entry(config)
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
        WidgetDiagnostics.record("snapshot (intent widget, preview: \(context.isPreview))")
        if context.isPreview { return .sample }
        return TeamEntryBuilder.entry(configuration.config)
    }

    func timeline(for configuration: SelectTeamIntent, in context: Context) async -> Timeline<TeamEntry> {
        WidgetDiagnostics.record("timeline start (intent widget)")
        let entry = await TeamEntryBuilder.refreshedEntry(configuration.config)
        WidgetDiagnostics.record("timeline done (intent widget), match: \(entry.match?.opponent ?? "keins"), error: \(entry.lastError ?? "keiner")")
        return Timeline(entries: [entry], policy: .after(TeamEntryBuilder.nextRefresh(for: entry)))
    }
}

/// Provider without widget configuration. Same data and view as the configurable widget; used to tell whether a
/// problem comes from the configuration (App Intents) or from loading the data.
struct SimpleTeamProvider: TimelineProvider {
    func placeholder(in context: Context) -> TeamEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (TeamEntry) -> Void) {
        WidgetDiagnostics.record("snapshot (simple widget, preview: \(context.isPreview))")
        completion(context.isPreview ? .sample : TeamEntryBuilder.entry(WidgetConfig()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TeamEntry>) -> Void) {
        WidgetDiagnostics.record("timeline start (simple widget)")
        Task {
            let entry = await TeamEntryBuilder.refreshedEntry(WidgetConfig())
            WidgetDiagnostics.record("timeline done (simple widget), match: \(entry.match?.opponent ?? "keins"), error: \(entry.lastError ?? "keiner")")
            completion(Timeline(entries: [entry], policy: .after(TeamEntryBuilder.nextRefresh(for: entry))))
        }
    }
}

/// Colours from the chosen theme. In accented mode (the system's Clear / Tinted Home Screen) iOS tints all content
/// white, so key content is marked with widgetAccentable() and uses neutral colours.
struct WidgetPalette {
    let accent: Color        // icons, badges, scores
    let accentText: Color    // small status text

    init(theme: ThemeID, scheme: ColorScheme, mode: WidgetRenderingMode) {
        if mode == .fullColor {
            let p = ThemeCatalog.palette(theme, dark: scheme == .dark)
            accent = p.primary
            accentText = p.accent
        } else {
            accent = Color.primary
            accentText = Color.primary
        }
    }
}

/// Container background. Glass (default) = clear: iOS supplies the surface and Liquid Glass in the Clear / Tinted
/// Home Screen looks. Without glass the theme's background gradient is used, in full-colour mode only.
struct WidgetBackground: View {
    let theme: ThemeID
    let scheme: ColorScheme
    let glass: Bool

    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode

    private var isAccessory: Bool {
        switch family {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline: return true
        default: return false
        }
    }

    var body: some View {
        if mode != .fullColor || isAccessory || glass {
            // iOS draws the surface: in the Clear and Tinted looks it removes this background and applies its own
            // Liquid Glass; in full colour a clear container shows the wallpaper. Nothing is faked here.
            Color.clear
        } else {
            let p = ThemeCatalog.palette(theme, dark: scheme == .dark)
            LinearGradient(colors: [p.backgroundTop, p.backgroundBottom], startPoint: .top, endPoint: .bottom)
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
    private var scheme: ColorScheme { entry.forcedScheme ?? systemScheme }
    private var palette: WidgetPalette {
        WidgetPalette(theme: entry.themeID, scheme: scheme, mode: renderingMode)
    }
    private var density: InfoDensity { appearance.density }

    // Contrast on a transparent surface: adaptive system colours, a soft halo that follows the colour scheme, and a
    // gentle vertical sheen on the scores. The container background is untouched (see WidgetBackground).
    private var softText: Color { Color.primary.opacity(0.78) }
    private var textHalo: Color {
        guard renderingMode == .fullColor else { return .clear }
        return scheme == .dark ? Color.black.opacity(0.35) : Color.white.opacity(0.5)
    }
    private var scoreStyle: AnyShapeStyle {
        guard renderingMode == .fullColor else { return AnyShapeStyle(Color.primary) }
        return AnyShapeStyle(LinearGradient(colors: [Color.primary, Color.primary.opacity(0.78)],
                                            startPoint: .top, endPoint: .bottom))
    }
    private var glassDivider: some View {
        LinearGradient(colors: [Color.primary.opacity(0), Color.primary.opacity(0.3), Color.primary.opacity(0)],
                       startPoint: .leading, endPoint: .trailing)
            .frame(height: 0.75)
    }

    var body: some View {
        content
            .fontDesign(appearance.fontDesign.design)
            .shadow(color: textHalo, radius: 2, x: 0, y: 0.5)
            .unredacted() // never fall back to grey skeleton lines
            .environment(\.colorScheme, scheme)
            .containerBackground(for: .widget) {
                WidgetBackground(theme: entry.themeID, scheme: scheme, glass: entry.glass)
            }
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
            Text(entry.team?.name.uppercased() ?? "VOLLEYPULSE")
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
                            .font(.system(size: 10)).foregroundStyle(softText)
                    }
                }
            } else {
                Text(lockEmptyMessage).font(.system(size: 12, weight: .semibold)).lineLimit(2)
            }
        }
    }

    /// Why the Lock Screen widget has no match: not set up yet, no connection yet, loading, or nothing planned.
    private var lockEmptyMessage: String {
        if entry.team == nil { return "Widget bearbeiten: Verein wählen" }
        if entry.lastUpdated == nil { return entry.lastError != nil ? "Keine Verbindung" : "Lädt …" }
        return "Kein Spiel geplant"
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
                Text("\(entry.team?.name ?? "VolleyPulse") · kein Team gewählt")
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
                    .font(.system(size: 14, weight: .bold)).lineLimit(2)
                if match.status == .live || match.status == .finished {
                    Text(match.setsText)
                        .font(.system(size: 26, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(scoreStyle)
                        .widgetAccentable()
                } else {
                    Text("\(match.dateText) · \(match.timeText)")
                        .font(.system(size: 12, weight: .semibold))
                }
                if density == .detailed {
                    Text(match.venue).font(.system(size: 10)).foregroundStyle(softText).lineLimit(1)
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
                            .font(.title3.weight(.bold)).lineLimit(1)
                        if density != .compact {
                            Label(match.venue, systemImage: "mappin.and.ellipse")
                                .font(.caption2).foregroundStyle(softText).lineLimit(1)
                        }
                        if density == .detailed, !match.competition.isEmpty {
                            Text(match.competition).font(.system(size: 9)).foregroundStyle(softText).lineLimit(1)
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
                            Text(team.name).font(.footnote.weight(.bold)).lineLimit(1)
                        }
                    }
                    Spacer()
                    VStack(spacing: 4) {
                        statusLabel(match, size: 12)
                        if match.status == .upcoming || match.status == .postponed {
                            Text("VS").font(.title.bold()).foregroundStyle(softText)
                        } else {
                            Text(match.setsText)
                                .font(.system(size: 40, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(scoreStyle)
                                .widgetAccentable()
                        }
                    }
                    Spacer()
                    VStack(spacing: 6) {
                        if appearance.showLogos {
                            TeamBadge(team: Team(id: "", name: match.opponent, league: "", volleynetTeamID: nil),
                                      size: 48, tint: .secondary, filled: false)
                        }
                        Text(match.opponent).font(.footnote.weight(.bold)).lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                }
                glassDivider
                HStack {
                    Label(match.dateText, systemImage: "calendar")
                    Spacer()
                    Label(match.timeText, systemImage: "clock")
                }
                .font(.callout.weight(.semibold))
                if density != .compact {
                    Label(match.venue, systemImage: "mappin.and.ellipse")
                        .font(.caption).foregroundStyle(softText).lineLimit(2)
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
                        .font(.caption.monospacedDigit()).foregroundStyle(softText)
                }
                if density != .compact, !match.competition.isEmpty {
                    Text(match.competition).font(.caption2).foregroundStyle(softText).lineLimit(1)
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
                Text(team.name).font(.footnote.weight(.bold)).lineLimit(1)
            } else {
                Text("VolleyPulse").font(.caption.weight(.bold))
            }
            Spacer(minLength: 4)
            if entry.total > 1 {
                Text("\(entry.position)/\(entry.total)")
                    .font(.system(size: 10, weight: .bold).monospacedDigit())
                    .foregroundStyle(softText)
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
                    .font(.system(size: 30, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(scoreStyle)
                    .widgetAccentable()
                if match.status == .live {
                    Text(match.pointsText).font(.caption.monospacedDigit()).foregroundStyle(softText)
                } else if density == .detailed, !match.setScores.isEmpty {
                    Text(match.setScoresText).font(.caption2.monospacedDigit()).foregroundStyle(softText)
                }
            }
        } else {
            VStack(alignment: .trailing, spacing: 2) {
                Text(match.dateText).font(.callout.weight(.bold))
                Text(match.timeText).font(.footnote.weight(.semibold)).foregroundStyle(softText)
                if match.date > entry.date {
                    Text(match.date, style: .relative)
                        .font(.caption2).foregroundStyle(softText).lineLimit(1)
                }
            }
        }
    }

    private var emptyState: some View {
        Text(emptyMessage).font(.caption).foregroundStyle(softText)
    }

    private var emptyMessage: String {
        if entry.team == nil { return entry.setupHint ?? "Verein im Widget wählen." }
        if entry.lastError != nil, entry.lastUpdated == nil { return "Keine Verbindung zu volleynet.at." }
        if entry.lastUpdated == nil { return "Spieldaten werden geladen …" }
        return "Kein weiteres Spiel geplant."
    }

    @ViewBuilder
    private var updatedFooter: some View {
        if density != .compact, entry.team != nil, entry.lastUpdated != nil || entry.lastError != nil {
            let stamp = entry.lastUpdated.map { "Stand \($0.formatted(.dateTime.day().month(.defaultDigits).hour().minute()))" }
            Text([stamp, entry.lastError == nil ? nil : "offline"].compactMap { $0 }.joined(separator: " · "))
                .font(.system(size: 9)).foregroundStyle(softText).lineLimit(1)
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
        Button(intent: SwitchTeamIntent(step: step, clubID: entry.switchClubID)) {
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
    let kind = "VolleyPulseTeams"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectTeamIntent.self, provider: TeamIntentProvider()) { entry in
            TeamWidgetView(entry: entry)
        }
        .configurationDisplayName("VolleyPulse")
        .description("Nächstes Spiel oder Stand. Ein Team, ein Verein oder alle Favoriten; mit den Pfeilen wechselst du das Team.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

/// Without configuration: follows the favourites (use the arrows to switch).
struct SimpleTeamsWidget: Widget {
    let kind = "VolleyPulseSimple"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SimpleTeamProvider()) { entry in
            TeamWidgetView(entry: entry)
        }
        .configurationDisplayName("VolleyPulse (einfach)")
        .description("Ohne Einrichtung: zeigt deine Favoriten, mit Pfeilen zum Wechseln.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct TeamLockScreenWidget: Widget {
    let kind = "VolleyPulseLockScreen"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectTeamIntent.self, provider: TeamIntentProvider()) { entry in
            TeamWidgetView(entry: entry)
        }
        .configurationDisplayName("VolleyPulse (Sperrbildschirm)")
        .description("Nächstes Spiel oder Stand für ein Team, einen Verein oder alle Favoriten.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
