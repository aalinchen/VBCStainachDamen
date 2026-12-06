# VolleyPulse – supported clubs and data (status 5 Dec 2026)

Status after the first Appetize run (5 Dec 2026, iOS 27.2 simulator): the build compiles and runs. Fixture discovery for
VBC Stainach was tested in the app (Datenquelle prüfen): 5 upcoming matches were read correctly (date, time, home/away,
opponent, venue, competition). Results, set scores, live scores and widget data were not verified in that run.

| Club / team | Automatic fixtures | Results and set scores | Live scores |
|---|---|---|---|
| VBC Stainach (ÖVV team 72616) | Works (tested in app, 5 fixtures) | Not yet seen in the app | Not available / not verified |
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

## Live scores
No verified live source. VolleyStation: only marketing material is public; see Experimental/VolleyStation/README.md.
