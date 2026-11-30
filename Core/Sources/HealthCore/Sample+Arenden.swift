import Foundation

// Invented case folders for Erik (a knee case with questions, steps, a diary and visits) and one for Maria.
// Days are worked out from `today`, so "a visit the day after tomorrow" and "a step due today" are true whenever it is shown.
public extension Sample {
    static func addArenden(to d: inout AppData, today: String = Day.today) {
        func day(_ offset: Int) -> String { Day.adding(today, days: offset) ?? today }
        let knee = "cond_knae", bp = "cond_bt"
        d.conditions += [
            Condition(id: knee, meta: meta(erik), name: "Värk i höger knä", types: ["Värk i knä"], startDay: day(-35), status: "Pågår, läkaren utreder",
                      text: "Började efter en lång promenad. Värker mest i trappor.", consequences: "Trappor och cykling känns.", statedByDoctor: true),
            Condition(id: bp, meta: meta(maria), name: "Blodtryck vid kontroll", types: ["Blodtryck"], startDay: day(-60), status: "Uppföljning pågår",
                      text: "Kontrollerat på vårdcentralen.", statedByDoctor: false),
        ]
        // Two older visits get their case.
        if let i = d.timeline.firstIndex(where: { $0.id == "v_kiro1" }) { d.timeline[i].conditionIDs = ["cond_rygg"] }
        if let i = d.timeline.firstIndex(where: { $0.id == "v_lak1" }) { d.timeline[i].conditionIDs = [bp] }
        d.timeline += [
            TimelineEntry(id: "v_kn1", meta: meta(erik), day: day(-30), kind: "lakarbesok", title: "Läkarbesök, knät", text: "Första besöket för knät.", contact: "Exempelkliniken Allmän",
                          cost: 250, status: "klar", conditionIDs: [knee],
                          said: "Ingen svullnad. Ska följas några veckor.", next: "Boka sjukgymnast och komma tillbaka om fyra veckor.", afterAskedAt: t0),
            TimelineEntry(id: "v_kn2", meta: meta(erik), day: day(-1), kind: "kinaterapi", title: "Sjukgymnast, knät", text: "Genomgång av övningar.", contact: "Exempelkliniken Rörelse",
                          cost: 600, status: "klar", conditionIDs: [knee]),
            TimelineEntry(id: "v_kn3", meta: meta(erik), day: day(2), kind: "lakarbesok", title: "Läkarbesök, uppföljning knät", contact: "Exempelkliniken Allmän",
                          status: "bokad", conditionIDs: [knee]),
        ]
        func note(_ id: String, _ kind: String, _ text: String, day: String, level: Int? = nil, due: String = "", done: Bool = false, answer: String = "", visit: String = "",
                  who: String = erik, cond: String = knee) -> CaseNote {
            CaseNote(id: id, meta: meta(who), conditionID: cond, kind: kind, day: day, text: text, level: level, dueDay: due, doneAt: done ? t0 : nil, answer: answer, visitID: visit)
        }
        d.caseNotes += [
            note("n_q1", "fraga", "Behövs det röntgen eller ultraljud?", day: day(-12)),
            note("n_q2", "fraga", "Hur länge ska jag skona knät?", day: day(-9)),
            note("n_q3", "fraga", "Är det något i menisken?", day: day(-30), done: true, answer: "Läkaren kände ingen låsning. Vi följer upp om några veckor.", visit: "v_kn1"),
            note("n_s1", "steg", "Boka tid hos sjukgymnast", day: day(-29), due: today),
            note("n_s2", "steg", "Be om remiss till röntgen vid nästa besök", day: day(-1)),
            note("n_s3", "steg", "Köpa knästöd", day: day(-28), due: day(-20), done: true),
            note("n_d1", "dagbok", "Värker i trappor.", day: day(-27), level: 6),
            note("n_d2", "dagbok", "Lite bättre på morgonen.", day: day(-20), level: 5),
            note("n_d3", "dagbok", "Likadant som förra veckan.", day: day(-13), level: 5),
            note("n_d4", "dagbok", "Bra efter övningarna.", day: day(-6), level: 4),
            note("n_d5", "dagbok", "Nästan inget idag.", day: day(-1), level: 3),
            note("n_bq1", "fraga", "Ska jag mäta hemma, och hur ofta?", day: day(-20), who: maria, cond: bp),
        ]
        d.ownCare += [
            OwnCare(id: "care_kn_kyla", meta: meta(erik), day: day(-3), title: "Kyla på knät", types: ["Kyla"], dosage: ["15 minuter"], conditionIDs: [knee]),
            OwnCare(id: "care_kn_vila", meta: meta(erik), day: day(-10), title: "Vila från löpning", types: ["Vila"], dosage: [], conditionIDs: [knee]),
            OwnCare(id: "care_te", meta: meta(erik), day: day(-5), title: "Te med honung", types: ["Dryck"], dosage: ["2 koppar"]),
        ]
    }
}
