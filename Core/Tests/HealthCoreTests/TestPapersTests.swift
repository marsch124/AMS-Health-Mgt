import XCTest
@testable import HealthCore

/// The invented reader test papers (Tools/make-test-papers.swift): every answer decodes as ReadResult, has its paper beside it, and there are enough of them.
final class TestPapersTests: XCTestCase {
    private func readingFolder() throws -> URL {
        // Fixtures are copied as a folder resource ("Fixtures"), so look inside it.
        let base = try XCTUnwrap(Bundle.module.resourceURL).appendingPathComponent("Fixtures/reading")
        return base
    }

    func testEveryAnswerDecodesAndHasItsPaper() throws {
        let folder = try readingFolder()
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        let answers = names.filter { $0.hasSuffix(".answer.json") }
        XCTAssertGreaterThanOrEqual(answers.count, 28, "the test set needs at least 28 papers")
        var counts = ["lab": 0, "browser": 0, "vaccin": 0, "kvitto": 0, "safety": 0]
        for a in answers {
            let base = String(a.dropLast(".answer.json".count))
            let data = try Data(contentsOf: folder.appendingPathComponent(a))
            let r = try JSONDecoder.app.decode(ReadResult.self, from: data)
            XCTAssertFalse(r.personName.isEmpty, "\(base): a name")
            let paper = ["pdf", "jpg", "png"].map { folder.appendingPathComponent("\(base).\($0)") }.first { FileManager.default.fileExists(atPath: $0.path) }
            XCTAssertNotNil(paper, "\(base): paper beside the answer")
            if let p = paper { XCTAssertLessThan(try Data(contentsOf: p).count, 400_000, "\(base): small fixture") }
            let meta = (try JSONSerialization.jsonObject(with: data) as? [String: Any])?["_meta"] as? [String: Any]
            if let g = meta?["group"] as? String { counts[g, default: 0] += 1 }
        }
        XCTAssertGreaterThanOrEqual(counts["lab"] ?? 0, 10); XCTAssertGreaterThanOrEqual(counts["browser"] ?? 0, 4); XCTAssertGreaterThanOrEqual(counts["vaccin"] ?? 0, 6)
        XCTAssertGreaterThanOrEqual(counts["kvitto"] ?? 0, 6); XCTAssertGreaterThanOrEqual(counts["safety"] ?? 0, 3)
    }

    func testTheHalfCoveredBatchIsMarkedUnsure() throws {
        let folder = try readingFolder()
        let data = try Data(contentsOf: folder.appendingPathComponent("20-vaccin-yellow-card-erik.answer.json"))
        let r = try JSONDecoder.app.decode(ReadResult.self, from: data)
        XCTAssertEqual(r.doses.filter { !$0.sure }.count, 1); XCTAssertFalse(r.unclear.isEmpty)
    }
}
