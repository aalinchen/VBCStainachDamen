import ActivityKit
import Foundation

@MainActor
enum LiveActivityManager {
    static func startOrUpdate(for match: VolleyballMatch) async throws {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            throw LiveActivityManagerError.activitiesDisabled
        }

        let attributes = MatchActivityAttributes(
            opponent: match.opponent,
            matchDate: match.date,
            matchID: match.matchID,
            isHome: match.isHome,
            teamName: match.vbcTeamName,
            venue: match.venue,
            competition: match.competition
        )
        let content = ActivityContent(state: makeState(from: match), staleDate: Date.now.addingTimeInterval(30 * 60))

        if let existing = Activity<MatchActivityAttributes>.activities.first(where: {
            $0.attributes.matchID == match.matchID &&
            $0.attributes.opponent == match.opponent
        }) {
            await existing.update(content)
            return
        }

        // Avoid leaving an older match's Live Activity on the Lock Screen.
        for activity in Activity<MatchActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }

        _ = try Activity<MatchActivityAttributes>.request(
            attributes: attributes,
            content: content,
            pushType: nil
        )
    }

    static func updateExisting(for match: VolleyballMatch) async {
        let content = ActivityContent(state: makeState(from: match), staleDate: Date.now.addingTimeInterval(30 * 60))
        for activity in Activity<MatchActivityAttributes>.activities where activity.attributes.opponent == match.opponent {
            await activity.update(content)
        }
    }

    static func endAll() async {
        for activity in Activity<MatchActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    /// False when the user has switched Live Activities off for VolleyPulse (Settings → VolleyPulse) or globally.
    static var areActivitiesEnabled: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    private static func status(for match: VolleyballMatch) -> String {
        if match.isLive { return "live" }
        if match.vbcSets + match.opponentSets > 0 { return "finished" }
        return "upcoming"
    }

    private static func makeState(from match: VolleyballMatch) -> MatchActivityAttributes.ContentState {
        MatchActivityAttributes.ContentState(
            vbcSets: match.vbcSets,
            opponentSets: match.opponentSets,
            currentSet: match.currentSet,
            vbcPoints: match.vbcPoints,
            opponentPoints: match.opponentPoints,
            isLive: match.isLive,
            updatedAt: .now,
            status: status(for: match)
        )
    }
}

enum LiveActivityManagerError: LocalizedError {
    case activitiesDisabled

    var errorDescription: String? {
        "Live Activities sind deaktiviert. Einschalten unter Einstellungen → VolleyPulse → Live Activities (und unter Einstellungen → Face ID & Code → Im Sperrzustand → Live Activities)."
    }
}
