# Live data access: findings and required approvals (6 Dec 2026)

> Übersicht aller Quellen, ihrer Nutzungsbedingungen und des Umfangs: [DATENQUELLEN.md](DATENQUELLEN.md).

## The HTTP 401
`GET https://api.volleynet.cc/web/matches/36763/live-ticker` with only `Accept: application/json` returns
`401 {"message":"Unauthenticated."}`. The server is reachable, the route exists, and it wants authentication.
That exact JSON is the default 401 of the Laravel PHP framework. That is a hint about the software, not documentation.
Which scheme it expects (token type, header, login) is not documented anywhere I could find.

## Earlier "request timed out"
The probe uses one request with a 20 s timeout and no retry. The schedule request to volleynet.at worked minutes earlier,
so the internet was fine; the api.volleynet.cc host did not answer in time at that moment. The cause is not visible from the app.

## Answers
1. Authentication required: unknown scheme. Not documented publicly. Do not guess headers.
2. Official public API: none found (no docs in the project, none on volleynet.at, none via search).
3. Credentials needed: whatever ÖVV / the platform provider issues. Unknown until they answer.
4. Schedules without authentication: yes. The public pages on volleynet.at return fixtures, results and set scores.
   Written permission for automated use is still outstanding.
5. Steps for an official integration:
   - Ask ÖVV (office@volleynet.at) in writing: is there an authorised API or data feed for a club app? Terms, rate limits, credentials.
   - Ask the platform provider (volleynet.at footer: "Made by Eliterro") the same, via ÖVV.
   - Live scores: ask VolleyStation (vsscore@volleystation.com) for partner access and documentation.
   - Run credentials through your own backend; the iOS app gets only short-lived tokens. Nothing secret in Swift or in GitHub.
   - For Live Activities: APNs push from that backend (see Experimental/VolleyStation/BACKEND_LIVE_ACTIVITY_PUSH.md).

## Draft request (German)
Betreff: Anfrage zu einer autorisierten Datenschnittstelle für eine Vereins-App (VBC Stainach Damen)

Wir entwickeln eine nicht kommerzielle iOS-App für Spielpläne, Ergebnisse und Live-Stände unseres Vereins.
Gibt es eine offizielle, dokumentierte Schnittstelle (API oder Datenfeed) für Dritte? Wir bitten um:
Dokumentation, Zugangsdaten, Nutzungsbedingungen, Abfragelimits und die schriftliche Erlaubnis zur automatisierten Nutzung der
öffentlichen Seiten von volleynet.at für Spielpläne. Bis zu Ihrer Antwort nutzen wir ausschließlich öffentlich erreichbare Seiten,
höchstens alle 10 bis 30 Minuten.
