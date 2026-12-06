# VolleyStation integration (experimental, NOT part of the Xcode targets)

Status 5 Dec 2026. These files are not compiled by the app. Volleynet stays the fixture source.

## What is publicly documented
Checked: https://score.volleystation.com/ (read), App Store listing, web search.
- VolleyStation "VS Score" is a referee/scorekeeping app. The site says it "pushes the score live during the game",
  gives partners "direct access to live data", offers "embeddable, ready-to-use widget controls" that refresh live,
  and live scores that streaming partners can use for overlays. Schedules are "pulled in from AES"; integrations with
  other scheduling software are "in progress".
- The ÖVV logo appears in the partner list. That shows a relationship; it is not a statement that third-party apps may
  use the data.
- Contact for partners and integrations: vsscore@volleystation.com.

## What is NOT documented (found nothing public)
- No API reference, SDK, public feed, data structures, authentication scheme or rate limits.
- Transport for live updates (polling, WebSocket, push): unknown.
- Team and match identifiers, and any mapping to Volleynet IDs: unknown.
- Whether several Austrian clubs are covered: unknown. Coverage depends on which matches are scored with VS Score.
- https://panel.volleystation.com/ disallows automated access (robots), so it was not read. No tokens, sessions or
  undocumented endpoints were used or are to be used.

## Plan
1. Ask VolleyStation and the ÖVV (office@volleynet.at) in writing: is there an authorised data feed for third-party apps,
   which transport, which IDs, which terms, and does it cover VBC Stainach matches?
2. If a feed exists, access runs through your own backend. Credentials never go into the iOS app.
3. Until then `VolleyStationDataProvider` is a skeleton that throws `.notConfigured`.

## Matching Volleynet and VolleyStation (until official IDs exist)
Match by date and start time plus normalised home/away team names. Store the mapping per match, keep Volleynet as the
fixture source, and treat VolleyStation as an overlay for live state only.

## ActivityKit
See BACKEND_LIVE_ACTIVITY_PUSH.md. The app side is prepared: `MatchActivityAttributes.ContentState` carries status,
current set, points and completed sets as optional fields.
