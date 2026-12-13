# VolleyPulse: Architektur (Stand Schritt 23)

Dieses Dokument beschreibt, wie die App aufgebaut ist, wohin neue Dinge gehören und was bewusst **nicht** vorhanden ist.
Die Datenregeln stehen in [DATENQUELLEN.md](DATENQUELLEN.md).

## Schichten

```
Features (SwiftUI)  ->  Services  ->  Domain (reines Foundation)
        |                  |
        |                  +-> DataProviders / VolleynetProvider (bestehend, auch im Widget)
        +-> Designsystem (AppTheme, VisualKit, ScoreboardKit)
```

| Ordner | Inhalt | Ziel |
|---|---|---|
| `VBCStainachDamen/Domain/` | Datenmodelle ohne UI und ohne Netzwerk: `Provenance`, `Season`, `Federation`, `CompetitionCategory`, `CompetitionSnapshot`, `Match`/`MatchState`, `Player` mit `PersonDataPolicy`, Statistik-, Turnier-, News-, Favoriten-Modelle, `SourceCatalog` | nur App; zusätzlich als Swift-Paket `VolleyDomain` (siehe `Package.swift`) testbar |
| `VBCStainachDamen/Services/` | `CompetitionService`, `FavoritesService`, `FileStore`, `MatchBridge`, `DomainServices` (Ranking, Statistik, Spieler, News, Turniere, Live), `Providers` | nur App |
| `VBCStainachDamen/Features/` | neue Bildschirme: Wettbewerbe, Favoriten-Hub, Datenquellen & Rechte, Bereichsseiten, gemeinsame Bausteine | nur App |
| `VBCStainachDamen/*.swift` | bestehender Code (Start, Teams, Vereine, Team-Seite, Design, Daten) | App; manche Dateien auch Widget |
| `VBCStainachWidget/` | Widgets und Live Activity | Widget |

Das Widget kompiliert nur: `AppTheme`, `ClubModels`, `DataProvider`, `MatchActivityAttributes`, `MatchService`,
`SharedModels`, `TeamModels`, `Volleynet`, `WidgetAppearance`. **Diese Dateien wurden in Schritt 23 nicht verändert.**
Alles Neue liegt in App-only-Dateien, damit die Widget-Erweiterung unverändert baut. `tools/check_project.py` prüft,
dass die Widget-Dateien keinen App-only-Typ benutzen.

## Navigation

Fünf Tabs: **Start**, **Entdecken**, **Wettbewerbe**, **Favoriten**, **Profil**.

- Start: Übersicht (unverändert in Aufbau und Design), zusätzlich „Meine Wettbewerbe“ und neue Kacheln.
- Entdecken (`TeamsHubView`): Suche über Teams und Vereine, Filter, Streifen „Bereiche“ (Spieler, Tabellen, Statistiken,
  Live, News, Beach), jeweils mit ehrlichem Status.
- Wettbewerbe (`CompetitionsView`): Katalog der Saison nach Verband gegliedert, Suche und Filter; Detailseite mit Teams und
  Spielplan; Tabelle und Statistik als „Noch nicht integriert“.
- Favoriten (`FavoritesHubView`): Übersicht (Teams, Vereine, Wettbewerbe) und die Spiele-Liste (`GamesView(embedded:)`,
  früher eigener Tab „Spiele“). Verwalten über die bestehende `FavoritesView`.
- Profil (`ProfileView`, früher „Mehr“): Vereine, Favoriten verwalten, Darstellung (sechs Themes, Hell/Dunkel/System),
  Datenquellen & Rechte, Datenquelle prüfen.

## Datenqualität in jedem Datensatz

`Provenance` trägt `dataSource`, `externalID`, `lastUpdated`, `seasonID`, `dataAvailability`, `dataStatus`.
Die Oberfläche benutzt genau diese vier Beschriftungen für den Umfang: **Vollständig verfügbar**, **Teilweise verfügbar**,
**Nur Verzeichnisdaten verfügbar**, **Noch nicht integriert** (`AvailabilityBadge`). Was keine Quelle hat, zeigt eine
`UnavailableCard` mit dem Grund aus dem `SourceCatalog`, nie leere Platzhalter und nie erfundene Werte.

`SourceCatalog` ist die einzige Stelle, die festhält, welche Quelle welchen Bereich liefert. Seine Regeln sind als
Invarianten testbar (`SourceCatalog.violations()`): Eine Quelle mit Partner-Zugang oder verweigertem Zugriff liefert
nichts; eine Quelle mit ungeklärten Bedingungen ist nie „vollständig“; jede Angabe hat eine Erklärung.

## Persistenz

- `UserDefaults` im App Group (`group.com.example.VBCStainachDamen`): Favoriten-Teams (`favoriteTeams.v1`), Team-Index,
  Vereinsverzeichnis, Spiele-Cache, Themes. Diese Schlüssel und die Team-IDs `ovv-<n>` sind unverändert, weil
  Widget-Konfigurationen darauf zeigen.
- Neu in `UserDefaults`: `favorites.v2` (Vereine und Wettbewerbe, die man verfolgt). Teams bleiben in `FavoritesStore`.
- Neu als Dateien (`FileStore`, Ordner `VolleyPulse/` im App Group): ein Schnappschuss pro Wettbewerb
  (`competition-<id>.json`) mit Teamliste und Spielplan. Große Daten gehören nicht in `UserDefaults`.

## Netzwerklast

- Es gibt keinen Hintergrundabruf für Wettbewerbe. Teamlisten werden beim Öffnen einer Wettbewerbsseite geladen
  (höchstens alle 24 Stunden je Wettbewerb), Spielpläne nur auf Tastendruck („Spielplan laden“).
- Ein Spielplan liest je Team eine Seite (`/teams/{id}/upcoming`), mit 0,4 s Pause, höchstens 30 Teams, danach 30 Minuten
  gültig. Jedes Spiel steht im Spielplan beider Teams und wird über seine ID zusammengeführt.
- Ein Spiel gehört nur dann zu einem Wettbewerb, wenn der Ligatext der Zeile den Wettbewerb benennt
  (`CompetitionMatching`). Cup-Spiele gegen Teams derselben Liga landen deshalb nicht in der Liga. Was sich nicht
  zuordnen lässt, wird weggelassen und gezählt.
- Der Spielplan enthält nur kommende Spiele: Die Spielplan-Seiten tragen keine Ergebnisse.

## Quellen anbinden

1. Quelle in `SourceCatalog` beschreiben (Betreiber, Zugang, Bedingungen, Umfang je Bereich, Erklärung). Solange die
   Bedingungen nicht geklärt sind, ist `terms` `.unclarified` und kein Bereich `.complete`.
2. Provider schreiben (`VolleyballDataProvider`) und in `DataProviders.all` aufnehmen (diese Datei ist auch im Widget,
   deshalb darf sie keine App-only-Typen benutzen).
3. Die zuständigen Services (`RankingService` usw.) liefern dann echte Werte statt `DataResult.unavailable`.
4. `Tests/VolleyDomainTests` ergänzen, `python3 -I tools/check_project.py` laufen lassen.

Ohne offizielle Schnittstelle bleibt der Bereich „Noch nicht integriert“. `VolleyStationProvider`,
`BeachVolleyballProvider` und `RegionalAssociationProvider` sind genau dafür da: Sie antworten mit dem Grund und
kontaktieren nie einen Server. `ÖVVProvider` ist der bestehende `VolleynetProvider` (der ÖVV veröffentlicht auf volleynet.at).

## Prüfen ohne Xcode

Auf dieser Entwicklungsumgebung gibt es keinen Swift-Compiler. Deshalb:

| Werkzeug | Prüft |
|---|---|
| `python3 -I tools/check_project.py` | Projektdatei, Zielzuordnung, Syntax (tree-sitter), doppelte Typnamen, Widget-Regel, Zugangsdaten und Hosts, Verweise und Argument-Labels |
| `python3 -I tools/check_references.py --baseline <Ordner>` | zusätzlich Namen, die weder deklariert noch im geprüft kompilierenden Stand vorkommen |
| `python3 -I tools/register_files.py --target app <Dateien>` | trägt neue Dateien in `project.pbxproj` ein (ohne Xcode) |
| `swift test` (Mac, Codemagic-Workflow `domain-tests`) | Unit-Tests der Domain-Schicht |
| Codemagic `ios-simulator-check` | echter Build von App und Widget für den Simulator |

**Nichts davon ersetzt den Build.** Der Stand ist nicht kompiliert und nicht im Simulator gelaufen.

## Bekannte Lücken

- Fest eingetragene Vereinsdaten sind noch im Code: `Team.vbcStainach` (Saatgut für den Suchindex), `ClubManifest`
  (VBC Stainach), die Test-IDs in `DataSourceView` und der Link in `ContentView`. Sie sind kein Beispieldatensatz der Oberfläche,
  gehören aber in einem späteren Schritt in eine Konfiguration.
- Der Wettbewerbskatalog (`LeagueCatalog`) ist eine feste Liste der Saison 2026/27. Wettbewerbs-IDs ändern sich jede Saison.
- Burgenland, Kärnten und Tirol haben in der ÖVV-Navigation keine Wettbewerbe: „Noch nicht integriert“.
- Tabellen, Kader, Statistiken, News, Beach, Live-Stände: „Noch nicht integriert“ (siehe DATENQUELLEN.md).
