import XCTest
@testable import HealthCore

/// 1.5.5: the All keys window.
final class AllKeysSvTests: XCTestCase {
    func testTheKeyCardsHaveNoKeyOrIdTwice() {
        let lines = AllKeysSv.cards.flatMap(\.lines)
        XCTAssertEqual(Set(lines.map(\.id)).count, lines.count)
        XCTAssertEqual(Set(lines.map(\.key)).count, lines.count)
        XCTAssertTrue(AllKeysSv.cards.allSatisfy { (1...5).contains($0.lines.count) })
        XCTAssertTrue(lines.contains { $0.title == "Visa alla tangenter" && $0.key == "⇧⌘?" })
    }
}
