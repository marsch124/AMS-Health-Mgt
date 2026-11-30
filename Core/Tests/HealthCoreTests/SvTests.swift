import XCTest
@testable import HealthCore

final class SvTests: XCTestCase {
    func testSwedishNumbersAreReadAsPrinted() {
        XCTAssertEqual(Sv.number("0,5").value, 0.5); XCTAssertEqual(Sv.number("5").value, 5)
        XCTAssertEqual(Sv.number("0,5").value == Sv.number("5").value, false, "0,5 is never 5")
        XCTAssertEqual(Sv.number("<5").value, 5); XCTAssertEqual(Sv.number("<5").comparator, "<")
        XCTAssertEqual(Sv.number("> 90").value, 90); XCTAssertEqual(Sv.number("> 90").comparator, ">")
        XCTAssertEqual(Sv.number("1 250").value, 1250); XCTAssertEqual(Sv.number("5.1").value, 5.1)
        XCTAssertNil(Sv.number("Negativ").value); XCTAssertNil(Sv.number("1,2,3").value); XCTAssertNil(Sv.number("").value)
    }
    func testRangesAsPrinted() {
        XCTAssertEqual(Sv.range("3,5–5,0").low, 3.5); XCTAssertEqual(Sv.range("3,5–5,0").high, 5.0)
        XCTAssertEqual(Sv.range("31 - 46").low, 31); XCTAssertEqual(Sv.range("0,40-4,0").high, 4.0)
        XCTAssertNil(Sv.range("<5").low); XCTAssertEqual(Sv.range("<5").high, 5)
        XCTAssertEqual(Sv.range(">1,0").low, 1.0); XCTAssertNil(Sv.range(">1,0").high)
        XCTAssertNil(Sv.range("se kommentar").low); XCTAssertNil(Sv.range("").high)
    }
    func testNumbersAreShownTheSwedishWay() {
        XCTAssertEqual(Sv.text(5.1), "5,1"); XCTAssertEqual(Sv.text(36), "36"); XCTAssertEqual(Sv.text(78.4, decimals: 1), "78,4")
        XCTAssertEqual(Sv.kronor(1250), "1\u{00A0}250 kr")
    }
    func testAReadResultToleratesMissingKeys() throws {
        let r = try JSONDecoder.app.decode(ReadResult.self, from: Data(#"{"kind":"labbsvar","labs":[{"analysis":"B-HbA1c","value":"36","unit":"mmol/mol"}]}"#.utf8))
        XCTAssertEqual(r.labs.first?.analysis, "B-HbA1c"); XCTAssertEqual(r.labs.first?.sure, true); XCTAssertTrue(r.doses.isEmpty)
    }
}
