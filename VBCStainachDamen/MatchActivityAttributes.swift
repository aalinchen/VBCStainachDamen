import ActivityKit
import Foundation

struct MatchActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var vbcSets: Int
        var opponentSets: Int
        var currentSet: Int
        var vbcPoints: Int
        var opponentPoints: Int
        var isLive: Bool
        var updatedAt: Date
    }

    var opponent: String
    var matchDate: Date
    var matchID: String
    var isHome: Bool
}
