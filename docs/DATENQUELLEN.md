# Datenquellen und Nutzungsbedingungen (Stand 13. Dezember 2026)

Regeln für die ganze App:

- Keine privaten Zugangsdaten und keine Sitzungen aus fremden Apps.
- Keine nicht dokumentierten Schnittstellen erfinden oder verwenden. Eine Anmeldung, die eine Quelle verlangt, wird nicht umgangen.
- Nur offiziell autorisierte Schnittstellen. Fehlt eine, ist die Integration als „Noch nicht integriert“ gekennzeichnet.
- Keine personenbezogenen Daten ohne Berechtigung (siehe unten „Personen“).
- Keine erfundenen Spieler, Mannschaften, Ergebnisse oder Statistiken. Keine fest codierten Beispieldaten in der Datenarchitektur.
- Keine Zugangsdaten in GitHub.

Der Code bildet diese Tabelle in `Domain/SourceCatalog.swift` ab; die App zeigt sie unter *Profil, Datenquellen & Rechte*.

## Quellen

| Quelle | Betreiber | Zugang | Bedingungen | Umfang |
|---|---|---|---|---|
| volleynet.at (öffentliche Seiten) | ÖVV (Plattform von Eliterro) | HTTP GET, ohne Login | **nicht geklärt**, Freigabe offen | Vereine nur als Verzeichnis (aus Teamnamen abgeleitet), Mannschaften, Wettbewerbe, Spielpläne, Ergebnisse und Satzstände: jeweils teilweise |
| api.volleynet.cc (Live-Ticker) | ÖVV-Plattform | verlangt Anmeldung (HTTP 401) | **nicht autorisiert** | nichts: wird nicht verwendet; die Prüfung fragt nur, ob eine Freigabe besteht |
| VolleyStation | VolleyStation | Partner-Zugang | **nur für Partner**, nicht beantragt | nichts |
| Beach-Touren | ÖVV | keine Schnittstelle geprüft | nicht geprüft | nichts |
| Burgenland, Kärnten, Tirol | Landesverbände | in der ÖVV-Navigation keine Wettbewerbe | nicht geprüft | nichts |
| Eigene Eingabe (VBC Stainach, manuell) | du | in der App | keine Daten Dritter | Live-Stand eines Spiels von Hand; zählt **nicht** als verfügbare Live-Quelle |

### Was die Nutzungsbedingungen von volleynet.at angeht

Ich konnte die Seite von der Entwicklungsumgebung aus nicht abrufen und habe daher weder `robots.txt` noch Impressum oder
Nutzungsbedingungen gelesen. **Es gibt keine schriftliche Erlaubnis für den automatischen Abruf.** Bis dahin gilt:

- nur lesende Abrufe (GET), nur öffentliche Seiten, keine Anmeldung;
- Cache 30 Minuten (10 Minuten rund um ein Spiel), Verzeichnis-Abgleich und Spielpläne mit Pausen (0,4 bis 0,5 s) und nur auf Tastendruck;
- nur für den eigenen Gebrauch auf dem eigenen Gerät. **Vor einer Veröffentlichung im App Store** braucht es die Freigabe des ÖVV.

Der Anfragetext steht in [LIVE_DATA_ACCESS.md](LIVE_DATA_ACCESS.md) (an office@volleynet.at; Live-Stände an vsscore@volleystation.com).

### Seitenaufbau prüfen (Diagnose)

Profil, Datenquellen & Rechte, „Seitenaufbau prüfen“ (und auf Wettbewerbsseiten ohne Teamliste) liest **eine** Seite, auf Tipp,
mit denselben Kopfzeilen wie jeder andere Abruf der App, und beschreibt ihren Aufbau: Links, sichtbare Texte, Tags und was
die Seite in Skripten mitbringt (nur Schlüsselnamen und Formen, keine Werte). Erlaubt sind nur die Seitenarten, die die App
ohnehin liest (`/levels/…`, `/teams/…`, `/teams/…/upcoming`, `/matches/…`). Damit lässt sich der Auswertungs-Code an der echten
Seite korrigieren, ohne Schnittstellen zu raten oder zu umgehen.

## Was die App heute zeigt

| Bereich | Stand | Quelle |
|---|---|---|
| Vereine | Nur Verzeichnisdaten verfügbar | aus Teamnamen der Wettbewerbe abgeleitet |
| Mannschaften, Wettbewerbe, Spielpläne, Ergebnisse, Satzstände | Teilweise verfügbar | volleynet.at |
| Tabellen, Kader, Spielerstatistiken, Teamstatistiken, News, Beach-Turniere | Noch nicht integriert | keine geprüfte Quelle |
| Live-Ergebnisse | Noch nicht integriert (nur manuelle Eingabe für VBC Stainach) | Live-Ticker liefert 401, VolleyStation nur Partner |

## Personen

Es gibt keine Spielerdaten, weil keine Quelle sie mit Berechtigung liefert. Wenn eine Quelle Kader veröffentlicht, gilt
`PersonDataPolicy`:

- Erwachsene: Name, Trikotnummer, Position; Statistiken nur mit ausdrücklicher Erlaubnis.
- Minderjährige und unbekanntes Alter: höchstens Name und Trikotnummer, und nur wenn die Quelle sie ausdrücklich veröffentlicht.
- Fotos und Geburtsdaten: nie.
- Ohne bekannte Veröffentlichungsgrundlage: keine Felder.

Das ist eine Voreinstellung. Sie ist eine Entscheidung für dich: soll sie strenger oder lockerer sein?

## Offene Schritte

1. Anfrage an den ÖVV senden (Text in LIVE_DATA_ACCESS.md) und die Antwort hier festhalten.
2. Falls gewünscht: VolleyStation-Partnerzugang beantragen.
3. Zur Prüfung der Bedingungen hilft: `https://volleynet.at/robots.txt`, Impressum und Nutzungsbedingungen, gesicherte Seitenquelltexte
   einer Team-Seite mit Kader, eines beendeten Spiels und einer Tabelle (Safari: Ablage, Sichern unter, Seitenquelltext).
