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

    static let nextMatch: VolleyballMatch = {
        // Initial example fixture from the ÖVV team schedule. Check it against ÖVV before relying on it.
        let date = Calendar(identifier: .gregorian).date(
            from: DateComponents(timeZone: TimeZone(identifier: "Europe/Vienna"), year: 2027, month: 1, day: 9, hour: 15, minute: 0)
        ) ?? .now

        return VolleyballMatch(
            opponent: "UVC Graz 5",
            date: date,
            venue: "Spielort laut ÖVV-Spielplan",
            isHome: false,
            isLive: false,
            vbcSets: 0,
            opponentSets: 0,
            currentSet: 1,
            vbcPoints: 0,
            opponentPoints: 0,
            matchID: "",
            competition: "StVV · 2. Gebietsliga Damen",
            matchNumber: "",
            sourceLabel: "ÖVV-Spielplan · Termin bitte prüfen"
        )
    }()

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
