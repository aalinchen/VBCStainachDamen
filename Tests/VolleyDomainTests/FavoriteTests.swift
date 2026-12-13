import XCTest
@testable import VolleyDomain

final class FavoriteTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testToggleAddsAndRemoves() {
        var list: [Favorite] = []
        list = FavoriteList.toggled(list, kind: .club, targetID: "club-a", now: now)
        XCTAssertTrue(FavoriteList.contains(list, kind: .club, targetID: "club-a"))
        XCTAssertEqual(list.count, 1)
        list = FavoriteList.toggled(list, kind: .competition, targetID: "58228", now: now)
        XCTAssertEqual(list.count, 2)
        list = FavoriteList.toggled(list, kind: .club, targetID: "club-a", now: now)
        XCTAssertFalse(FavoriteList.contains(list, kind: .club, targetID: "club-a"))
        XCTAssertEqual(list.count, 1)
    }

    func testSameTargetInDifferentKindsIsNotTheSameFavorite() {
        var list: [Favorite] = []
        list = FavoriteList.toggled(list, kind: .club, targetID: "1", now: now)
        list = FavoriteList.toggled(list, kind: .competition, targetID: "1", now: now)
        XCTAssertEqual(list.count, 2)
        XCTAssertEqual(Set(list.map { $0.id }).count, 2)
    }

    func testFilterByKindKeepsTheOrder() {
        var list: [Favorite] = []
        list = FavoriteList.toggled(list, kind: .club, targetID: "a", now: now)
        list = FavoriteList.toggled(list, kind: .competition, targetID: "x", now: now)
        list = FavoriteList.toggled(list, kind: .club, targetID: "b", now: now)
        XCTAssertEqual(FavoriteList.ofKind(list, .club).map { $0.targetID }, ["a", "b"])
        XCTAssertEqual(FavoriteList.ofKind(list, .competition).map { $0.targetID }, ["x"])
        XCTAssertTrue(FavoriteList.ofKind(list, .player).isEmpty)
    }

    func testUniqueKeepsTheFirst() {
        let first = Favorite(kind: .club, targetID: "a", addedAt: now)
        let later = Favorite(kind: .club, targetID: "a", addedAt: now.addingTimeInterval(60))
        let other = Favorite(kind: .competition, targetID: "a", addedAt: now)
        let result = FavoriteList.unique([first, later, other])
        XCTAssertEqual(result.count, 2)
        XCTAssertEqual(result[0].addedAt, now)
    }

    func testFavoritesSurviveEncoding() throws {
        let list = [Favorite(kind: .competition, targetID: "58228", addedAt: now)]
        let data = try JSONEncoder().encode(list)
        let decoded = try JSONDecoder().decode([Favorite].self, from: data)
        XCTAssertEqual(decoded, list)
    }
}
