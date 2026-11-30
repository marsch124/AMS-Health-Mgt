import Foundation

// Invented teeth, dental work and dentist visits (0.6). Clinic and dentist are called "Exempel"; codes and amounts
// are made up. "v_tand1" is made in Sample.swift (an old, Notion-style visit) and keeps its id.
public extension Sample {
    static func addTandvard(to d: inout AppData, today: String = Day.today) {
        let ago = { (n: Int) in Day.adding(today, days: -n) ?? today }
        // Erik's four wisdom teeth are not there.
        for n in [18, 28, 38, 48] { d.teeth.append(Tooth(id: Tooth.id(person: erik, fdi: n), meta: meta(erik), fdi: n, state: "saknas")) }
        d.teeth.append(Tooth(id: Tooth.id(person: maria, fdi: 18), meta: meta(maria), fdi: 18, state: "ej_frambruten"))
        // The dentist's period started 200 days ago: three things done inside it, with the receipt's three numbers.
        if let i = d.people.firstIndex(where: { $0.id == erik }) { d.people[i].dentalPeriodStart = ago(200) }
        d.timeline += [
            TimelineEntry(id: "v_tand2", meta: meta(erik), day: ago(200), kind: "tandlakare", title: "Tandhygienist, rengöring", text: "Tandsten borttagen. Tandköttet mätt.",
                          contact: "Exempel Tandvård", cost: 1150, status: "klar"),
            TimelineEntry(id: "v_tand3", meta: meta(erik), day: ago(30), kind: "tandlakare", title: "Tandläkare, krona på 36", text: "Ny krona, keramik.",
                          contact: "Tandläkare B. Exempel", cost: 4450, status: "klar"),
            TimelineEntry(id: "v_tand4", meta: meta(erik), day: Day.adding(today, days: 14) ?? today, kind: "tandlakare", title: "Tandläkare, undersökning",
                          contact: "Tandläkare B. Exempel", status: "bokad"),
            TimelineEntry(id: "v_tand_m1", meta: meta(maria), day: ago(95), kind: "tandlakare", title: "Tandläkare, undersökning", text: "Inget att åtgärda.",
                          contact: "Exempel Tandvård", cost: 1050, status: "klar"),
        ]
        func w(_ id: String, _ day: String, _ kind: String, _ teeth: [Int] = [], surfaces: [String] = [], material: String = "", code: String = "",
               price: Double? = nil, ref: Double? = nil, support: Double? = nil, visit: String = "", pockets: String = "", bleeding: String = "", note: String = "", who: String = erik) -> DentalWork {
            DentalWork(id: id, meta: meta(who), day: day, kind: kind, teeth: teeth, surfaces: surfaces, material: material, code: code, price: price, referencePrice: ref,
                       support: support, visitID: visit, pockets: pockets, bleeding: bleeding, note: note)
        }
        d.dentalWorks += [
            w("dw_fill11", "2018-06-11", "fyllning", [11], surfaces: ["M"], material: "komposit", code: "704", price: 1250),
            w("dw_fill24", "2018-06-11", "fyllning", [24], surfaces: ["O"], material: "komposit", code: "701", price: 980),
            w("dw_root36", "2019-03-14", "rotfyllning", [36], code: "503", price: 5200),
            w("dw_fill4546", "2020-10-05", "fyllning", [45, 46], surfaces: ["D", "O"], material: "komposit", code: "706", price: 1900),
            w("dw_fill26", "2021-02-03", "fyllning", [26], surfaces: ["M", "O"], material: "komposit", code: "705", price: 1550),
            w("dw_exam1", "2023-03-20", "undersokning", code: "101", price: 1150, visit: "v_tand1"),
            w("dw_xray1", "2023-03-20", "rontgen", visit: "v_tand1", note: "Fyra bilder."),
            w("dw_guard", "2025-01-20", "bettskena", material: "hård akryl", price: 4200, note: "För överkäken, används på natten."),
            w("dw_clean", ago(200), "rengoring", code: "341", price: 1150, ref: 1100, support: 0, visit: "v_tand2"),
            w("dw_gum", ago(200), "tandkott", visit: "v_tand2", pockets: "2", bleeding: "8 %"),
            w("dw_fill16", ago(60), "fyllning", [16], surfaces: ["M", "O"], material: "komposit", code: "705", price: 1650, ref: 1500, support: 0),
            w("dw_crown36", ago(30), "krona", [36], material: "keramik", code: "800", price: 7900, ref: 7300, support: 3450, visit: "v_tand3"),
            w("dw_m_exam", ago(95), "undersokning", code: "101", price: 1050, ref: 1000, support: 0, visit: "v_tand_m1", who: maria),
            w("dw_m_fill", "2022-04-19", "fyllning", [37], surfaces: ["O"], material: "komposit", code: "701", price: 1100, who: maria),
        ]
    }
}
