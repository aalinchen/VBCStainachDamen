# Server-triggered Live Activity updates (design)

Live Activities can only be updated while the app is in the background by a push from a server (APNs). The app cannot
poll reliably in the background.

1. App starts the activity with `pushType: .token` (today: `nil`) and sends `activity.pushToken` plus the match to
   the backend. For starting an activity remotely, iOS 17.2+ offers push-to-start tokens.
2. Backend watches the live source (only a source that is confirmed as authorised) and sends APNs pushes
   (`apns-push-type: liveactivity`, topic `<bundle id>.push-type.liveactivity`) with a `content-state` JSON matching
   `MatchActivityAttributes.ContentState` (vbcSets, opponentSets, currentSet, vbcPoints, opponentPoints, isLive,
   updatedAt, status, completedSets).
3. Backend ends the activity with `event: end` after the final result.
4. The app needs the Push Notifications capability and an APNs key on the backend. Neither exists yet.

Not promised: real-time updates. Delivery depends on the source's latency and APNs budgets.
