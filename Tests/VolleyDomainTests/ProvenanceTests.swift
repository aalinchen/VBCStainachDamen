import XCTest
@testable import VolleyDomain

final class ProvenanceTests: XCTestCase {
    func testAvailabilityTitlesAreTheFixedWording() {
        XCTAssertEqual(DataAvailability.complete.title, "Vollständig verfügbar")
        XCTAssertEqual(DataAvailability.partial.title, "Teilweise verfügbar")
        XCTAssertEqual(DataAvailability.directoryOnly.title, "Nur Verzeichnisdaten verfügbar")
        XCTAssertEqual(DataAvailability.notIntegrated.title, "Noch nicht integriert")
    }

    func testBestAvailability() {
        XCTAssertEqual(DataAvailability.best(of: []), .notIntegrated)
        XCTAssertEqual(DataAvailability.best(of: [.notIntegrated, .notIntegrated]), .notIntegrated)
        XCTAssertEqual(DataAvailability.best(of: [.directoryOnly, .partial, .notIntegrated]), .partial)
        XCTAssertEqual(DataAvailability.best(of: [.partial, .complete]), .complete)
        XCTAssertEqual(DataAvailability.best(of: [.notIntegrated, .directoryOnly]), .directoryOnly)
    }

    func testStatusEvaluation() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertEqual(DataStatus.evaluate(lastUpdated: nil, lastError: nil, lifetime: 600, now: now), .unknown)
        XCTAssertEqual(DataStatus.evaluate(lastUpdated: nil, lastError: "Fehler", lifetime: 600, now: now), .failed)
        XCTAssertEqual(DataStatus.evaluate(lastUpdated: now.addingTimeInterval(-300), lastError: nil, lifetime: 600, now: now), .current)
        XCTAssertEqual(DataStatus.evaluate(lastUpdated: now.addingTimeInterval(-900), lastError: nil, lifetime: 600, now: now), .outdated)
        XCTAssertEqual(DataStatus.evaluate(lastUpdated: now.addingTimeInterval(-10), lastError: "Fehler", lifetime: 600, now: now), .failed)
    }

    func testEntityIDRoundTrip() {
        let id = EntityID(source: "volleynet", kind: .team, external: "72616")
        XCTAssertEqual(id.rawValue, "volleynet:team:72616")
        let parsed = EntityID(rawValue: "volleynet:team:72616")
        XCTAssertEqual(parsed, id)
    }

    func testEntityIDKeepsColonsInTheExternalPart() {
        let parsed = EntityID(rawValue: "volleystation:match:2026:abc")
        XCTAssertEqual(parsed?.source, "volleystation")
        XCTAssertEqual(parsed?.kind, .match)
        XCTAssertEqual(parsed?.external, "2026:abc")
    }

    func testLegacyTeamIDsAreUnderstood() {
        let parsed = EntityID(rawValue: "ovv-72616")
        XCTAssertEqual(parsed?.source, "volleynet")
        XCTAssertEqual(parsed?.kind, .team)
        XCTAssertEqual(parsed?.external, "72616")
        XCTAssertEqual(EntityID.legacyTeamID(volleynetTeamID: "72616"), "ovv-72616")
    }

    func testInvalidIDsAreRejected() {
        XCTAssertNil(EntityID(rawValue: ""))
        XCTAssertNil(EntityID(rawValue: "ovv-"))
        XCTAssertNil(EntityID(rawValue: "ovv-abc"))
        XCTAssertNil(EntityID(rawValue: "volleynet:team"))
        XCTAssertNil(EntityID(rawValue: "volleynet:unbekannt:1"))
        XCTAssertNil(EntityID(rawValue: ":team:1"))
        XCTAssertNil(EntityID(rawValue: "volleynet:team:"))
        XCTAssertNil(EntityID(rawValue: "vbc-stainach-damen"))
    }

    func testProvenanceSurvivesEncoding() throws {
        let original = Provenance(dataSource: "volleynet", externalID: "72616",
                                  lastUpdated: Date(timeIntervalSince1970: 1_700_000_000), seasonID: "2026-27",
                                  dataAvailability: .partial, dataStatus: .current)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Provenance.self, from: data)
        XCTAssertEqual(decoded, original)
    }
}
