import Foundation

extension Sample {
    /// Invented hearing for the picture and the tests: Erik has two clinic tests, an own tone check, an aid with care, tinnitus notes and loud days.
    static func addHorsel(to d: inout AppData, today: String = Day.today) {
        let ago = { (n: Int) in Day.adding(today, days: -n) ?? today }
        let m = HearingTest.missing
        d.hearingTests += [
            HearingTest(id: "hearing_erik_1", meta: meta(erik), day: ago(900), place: "Audionomen Norrköping", left: [10, 15, 20, 25, 35, 45], right: [10, 10, 15, 20, 30, 40], speechLeft: 96, speechRight: 100),
            HearingTest(id: "hearing_erik_2", meta: meta(erik), day: ago(120), place: "Audionomen Norrköping", left: [15, 20, 25, 30, 40, 55], right: [10, 15, 20, 25, 35, 45], speechLeft: 92, speechRight: 96, note: "Kontroll efter tinnitus."),
            HearingTest(id: "hearing_erik_3", meta: meta(erik), day: ago(10), source: "egen", place: "Egen tonkoll i appen", left: [10, 10, 20, 20, 30, m], right: [10, 10, 10, 20, 20, m], note: HearingRules.ownCheckNote),
            HearingTest(id: "hearing_maria_1", meta: meta(maria), day: ago(400), place: "Vårdcentralen", left: [5, 10, 10, 15, 15, 20], right: [5, 5, 10, 10, 15, 20]),
        ]
        d.hearingAids += [
            HearingAid(id: "hearaid_erik_1", meta: meta(erik), name: "Phonak Audéo", side: "bada", boughtDay: ago(100), warrantyTo: Day.adding(today, days: 60) ?? today, care: [
                HearingCare(day: ago(90), kind: "justering", note: "Första inställningen"), HearingCare(day: ago(30), kind: "batteri"), HearingCare(day: ago(5), kind: "filter")]),
        ]
        d.earProblems += [
            EarProblem(id: "ear_erik_1", meta: meta(erik), day: ago(30), kind: "tinnitus", side: "vanster", strength: 4, tried: "Ljud på natten", helped: "lite", note: "Värst på kvällen."),
            EarProblem(id: "ear_erik_2", meta: meta(erik), day: ago(150), kind: "vax", side: "hoger", note: "Spolades hos vårdcentralen."),
        ]
        d.noiseNotes += [
            NoiseNote(id: "noise_erik_1", meta: meta(erik), day: ago(14), what: "Konsert", hours: 3, protected: "ja"),
            NoiseNote(id: "noise_erik_2", meta: meta(erik), day: ago(40), what: "Slåttermaskin", hours: 1.5, protected: "nej"),
        ]
    }
}
