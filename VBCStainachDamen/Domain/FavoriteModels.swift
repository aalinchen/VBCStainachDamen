import Foundation

enum FavoriteKind: String, Codable, CaseIterable, Hashable, Identifiable {
    case team, club, competition, player, tournament

    var id: String { rawValue }

    var title: String {
        switch self {
        case .team: return "Teams"
        case .club: return "Vereine"
        case .competition: return "Wettbewerbe"
        case .player: return "Spieler:innen"
        case .tournament: return "Turniere"
        }
    }

    var singularTitle: String {
        switch self {
        case .team: return "Team"
        case .club: return "Verein"
        case .competition: return "Wettbewerb"
        case .player: return "Spieler:in"
        case .tournament: return "Turnier"
        }
    }

    /// The data area that has to exist before something of this kind can be followed.
    var requiredCapability: DataCapability {
        switch self {
        case .team: return .teamDirectory
        case .club: return .clubDirectory
        case .competition: return .competitionDirectory
        case .player: return .rosters
        case .tournament: return .beachTournaments
        }
    }
}

/// Something the user follows. Teams are kept in the older team list (widgets read it); this type describes the
/// other kinds and gives the whole list one shape.
struct Favorite: Codable, Hashable, Identifiable {
    var kind: FavoriteKind
    var targetID: String
    var addedAt: Date

    var id: String { kind.rawValue + "|" + targetID }
}

/// Pure list operations, so they can be tested without storage.
enum FavoriteList {
    static func contains(_ list: [Favorite], kind: FavoriteKind, targetID: String) -> Bool {
        list.contains { $0.kind == kind && $0.targetID == targetID }
    }

    /// Adds the favourite when it is missing, removes it when it is there.
    static func toggled(_ list: [Favorite], kind: FavoriteKind, targetID: String, now: Date = Date()) -> [Favorite] {
        if contains(list, kind: kind, targetID: targetID) {
            return list.filter { !($0.kind == kind && $0.targetID == targetID) }
        }
        return list + [Favorite(kind: kind, targetID: targetID, addedAt: now)]
    }

    static func ofKind(_ list: [Favorite], _ kind: FavoriteKind) -> [Favorite] {
        list.filter { $0.kind == kind }
    }

    /// Removes duplicates (same kind and target) and keeps the first occurrence.
    static func unique(_ list: [Favorite]) -> [Favorite] {
        var seen = Set<String>()
        var result: [Favorite] = []
        for favorite in list where seen.insert(favorite.id).inserted {
            result.append(favorite)
        }
        return result
    }
}
