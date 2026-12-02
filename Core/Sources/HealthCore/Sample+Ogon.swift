import Foundation

extension Sample {
    /// Invented eyes for the picture and the tests: Erik has two clinic tests, an own sight check, two pairs of glasses with care, eye problems and screen days.
    static func addOgon(to d: inout AppData, today: String = Day.today) {
        let ago = { (n: Int) in Day.adding(today, days: -n) ?? today }
        d.eyeTests += [
            EyeTest(id: "eyetest_erik_1", meta: meta(erik), day: ago(800), place: "Optiker Norrköping", sphereLeft: -1.5, sphereRight: -1.25, cylLeft: -0.5, axisLeft: 90, visusLeft: 1.0, visusRight: 1.0, corrected: true, pressureLeft: 15, pressureRight: 16),
            EyeTest(id: "eyetest_erik_2", meta: meta(erik), day: ago(60), place: "Optiker Norrköping", sphereLeft: -1.75, sphereRight: -1.5, cylLeft: -0.5, cylRight: -0.25, axisLeft: 90, axisRight: 80, addition: 1.0, visusLeft: 1.0, visusRight: 1.25, corrected: true, pressureLeft: 14, pressureRight: 15, nextCheckDay: Day.adding(today, days: 40) ?? today, note: "Läsdel tillkom."),
            EyeTest(id: "eyetest_erik_3", meta: meta(erik), day: ago(8), source: "egen", place: "Egen synkoll i appen", visusLeft: 0.8, visusRight: 1.0, note: EyeRules.ownCheckNote),
            EyeTest(id: "eyetest_maria_1", meta: meta(maria), day: ago(300), place: "Synoptik", sphereLeft: 0.5, sphereRight: 0.75, visusLeft: 1.0, visusRight: 1.0),
        ]
        d.glasses += [
            Glasses(id: "glasses_erik_1", meta: meta(erik), name: "Vardagsglasögon", kind: "progressiva", lensType: "Reflexfri", boughtDay: ago(55), shop: "Optiker Norrköping", replaceBy: Day.adding(today, days: 30) ?? today, care: [GlassesCare(day: ago(20), kind: "justering", note: "Näsklämmor")]),
            Glasses(id: "glasses_erik_2", meta: meta(erik), name: "Gamla läsglasögon", kind: "las", boughtDay: ago(900), toDay: ago(55)),
        ]
        d.eyeProblems += [
            EyeProblem(id: "eyeprob_erik_1", meta: meta(erik), day: ago(25), kind: "torra", side: "bada", strength: 5, tried: "Ögondroppar", helped: "lite", note: "Värst efter långa skärmdagar."),
            EyeProblem(id: "eyeprob_erik_2", meta: meta(erik), day: ago(200), kind: "flugor", side: "vanster", note: "Kontrollerat hos optikern, inget att göra."),
        ]
        d.screenNotes += [
            ScreenNote(id: "screen_erik_1", meta: meta(erik), day: ago(2), hours: 9, rests: "nej", tired: 6),
            ScreenNote(id: "screen_erik_2", meta: meta(erik), day: ago(5), hours: 7, rests: "ja", tired: 3, note: "Gick ut vid lunch."),
        ]
    }
}
