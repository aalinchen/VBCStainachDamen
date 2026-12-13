import XCTest
@testable import VolleyDomain

final class PageProbeTests: XCTestCase {
    func testOnlyKnownPageKindsAreAllowed() {
        XCTAssertTrue(ProbePath.isAllowed("/levels/62835"))
        XCTAssertTrue(ProbePath.isAllowed("/levels/62835/12"))
        XCTAssertTrue(ProbePath.isAllowed("/teams/72616"))
        XCTAssertTrue(ProbePath.isAllowed("/teams/72616/upcoming"))
        XCTAssertTrue(ProbePath.isAllowed("/matches/36662"))

        XCTAssertFalse(ProbePath.isAllowed("/"))
        XCTAssertFalse(ProbePath.isAllowed("/levels/"))
        XCTAssertFalse(ProbePath.isAllowed("/levels/abc"))
        XCTAssertFalse(ProbePath.isAllowed("/admin"))
        XCTAssertFalse(ProbePath.isAllowed("/levels/1/2/3"))
        XCTAssertFalse(ProbePath.isAllowed("/teams/1/roster"))
        XCTAssertFalse(ProbePath.isAllowed("https://example.com/levels/1"))
    }

    func testNormalizingInput() {
        XCTAssertEqual(ProbePath.normalized("https://volleynet.at/levels/62835?tab=teams#x"), "/levels/62835")
        XCTAssertEqual(ProbePath.normalized("https://www.volleynet.at/teams/72616/"), "/teams/72616")
        XCTAssertEqual(ProbePath.normalized("levels/62835"), "/levels/62835")
        XCTAssertEqual(ProbePath.normalized("  /matches/36662  "), "/matches/36662")
        XCTAssertNil(ProbePath.normalized("62835"))
        XCTAssertNil(ProbePath.normalized("https://example.com/levels/1"))
        XCTAssertNil(ProbePath.normalized(""))
    }

    func testJSONShapeShowsKeysAndKindsButNoValues() {
        let json = Data("{\"a\":{\"b\":[1,2],\"c\":\"geheim\"},\"d\":null,\"e\":true}".utf8)
        let lines = JSONShape.lines(from: json)
        XCTAssertEqual(lines, [
            "Wurzel: Objekt (3 Schlüssel)",
            "  a: Objekt (2 Schlüssel)",
            "    b: Liste (Länge 2)",
            "      [0]: Zahl oder Wahrheitswert",
            "    c: Text",
            "  d: null",
            "  e: Zahl oder Wahrheitswert"
        ])
        XCTAssertFalse(lines.joined().contains("geheim"))
    }

    func testJSONShapeHandlesInvalidInput() {
        XCTAssertEqual(JSONShape.lines(from: Data("kein json".utf8)), ["(kein lesbares JSON)"])
    }

    func testJSONShapeStopsAtTheLineLimit() {
        var object: [String] = []
        for index in 0..<50 {
            object.append("\"k\(index)\":{\"x\":1}")
        }
        let json = Data(("{" + object.joined(separator: ",") + "}").utf8)
        let lines = JSONShape.lines(from: json, maxDepth: 6, maxLines: 10)
        XCTAssertEqual(lines.count, 11)
        XCTAssertEqual(lines.last, "... (gekürzt)")
    }

    func testKeyCensusCountsPlainAndEscapedKeys() {
        let text = #"{"aa":1,"bb":{"aa":2,"cc":3}} \"aa\":4"#
        XCTAssertEqual(KeyCensus.top(in: text), ["aa ×3", "bb ×1", "cc ×1"])
        XCTAssertEqual(KeyCensus.top(in: text, limit: 1), ["aa ×3"])
        XCTAssertEqual(KeyCensus.top(in: "kein Schlüssel hier"), [])
    }

    func testTagCensusCountsWholeTagsOnly() {
        let html = "<table><tr><td>x</td></tr><tr><td>y</td></tr></table><a href=\"/x\">l</a><abbr>z</abbr>"
        XCTAssertEqual(PageAnalysis.tagCensus(html),
                       "table 1, tr 2, li 0, a 1, h1 0, h2 0, h3 0, img 0, button 0, select 0, option 0, nav 0, section 0, script 0")
    }

    func testScriptBlocksAreFoundCaseInsensitively() {
        let html = "<p>x</p><script>var a=1;</script><SCRIPT type=\"application/json\">{\"k\":1}</SCRIPT>"
        let blocks = PageAnalysis.scriptBlocks(in: html)
        XCTAssertEqual(blocks.count, 2)
        XCTAssertEqual(blocks.first, "<script>var a=1;</script>")
        XCTAssertEqual(blocks.last, "<SCRIPT type=\"application/json\">{\"k\":1}</SCRIPT>")
    }

    func testScriptCensusDescribesEmbeddedData() {
        let html = "<html><script id=\"__NEXT_DATA__\" type=\"application/json\">{\"props\":{\"teams\":[{\"id\":1}]}}</script></html>"
        let text = PageAnalysis.scriptCensus(html).joined(separator: "\n")
        XCTAssertTrue(text.contains("Skript-Blöcke: 1"))
        XCTAssertTrue(text.contains("__NEXT_DATA__ ×1"))
        XCTAssertTrue(text.contains("props: Objekt (1 Schlüssel)"))
        XCTAssertTrue(text.contains("teams: Liste (Länge 1)"))
    }

    func testScriptCensusWithoutScripts() {
        let lines = PageAnalysis.scriptCensus("<p>nur Text</p>")
        XCTAssertEqual(lines.first, "Skript-Blöcke: 0, zusammen 0 Bytes")
        XCTAssertTrue(lines.contains("Hinweise auf eingebettete Daten: keine"))
    }
}
