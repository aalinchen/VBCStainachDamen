import XCTest
@testable import VolleyDomain

final class SeasonAndCompetitionTests: XCTestCase {
    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        let components = DateComponents(year: year, month: month, day: day, hour: 12)
        return Season.viennaCalendar.date(from: components)!
    }

    // MARK: Season

    func testSeasonContainingADate() {
        XCTAssertEqual(Season.containing(date(2026, 12, 13)).id, "2026-27")
        XCTAssertEqual(Season.containing(date(2027, 1, 5)).id, "2026-27")
        XCTAssertEqual(Season.containing(date(2027, 7, 31)).id, "2026-27")
        XCTAssertEqual(Season.containing(date(2027, 8, 1)).id, "2027-28")
        XCTAssertEqual(Season.containing(date(2026, 7, 31)).id, "2025-26")
    }

    func testSeasonNames() {
        XCTAssertEqual(Season(startYear: 2026).id, "2026-27")
        XCTAssertEqual(Season(startYear: 2026).title, "2026/27")
        XCTAssertEqual(Season(startYear: 2008).title, "2008/09")
        XCTAssertEqual(Season(startYear: 2099).id, "2099-00")
    }

    func testSeasonParsing() {
        XCTAssertEqual(Season(id: "2026-27")?.startYear, 2026)
        XCTAssertEqual(Season(id: "2026/27")?.startYear, 2026)
        XCTAssertNil(Season(id: "2026-28"))
        XCTAssertNil(Season(id: "26-27"))
        XCTAssertNil(Season(id: "abc"))
        XCTAssertNil(Season(id: ""))
    }

    func testSeasonOrderAndBounds() {
        XCTAssertTrue(Season(startYear: 2025) < Season(startYear: 2026))
        let season = Season(startYear: 2026)
        let calendar = Season.viennaCalendar
        let start = season.startDate()!
        let end = season.endDate()!
        XCTAssertEqual(calendar.component(.year, from: start), 2026)
        XCTAssertEqual(calendar.component(.month, from: start), 8)
        XCTAssertEqual(calendar.component(.day, from: start), 1)
        XCTAssertEqual(calendar.component(.year, from: end), 2027)
        XCTAssertEqual(calendar.component(.month, from: end), 7)
        XCTAssertEqual(calendar.component(.day, from: end), 31)
    }

    // MARK: Federations

    func testFederationFromCompetitionName() {
        let cases: [(String, String)] = [
            ("StVV - 2. Gebietsliga Damen", "stvv"),
            ("SVV - 1. Landesliga Herren", "svv"),
            ("NÖVV - Cup Damen", "noevv"),
            ("OÖVV - 1.Landesliga Herren", "ooevv"),
            ("VVV - Vorarlberg Cup Herren", "vvv"),
            ("WVV - Damen", "wvv"),
            ("Austrian Volley League Men", "oevv"),
            ("2. Bundesliga Damen", "oevv"),
            ("U20 männlich", "oevv")
        ]
        for (name, expected) in cases {
            XCTAssertEqual(FederationCatalog.federation(forCompetitionName: name).id, expected, name)
        }
    }

    func testFederationCatalog() {
        let all = FederationCatalog.all
        XCTAssertEqual(all.count, 10)
        XCTAssertEqual(Set(all.map { $0.id }).count, all.count)
        for federation in FederationCatalog.withoutSource {
            XCTAssertEqual(federation.availability, .notIntegrated, federation.id)
            XCTAssertNil(federation.shortName, federation.id)
        }
        XCTAssertEqual(FederationCatalog.national.displayName, "Österreichischer Volleyball Verband (ÖVV)")
        XCTAssertEqual(FederationCatalog.federation(id: "stvv")?.stateKey, "steiermark")
    }

    // MARK: Categories

    func testCategoryDetection() {
        let cases: [(String, CompetitionCategory)] = [
            ("Austrian Volley League Men", .league),
            ("Austrian Volley League Women", .league),
            ("2. Bundesliga Herren", .league),
            ("Österreichischer Cup Herren", .cup),
            ("U20 männlich", .youth),
            ("NÖVV - 1. Landesliga Herren", .league),
            ("NÖVV - 1. Klasse Damen", .league),
            ("NÖVV - Cup Damen", .cup),
            ("OÖVV - Harald Rößler Cup Damen", .cup),
            ("SVV - LCUP Herren", .cup),
            ("StVV - Styrian Cup Damen", .cup),
            ("StVV - 2. Gebietsliga Damen", .league),
            ("WVV - Herren", .league),
            ("WVV - Cup Damen", .cup),
            ("VVV - Vorarlberg Cup Herren", .cup),
            ("Beach Tour", .beach),
            ("Sommerturnier", .tournament),
            ("Irgendwas", .other)
        ]
        for (name, expected) in cases {
            XCTAssertEqual(CompetitionCategory.detect(in: name), expected, name)
        }
    }

    // MARK: Snapshots

    func testSnapshotStartsEmptyAndSurvivesEncoding() throws {
        let snapshot = CompetitionSnapshot(competitionID: "58228", seasonID: "2026-27")
        XCTAssertTrue(snapshot.entries.isEmpty)
        XCTAssertTrue(snapshot.fixtures.isEmpty)
        XCTAssertNil(snapshot.teamsFetchedAt)
        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(CompetitionSnapshot.self, from: data)
        XCTAssertEqual(decoded, snapshot)
    }

    // MARK: Assigning fixtures to a competition

    func testRowTextDecidesWhichCompetitionAMatchBelongsTo() {
        let name = "StVV - 2. Gebietsliga Damen"
        let title = "2. Gebietsliga Damen"
        let neighbours = ["VBC Stainach", "UVC Graz 5"]
        // The row names the league (with or without association prefix).
        XCTAssertTrue(CompetitionMatching.belongs(rowText: "2. Gebietsliga Damen", competitionName: name, competitionTitle: title,
                                                  opponent: "UVC Graz 5", competitionTeamNames: neighbours))
        XCTAssertTrue(CompetitionMatching.belongs(rowText: "StVV - 2. Gebietsliga Damen", competitionName: name, competitionTitle: title,
                                                  opponent: "Unbekannt", competitionTeamNames: neighbours))
        // A cup match against a team of the same league is not a league match, although the opponent is in the league.
        XCTAssertFalse(CompetitionMatching.belongs(rowText: "StVV - Styrian Cup Damen", competitionName: name, competitionTitle: title,
                                                   opponent: "UVC Graz 5", competitionTeamNames: neighbours))
    }

    func testRowWithoutTextFallsBackToTheOpponent() {
        let name = "StVV - 2. Gebietsliga Damen"
        let neighbours = ["VBC Stainach", "UVC Graz 5"]
        XCTAssertTrue(CompetitionMatching.belongs(rowText: "", competitionName: name, competitionTitle: name,
                                                  opponent: "UVC Graz 5", competitionTeamNames: neighbours))
        XCTAssertFalse(CompetitionMatching.belongs(rowText: "  ", competitionName: name, competitionTitle: name,
                                                   opponent: "Fremdverein", competitionTeamNames: neighbours))
    }

    func testShortTextsAreNotComparedByContainment() {
        // "Damen" must not match every women's competition.
        XCTAssertFalse(CompetitionMatching.rowFits(rowText: "Damen", competitionName: "WVV - Landesliga Damen",
                                                   competitionTitle: "Landesliga Damen"))
        // Men's and women's league of the same name are different competitions.
        XCTAssertFalse(CompetitionMatching.rowFits(rowText: "Landesliga Herren", competitionName: "WVV - Landesliga Damen",
                                                   competitionTitle: "Landesliga Damen"))
        XCTAssertTrue(CompetitionMatching.rowFits(rowText: "Landesliga Damen", competitionName: "WVV - Landesliga Damen",
                                                  competitionTitle: "Landesliga Damen"))
    }

    func testNormalisingIgnoresCaseSpacesAndAccents() {
        XCTAssertEqual(CompetitionMatching.normalized("ÖVV - Österreichischer Cup"), "ovvosterreichischercup")
        XCTAssertTrue(CompetitionMatching.sameName("UVC  Graz", "uvc graz 5"))
        XCTAssertFalse(CompetitionMatching.sameName("", "uvc graz"))
    }
}
