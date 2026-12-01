import XCTest
@testable import HealthCore

final class PollenTests: XCTestCase {
    func testLinesSortedLevelWordsAsPublishedAndOutOfSeasonTextUnchanged() {
        let types = Data(#"{"items":[{"id":"a","name":"Gräs"},{"id":"b","name":"Björk"},{"id":"c","name":"Al"}]}"#.utf8)
        let levels = Data(#"{"items":[{"level":0,"name":"Inga halter"},{"level":1,"name":"Låga"},{"level":5,"name":"Höga"}]}"#.utf8)
        let inSeason = Data(#"{"items":[{"startDate":"2026-05-02","endDate":"2026-05-04","text":"Höga halter av björkpollen väntas.","isEndOfSeason":false,"levelSeries":[{"pollenId":"a","level":1,"time":"2026-05-02T00:00:00"},{"pollenId":"b","level":5,"time":"2026-05-02T00:00:00"},{"pollenId":"c","level":0,"time":"2026-05-03T00:00:00"},{"pollenId":"x","level":3,"time":"2026-05-02T00:00:00"}]}]}"#.utf8)
        let out = Data(#"{"items":[{"startDate":"2026-11-23","endDate":"2026-11-23","text":"I slutet av september avslutades säsongens rapportering av pollenprognoser.","isEndOfSeason":true,"images":[],"levelSeries":[]}]}"#.utf8)
        let t = PollenRules.decodeTypes(types), l = PollenRules.decodeLevels(levels)
        let f = PollenRules.decodeForecast(inSeason)
        XCTAssertEqual(PollenRules.today(f!, types: t, levels: l, day: "2026-05-02"), [PollenLine(name: "Björk", level: 5, levelName: "Höga"), PollenLine(name: "Gräs", level: 1, levelName: "Låga")])
        XCTAssertEqual(PollenRules.state(f, types: t, levels: l, day: "2026-05-03"), .season([PollenLine(name: "Al", level: 0, levelName: "Inga halter")], "Höga halter av björkpollen väntas."))
        XCTAssertEqual(PollenRules.state(PollenRules.decodeForecast(out), types: t, day: "2026-12-01"), .outOfSeason("I slutet av september avslutades säsongens rapportering av pollenprognoser."))
        XCTAssertEqual(PollenRules.state(nil, types: t, day: "2026-12-01"), .nothing)
    }
}
