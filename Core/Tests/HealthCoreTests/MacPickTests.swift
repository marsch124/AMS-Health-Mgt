import XCTest
@testable import HealthCore

final class MacPickTests: XCTestCase {
    func testOpenFirstRule() {
        XCTAssertEqual(MacPick.initial(current: nil, available: ["a", "b"], openFirst: true), "a")
        XCTAssertEqual(MacPick.initial(current: "b", available: ["a", "b"], openFirst: true), "b")
        XCTAssertEqual(MacPick.initial(current: "x", available: ["a", "b"], openFirst: true), "a")
        XCTAssertNil(MacPick.initial(current: nil, available: ["a", "b"], openFirst: false))
        XCTAssertEqual(MacPick.initial(current: "b", available: ["a", "b"], openFirst: false), "b")
        XCTAssertNil(MacPick.initial(current: "x", available: [String](), openFirst: true))
    }
}
