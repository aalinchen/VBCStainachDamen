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
        /// "upcoming", "live" or "finished". nil in states created by older app versions.
        var status: String? = nil
        /// Finished sets as [own, opponent] points; optional so a future server push can fill it.
        var completedSets: [[Int]]? = nil
    }

    var opponent: String
    var matchDate: Date
    var matchID: String
    var isHome: Bool
    /// Name of the followed team; nil in activities started by older app versions.
    var teamName: String? = nil
    var venue: String? = nil
    var competition: String? = nil
}
