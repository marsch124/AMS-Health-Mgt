import Foundation

// Invented hypersensitivities, a pen and two emergency cards (0.9). No real person, no real clinic ("Exempel").
public extension Sample {
    static func addAllergier(to d: inout AppData, today: String = Day.today) {
        func a(_ id: String, _ who: String, _ substance: String, _ category: String, _ type: String, _ reaction: String, certainty: String = "misstankt",
               by: String = "", confirmed: String = "", first: String = "", anaphylaxis: Bool = false, group: String = "", ended: String = "", why: String = "", note: String = "") -> Allergy {
            Allergy(id: id, meta: meta(who), substance: substance, category: category, type: type, reaction: reaction, anaphylaxis: anaphylaxis, group: group,
                    certainty: certainty, confirmedBy: by, confirmedDay: confirmed, firstDay: first, endedDay: ended, endedWhy: why,
                    onCard: ended.isEmpty && AllergiRules.cardDefault(type: type), note: note)
        }
        d.allergies += [
            a("al_pen", erik, "Penicillin", "lakemedel", "allergi", "nässelutslag, svullna läppar", certainty: "bekraftad", by: "Exempel Allergimottagning", confirmed: "2019", first: "1994", group: "penicilliner"),
            a("al_geting", erik, "Getingstick", "insekt", "allergi", "andnöd, svullnad i ansiktet", certainty: "bekraftad", by: "Exempel Allergimottagning", confirmed: "2021-08-17", first: "2021-07", anaphylaxis: true,
              note: "# Efter sticket 2021\nÅkte ambulans. **Adrenalinpenna** utskriven efteråt.\n- [ ] Fråga om vaccination mot getinggift"),
            a("al_bjork", erik, "Björkpollen", "pollen", "allergi", "rinnande näsa, kliande ögon", certainty: "bekraftad", by: "Vårdcentralen Exempelgården", confirmed: "2008", first: "2005"),
            a("al_jord", erik, "Jordnötter", "mat", "okant", "klåda i munnen", first: "2024"),
            a("al_laktos", erik, "Laktos", "mat", "intolerans", "ont i magen"),
            a("al_kodein", erik, "Kodein", "lakemedel", "biverkning", "illamående", first: "2016", ended: "2022-03-10", why: "Tål enligt läkare efter ny prövning."),
            a("al_katt", maria, "Katt", "djur", "allergi", "nysningar"),
        ]
        let month = String((Day.adding(today, months: 3) ?? today).prefix(7))
        d.pens += [RescuePen(id: "pen_e1", meta: meta(erik), name: "Exempelpenna 300 mikrogram", expiry: month, count: 2, place: "röda väskan i hallen")]
        d.medicines += [Medicine(id: "m_tunn", meta: meta(erik), name: "Exempelxaban", dosage: "1 tablett morgon och kväll", area: "Hjärta", inUse: true, startDay: "2023-02-01")]
        if let i = d.medicines.firstIndex(where: { $0.id == "m_tunn" }) { d.medicines[i].strength = "5 mg"; d.medicines[i].atc = "B01AF02"; d.medicines[i].kind = "recept"; d.medicines[i].reason = "mot blodpropp" }
        if let i = d.people.firstIndex(where: { $0.id == erik }) {
            d.people[i].bloodType = "A RhD positiv"; d.people[i].bloodTypeSource = "blodgivarkort"; d.people[i].implants = "Inga"
            d.people[i].importantToKnow = "Bär hörapparat på höger öra."; d.people[i].cardConditions = "Förmaksflimmer"; d.people[i].language = "svenska"
            d.people[i].emergencyContacts = [EmergencyContact(id: "ice_1", name: "Maria Testsson", relation: "maka", phone: "070-555 01 23"),
                                             EmergencyContact(id: "ice_2", name: "Jonas Testsson", relation: "son", phone: "070-555 01 45")]
            d.people[i].allergyPlan = "# Vid getingstick\n- Ta adrenalinpennan **direkt** i lårets utsida\n- Ring 112\n- Lägg dig ner med benen högt"
        }
        if let i = d.people.firstIndex(where: { $0.id == maria }) {
            d.people[i].noKnownDrugAllergies = true
            d.people[i].emergencyContacts = [EmergencyContact(id: "ice_3", name: "Erik Testsson", relation: "make", phone: "070-555 01 67")]
        }
    }
}
