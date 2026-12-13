import Foundation

/// Everything the user follows, in one place. Teams stay in `FavoritesStore` (the widgets read that list and the
/// widget configurations refer to its IDs); clubs and competitions are stored here. Player and tournament favourites
/// are refused until a source exists for them (see `SourceCatalog`).
enum FavoritesService {
    private static let key = "favorites.v2"

    /// The favourites that are not teams.
    static func stored() -> [Favorite] {
        guard let data = AppGroup.defaults.data(forKey: key),
              let list = try? JSONDecoder().decode([Favorite].self, from: data) else { return [] }
        return FavoriteList.unique(list)
    }

    private static func save(_ list: [Favorite]) {
        guard let data = try? JSONEncoder().encode(list) else { return }
        AppGroup.defaults.set(data, forKey: key)
    }

    /// All favourites: the teams first, then clubs and competitions.
    static func all() -> [Favorite] {
        var list: [Favorite] = []
        for team in FavoritesStore.loadTeams() {
            list.append(Favorite(kind: .team, targetID: team.id, addedAt: Date.distantPast))
        }
        for favorite in stored() where favorite.kind != .team {
            list.append(favorite)
        }
        return list
    }

    static func isFollowing(_ kind: FavoriteKind, id: String) -> Bool {
        if kind == .team {
            return FavoritesStore.loadTeams().contains { $0.id == id }
        }
        return FavoriteList.contains(stored(), kind: kind, targetID: id)
    }

    /// Whether any source can deliver this kind of thing.
    static func canFollow(_ kind: FavoriteKind) -> Bool {
        SourceCatalog.availability(of: kind.requiredCapability) != .notIntegrated
    }

    /// Follows or unfollows a club or a competition. Teams are handled by `FollowActions` (widget list).
    /// Returns whether the item is followed afterwards.
    @discardableResult
    static func toggle(_ kind: FavoriteKind, id: String) -> Bool {
        if kind == .team || !canFollow(kind) {
            return isFollowing(kind, id: id)
        }
        let updated = FavoriteList.toggled(stored(), kind: kind, targetID: id)
        save(updated)
        return FavoriteList.contains(updated, kind: kind, targetID: id)
    }

    static func clubs() -> [Club] {
        let followed = FavoriteList.ofKind(stored(), .club)
        if followed.isEmpty { return [] }
        let directory = ClubDirectoryStore.all()
        var result: [Club] = []
        for favorite in followed {
            if let club = directory.first(where: { $0.id == favorite.targetID }) { result.append(club) }
        }
        return result
    }

    static func competitions() -> [Competition] {
        var result: [Competition] = []
        for favorite in FavoriteList.ofKind(stored(), .competition) {
            if let competition = CompetitionService.competition(id: favorite.targetID) { result.append(competition) }
        }
        return result
    }
}
