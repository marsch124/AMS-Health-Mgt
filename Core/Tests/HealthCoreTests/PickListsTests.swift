import XCTest
@testable import HealthCore

/// The lists with a search (1.6.4). SearchPick.swift and PickLists.swift here are links to the app's own files.
final class PickListsTests: XCTestCase {
    private let names = ["Zürich note", "Alpha", "Beta", "Alpine tent", "Crème", "Øre", "New Alpha"] + (1...60).map { "Thing \($0)" }
    private var sample: [PickItem<Int>] {
        [PickItem(id: -1, name: "None", pinned: true)] + names.enumerated().map { i, n in PickItem(id: i, name: n, detail: i == 2 ? "garden" : "", section: i < 7 ? "First" : "Many", symbol: "tag") }
    }

    func testSearchPickFindsAndOrders() {
        let n = { (t: String) in PickSearch.hits(t, in: self.sample).map(\.name) }
        XCTAssertEqual(n("alp"), ["Alpha", "Alpine tent", "New Alpha"])
        XCTAssertEqual(n("creme"), ["Crème"]); XCTAssertEqual(n("ore"), ["Øre"]); XCTAssertEqual(n("GARDEN"), ["Beta"])
        XCTAssertEqual(n("tent alp"), ["Alpine tent"]); XCTAssertEqual(n("  ").first, "None"); XCTAssertEqual(n("qqq"), [])
        let two = [PickItem(id: 1, name: "Insurance car"), PickItem(id: 2, name: "Insurance"), PickItem(id: 3, name: "Mal")]
        XCTAssertEqual(PickSearch.hits("insurance", in: two).map(\.id), [2, 1]); XCTAssertEqual(PickSearch.newName("M\u{E5}l", in: two), "M\u{E5}l")
        XCTAssertEqual(PickSearch.hits("co2", in: [PickItem(id: 1, name: "CO\u{2082} table")]).count, 1)
        XCTAssertNil(PickSearch.newName("alpha ", in: sample)); XCTAssertEqual(PickSearch.newName(" Gamma ", in: sample), "Gamma")
    }

    func testNoneStandsFirstAndAChosenValueThatIsGoneStays() {
        let visits = [TimelineEntry(id: "v1", day: "2026-11-12", kind: "kiropraktor", title: "", contact: "Exempelkliniken"),
                      TimelineEntry(id: "v2", day: "2026-10-01", kind: "lakarbesok", title: "Uppföljning")]
        let list = [PickLists.none("Inget besök")] + PickLists.visits(visits)
        XCTAssertEqual(list.map(\.name), ["Inget besök", "2026-11-12 · Kiropraktor", "2026-10-01 · Uppföljning"])
        XCTAssertEqual(PickSearch.hits("exempel", in: list).map(\.id), ["v1"]); XCTAssertEqual(PickSearch.hits("läkar", in: list).map(\.id), ["v2"])
        XCTAssertEqual(PickLists.keeping("", list).count, 3); XCTAssertEqual(PickLists.keeping("v2", list).count, 3)
        XCTAssertEqual(PickLists.keeping("gone", list, word: "Besöket finns inte längre").last?.name, "Besöket finns inte längre")
    }

    func testFixedListsHaveUniqueIdsAndProductsAreFoundByDisease() {
        let facts = VaccineFacts.shared
        for l in [PickLists.visitKinds, PickLists.zones, PickLists.products(facts), PickLists.diseases(facts)] { XCTAssertEqual(Set(l.map(\.id)).count, l.count); XCTAssertGreaterThan(l.count, 12) }
        XCTAssertTrue(PickSearch.hits("tbe", in: PickLists.products(facts)).map(\.id).contains("Encepur"))
        XCTAssertNil(PickLists.diseaseWords([], facts))
    }
}
