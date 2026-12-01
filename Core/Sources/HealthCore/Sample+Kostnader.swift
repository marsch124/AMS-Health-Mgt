import Foundation

// Invented pharmacy purchases, other costs and a few priced doctor visits (0.10 Kostnader). Pharmacies and clinics are
// called "Exempel"; amounts are made up; days move with today. "pay_e1" is Erik's pharmacy purchase.
public extension Sample {
    static func addKostnader(to d: inout AppData, today: String = Day.today) {
        let ago = { (n: Int) in Day.adding(today, days: -n) ?? today }
        func v(_ id: String, _ n: Int, _ kind: String, _ title: String, cost: Double, who: String = erik, contact: String, ceiling: String = "") -> TimelineEntry {
            var e = TimelineEntry(id: id, meta: meta(who), day: ago(n), kind: kind, title: title, contact: contact, cost: cost, status: "klar")
            e.ceiling = ceiling
            return e
        }
        d.timeline += [
            v("v_kost1", 130, "lakarbesok", "Läkarbesök, vårdcentralen", cost: 250, contact: "Vårdcentralen Exempelgården"),
            v("v_kost2", 75, "fysioterapi", "Fysioterapi, axeln", cost: 200, contact: "Exempel Fysio"),
            v("v_kost3", 22, "lakarbesok", "Privat läkare, hudkontroll", cost: 1200, contact: "Exempel Privatläkare", ceiling: "nej"),
            v("v_kost4", 400, "lakarbesok", "Läkarbesök, vårdcentralen", cost: 250, contact: "Vårdcentralen Exempelgården"),
            v("v_kost_m1", 50, "lakarbesok", "Läkarbesök, vårdcentralen", cost: 250, who: maria, contact: "Vårdcentralen Exempelgården"),
            v("v_kost_m2", 20, "lakarbesok", "Läkarbesök, ryggen", cost: 250, who: maria, contact: "Vårdcentralen Exempelgården"),
        ]
        func p(_ id: String, _ who: String, _ n: Int, _ kind: String, _ amount: Double, _ what: String, place: String, counts: String = "", meds: [String] = [], note: String = "") -> Payment {
            Payment(id: id, meta: meta(who), day: ago(n), kind: kind, amount: amount, what: what, medicineIDs: meds, counts: counts, place: place, note: note)
        }
        d.payments += [
            p("pay_e1", erik, 45, "apotek", 189.5, "Omeprazol 20 mg, 56 st", place: "Exempelapoteket", meds: ["med_deslo"]),
            p("pay_e2", erik, 15, "apotek", 412, "Exempelxaban 5 mg, 100 st", place: "Exempelapoteket"),
            p("pay_e3", erik, 100, "annat", 349, "Ortopedisk sula", place: "Exempel Ortopedteknik", note: "Efter besöket hos fysioterapeuten."),
            p("pay_e4", erik, 410, "apotek", 640, "Desloratadin 5 mg, 100 st", place: "Exempelapoteket"),
            p("pay_m1", maria, 30, "apotek", 285, "Exempelmedel 10 mg, 30 st", place: "Exempelapoteket"),
            p("pay_m2", maria, 8, "apotek", 96, "Receptfritt, nässpray", place: "Exempelapoteket", counts: "nej"),
        ]
    }
}
