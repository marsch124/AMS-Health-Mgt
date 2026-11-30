import Foundation

// The three published formulas of the Longevity part (SCORE2, Life's Essential 8, PhenoAge), the quarterly form's
// rules and the "own past" comparison. Every coefficient, band and conversion lives in Resources/poang-facts.json
// with its source and the day it was checked; this file only does the arithmetic.
// WHY so strict: a plausible-looking wrong number is worse than no number. Each formula refuses to answer
// outside the limits its publication states, when an input is a "<" or ">" value, or when it is not verified.

// MARK: - Facts (from poang-facts.json)

public struct PoangFacts: Decodable {
    public struct Formula: Decodable {
        public let name, publication, year, url, checked, verifiedAgainst: String
        public let verified: Bool
        public let limits: [String]
    }
    public struct Band: Decodable, Equatable {
        public let from: Double?
        public let to: Double?
        public let points: Int
        /// `from` is inclusive, `to` exclusive; a missing end is open.
        public func holds(_ v: Double) -> Bool { (from.map { v >= $0 } ?? true) && (to.map { v < $0 } ?? true) }
    }
    public struct Score2Sex: Decodable {
        public let age, smoking, sbp, tchol, hdl, ageSmoking, ageSbp, ageTchol, ageHdl, baselineSurvival, scale1, scale2: Double
    }
    public struct Score2: Decodable {
        public let source, checked, region: String
        public let men, women: Score2Sex
        public let lowScales, veryHighScales: [String: [Double]]
        public let minAge, maxAge: Int
    }
    public struct LE8: Decodable {
        public let source, checked: String
        public let activityMinutes, sleepHours, bmi, nonHdlMgDl, glucoseNoDiabetesMgDl, hba1cNoDiabetesPercent, hba1cDiabetesPercent, systolic, diastolic: [Band]
        public let nicotine: [String: Int]
        public let treatedDeduction, indoorSmokerDeduction: Int
    }
    public struct Pheno: Decodable {
        public let source, checked: String
        public let constant, albumin, creatinine, glucose, lnCrpMgDl, lymphocytePercent, mcv, rdw, alpUL, wbc, age: Double
        public let gamma, months, ageIntercept, ageLogFactor, ageDivisor: Double
    }
    public struct Conversion: Decodable {
        public let key, text, source, checked: String
        public let factor: Double
        public let offset: Double?
    }
    public struct Programme: Decodable, Identifiable {
        public let name, source, checked: String
        public var id: String { name }
    }
    public struct ChecklistItem: Decodable, Identifiable {
        public let key, name, unit: String
        public var id: String { key }
    }
    public let checked: String
    public let formulas: [String: Formula]
    public let score2: Score2
    public let le8: LE8
    public let phenoage: Pheno
    public let conversions: [Conversion]
    public let programmes: [Programme]
    public let bloodChecklist: [ChecklistItem]

    public func conversion(_ key: String) -> Conversion { conversions.first { $0.key == key }! }
    public static func points(_ bands: [Band], _ v: Double) -> Int? { bands.first { $0.holds(v) }?.points }
}

// MARK: - What every formula shows

/// One input of a formula, shown with its value, day, where it came from and its provenance word.
public struct ScoreInput: Equatable, Identifiable {
    public var name: String
    public var value: String
    public var day: String
    /// "fP-Glukos, Provlabbet Öst", "Hemma", "Kvartalsformuläret", "Klocka".
    public var source: String
    public var provenance: Provenance
    public var id: String { name }
    public init(name: String, value: String, day: String, source: String, provenance: Provenance) {
        self.name = name; self.value = value; self.day = day; self.source = source; self.provenance = provenance
    }
}

public enum ScoreStatus: Equatable {
    /// A number could be computed.
    case value
    /// "Gäller inte för dig" — with the reason. Never a number.
    case notValid(String)
    /// Inputs that are missing, in plain words.
    case missing([String])
    /// "Formeln är inte verifierad än".
    case notVerified
}

// MARK: - Unit conversions (done once, here, and tested)

public enum Units {
    static var f: PoangFacts { Poang.facts }
    public static func cholesterolMgDl(_ mmolL: Double) -> Double { mmolL * f.conversion("cholesterol").factor }
    public static func glucoseMgDl(_ mmolL: Double) -> Double { mmolL * f.conversion("glucose").factor }
    /// IFCC mmol/mol → NGSP %.
    public static func hba1cPercent(_ mmolMol: Double) -> Double {
        let c = f.conversion("hba1c"); return c.factor * mmolMol + (c.offset ?? 0)
    }
    public static func alpUL(_ microkatL: Double) -> Double { microkatL * f.conversion("alp").factor }
    public static func crpMgDl(_ mgL: Double) -> Double { mgL * f.conversion("crp").factor }
    public static func wbcThousandPerMicroL(_ perNanoL: Double) -> Double { perNanoL * f.conversion("wbc").factor }

    /// A printed unit in one comparable spelling: "µmol/L", "umol/l", "μmol/L" → "µmol/l"; "x10^9/L", "×10⁹/L" → "109/l".
    public static func key(_ printed: String) -> String {
        var t = printed.lowercased().replacingOccurrences(of: " ", with: "")
        t = t.replacingOccurrences(of: "\u{03BC}", with: "\u{00B5}")   // Greek mu → micro sign
        if t.hasPrefix("u") { t = "\u{00B5}" + t.dropFirst() }
        for (a, b) in [("×", ""), ("⁹", "9"), ("^", ""), ("*", "")] { t = t.replacingOccurrences(of: a, with: b) }
        if t.hasPrefix("x") { t = String(t.dropFirst()) }
        return t
    }
}

// MARK: - The rules

public enum Poang {
    public static let facts: PoangFacts = {
        guard let url = Bundle.module.url(forResource: "poang-facts", withExtension: "json"),
              let data = try? Data(contentsOf: url), let f = try? JSONDecoder().decode(PoangFacts.self, from: data) else {
            fatalError("poang-facts.json is missing or broken")   // a build error, caught by the tests
        }
        return f
    }()

    // MARK: Reading the records

    /// The person's newest quarterly form.
    public static func latestForm(_ data: AppData, person: String) -> LifestyleForm? {
        data.of(data.forms, person).filter { $0.meta.personID == person }.max { $0.day < $1.day }
    }

    /// The newest measurement of a kind (by day, then time).
    public static func latest(_ data: AppData, person: String, kind: MeasureKind) -> Measurement? {
        data.of(data.measurements, person).filter { $0.meta.personID == person && $0.kind == kind.rawValue }.max { ($0.day, $0.time) < ($1.day, $1.time) }
    }

    /// The blood draws of a person, newest first: drawID → its values.
    public static func draws(_ data: AppData, person: String) -> [(id: String, day: String, values: [LabValue])] {
        let labs = data.of(data.labs, person).filter { $0.meta.personID == person && !$0.drawID.isEmpty }
        return Dictionary(grouping: labs, by: \.drawID).map { (id: $0.key, day: $0.value.map(\.sampleDay).max() ?? "", values: $0.value) }
            .sorted { ($0.day, $0.id) > ($1.day, $1.id) }
    }

    static func labInput(_ v: LabValue, name: String) -> ScoreInput {
        ScoreInput(name: name, value: "\(v.printed) \(v.unit)", day: v.sampleDay, source: [v.analysis, v.lab].filter { !$0.isEmpty }.joined(separator: ", "), provenance: v.meta.provenance)
    }
    static func formInput(_ f: LifestyleForm, name: String, value: String, from: String? = nil) -> ScoreInput {
        let watch = from == "klocka"
        return ScoreInput(name: name, value: value, day: f.day, source: watch ? "Klocka, i kvartalsformuläret" : "Kvartalsformuläret", provenance: watch ? .device : f.meta.provenance)
    }
    static func measureInput(_ m: Measurement, name: String, value: String? = nil) -> ScoreInput {
        ScoreInput(name: name, value: value ?? "\(Sv.text(m.value)) \(m.unit)", day: m.day, source: m.setting.isEmpty ? "Mätning" : m.setting, provenance: m.meta.provenance)
    }
    static func number(_ s: String?) -> Double? { s.flatMap { Sv.number($0).value } }

    // MARK: SCORE2

    public struct Score2Result: Equatable {
        public var status: ScoreStatus
        public var inputs: [ScoreInput]
        /// 0…100, only when status is .value.
        public var percent: Double?
        public var age: Int?
        /// Some input is "Från dokument, ej bekräftad".
        public var unconfirmed: Bool
    }

    /// SCORE2 10-year risk (0…1) with the moderate-risk recalibration, or other scales for the tests.
    public static func score2Risk(male: Bool, age: Double, smoker: Bool, sbp: Double, tchol: Double, hdl: Double, scales: [Double]? = nil) -> Double {
        let c = male ? facts.score2.men : facts.score2.women
        let cage = (age - 60) / 5, csbp = (sbp - 120) / 20, ctc = tchol - 6, chdl = (hdl - 1.3) / 0.5, s = smoker ? 1.0 : 0
        let lp = c.age * cage + c.smoking * s + c.sbp * csbp + c.tchol * ctc + c.hdl * chdl
            + c.ageSmoking * cage * s + c.ageSbp * cage * csbp + c.ageTchol * cage * ctc + c.ageHdl * cage * chdl
        let uncalibrated = 1 - pow(c.baselineSurvival, exp(lp))
        let s1 = scales?[0] ?? c.scale1, s2 = scales?[1] ?? c.scale2
        return 1 - exp(-exp(s1 + s2 * log(-log(1 - uncalibrated))))
    }

    public static func score2(_ data: AppData, person: String, today: String = Day.today) -> Score2Result {
        var out = Score2Result(status: .value, inputs: [], percent: nil, age: nil, unconfirmed: false)
        guard facts.formulas["score2"]?.verified == true else { out.status = .notVerified; return out }
        guard let p = data.person(person) else { out.status = .missing(["person"]); return out }
        var missing: [String] = []
        let age = Day.age(born: p.born, on: today)
        out.age = age
        if let age {
            out.inputs.append(ScoreInput(name: "Ålder", value: "\(age) år", day: today, source: "Född \(p.born)", provenance: p.meta.provenance))
            if age >= 70 { out.status = .notValid("Gäller inte (70 år eller äldre). SCORE2-OP för den åldern är inte verifierad i appen."); return out }
            if age < facts.score2.minAge { out.status = .notValid("Gäller från 40 år. Du är \(age) år."); return out }
        } else { missing.append("födelsedag") }
        let male = p.sex == "man", female = p.sex == "kvinna"
        if male || female { out.inputs.append(ScoreInput(name: "Kön", value: p.sex, day: "", source: "Personuppgifter", provenance: p.meta.provenance)) } else { missing.append("kön") }

        let form = latestForm(data, person: person)
        let a = form?.answers ?? [:]
        // Exclusions stated by the publication: never a number for these.
        for (key, word) in [("cvd", "tidigare hjärt-kärlsjukdom"), ("diabetes", "diabetes"), ("ckd", "kronisk njursjukdom"), ("fh", "ärftligt högt kolesterol")] {
            switch a[key] {
            case "ja": out.status = .notValid("Gäller inte vid \(word)."); return out
            case "nej": break
            default: missing.append("svar om \(word) (kvartalsformuläret)")
            }
        }
        // SCORE2 asks about smoking only; e-cigarettes are not described by the formula, so no guess either way.
        if a["smoking"] == "e-cigarett" { out.status = .notValid("Formeln frågar bara om rökning – e-cigarett beskrivs inte i den."); return out }
        if let f = form, let s = a["smoking"], facts.le8.nicotine[s] != nil {
            out.inputs.append(formInput(f, name: "Rökning", value: s == "roker" ? "röker" : "röker inte"))
        } else { missing.append("rökning (kvartalsformuläret)") }
        if let m = latest(data, person: person, kind: .systolic) {
            out.inputs.append(measureInput(m, name: "Systoliskt blodtryck (övre)"))
        } else { missing.append("systoliskt blodtryck") }
        let lipids = draws(data, person: person).lazy.compactMap { d -> (LabValue, LabValue)? in
            guard let tc = d.values.first(where: { $0.key == "kolesterol" }), let h = d.values.first(where: { $0.key == "hdl" }) else { return nil }
            return (tc, h)
        }.first
        if let (tc, h) = lipids {
            out.inputs += [labInput(tc, name: "Totalkolesterol"), labInput(h, name: "HDL-kolesterol")]
            for v in [tc, h] {
                if !v.comparator.isEmpty || v.number == nil { out.status = .notValid("\(v.analysis) är skrivet som \"\(v.printed)\" – formeln behöver ett exakt tal."); return out }
                if Units.key(v.unit) != "mmol/l" { out.status = .notValid("\(v.analysis) har enheten \(v.unit) – formeln behöver mmol/L."); return out }
            }
        } else { missing.append("totalkolesterol och HDL från samma provtagning") }
        out.unconfirmed = out.inputs.contains { $0.provenance == .documentUnconfirmed }
        if !missing.isEmpty { out.status = .missing(missing); return out }

        let smoker = a["smoking"] == "roker"
        let sbp = latest(data, person: person, kind: .systolic)!.value
        out.percent = 100 * score2Risk(male: male, age: Double(age!), smoker: smoker, sbp: sbp, tchol: lipids!.0.number!, hdl: lipids!.1.number!)
        return out
    }

    // MARK: Life's Essential 8

    public struct LE8Part: Equatable, Identifiable {
        public var key: String
        public var name: String
        /// 0…100 by the published table; nil = "saknas".
        public var points: Int?
        /// How it was computed, or why it is missing.
        public var note: String
        public var inputs: [ScoreInput]
        public var id: String { key }
    }
    public struct LE8Result: Equatable {
        public var status: ScoreStatus
        public var parts: [LE8Part]
        /// Mean of the parts computed by the published method; nil when none.
        public var partialMean: Double?
        public var covered: Int
        /// "7 av 8 delar" + why it is not the published total.
        public var label: String
        /// The person's own diet rating — never part of the score.
        public var dietSelf: String?
    }

    static func minus(_ p: Int, _ d: Int) -> Int { max(0, p - d) }   // the published scores run 0…100

    public static func le8(_ data: AppData, person: String) -> LE8Result {
        let t = facts.le8
        guard facts.formulas["le8"]?.verified == true else { return LE8Result(status: .notVerified, parts: [], partialMean: nil, covered: 0, label: "", dietSelf: nil) }
        let form = latestForm(data, person: person)
        let a = form?.answers ?? [:]
        var parts: [LE8Part] = []

        // 1 Diet: the published method is a 16-item questionnaire the app does not ask.
        parts.append(LE8Part(key: "kost", name: "Kost", points: nil, note: "Saknas – den publicerade kostskalan (MEPA, 16 frågor) ställs inte i appen.", inputs: []))

        // 2 Physical activity: moderate minutes + 2 × vigorous minutes per week.
        if let f = form, let m = number(a["activeMinutes"]) {
            parts.append(LE8Part(key: "rorelse", name: "Fysisk aktivitet", points: PoangFacts.points(t.activityMinutes, m),
                                 note: "Minuter per vecka, hård aktivitet räknas dubbelt.", inputs: [formInput(f, name: "Aktivitet", value: "\(Sv.text(m)) min/vecka", from: a["activeMinutesFrom"])]))
        } else { parts.append(LE8Part(key: "rorelse", name: "Fysisk aktivitet", points: nil, note: "Saknas – fyll i kvartalsformuläret.", inputs: [])) }

        // 3 Nicotine.
        if let f = form, let s = a["smoking"], let p = t.nicotine[s] {
            var pts = p, note = "Enligt svaret om rökning."
            if a["indoorSmoke"] == "ja", p > 0 { pts = minus(p, t.indoorSmokerDeduction); note += " Minus \(t.indoorSmokerDeduction) för rökning inomhus i hemmet." }
            parts.append(LE8Part(key: "nikotin", name: "Nikotin", points: pts, note: note, inputs: [formInput(f, name: "Rökning", value: smokingWord(s))]))
        } else { parts.append(LE8Part(key: "nikotin", name: "Nikotin", points: nil, note: "Saknas – fyll i kvartalsformuläret.", inputs: [])) }

        // 4 Sleep.
        if let f = form, let h = number(a["sleepHours"]) {
            parts.append(LE8Part(key: "somn", name: "Sömn", points: PoangFacts.points(t.sleepHours, h), note: "Timmar per natt i genomsnitt.",
                                 inputs: [formInput(f, name: "Sömn", value: "\(Sv.text(h, decimals: 1)) tim", from: a["sleepHoursFrom"])]))
        } else { parts.append(LE8Part(key: "somn", name: "Sömn", points: nil, note: "Saknas – fyll i kvartalsformuläret.", inputs: [])) }

        // 5 BMI from the newest weight and height.
        if let w = latest(data, person: person, kind: .weight), let h = latest(data, person: person, kind: .height), h.value > 0 {
            let bmi = w.value / pow(h.value / 100, 2)
            parts.append(LE8Part(key: "bmi", name: "BMI", points: PoangFacts.points(t.bmi, bmi), note: "BMI \(Sv.text(bmi, decimals: 1)) (vikt ÷ längd²).",
                                 inputs: [measureInput(w, name: "Vikt"), measureInput(h, name: "Längd")]))
        } else { parts.append(LE8Part(key: "bmi", name: "BMI", points: nil, note: "Saknas – vikt och längd behövs.", inputs: [])) }

        // 6 Blood lipids: non-HDL = total − HDL from one draw, in mg/dL as the table is written.
        parts.append(lipidPart(data, person: person, form: form))
        // 7 Blood glucose.
        parts.append(glucosePart(data, person: person, form: form))
        // 8 Blood pressure: the newest pair from one day and one setting (home and clinic are never mixed).
        parts.append(bpPart(data, person: person, form: form))

        let scored = parts.compactMap(\.points)
        let mean = scored.isEmpty ? nil : Double(scored.reduce(0, +)) / Double(scored.count)
        let label = scored.count == 8 ? "8 av 8 delar" : "\(scored.count) av 8 delar – medel av de delar som finns, inte den publicerade totalen"
        let diet = a["dietSelf"].flatMap { dietWords[$0] }
        return LE8Result(status: scored.isEmpty ? .missing(["alla delar"]) : .value, parts: parts, partialMean: mean, covered: scored.count, label: label, dietSelf: diet)
    }

    public static let dietWords = ["1": "1 av 5 (sällan som jag vill)", "2": "2 av 5", "3": "3 av 5", "4": "4 av 5", "5": "5 av 5 (nästan alltid som jag vill)"]

    public static func smokingWord(_ s: String) -> String {
        ["aldrig": "har aldrig rökt", "slutat-5": "slutade för 5 år sedan eller mer", "slutat-1-5": "slutade för 1–5 år sedan",
         "slutat-under-1": "slutade för mindre än ett år sedan", "e-cigarett": "använder e-cigarett", "roker": "röker"][s] ?? s
    }

    static func exact(_ v: LabValue) -> Double? { v.comparator.isEmpty ? v.number : nil }

    static func lipidPart(_ data: AppData, person: String, form: LifestyleForm?) -> LE8Part {
        let name = "Blodfetter"
        guard let d = draws(data, person: person).first(where: { d in d.values.contains { $0.key == "kolesterol" } && d.values.contains { $0.key == "hdl" } }),
              let tc = d.values.first(where: { $0.key == "kolesterol" }), let h = d.values.first(where: { $0.key == "hdl" }) else {
            return LE8Part(key: "blodfetter", name: name, points: nil, note: "Saknas – totalkolesterol och HDL från samma provtagning behövs.", inputs: [])
        }
        let inputs = [labInput(tc, name: "Totalkolesterol"), labInput(h, name: "HDL-kolesterol")]
        guard let a = exact(tc), let b = exact(h), Units.key(tc.unit) == "mmol/l", Units.key(h.unit) == "mmol/l" else {
            return LE8Part(key: "blodfetter", name: name, points: nil, note: "Saknas – ett värde är inte ett exakt tal i mmol/L.", inputs: inputs)
        }
        guard let f = form, let treated = form?.answers["lipidTreated"], treated == "ja" || treated == "nej" else {
            return LE8Part(key: "blodfetter", name: name, points: nil, note: "Saknas – svar om blodfettsmedicin (kvartalsformuläret).", inputs: inputs)
        }
        let nonHdl = a - b, mg = Units.cholesterolMgDl(nonHdl)
        var pts = PoangFacts.points(facts.le8.nonHdlMgDl, mg)!
        var note = "Non-HDL \(Sv.text(nonHdl, decimals: 1)) mmol/L = \(Sv.text(mg, decimals: 0)) mg/dL."
        if treated == "ja" { pts = minus(pts, facts.le8.treatedDeduction); note += " Minus \(facts.le8.treatedDeduction) för behandlat värde." }
        return LE8Part(key: "blodfetter", name: name, points: pts, note: note, inputs: inputs + [formInput(f, name: "Blodfettsmedicin", value: treated)])
    }

    static func glucosePart(_ data: AppData, person: String, form: LifestyleForm?) -> LE8Part {
        let name = "Blodsocker"
        guard let f = form, let diabetes = form?.answers["diabetes"], diabetes == "ja" || diabetes == "nej" else {
            return LE8Part(key: "blodsocker", name: name, points: nil, note: "Saknas – svar om diabetes (kvartalsformuläret).", inputs: [])
        }
        let labs = data.of(data.labs, person).filter { $0.meta.personID == person }
        // Fasting glucose only when the printed name says fasting ("fP-", "fS-"); HbA1c in mmol/mol.
        let fasting = labs.filter { $0.key == "glukos" && $0.analysis.hasPrefix("f") && Units.key($0.unit) == "mmol/l" && exact($0) != nil }.max { $0.sampleDay < $1.sampleDay }
        let a1c = labs.filter { $0.key == "hba1c" && Units.key($0.unit) == "mmol/mol" && exact($0) != nil }.max { $0.sampleDay < $1.sampleDay }
        let dia = formInput(f, name: "Diabetes", value: diabetes)
        if diabetes == "ja" {
            guard let h = a1c else { return LE8Part(key: "blodsocker", name: name, points: nil, note: "Saknas – HbA1c behövs vid diabetes.", inputs: [dia]) }
            let pct = Units.hba1cPercent(h.number!)
            return LE8Part(key: "blodsocker", name: name, points: PoangFacts.points(facts.le8.hba1cDiabetesPercent, pct),
                           note: "HbA1c \(Sv.text(h.number!)) mmol/mol = \(Sv.text(pct, decimals: 1)) %.", inputs: [dia, labInput(h, name: "HbA1c")])
        }
        // Without diabetes: the newer of fasting glucose and HbA1c (glucose on the same day).
        let useGlucose: Bool = {
            switch (fasting, a1c) {
            case let (g?, h?): return g.sampleDay >= h.sampleDay
            case (.some, nil): return true
            default: return false
            }
        }()
        if useGlucose, let g = fasting {
            let mg = Units.glucoseMgDl(g.number!)
            let pts = PoangFacts.points(facts.le8.glucoseNoDiabetesMgDl, mg)
            return LE8Part(key: "blodsocker", name: name, points: pts,
                           note: pts == nil ? "Saknas – tabellen har ingen rad för fasteglukos 126 mg/dL eller mer utan diabetes." : "Fasteglukos \(Sv.text(g.number!)) mmol/L = \(Sv.text(mg, decimals: 0)) mg/dL.",
                           inputs: [dia, labInput(g, name: "Fasteglukos")])
        }
        if let h = a1c {
            let pct = Units.hba1cPercent(h.number!)
            let pts = PoangFacts.points(facts.le8.hba1cNoDiabetesPercent, pct)
            return LE8Part(key: "blodsocker", name: name, points: pts,
                           note: pts == nil ? "Saknas – tabellen har ingen rad för HbA1c 6,5 % eller mer utan diabetes." : "HbA1c \(Sv.text(h.number!)) mmol/mol = \(Sv.text(pct, decimals: 1)) %.",
                           inputs: [dia, labInput(h, name: "HbA1c")])
        }
        return LE8Part(key: "blodsocker", name: name, points: nil, note: "Saknas – fasteglukos (fP-Glukos) eller HbA1c behövs.", inputs: [dia])
    }

    static func bpPart(_ data: AppData, person: String, form: LifestyleForm?) -> LE8Part {
        let name = "Blodtryck"
        let ms = data.of(data.measurements, person).filter { $0.meta.personID == person }
        let pairs = ms.filter { $0.kind == MeasureKind.systolic.rawValue }.compactMap { s -> (Measurement, Measurement)? in
            guard let d = ms.first(where: { $0.kind == MeasureKind.diastolic.rawValue && $0.day == s.day && $0.setting == s.setting && $0.time == s.time }) else { return nil }
            return (s, d)
        }
        guard let (s, d) = pairs.max(by: { ($0.0.day, $0.0.time) < ($1.0.day, $1.0.time) }) else {
            return LE8Part(key: "blodtryck", name: name, points: nil, note: "Saknas – övre och undre blodtryck från samma mätning behövs.", inputs: [])
        }
        let inputs = [measureInput(s, name: "Övre"), measureInput(d, name: "Undre")]
        guard let f = form, let treated = form?.answers["bpTreated"], treated == "ja" || treated == "nej" else {
            return LE8Part(key: "blodtryck", name: name, points: nil, note: "Saknas – svar om blodtrycksmedicin (kvartalsformuläret).", inputs: inputs)
        }
        var pts = min(PoangFacts.points(facts.le8.systolic, s.value)!, PoangFacts.points(facts.le8.diastolic, d.value)!)
        var note = "\(Sv.text(s.value))/\(Sv.text(d.value)) mmHg, \(s.setting.isEmpty ? "mätning" : s.setting.lowercased())."
        if treated == "ja" { pts = minus(pts, facts.le8.treatedDeduction); note += " Minus \(facts.le8.treatedDeduction) för behandlat värde." }
        return LE8Part(key: "blodtryck", name: name, points: pts, note: note, inputs: inputs + [formInput(f, name: "Blodtrycksmedicin", value: treated)])
    }

    // MARK: PhenoAge

    /// The nine lab keys, with the unit each must be printed in (comparable spelling) and its Swedish name.
    public static let phenoKeys: [(key: String, unit: String, name: String)] = [
        ("albumin", "g/l", "Albumin"), ("kreatinin", "µmol/l", "Kreatinin"), ("glukos", "mmol/l", "Glukos"), ("crp", "mg/l", "CRP"),
        ("lymfocyter-procent", "%", "Lymfocyter, andel"), ("mcv", "fl", "MCV"), ("rdw", "%", "RDW"), ("alp", "µkat/l", "ALP"), ("lpk", "109/l", "LPK"),
    ]

    /// Phenotypic age in years, all inputs in the publication's units (albumin g/L, creatinine µmol/L, glucose mmol/L,
    /// CRP mg/dL, lymphocytes %, MCV fL, RDW %, ALP U/L, white cells 1000/µL, age years).
    public static func phenoAge(albumin: Double, creatinine: Double, glucose: Double, crpMgDl: Double, lymphocytePercent: Double, mcv: Double,
                                rdw: Double, alpUL: Double, wbc: Double, age: Double) -> Double {
        let p = facts.phenoage
        let xb = p.constant + p.albumin * albumin + p.creatinine * creatinine + p.glucose * glucose + p.lnCrpMgDl * log(crpMgDl)
            + p.lymphocytePercent * lymphocytePercent + p.mcv * mcv + p.rdw * rdw + p.alpUL * alpUL + p.wbc * wbc + p.age * age
        let mortality = 1 - exp(-exp(xb) * (exp(p.months * p.gamma) - 1) / p.gamma)
        return p.ageIntercept + log(p.ageLogFactor * log(1 - mortality)) / p.ageDivisor
    }

    public struct PhenoResult: Equatable {
        public var status: ScoreStatus
        public var inputs: [ScoreInput]
        public var years: Int?
        public var drawDay: String
        public var unconfirmed: Bool
    }

    /// From one blood draw. Refused when a value is missing, a "<"/">" value, or in an unknown unit.
    public static func phenoAge(draw values: [LabValue], born: String) -> PhenoResult {
        var out = PhenoResult(status: .value, inputs: [], years: nil, drawDay: values.map(\.sampleDay).max() ?? "", unconfirmed: false)
        guard facts.formulas["phenoage"]?.verified == true else { out.status = .notVerified; return out }
        var n: [String: Double] = [:], missing: [String] = []
        for k in phenoKeys {
            guard let v = values.first(where: { $0.key == k.key }) else { missing.append(k.name); continue }
            out.inputs.append(labInput(v, name: k.name))
            if !v.comparator.isEmpty || v.number == nil {
                out.status = .notValid("\(v.analysis) är skrivet som \"\(v.printed)\". Formeln behöver ett exakt tal – ett \"<\"- eller \">\"-värde räknas aldrig.")
                return out
            }
            if Units.key(v.unit) != k.unit { out.status = .notValid("\(v.analysis) har enheten \(v.unit), som appen inte räknar om."); return out }
            n[k.key] = v.number!
        }
        out.unconfirmed = out.inputs.contains { $0.provenance == .documentUnconfirmed }
        if !missing.isEmpty { out.status = .missing(missing); return out }
        guard let age = Day.age(born: born, on: out.drawDay) else { out.status = .missing(["födelsedag"]); return out }
        guard n["crp"]! > 0 else { out.status = .notValid("CRP 0 kan inte räknas (formeln tar logaritmen)."); return out }
        out.inputs.append(ScoreInput(name: "Ålder vid provtagningen", value: "\(age) år", day: out.drawDay, source: "Född \(born)", provenance: .typed))
        let y = phenoAge(albumin: n["albumin"]!, creatinine: n["kreatinin"]!, glucose: n["glukos"]!, crpMgDl: Units.crpMgDl(n["crp"]!),
                         lymphocytePercent: n["lymfocyter-procent"]!, mcv: n["mcv"]!, rdw: n["rdw"]!, alpUL: Units.alpUL(n["alp"]!),
                         wbc: Units.wbcThousandPerMicroL(n["lpk"]!), age: Double(age))
        guard y.isFinite else { out.status = .notValid("Formeln gav inget tal för de här värdena."); return out }
        out.years = Int(y.rounded())
        return out
    }

    /// The newest draw that holds all nine; otherwise what the newest draw lacks.
    public static func phenoAge(_ data: AppData, person: String) -> PhenoResult {
        guard let p = data.person(person) else { return PhenoResult(status: .missing(["person"]), inputs: [], years: nil, drawDay: "", unconfirmed: false) }
        let ds = draws(data, person: person)
        if let full = ds.first(where: { d in phenoKeys.allSatisfy { k in d.values.contains { $0.key == k.key } } }) {
            return phenoAge(draw: full.values, born: p.born)
        }
        guard let newest = ds.first else { return PhenoResult(status: .missing(phenoKeys.map(\.name)), inputs: [], years: nil, drawDay: "", unconfirmed: false) }
        return phenoAge(draw: newest.values, born: p.born)
    }

    /// Every draw that gives a number, oldest first — a trend line only from three on.
    public static func phenoHistory(_ data: AppData, person: String) -> [PhenoResult] {
        guard let p = data.person(person) else { return [] }
        return draws(data, person: person).reversed().map { phenoAge(draw: $0.values, born: p.born) }.filter { $0.years != nil }
    }
    public static let phenoTrendMinimum = 3

    // MARK: Against the person's own past

    public enum Direction: Equatable { case up, down, steady }
    public struct YearChange: Equatable {
        public var latest: Double
        public var earlier: Double
        public var earlierDay: String
        public var direction: Direction
        /// "ned 3 på ett år", "upp 0,4 på ett år", "oförändrat på ett år".
        public var words: String
    }

    /// The newest value against the one about a year before it (between 10 and 14 months earlier, nearest to 12).
    /// Says only up, down or the same — never good or bad, never why.
    public static func yearChange(_ points: [(day: String, value: Double)], decimals: Int = 0) -> YearChange? {
        guard let last = points.max(by: { $0.day < $1.day }) else { return nil }
        let earlier = points.compactMap { p -> (day: String, value: Double, gap: Int)? in
            guard let d = Day.days(from: p.day, to: last.day), d >= 300, d <= 430 else { return nil }
            return (p.day, p.value, abs(d - 365))
        }.min { $0.gap < $1.gap }
        guard let e = earlier else { return nil }
        let scale = pow(10, Double(decimals)), diff = ((last.value - e.value) * scale).rounded() / scale
        let dir: Direction = diff > 0 ? .up : diff < 0 ? .down : .steady
        let amount = decimals == 0 ? Sv.text(abs(diff), decimals: 0) : Sv.text(abs(diff), decimals: decimals)
        let words = dir == .steady ? "oförändrat på ett år" : "\(dir == .up ? "upp" : "ned") \(amount) på ett år"
        return YearChange(latest: last.value, earlier: e.value, earlierDay: e.day, direction: dir, words: words)
    }

    // MARK: The quarterly form

    /// "2026-Q4" for a day.
    public static func quarter(_ day: String) -> String? {
        guard Day.isExact(day), let y = Int(day.prefix(4)), let m = Int(day.dropFirst(5).prefix(2)) else { return nil }
        return "\(y)-Q\((m - 1) / 3 + 1)"
    }
    public static func quarterStart(_ day: String) -> String? {
        guard Day.isExact(day), let m = Int(day.dropFirst(5).prefix(2)) else { return nil }
        return String(day.prefix(4)) + String(format: "-%02d-01", (m - 1) / 3 * 3 + 1)
    }
    /// Due once each quarter per person: no form of this person in today's quarter.
    public static func formDue(_ data: AppData, person: String, today: String = Day.today) -> Bool {
        guard let q = quarter(today) else { return false }
        return !data.of(data.forms, person).contains { $0.meta.personID == person && quarter($0.day) == q }
    }
    /// Lines for the Today strip — the lead adds this to `Today.extra`.
    public static func todayItems(_ data: AppData, person: String, today: String = Day.today) -> [TodayItem] {
        let people = person.isEmpty ? data.livePeople.map(\.id) : [person]
        return people.filter { formDue(data, person: $0, today: today) }.map { p in
            TodayItem(id: "form-\(p)-\(quarter(today) ?? "")", kind: .form, module: "livslangd", personID: p, text: "Kvartalsformulär",
                      day: quarterStart(today) ?? today, overdue: false, recordID: "")
        }
    }
    /// Watch values for the form (another lane writes them as device Measurements): the mean of the last 90 days.
    public static func watchMean(_ data: AppData, person: String, kind: MeasureKind, today: String = Day.today) -> Double? {
        let start = Day.adding(today, days: -90) ?? today
        let v = data.of(data.measurements, person).filter { $0.meta.personID == person && $0.kind == kind.rawValue && $0.meta.provenance == .device && $0.day >= start && $0.day <= today }
        return v.isEmpty ? nil : v.map(\.value).reduce(0, +) / Double(v.count)
    }

    // MARK: Check-up letters

    /// "Klar 2026-10-20", "Bokad 2026-10-20", "Mottagen 2026-09-14".
    public static func letterStatus(_ l: CheckupLetter) -> String {
        if !l.doneDay.isEmpty { return "Klar \(l.doneDay)" }
        if !l.bookedDay.isEmpty { return "Bokad \(l.bookedDay)" }
        if !l.receivedDay.isEmpty { return "Mottagen \(l.receivedDay)" }
        return "Inget datum"
    }
}
