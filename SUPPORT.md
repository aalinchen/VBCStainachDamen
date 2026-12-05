# VolleyPulse – supported clubs and data (status 5 Dec 2026)

Nothing below has been run on a device or in the Codemagic build yet. "Read on the website" means the page content
was checked by hand; the Swift code that reads it is unverified until the first run (see Datenquelle prüfen in the app).

| Club / team | Automatic fixtures | Results and set scores | Live scores |
|---|---|---|---|
| VBC Stainach (ÖVV team 72616) | Page structure checked on volleynet.at; app parser untested | Match page 36662 checked; app parser untested | Not available / not verified |
| Every other club in the directory | Same source and parser in principle; not checked per club | Same | Not available / not verified |

Directory entries are not support claims. A club counts as supported only after its fixtures appear in the app
(Favoriten → Datenquelle prüfen) and the result is recorded here.

## Data source
- Provider `volleynet` (ÖVV, platform by Eliterro): public pages `/teams/{id}/upcoming`, `/teams/{id}`, `/matches/{id}`, `/levels/{id}`.
- No documented API found. A complete club directory could not be verified: ÖVV lists teams, not clubs. Clubs are derived
  from team names (heuristic) and states from the regional association in the competition name.
- Live scores: no verified live source. The match page shows set scores; whether they update during play is untested.
  ActivityKit push updates need a server and APNs; not implemented.
- Permission: written permission from ÖVV for automated access is still needed (office@volleynet.at).

## Adding another source or club
Implement `VolleyballDataProvider` (DataProvider.swift) and register it in `DataProviders.all`; add clubs as data in
`ClubManifest.json` string (ClubModels.swift).
