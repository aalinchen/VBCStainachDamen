import Foundation
import WidgetKit

struct VolleyballMatch: Codable, Hashable {
    var opponent: String
    var date: Date
    var venue: String
    var isHome: Bool
    var isLive: Bool
    var vbcSets: Int
    var opponentSets: Int
    var currentSet: Int
    var vbcPoints: Int
    var opponentPoints: Int
    var matchID: String
    var competition: String
    var matchNumber: String
    var sourceLabel: String

    /// Neutral state until the first automatic update from volleynet.at arrives (no hardcoded fixture).
    static let nextMatch = VolleyballMatch(
        opponent: "Wird geladen …",
        date: .now,
        venue: "",
        isHome: false,
        isLive: false,
        vbcSets: 0,
        opponentSets: 0,
        currentSet: 1,
        vbcPoints: 0,
        opponentPoints: 0,
        matchID: "",
        competition: "",
        matchNumber: "",
        sourceLabel: "volleynet.at · wird abgerufen"
    )

    var vbcTeamName: String { "VBC Stainach" }
    var homeTeamName: String { isHome ? vbcTeamName : opponent }
    var awayTeamName: String { isHome ? opponent : vbcTeamName }
}

enum MatchStorage {
    static let appGroup = "group.com.example.VBCStainachDamen"
    static let key = "savedMatch"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroup) ?? .standard
    }

    static func load() -> VolleyballMatch {
        guard let data = defaults.data(forKey: key),
              let match = try? JSONDecoder().decode(VolleyballMatch.self, from: data) else {
            return .nextMatch
        }
        return match
    }

    static func save(_ match: VolleyballMatch) {
        guard let data = try? JSONEncoder().encode(match) else { return }
        defaults.set(data, forKey: key)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
