import XCTest
@testable import VolleyDomain

final class MatchAndPersonTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: Match state

    func testLegacyStatusMapping() {
        XCTAssertEqual(MatchState.from(legacyStatus: "live", date: now, now: now), .live)
        XCTAssertEqual(MatchState.from(legacyStatus: "finished", date: now.addingTimeInterval(-3600), now: now), .finished)
        XCTAssertEqual(MatchState.from(legacyStatus: "postponed", date: now.addingTimeInterval(3600), now: now), .postponed)
    }

    func testUpcomingBecomesSoonWithinTheWindow() {
        XCTAssertEqual(MatchState.from(legacyStatus: "upcoming", date: now.addingTimeInterval(2 * 3600), now: now), .soon)
        XCTAssertEqual(MatchState.from(legacyStatus: "upcoming", date: now.addingTimeInterval(24 * 3600), now: now), .soon)
        XCTAssertEqual(MatchState.from(legacyStatus: "upcoming", date: now.addingTimeInterval(3 * 24 * 3600), now: now), .scheduled)
        XCTAssertEqual(MatchState.from(legacyStatus: "upcoming", date: now.addingTimeInterval(2 * 3600), now: now, soonWindow: 3600), .scheduled)
    }

    func testAMatchInThePastWithoutResultIsNotGuessedAsLive() {
        XCTAssertEqual(MatchState.from(legacyStatus: "upcoming", date: now.addingTimeInterval(-3600), now: now), .scheduled)
    }

    func testStateTitlesAndFlags() {
        XCTAssertEqual(MatchState.allCases.count, 8)
        XCTAssertEqual(MatchState.scheduled.title, "Geplant")
        XCTAssertEqual(MatchState.soon.title, "Demnächst")
        XCTAssertEqual(MatchState.setBreak.title, "Satzpause")
        XCTAssertEqual(MatchState.interrupted.title, "Unterbrochen")
        XCTAssertTrue(MatchState.live.isInProgress)
        XCTAssertTrue(MatchState.setBreak.isInProgress)
        XCTAssertFalse(MatchState.finished.isInProgress)
        XCTAssertTrue(MatchState.finished.isClosed)
        XCTAssertTrue(MatchState.cancelled.isClosed)
        XCTAssertFalse(MatchState.postponed.isClosed)
    }

    // MARK: Neutral match

    private func build(isHome: Bool, matchID: String?, status: String = "finished") -> Match {
        Match.fromTeamPerspective(
            matchID: matchID, teamID: "ovv-1", teamName: "VBC Eins", opponent: "UVC Zwei", isHome: isHome,
            date: now.addingTimeInterval(-7200), venue: "Halle", legacyStatus: status,
            setsFor: 3, setsAgainst: 1,
            setScores: [(own: 25, other: 20), (own: 20, other: 25), (own: 25, other: 22), (own: 25, other: 18)],
            competitionName: "Testliga", source: "volleynet", lastUpdated: now, now: now
        )
    }

    func testHomeTeamPerspective() {
        let match = build(isHome: true, matchID: "123")
        XCTAssertEqual(match.homeTeamName, "VBC Eins")
        XCTAssertEqual(match.awayTeamName, "UVC Zwei")
        XCTAssertEqual(match.homeTeamID, "ovv-1")
        XCTAssertNil(match.awayTeamID)
        XCTAssertEqual(match.resultText, "3 : 1")
        XCTAssertEqual(match.sets.count, 4)
        XCTAssertEqual(match.sets[1].home, 20)
        XCTAssertEqual(match.sets[1].away, 25)
        XCTAssertEqual(match.setScoresText, "25:20 · 20:25 · 25:22 · 25:18")
    }

    func testAwayTeamPerspectiveSwapsSidesAndScores() {
        let match = build(isHome: false, matchID: "123")
        XCTAssertEqual(match.homeTeamName, "UVC Zwei")
        XCTAssertEqual(match.awayTeamName, "VBC Eins")
        XCTAssertNil(match.homeTeamID)
        XCTAssertEqual(match.awayTeamID, "ovv-1")
        XCTAssertEqual(match.homeSetsWon, 1)
        XCTAssertEqual(match.awaySetsWon, 3)
        XCTAssertEqual(match.resultText, "1 : 3")
        XCTAssertEqual(match.sets[0].home, 20)
        XCTAssertEqual(match.sets[0].away, 25)
    }

    func testMatchIDs() {
        XCTAssertEqual(build(isHome: true, matchID: "123").id, "volleynet:match:123")
        let local = build(isHome: true, matchID: nil)
        XCTAssertTrue(local.id.hasPrefix("volleynet:match:local-"))
        XCTAssertTrue(local.id.hasSuffix("-vbc-eins-uvc-zwei"))
        XCTAssertEqual(build(isHome: true, matchID: "").id, local.id)
    }

    func testMatchFlagsAndProvenance() {
        let finished = build(isHome: true, matchID: "123")
        XCTAssertEqual(finished.state, .finished)
        XCTAssertTrue(finished.hasScore)
        XCTAssertTrue(finished.involves(teamName: "UVC Zwei"))
        XCTAssertFalse(finished.involves(teamName: "Anderes Team"))
        XCTAssertEqual(finished.provenance.dataSource, "volleynet")
        XCTAssertEqual(finished.provenance.externalID, "123")
        XCTAssertEqual(finished.provenance.dataStatus, .current)
        XCTAssertEqual(finished.provenance.dataAvailability, .partial)
        XCTAssertNotNil(finished.seasonID)

        let upcoming = Match.fromTeamPerspective(
            matchID: "9", teamID: "ovv-1", teamName: "VBC Eins", opponent: "UVC Zwei", isHome: true,
            date: now.addingTimeInterval(3600), venue: "", legacyStatus: "upcoming", setsFor: 0, setsAgainst: 0,
            setScores: [], competitionName: "Testliga", source: "volleynet", lastUpdated: nil, now: now
        )
        XCTAssertEqual(upcoming.state, .soon)
        XCTAssertFalse(upcoming.hasScore)
        XCTAssertEqual(upcoming.provenance.dataStatus, .unknown)
    }

    func testSlug() {
        XCTAssertEqual(Match.slug("VBC Stainach 1"), "vbc-stainach-1")
        XCTAssertEqual(Match.slug("  UVC  Graz!  "), "uvc-graz")
        XCTAssertEqual(Match.slug(""), "")
    }

    // MARK: Personal data

    func testNothingIsAllowedWithoutAPublicationBasis() {
        for age in AgeGroup.allCases {
            XCTAssertTrue(PersonDataPolicy.allowedFields(basis: .unknown, ageGroup: age).isEmpty)
        }
    }

    func testAdultsGetNameNumberAndPosition() {
        let fields = PersonDataPolicy.allowedFields(basis: .publishedByOrganiser, ageGroup: .adult)
        XCTAssertEqual(fields, [.displayName, .jerseyNumber, .position])
        let withPermission = PersonDataPolicy.allowedFields(basis: .explicitPermission, ageGroup: .adult)
        XCTAssertTrue(withPermission.contains(.statistics))
    }

    func testMinorsAndUnknownAgeGetNameAndNumberOnly() {
        for basis in [PublicationBasis.publishedByOrganiser, PublicationBasis.explicitPermission] {
            for age in [AgeGroup.youth, AgeGroup.unknown] {
                XCTAssertEqual(PersonDataPolicy.allowedFields(basis: basis, ageGroup: age), [.displayName, .jerseyNumber])
            }
        }
    }

    func testPhotosAndBirthDatesAreNeverAllowed() {
        let bases: [PublicationBasis] = [.explicitPermission, .publishedByOrganiser, .unknown]
        for basis in bases {
            for age in AgeGroup.allCases {
                XCTAssertFalse(PersonDataPolicy.isAllowed(.photo, basis: basis, ageGroup: age))
                XCTAssertFalse(PersonDataPolicy.isAllowed(.birthDate, basis: basis, ageGroup: age))
            }
        }
    }

    func testAgeGroupDetection() {
        XCTAssertEqual(AgeGroup.detect(in: "U20 weiblich"), .youth)
        XCTAssertEqual(AgeGroup.detect(in: "Jugend Liga"), .youth)
        XCTAssertEqual(AgeGroup.detect(in: "StVV - 2. Gebietsliga Damen"), .adult)
        XCTAssertEqual(AgeGroup.detect(in: "Austrian Volley League Men"), .adult)
        XCTAssertEqual(AgeGroup.detect(in: "Austrian Volley League Women"), .adult)
        XCTAssertEqual(AgeGroup.detect(in: "Irgendwas"), .unknown)
    }
}
