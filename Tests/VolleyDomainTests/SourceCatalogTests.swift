import XCTest
@testable import VolleyDomain

final class SourceCatalogTests: XCTestCase {
    func testCatalogObeysItsOwnRules() {
        XCTAssertEqual(SourceCatalog.violations(), [])
    }

    func testSourceIDsAreUnique() {
        let ids = SourceCatalog.all.map { $0.id }
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testRefusedAndPartnerSourcesDeliverNothing() {
        XCTAssertEqual(SourceCatalog.volleynetLiveTicker.terms, .notAuthorised)
        XCTAssertEqual(SourceCatalog.volleyStation.terms, .partnerOnly)
        for source in [SourceCatalog.volleynetLiveTicker, SourceCatalog.volleyStation] {
            for capability in DataCapability.allCases {
                XCTAssertEqual(source.availability(of: capability), .notIntegrated, source.id + " " + capability.rawValue)
            }
        }
    }

    func testWhatTheAppReallyKnowsToday() {
        XCTAssertEqual(SourceCatalog.availability(of: .clubDirectory), .directoryOnly)
        XCTAssertEqual(SourceCatalog.availability(of: .teamDirectory), .partial)
        XCTAssertEqual(SourceCatalog.availability(of: .competitionDirectory), .partial)
        XCTAssertEqual(SourceCatalog.availability(of: .fixtures), .partial)
        XCTAssertEqual(SourceCatalog.availability(of: .results), .partial)
        XCTAssertEqual(SourceCatalog.availability(of: .standings), .notIntegrated)
        XCTAssertEqual(SourceCatalog.availability(of: .rosters), .notIntegrated)
        XCTAssertEqual(SourceCatalog.availability(of: .playerStatistics), .notIntegrated)
        XCTAssertEqual(SourceCatalog.availability(of: .news), .notIntegrated)
        XCTAssertEqual(SourceCatalog.availability(of: .beachTournaments), .notIntegrated)
    }

    func testManualLiveEntryDoesNotMakeLiveScoresLookAvailable() {
        XCTAssertEqual(SourceCatalog.availability(of: .liveScores), .notIntegrated)
        XCTAssertEqual(SourceCatalog.availability(of: .liveScores, includingOwnEntry: true), .partial)
    }

    func testNothingIsPromisedAsComplete() {
        for capability in DataCapability.allCases {
            XCTAssertNotEqual(SourceCatalog.availability(of: capability, includingOwnEntry: true), .complete, capability.rawValue)
        }
    }

    func testEveryCapabilityHasATitle() {
        for capability in DataCapability.allCases {
            XCTAssertFalse(capability.title.isEmpty, capability.rawValue)
        }
    }

    func testDescriptorLookup() {
        XCTAssertEqual(SourceCatalog.descriptor(id: "volleynet")?.operatorName, "Österreichischer Volleyball Verband (ÖVV)")
        XCTAssertNil(SourceCatalog.descriptor(id: "gibt-es-nicht"))
        XCTAssertNotNil(SourceCatalog.volleynet.note(for: .standings))
        XCTAssertEqual(SourceCatalog.sources(for: .rosters).count, 0)
        XCTAssertEqual(SourceCatalog.sources(for: .fixtures).map { $0.id }, ["volleynet"])
    }

    func testPlayersAndTournamentsCannotBeFollowedYet() {
        XCTAssertEqual(SourceCatalog.availability(of: FavoriteKind.player.requiredCapability), .notIntegrated)
        XCTAssertEqual(SourceCatalog.availability(of: FavoriteKind.tournament.requiredCapability), .notIntegrated)
        XCTAssertNotEqual(SourceCatalog.availability(of: FavoriteKind.team.requiredCapability), .notIntegrated)
        XCTAssertNotEqual(SourceCatalog.availability(of: FavoriteKind.club.requiredCapability), .notIntegrated)
        XCTAssertNotEqual(SourceCatalog.availability(of: FavoriteKind.competition.requiredCapability), .notIntegrated)
    }
}
