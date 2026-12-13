# VBC Stainach Damen — iOS app and widgets

A native SwiftUI + WidgetKit + ActivityKit starter project for VBC Stainach Damen.

## Included in this version

- Pink/lavender SwiftUI match overview.
- Next-match card with opponent, date, time, venue and countdown.
- Manual fixture and score editor for testing.
- Home Screen widgets: small, medium and large.
- Lock Screen widgets: circular, rectangular and inline.
- Live Activity and Dynamic Island scoreboard layouts.
- Shared App Group storage so the app and widget use the same match.
- A diagnostic request button for the documented VolleyNet live-ticker route. It shows the HTTP status and a short raw response preview; it does not pretend to understand an unverified response schema.
- Existing Live Activities are updated when the app saves a live score, rather than always creating duplicate activities.

## Fixture used as initial sample data

The project starts with the fixture that was present in the ÖVV team schedule when the first starter was prepared:

- Saturday, 9 January 2027, 15:00
- UVC Graz 5 vs. VBC Stainach
- StVV · 2. Gebietsliga Damen

Official team schedule: https://volleynet.at/teams/72616/upcoming?seasonId=10

**Please verify this fixture in VolleyAustria / ÖVV before relying on it.** The app labels it as a provisional schedule entry. You can edit the opponent, date, venue, competition and match ID in the app.

## Important live-data status

This version is a UI and integration foundation, not a fully automatic live-score app yet.

- The app does not currently scrape the VolleyAustria app.
- The API diagnostic calls `https://api.volleynet.cc/web/matches/{match_id}/live-ticker` and displays the response. The actual live response format and availability for VBC Stainach's regional matches still need to be verified during a live match.
- A match number shown in the app (for example, `29`) is not necessarily the API's match ID. Use the match URL/share link or the actual ID from the ÖVV page, if available.
- The Live Activity currently updates locally when a score is saved in the app. It is not receiving automatic ÖVV updates yet.
- WidgetKit schedules periodic refreshes and iOS may defer them. A Home Screen or Lock Screen widget is not suitable for second-by-second volleyball scoring. For timely automatic scores, the likely next step is a small server that reads a supported ÖVV live feed and sends ActivityKit push updates through APNs.
- No passwords or club login details are needed for the diagnostic test. Do not put credentials into the Match-ID field.

Apple's WidgetKit documentation explains that widgets use scheduled timelines and system refresh budgets, while Live Activities use ActivityKit updates and can receive push notifications:
https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date
https://developer.apple.com/documentation/activitykit

## Open and run in Xcode

1. Unzip the project on your Mac.
2. Open `VBCStainachDamen.xcodeproj` directly in Xcode.
3. Select the `VBCStainachDamen` app target and open **Signing & Capabilities**.
4. Choose your Apple development team. Change the example bundle identifier `com.example.VBCStainachDamen` to a unique identifier if Xcode asks.
5. Under **App Groups**, create or select the same group for both targets. The starter currently uses `group.com.example.VBCStainachDamen`; change it in both `.entitlements` files and `SharedModels.swift` if you choose a different group.
6. Select the `VBCStainachWidget` target and configure its signing team too.
7. Connect your iPhone, select it as the run destination, and press **Run**.

The project targets iOS 17 or newer. Xcode and an Apple development team are required to install it on an iPhone. A paid Apple Developer Program membership is not required for basic testing on your own device, but some distribution and push-notification capabilities require additional setup.

## Add the widgets on iPhone

- Home Screen: long-press an empty area → Edit → Add Widget → VBC Stainach Damen.
- Lock Screen: long-press the Lock Screen → Customize → Lock Screen → tap a widget slot → choose VBC Stainach Damen.
- Live Activity: open the app and tap **Live Activity starten / aktualisieren**. Make sure Live Activities are allowed in iPhone Settings.

## Test the ÖVV live-ticker request

1. Open a match in VolleyAustria / ÖVV and use its share option if it provides a match link.
2. In VBC Stainach Damen, tap **Spiel & Match-ID bearbeiten**.
3. Paste the match ID or share URL into **ÖVV-Match-ID oder Match-Link** and save.
4. Tap **ÖVV-Live-Ticker testen**.
5. Note the HTTP status and response preview. This is diagnostic output; a successful HTTP response alone does not prove that the response contains live point scores.

Please send the HTTP status and response preview (remove any personal information) if you want the response mapped into the app's score model.


## Multi-team update (step 2)

- **Favourites:** open "Favoriten" in the app to follow/unfollow teams (heart), reorder (Edit) and delete. Stored in the App Group (`FavoritesStore` in `TeamModels.swift`). First launch keeps VBC Stainach as the only favourite.
- **Team search:** searches the built-in list plus teams you add yourself. A real search across all Austrian teams needs a verified ÖVV data source and is **not** implemented yet.
- **Home Screen widget "Favoriten-Teams"** (small/medium/large): shows the selected favourite, its position (e.g. 2/3), next match, live/finished/postponed status and set scores. Previous/next buttons use AppIntents (`SwitchTeamIntent`); the selection is stored in the App Group.
- **Lock Screen widget "Favoriten-Team (Sperrbildschirm)"** (circular/rectangular/inline): long-press the widget → Edit Widget → choose a favourite team (`SelectTeamIntent`).
- **Match data:** VBC Stainach still comes from the manual editor. Other teams show "Noch keine Spieldaten" until a data provider calls `FavoritesStore.setMatch(_:for:)`.
- The original "VBC Stainach Damen" widget and the Live Activity are unchanged.

## Liquid Glass widgets (step 3)

- **Widget-Darstellung** (app → "Widget-Darstellung"): System-Standard, Klares / Rosa / Mattes / Dunkles Glas, Akzentfarbe, Schriftdesign, Team-Logos an/aus, Informationsdichte (kompakt/standard/ausführlich) and Hintergrund (Glas / Verlauf / Ohne). Stored in the App Group (`AppearanceStore`), widgets reload on every change.
- **Rendering modes:** in full-colour mode the widget draws translucent materials (no wallpaper image, no opaque fill). In the system's Clear / Tinted Home Screen looks (accented mode) iOS removes the widget background and applies its own Liquid Glass; the widget then returns a clear background, uses neutral colours and marks key content with `widgetAccentable()`.
- **Limit:** WidgetKit does not let a widget make its own container see-through in full-colour mode. The five styles are approximations built from system materials; true see-through glass comes from the iOS Clear / Tinted Home Screen setting.
- **Per-instance teams:** the Home Screen widget is now configurable like the Lock Screen widgets. No team chosen = follows the favourites selection and shows the previous/next buttons; a team chosen = pinned to that team (no buttons).
- **In the app** `glassEffect()` (iOS 26+, Material fallback before) is used for the Favoriten/Darstellung cards and the settings panels (`glassCard()` in `WidgetAppearanceView.swift`).

### Update: Liquid Glass first
- The original "VBC Stainach Damen" Home Screen widget is no longer offered (replaced by "Favoriten-Teams"; code kept in `VBCStainachWidget.swift`).
- Default appearance is now "Klares Glas".
- Real Liquid Glass is applied by iOS itself in the Clear/Tinted Home Screen looks (accented rendering mode); see the app's Widget-Darstellung screen.

### Update: native Liquid Glass only
- Widgets draw **no** backgrounds or materials: `containerBackground(for: .widget) { Color.clear }`, outline logos instead of filled badges, no capsule/pill fills. iOS supplies the surface and applies Liquid Glass in the Clear / Tinted Home Screen looks.
- The old opaque pink widget code and the pink Live Activity tint were removed (`activityBackgroundTint(nil)`).
- The style/background options were removed from "Widget-Darstellung"; accent, font, logos and density remain.

## Automatic match data (step 6)

- **Source:** public pages of volleynet.at (ÖVV, platform by Eliterro). No documented API found. Used pages: `/teams/{id}/upcoming` (fixtures), `/matches/{id}` (date, venue, set scores), `/teams/{id}` (last match, league table), `/levels/{id}` (league teams).
- **Code:** `Volleynet.swift` (client, tokenizer, parser), `MatchService.swift` (cache, refresh, team discovery, league list), `DataSourceView.swift` (diagnostics, share the report if parsing fails).
- **Refresh:** app start, favourite changes, pull-to-refresh, and inside every widget timeline (cache 30 min, 10 min around match time). Last good data is kept on errors; widgets show "Stand …".
- **Not verified:** the parser was written from the page content seen on 5 Dec 2026 and has not been run against the raw HTML. Live scores are not implemented. Written permission from ÖVV for automated access is still needed before publishing.

## VolleyPulse (steps 7+)
- Display name "VolleyPulse" (bundle ID, targets and Codemagic names unchanged). Club/team/competition models, club directory,
  provider protocol, six themes with light/dark, glass toggle, per-widget team/club/theme/appearance/glass/layout. See SUPPORT.md.

## Live Activity (step 10)
- Cause of the black Lock Screen card: `activityBackgroundTint(nil)`. On iOS 17 and later, nil renders solid black instead of
  a system material (reported by developers; the code change before had a pink tint). Now `Color.clear`, adaptive
  foreground styles and a faint top highlight. Not verified on a device.
- Dynamic Island: compact leading/trailing, minimal and expanded. Permission hint with a Settings shortcut.
- VolleyStation research and skeleton: Experimental/VolleyStation (not compiled).

## Widget diagnosis (step 11)
- The white card with sample data (Sporthalle, "Stand …") is the system placeholder: the widget's timeline was never delivered.
  It is not a background drawn by the widget. New: "VolleyPulse (einfach)" widget without App Intents configuration to tell
  configuration problems from data problems; widget heartbeat shown in Datenquelle prüfen; the ÖVV page is stripped of
  <script> blocks on raw bytes (widget memory).

## Step 12
- Widget container is native only (Color.clear; iOS applies Liquid Glass in Clear/Tinted). White highlight/rim removed.
- Sample/placeholder data is now clearly labelled ("Beispiel-Team", "Beispielhalle (Vorschau)") so it cannot be mistaken for real data.
- Expanded Dynamic Island shows venue and competition.

## Step 13
- Widget kinds renamed (VolleyPulseTeams, VolleyPulseLockScreen) so iOS creates fresh widget instances instead of reusing
  stale configurations from earlier builds. Network time limit in widgets reduced to 5 s.

## Step 15: neutral start, explicit widget choice
- New start screen (HomeView): no club is assumed. First launch asks for a club or team; afterwards "Meine Teams" with fixtures,
  results and a team detail view. The old VBC screen is now "Live-Erfassung (manuell)" inside the VBC team detail.
- No default favourite any more. VBC Stainach is only a seed for the search index.
- Widgets: the default is "Ein Verein" with no club preselected; the widget shows "Widget bearbeiten → Verein wählen" until a club
  (or team, or favourites) is chosen. Clubs and teams come from the whole directory, not only from favourites.
  Widgets of one club cycle through that club's teams with the arrow buttons.
- "VolleyPulse (einfach)" (no configuration) was removed from the widget list because it cannot ask for a club.

## Step 16
- Dictionary merges for the club directory and team index no longer trap on duplicate ids (stale stored data cannot crash the app).

## Step 17
- New start screen: greeting and pulsing logo, drifting theme-coloured backdrop behind the glass, onboarding with three steps,
  "next match" hero card (live first, then soonest), horizontal team cards, discover tiles. Same destinations as before.

## Redesign (step 19)
- New root `AppShell`: tab bar with Start, Spiele, Teams and Mehr (Liquid Glass tab bar on iOS 26).
- `ScoreboardKit.swift`: scoreboard card, match row and team colours. Team colours are derived from the team name
  (no logo source exists), independent of the theme.
- Start: scoreboard for the live or next match, "Als nächstes" list, swipeable team cards.
- Spiele: all matches of all followed teams, filter Alle / Kommend / Ergebnisse, pull to refresh.
- Teams: banner per followed team; team page with banner, scoreboard, last result and fixture list.
- Mehr: clubs, favourites, appearance and data source (formerly the "Entdecken" tiles).
- Lock Screen widget shows the real reason when empty (same fix as step 18).
- Data layer, widgets and Live Activity are unchanged.

## Overview, search and intro (step 20)
- Start is now an overview: live or next match, key numbers, "Als nächstes" strip, my teams, latest results, shortcuts.
- Teams tab: my teams plus search over teams and clubs (scopes Alle, Teams, Vereine, Spieler), filters for category and
  state, follow with the heart, directory sync. The "Spieler" scope only explains that no player data source is connected.
- Intro animation on cold start (`LaunchSplashView`), staggered entrance of the start page, drifting aurora background.
- New files: `VisualKit.swift`, `LaunchSplashView.swift`, `TeamsSearchView.swift`.

## Simpler themes (step 21)
- A theme is now three colours (`ThemeBase`: primary, secondary, background tone). Light and dark palettes, text, cards,
  borders, selection and the text colour on buttons are derived from them in `ThemeCatalog`.
- The `ThemePalette` fields and `ThemeCatalog.palette(_:dark:)` are unchanged, so no view and no widget needed changes.

## Start screen fix and colours (step 22)
- Start screen glitch after a restart: the endless animations (`repeatForever` in `onAppear`) were replaced. The drifting
  background (`AuroraBackground`), the header ring (`PulseRing`), the live dot and the intro rings are now driven by
  `TimelineView` (the clock), so no animation transaction can leak into other views. The staggered entrance
  (`reveal`) is bound to its own value with `.animation(_, value:)` and no longer scales glass surfaces.
- Onboarding for fans: "Bleib am Ball." with the steps "Team suchen", "Folgen" and "Spiele im Blick".
- Colours: scoreboard card, team banners, crests, club icons and the intro now use the theme colours only
  (`ThemePalette.heroStart` / `heroEnd`, derived from the theme's primary and background colour, white text always reads).
  The per-team colours derived from the team name were removed. Ticket and team cards are glass surfaces.
- All three key-number tiles have the same height now.

## Competitions, favourites and honest data (step 23)
- New tab bar: Start, Entdecken, Wettbewerbe, Favoriten, Profil. The matches of the followed teams (the old "Spiele" tab) are
  the second view of Favoriten (`GamesView(embedded:)`); "Mehr" became Profil. Nothing was removed.
- Wettbewerbe: all 51 competitions of the season grouped by association, search and filters (men/women, association, kind),
  a page per competition with its teams (competition page) and a fixture list put together from the teams' schedules
  (only on tap, cached 30 minutes). Tables and statistics are shown as "Noch nicht integriert".
- Entdecken: the search now finds competitions as well as teams and clubs (top 8, the rest is in the Wettbewerbe tab).
- Favoriten: teams, clubs and competitions in one place. Players and tournaments are "Noch nicht integriert".
- Datenquellen & Rechte (Profil): sources, their terms (volleynet.at: not clarified, permission outstanding), what each delivers.
  Every area carries one of four labels: Vollständig verfügbar, Teilweise verfügbar, Nur Verzeichnisdaten verfügbar, Noch nicht integriert.
- New code is app-only and lives in `Domain/` (pure models, tested through `Package.swift`), `Services/` and `Features/`.
  The widget extension, the shared data files, the Live Activity and the six themes are unchanged.
- Tools without Xcode: `tools/check_project.py` (project file, syntax, references and argument labels), `tools/register_files.py`.
  Unit tests of the domain layer run with `swift test` on a Mac (Codemagic workflow `domain-tests`).
- **Not compiled, not run.** This step was written without a Swift compiler or simulator. Build it with the Codemagic workflow
  `ios-simulator-check` and send the first error if there is one. See `docs/ARCHITEKTUR.md` and `docs/DATENQUELLEN.md`.

## Step 24: competition pages without a team list
Step 23 ran in the simulator. Two competition pages (U20 weiblich, Österreichischer Cup Herren) showed "keine Teams gefunden":
the request worked, but the parser found no `/teams/` links on those pages. Because the real page cannot be reached from the
development environment, nothing is guessed. Instead:
- The empty state now says what is known (no team links found; the page may have no team list, or its structure is not known yet).
- "Bekannte Teams" lists teams the app knows from other pages (favourites, league tables) whose league names the competition,
  and "Spiele deiner Favoriten in diesem Wettbewerb" shows upcoming matches of followed teams from their stored schedules. No network.
- "Seitenaufbau prüfen" (competition page, and Profil > Datenquellen & Rechte) reads one page of an allowed kind and produces a
  report (structure, links incl. query parameters, tags, script data keys and shape, never values) that can be copied or shared.
  `Domain/PageProbe.swift` holds the pure parts (tested in `PageProbeTests`), `Services/PageDiagnostics.swift` the request.
- The banner line of a competition shows the short association name ("ÖVV · Nachwuchs · Damen") so that it fits.
