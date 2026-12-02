import Foundation

// Invented people and values for tests, guide pictures and the first look. Nothing here is real.
public extension AppData {
    static var sample: AppData { Sample.make() }
}

public enum Sample {
    public static let erik = "p_sample_erik", maria = "p_sample_maria"
    static let t0 = Date(timeIntervalSince1970: 1_790_000_000)   // a fixed moment, so tests are steady

    static func meta(_ person: String, _ p: Provenance = .typed, origin: String = "", paper: String = "", printed: String = "") -> Meta {
        var m = Meta(personID: person, provenance: p, origin: origin, now: t0, by: "Erik")
        if !paper.isEmpty { m.source = SourceRef(paperID: paper, page: 1, x: 0.08, y: 0.32, w: 0.84, h: 0.05, printed: printed) }
        if p == .documentConfirmed { m.confirmedAt = t0 }
        return m
    }

    public static func make() -> AppData {
        var d = AppData()
        d.people = [
            Person(id: erik, meta: meta(""), name: "Erik Testsson", born: "1968-04-12", sex: "man", personnummer: "19680412-XXXX",
                   hypersensitivity: "Penicillin (utslag 1994, angivet av läkare)", medicinesNow: "Desloratadin 5 mg vid behov, D-vitamin 20 µg", order: 0),
            Person(id: maria, meta: meta(""), name: "Maria Testsson", born: "1970-09-03", sex: "kvinna", personnummer: "19700903-XXXX",
                   hypersensitivity: "Inga kända", medicinesNow: "Inga", order: 1),
        ]
        d.contacts = [
            Contact(id: "c_vc", meta: meta(""), name: "Vårdcentralen Exempelgården", kind: "vardcentral", phone: "011-555 01 20", address: "Exempelgatan 4, Exempelstad"),
            Contact(id: "c_vacc", meta: meta(""), name: "Vaccinmottagningen Hamnen", kind: "vaccination", phone: "011-555 01 44", address: "Kajgatan 2, Exempelstad"),
            Contact(id: "c_lab", meta: meta(""), name: "Provlabbet Öst", kind: "labb", web: "https://example.se"),
        ]
        d.papers = [
            Paper(id: "paper_vacc", meta: meta(erik), title: "Vaccinationskort", kind: "vaccination", day: "2024-05-14", file: "Erik Testsson/2024-05-14 Vaccinationskort.pdf",
                  originalName: "kort.pdf", pages: 1, status: .filed, summary: "Vaccinationskort med 6 doser.", unclear: ["Batchnummer för dos 2 är svårläst"], module: "vaccin", whoIssued: "Vaccinmottagningen Hamnen"),
            Paper(id: "paper_lab25", meta: meta(erik), title: "Labbsvar mars 2025", kind: "labbsvar", day: "2025-03-12", file: "Erik Testsson/2025-03-12 Labbsvar.pdf",
                  originalName: "provsvar.pdf", pages: 2, status: .confirmed, summary: "Blodprov 12 mars 2025, 9 värden.", module: "livslangd", whoIssued: "Provlabbet Öst"),
            Paper(id: "paper_lab26", meta: meta(erik), title: "Labbsvar oktober 2026", kind: "labbsvar", day: "2026-10-06", file: "Erik Testsson/2026-10-06 Labbsvar.pdf",
                  originalName: "provsvar-2026.pdf", pages: 2, status: .filed, summary: "Blodprov 6 oktober 2026, 9 värden.", module: "livslangd", whoIssued: "Provlabbet Öst"),
        ]
        func dose(_ id: String, _ p: String, _ product: String, _ dis: [String], _ day: String, _ label: String, _ n: Int, total: Int = 0, batch: String = "", given: Bool = true,
                  prov: Provenance = .documentConfirmed, paper: String = "paper_vacc") -> VaccineDose {
            VaccineDose(id: id, meta: meta(p, prov, paper: prov == .typed ? "" : paper, printed: "\(day) \(product) \(batch)"), product: product, diseases: dis, day: day, doseLabel: label,
                        doseNumber: n, seriesTotal: total, batch: batch, place: "Vaccinmottagningen Hamnen", vaccinator: "Sjuksköterska L. Exempel", country: "Sverige", given: given,
                        paperIDs: prov == .typed ? [] : [paper])
        }
        d.doses = [
            // Erik was 55 at his first TBE dose, so the 50-and-over schedule applies: four doses, then one after three years.
            dose("d_tbe1", erik, "FSME-Immun", ["tbe"], "2023-06-30", "Dos 1", 1, total: 4, batch: "VNR1A23"),
            dose("d_tbe2", erik, "FSME-Immun", ["tbe"], "2023-08-17", "Dos 2", 2, total: 4, batch: "VNR1B07", prov: .documentUnconfirmed),
            dose("d_tbe3", erik, "FSME-Immun", ["tbe"], "2023-10-19", "Dos 3", 3, total: 4, batch: "VNR1B31"),
            dose("d_tbe4", erik, "FSME-Immun", ["tbe"], "2024-06-03", "Dos 4", 4, total: 4, batch: "VNR2C11"),
            dose("d_dt", erik, "diTeBooster", ["difteri", "stelkramp"], "2015-03-09", "Påfyllnadsdos", 0, batch: "DT4471"),
            dose("d_cov3", erik, "Comirnaty", ["covid19"], "2022-02-16", "Dos 3", 3, batch: "FN4072"),
            dose("d_tbe5plan", erik, "FSME-Immun", ["tbe"], "2027-05-20", "Dos 5", 5, given: false, prov: .typed),
            dose("d_m_tbe1", maria, "Encepur", ["tbe"], "2022-06-30", "Dos 1", 1, total: 3, batch: "EN8812", prov: .typed),
            dose("d_m_shing1", maria, "Shingrix", ["baltros"], "2026-06-02", "Dos 1", 1, total: 2, batch: "SH2291", prov: .typed),
            dose("d_m_shing2", maria, "Shingrix", ["baltros"], "2026-08-17", "Dos 2", 2, total: 2, batch: "SH2377", prov: .typed),
        ]
        func lab(_ day: String, _ paper: String, _ prov: Provenance, _ name: String, _ key: String, _ printed: String, _ n: Double?, _ unit: String, _ range: String, _ lo: Double?, _ hi: Double?, cmp: String = "") -> LabValue {
            LabValue(id: "lab_\(day)_\(key)", meta: meta(erik, prov, paper: paper, printed: "\(name) \(printed) \(unit)"), analysis: name, key: key, printed: printed, number: n, comparator: cmp,
                     unit: unit, rangePrinted: range, rangeLow: lo, rangeHigh: hi, sampleDay: day, sampleTime: "07:45", lab: "Provlabbet Öst", drawID: "draw_\(day)")
        }
        for (day, paper, prov, v) in [
            ("2023-03-08", "", Provenance.typed, [5.4, 3.4, 1.5, 36, 5.2, 88, 0.6, 148, 1.9] as [Double]),
            ("2025-03-12", "paper_lab25", .documentConfirmed, [5.1, 3.1, 1.6, 35, 5.0, 91, 0.5, 151, 2.1]),
            ("2026-10-06", "paper_lab26", .documentUnconfirmed, [5.6, 3.6, 1.5, 37, 5.3, 86, 0.7, 149, 4.6]),
        ] {
            d.labs += [
                lab(day, paper, prov, "P-Kolesterol", "kolesterol", sv(v[0]), v[0], "mmol/L", "3,9–7,8", 3.9, 7.8),
                lab(day, paper, prov, "P-LDL-kolesterol", "ldl", sv(v[1]), v[1], "mmol/L", "2,0–5,3", 2.0, 5.3),
                lab(day, paper, prov, "P-HDL-kolesterol", "hdl", sv(v[2]), v[2], "mmol/L", "0,80–2,1", 0.8, 2.1),
                lab(day, paper, prov, "B-HbA1c", "hba1c", sv(v[3]), v[3], "mmol/mol", "31–46", 31, 46),
                lab(day, paper, prov, "fP-Glukos", "glukos", sv(v[4]), v[4], "mmol/L", "4,2–6,0", 4.2, 6.0),
                lab(day, paper, prov, "P-Kreatinin", "kreatinin", sv(v[5]), v[5], "µmol/L", "60–105", 60, 105),
                lab(day, paper, prov, "P-CRP", "crp", "<5", 5, "mg/L", "<5", nil, 5, cmp: "<"),
                lab(day, paper, prov, "B-Hemoglobin", "hb", sv(v[7]), v[7], "g/L", "134–170", 134, 170),
                lab(day, paper, prov, "S-TSH", "tsh", sv(v[8]), v[8], "mIE/L", "0,40–4,0", 0.4, 4.0),
            ]
        }
        func m(_ p: String, _ k: MeasureKind, _ day: String, _ v: Double, setting: String = "Hemma") -> Measurement {
            Measurement(id: "m_\(p)_\(k.rawValue)_\(day)", meta: meta(p, .typed), kind: k.rawValue, value: v, unit: k.unit, day: day, setting: setting)
        }
        for (i, day) in ["2025-11-30", "2026-02-28", "2026-05-31", "2026-08-31", "2026-11-28"].enumerated() {
            let x = Double(i)
            d.measurements += [m(erik, .weight, day, 78.4 - x * 0.3), m(erik, .systolic, day, 124 - x), m(erik, .diastolic, day, 78 - x * 0.5),
                               m(maria, .weight, day, 64.2 + x * 0.1), m(maria, .systolic, day, 118 + x), m(maria, .diastolic, day, 74)]
        }
        d.measurements.append(m(erik, .height, "2025-11-30", 181, setting: "Mottagning"))
        d.timeline = [
            TimelineEntry(id: "v_kiro1", meta: meta(erik, origin: "Notion"), day: "2021-04-15", kind: "kiropraktor", title: "Kiropraktor, ländrygg", text: "Justering L4–L5. Bättre direkt efteråt.",
                          contact: "Kiropraktor A. Exempel", cost: 650, status: "klar"),
            TimelineEntry(id: "v_tand1", meta: meta(erik, origin: "Notion"), day: "2023-03-20", kind: "tandlakare", title: "Tandläkare, undersökning", text: "Undersökning och röntgen. Inget att åtgärda.",
                          contact: "Tandläkare B. Exempel", cost: 1150, status: "klar"),
            TimelineEntry(id: "v_lak1", meta: meta(maria, origin: "Notion"), day: "2023-08-17", kind: "lakarbesok", title: "Läkarbesök, vårdcentralen", text: "Kontroll av blodtryck.",
                          contact: "Vårdcentralen Exempelgården", cost: 250, status: "klar", directoryID: "c_vc"),
            TimelineEntry(id: "v_fys1", meta: meta(erik, origin: "Notion"), day: "2023-09-01", kind: "fystest", title: "Fystest, löpband", text: "Mjölksyratröskel och VO2max på löpband.", status: "klar"),
        ]
        d.conditions = [
            Condition(id: "cond_rygg", meta: meta(erik, origin: "Notion"), name: "Stel ländrygg", types: ["Stel/Spänd korsrygg"], startDay: "2021-03-28", endDay: "2021-04-20",
                      status: "Mild – behandling lyckad", text: "Efter långt cykelpass.", statedByDoctor: false),
        ]
        d.medicines = [
            Medicine(id: "med_deslo", meta: meta(erik, origin: "Notion"), name: "Desloratadin", substance: "Desloratadin 5 mg", tradeName: "Exempeltablett", form: "tablett",
                     dosage: "1 tablett vid behov", area: "Allergi", inUse: true, startDay: "2019-04-01"),
        ]
        d.forms = [
            LifestyleForm(id: "form_e1", meta: meta(erik), day: "2026-10-01", answers: ["smoking": "aldrig", "dietScore": "11", "activeMinutes": "420", "sleepHours": "7.4", "diabetes": "nej", "bpTreated": "nej",
                                                                              "lipidTreated": "nej", "cvd": "nej", "ckd": "nej", "fh": "nej", "indoorSmoke": "nej", "dietSelf": "4"]),
        ]
        d.letters = [
            CheckupLetter(id: "letter_1", meta: meta(maria), programme: "Mammografi", receivedDay: "2026-09-14", bookedDay: "2026-10-20", doneDay: "2026-10-20"),
        ]
        addVaccin(to: &d)
        addArenden(to: &d)
        addLakemedel(to: &d)
        addTandvard(to: &d)
        addKroppsvard(to: &d)
        addHud(to: &d)
        addKost(to: &d)
        addSomn(to: &d)
        addHorsel(to: &d)
        addOgon(to: &d)
        addSinne(to: &d)
        addAllergier(to: &d)
        addKostnader(to: &d)
        d.savedAt = t0
        return d
    }

    /// A number as a Swedish paper prints it: 5.1 → "5,1", 36 → "36".
    public static func sv(_ v: Double) -> String {
        let s = v == v.rounded() ? String(Int(v)) : String(v)
        return s.replacingOccurrences(of: ".", with: ",")
    }
}
