import Foundation

// More invented doses so the Vaccin screen looks complete with the sample: a month-only day, a year-only day,
// a three-dose hepatitis A+B series and a yellow fever dose. The lead calls `addVaccin` from `Sample.make`.
public extension Sample {
    static func addVaccin(to d: inout AppData) {
        func dose(_ id: String, _ p: String, _ product: String, _ dis: [String], _ day: String, _ label: String, _ n: Int, total: Int = 0, batch: String = "", place: String = "Exempelkliniken") -> VaccineDose {
            VaccineDose(id: id, meta: meta(p, .typed), product: product, diseases: dis, day: day, doseLabel: label, doseNumber: n, seriesTotal: total,
                        batch: batch, place: place, vaccinator: "Sjuksköterska A. Exempel", country: "Sverige")
        }
        d.doses += [
            dose("d_e_gula", erik, "Stamaril", ["gula-febern"], "2019-06", "Dos 1", 1, batch: "SX1190"),
            dose("d_m_boost", maria, "Boostrix", ["difteri", "stelkramp", "kikhosta"], "2015", "Påfyllnadsdos", 0),
            dose("d_m_tw1", maria, "Twinrix", ["hepatit-a", "hepatit-b"], "2017-03-01", "Dos 1", 1, total: 3, batch: "TW5501"),
            dose("d_m_tw2", maria, "Twinrix", ["hepatit-a", "hepatit-b"], "2017-04-03", "Dos 2", 2, total: 3, batch: "TW5532"),
            dose("d_m_tw3", maria, "Twinrix", ["hepatit-a", "hepatit-b"], "2017-10-05", "Dos 3", 3, total: 3, batch: "TW5698"),
        ]
    }
}
