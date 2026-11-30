import Foundation

// Invented medicines, supplements, a prescription and intake ticks (0.5). Product names are generic ("Exempeltablett");
// only plain substance names are real words. "med_deslo" is made in Sample.swift (an old, Notion-style record); it is
// completed here so it keeps its id and gets the new fields.
public extension Sample {
    static func addLakemedel(to d: inout AppData, today: String = Day.today) {
        let ago = { (n: Int) in Day.adding(today, days: -n) ?? today }
        // Desloratadin: taken when needed, a pharmacy medicine.
        if let i = d.medicines.firstIndex(where: { $0.id == "med_deslo" }) {
            d.medicines[i].kind = "receptfritt"; d.medicines[i].strength = "5 mg"; d.medicines[i].reason = "mot pollenallergi"; d.medicines[i].asNeeded = true
        }
        d.medicines += [
            // A prescription with two moments, a reminder at the time, two withdrawals left and a last day 20 days from today.
            Medicine(id: "med_rx1", meta: meta(erik), name: "Exempeltablett", substance: "Enalapril", form: "tablett", dosage: "1 tablett morgon och kväll", inUse: true,
                     startDay: "2024-02-01", kind: "recept", strength: "10 mg", reason: "mot högt blodtryck", prescriber: "Läkare A. Exempel, Vårdcentralen Exempelgården",
                     slots: ["08:00", "20:00"], timeCritical: true, withdrawalsLeft: 2, validUntil: Day.adding(today, days: 20) ?? today),
            Medicine(id: "med_dvit", meta: meta(erik), name: "D-vitamin", form: "tablett", dosage: "1 tablett", inUse: true, startDay: "2025-10-01",
                     kind: "kosttillskott", strength: "20 µg", slots: ["Efter frukost"]),
            // A stopped one, with its reason.
            Medicine(id: "med_old", meta: meta(erik), name: "Exempelsalva", substance: "Hydrokortison", form: "salva", dosage: "Smörjas på 2 gånger per dag", inUse: false,
                     startDay: "2025-08-04", endDay: "2025-08-18", kind: "receptfritt", reason: "mot eksem på handen", stopReason: "Besvären gick över"),
            Medicine(id: "med_m_mag", meta: meta(maria), name: "Magnesium", form: "tablett", dosage: "1 tablett", inUse: true, startDay: "2026-03-01",
                     kind: "kosttillskott", strength: "300 mg", slots: ["Efter middag"]),
        ]
        // Intake ticks for the last days: the prescription at both moments, D-vitamin, one skipped with a reason, one "when needed".
        func tick(_ id: String, _ day: String, _ slot: String, _ status: String, at time: String, why: String = "") -> Intake {
            let m = d.medicines.first { $0.id == id }!
            return Intake(id: Intake.id(medicine: id, day: day, slot: slot), meta: meta(m.meta.personID), medicineID: id, day: day, slot: slot, status: status, why: why,
                          at: LakemedelRules.moment(day: day, time: time))
        }
        var ticks: [Intake] = []
        for n in 1...6 {
            let day = ago(n)
            ticks.append(tick("med_rx1", day, "08:00", "tagit", at: "08:05"))
            ticks.append(n == 2 ? tick("med_rx1", day, "20:00", "hoppat", at: "20:10", why: "ont i magen") : tick("med_rx1", day, "20:00", "tagit", at: "20:04"))
            ticks.append(tick("med_dvit", day, "Efter frukost", "tagit", at: "08:40"))
        }
        ticks.append(tick("med_rx1", today, "08:00", "tagit", at: "08:12"))
        ticks.append(tick("med_deslo", ago(3), "vb-0715", "tagit", at: "07:15"))
        d.intakes += ticks
        // The list was last compared 40 days ago.
        if let i = d.people.firstIndex(where: { $0.id == erik }) { d.people[i].medicineListCheckedDay = ago(40) }
    }
}
