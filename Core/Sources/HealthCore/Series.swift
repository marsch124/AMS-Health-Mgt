import Foundation

// Measurements from devices (a watch, a scale, a cuff, Apple Health) — "series": one value per day.
// 🚨 A series is NOT a record in health.json: ten years of daily values would bloat that file, and a series can
// always be fetched again. It lives in its own small file per person + kind + source (see SeriesFolder).
// 🚨 One measuring method per line, always: Garmin's overnight HRV and Apple's HRV are different measures, a watch's
// VO2max is an estimate, home and clinic blood pressure differ (panel A41–A42). Nothing here mixes them.

public enum SeriesSource {
    public static let garmin = "Garmin"
    public static let apple = "Apple Hälsa"
    public static let all = [garmin, apple]
    /// "Only what I type": no device source is used for the measure.
    public static let none = "Ingen"
    /// A plain ASCII word for file names.
    public static func slug(_ source: String) -> String {
        switch source {
        case garmin: return "garmin"
        case apple: return "apple"
        default: return source.lowercased().unicodeScalars.map { $0.isASCII && ($0.properties.isAlphabetic) ? String($0) : "_" }.joined()
        }
    }
}

public struct SeriesPoint: Codable, Equatable {
    public var day: String
    public var value: Double
    /// When this value was written — the newest write per day wins when two copies are merged.
    public var at: Date
    public init(day: String, value: Double, at: Date) { self.day = day; self.value = value; self.at = at }
    enum CodingKeys: String, CodingKey { case day, value, at }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        day = try c.get(.day, ""); value = try c.get(.value, 0); at = try c.get(.at, .distantPast)
    }
}

public struct Series: Codable, Equatable, Identifiable {
    public var person: String
    /// A `MeasureKind` raw value.
    public var kind: String
    public var source: String
    /// Sorted by day, one per day.
    public var points: [SeriesPoint]
    /// The days a fetch has already covered (so a day Garmin has nothing for is not asked for again and again).
    public var coveredFrom: String
    public var coveredTo: String
    public var fetchedAt: Date?

    public var id: String { "\(person)|\(kind)|\(source)" }

    public init(person: String, kind: String, source: String, points: [SeriesPoint] = [], coveredFrom: String = "", coveredTo: String = "", fetchedAt: Date? = nil) {
        self.person = person; self.kind = kind; self.source = source
        self.points = Series.clean(points); self.coveredFrom = coveredFrom; self.coveredTo = coveredTo; self.fetchedAt = fetchedAt
    }
    public init(person: String, kind: MeasureKind, source: String, values: [String: Double], at: Date = Date(), coveredFrom: String = "", coveredTo: String = "") {
        self.init(person: person, kind: kind.rawValue, source: source, points: values.map { SeriesPoint(day: $0.key, value: $0.value, at: at) },
                  coveredFrom: coveredFrom, coveredTo: coveredTo, fetchedAt: at)
    }
    enum CodingKeys: String, CodingKey { case person, kind, source, points, coveredFrom, coveredTo, fetchedAt }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        person = try c.get(.person, ""); kind = try c.get(.kind, ""); source = try c.get(.source, "")
        points = Series.clean(((try? c.lossy(.points)) ?? (items: [SeriesPoint](), unreadable: [])).items)
        coveredFrom = try c.get(.coveredFrom, ""); coveredTo = try c.get(.coveredTo, ""); fetchedAt = try c.opt(.fetchedAt)
    }

    /// Sorted by day, one per day (the newest write wins), no unreadable days, no values that are not numbers.
    static func clean(_ pts: [SeriesPoint]) -> [SeriesPoint] {
        var byDay: [String: SeriesPoint] = [:]
        for p in pts where Day.isExact(p.day) && p.value.isFinite {
            if let have = byDay[p.day], have.at > p.at { continue }
            byDay[p.day] = p
        }
        return byDay.values.sorted { $0.day < $1.day }
    }

    public var days: Int { points.count }
    public var firstDay: String? { points.first?.day }
    public var lastDay: String? { points.last?.day }
    public var isEmpty: Bool { points.isEmpty }
    public func value(on day: String) -> Double? { points.first { $0.day == day }?.value }
    public var measureKind: MeasureKind? { MeasureKind(rawValue: kind) }

    /// Two copies of one series become one: a union, the newest write per day wins (a tie goes to `b`, the incoming one).
    public static func merged(_ a: Series, _ b: Series) -> Series {
        var out = a
        // `clean` lets a later point replace an earlier one with the same stamp, so b (the incoming one) wins a tie.
        out.points = clean(a.points + b.points)
        out.coveredFrom = [a.coveredFrom, b.coveredFrom].filter { !$0.isEmpty }.min() ?? ""
        out.coveredTo = [a.coveredTo, b.coveredTo].filter { !$0.isEmpty }.max() ?? ""
        out.fetchedAt = [a.fetchedAt, b.fetchedAt].compactMap { $0 }.max()
        return out
    }

    /// Adds fetched values (day → value) written at `at`, and notes which days the fetch covered.
    public mutating func write(_ values: [String: Double], at: Date, covering from: String, to: String) {
        let incoming = values.map { SeriesPoint(day: $0.key, value: $0.value, at: at) }
        points = Series.clean(points + incoming)
        if !from.isEmpty, coveredFrom.isEmpty || from < coveredFrom { coveredFrom = from }
        if !to.isEmpty, coveredTo.isEmpty || to > coveredTo { coveredTo = to }
        fetchedAt = at
    }
}

// MARK: - Days as numbers (fast, no time zone: a day is a day)

public enum SeriesDay {
    /// Days since 1970-01-01 for "yyyy-MM-dd". Nil for anything else.
    public static func number(_ text: String) -> Int? {
        let p = text.split(separator: "-")
        guard text.count == 10, p.count == 3, let y = Int(p[0]), let m = Int(p[1]), let d = Int(p[2]), (1...12).contains(m), (1...31).contains(d) else { return nil }
        let yy = m <= 2 ? y - 1 : y
        let era = (yy >= 0 ? yy : yy - 399) / 400
        let yoe = yy - era * 400
        let doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146097 + doe - 719468
    }
    public static func text(_ number: Int) -> String {
        let z = number + 719468
        let era = (z >= 0 ? z : z - 146096) / 146097
        let doe = z - era * 146097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
        let y = yoe + era * 400
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        return String(format: "%04d-%02d-%02d", m <= 2 ? y + 1 : y, m, d)
    }
    public static func adding(_ text: String, days: Int) -> String? { number(text).map { SeriesDay.text($0 + days) } }
    public static func between(_ a: String, _ b: String) -> Int? {
        guard let x = number(a), let y = number(b) else { return nil }
        return y - x
    }
    /// The same day one year earlier (29 Feb → 28 Feb).
    public static func yearBefore(_ text: String) -> String? {
        guard text.count == 10, let y = Int(text.prefix(4)) else { return nil }
        var t = String(format: "%04d", y - 1) + text.dropFirst(4)
        // 29 Feb has no twin the year before: the day before it stands in.
        if let n = number(t), SeriesDay.text(n) != t { t = String(format: "%04d", y - 1) + "-02-28" }
        return number(t) == nil ? nil : t
    }
}

// MARK: - The trend rules

/// One dot on a chart: a day, a value (and a second one for blood pressure: upper = value, lower = value2).
public struct TrendPoint: Identifiable, Equatable {
    public var day: String
    public var time: String
    public var value: Double
    public var value2: Double?
    /// The `Measurement` it came from, "" for a device value.
    public var recordID: String
    /// A weekly median instead of one day (device series older than a year).
    public var weekly: Bool
    public var id: String { recordID.isEmpty ? "\(day)\(weekly ? "w" : "")" : recordID }
    public init(day: String, time: String = "", value: Double, value2: Double? = nil, recordID: String = "", weekly: Bool = false) {
        self.day = day; self.time = time; self.value = value; self.value2 = value2; self.recordID = recordID; self.weekly = weekly
    }
}

/// One line on a chart = ONE measuring method. Never two sources, never two settings.
public struct TrendLine: Identifiable, Equatable {
    public var id: String
    /// What the chart says under it: "Garmin", "Apple Hälsa", "Skrivet av mig · Hemma", "Mottagning".
    public var name: String
    public var isDevice: Bool
    public var source: String
    public var setting: String
    public var points: [TrendPoint]
    public var last: TrendPoint? { points.last }
}

public enum Trend {
    /// The five trends of 0.1 and the measures each one is made of.
    public enum Card: String, CaseIterable, Identifiable {
        case restingPulse, vo2max, hrv, weight, bloodPressure
        public var id: String { rawValue }
        public var name: String {
            switch self {
            case .restingPulse: return "Vilopuls"
            case .vo2max: return "VO2max"
            case .hrv: return "HRV"
            case .weight: return "Vikt"
            case .bloodPressure: return "Blodtryck"
            }
        }
        public var unit: String { self == .bloodPressure ? "mmHg" : (kinds[0].unit) }
        public var kinds: [MeasureKind] {
            switch self {
            case .restingPulse: return [.restingPulse]
            case .vo2max: return [.vo2max]
            case .hrv: return [.hrv]
            case .weight: return [.weight]
            case .bloodPressure: return [.systolic, .diastolic]
            }
        }
        /// Decimals as the figure is printed: weight and VO2max with one, the rest whole.
        public var decimals: Int { self == .weight || self == .vo2max ? 1 : 0 }
        /// A word for what a device measures, for the page that explains the line.
        public var methodNote: String {
            switch self {
            case .restingPulse: return "Vilopulsen är klockans eget värde för dagen."
            case .vo2max: return "VO2max från en klocka är en uppskattning, inte ett labbtest."
            case .hrv: return "HRV mäts olika av olika enheter (Garmin mäter över natten, Apple under dagen). De ritas aldrig på samma linje."
            case .weight: return "Skrivna vikter och vikter från en enhet ritas som varsin linje."
            case .bloodPressure: return "Hemma och på mottagning mäts under olika förhållanden. De ritas aldrig på samma linje."
            }
        }
    }

    // MARK: Numbers

    public static func median(_ v: [Double]) -> Double? {
        guard !v.isEmpty else { return nil }
        let s = v.sorted()
        return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
    }

    /// The value nearest a day, within `within` days either way (a tie goes to the earlier day). Points sorted by day.
    public static func nearest(_ pts: [TrendPoint], to day: String, within: Int = 30) -> TrendPoint? {
        guard let target = SeriesDay.number(day) else { return nil }
        var best: (TrendPoint, Int)?
        for p in pts {
            guard let n = SeriesDay.number(p.day) else { continue }
            let gap = abs(n - target)
            guard gap <= within else { continue }
            if best == nil || gap < best!.1 || (gap == best!.1 && p.day < best!.0.day) { best = (p, gap) }
        }
        return best?.0
    }

    /// A value "a year ago": nearest to the same day one year before, within ±30 days.
    public static func yearAgo(_ pts: [TrendPoint], from day: String) -> TrendPoint? {
        guard let target = SeriesDay.yearBefore(day) else { return nil }
        return nearest(pts, to: target, within: 30)
    }

    /// The median of the days around a day (a noisy daily value is read as its few days' middle). Value2 likewise.
    public static func smoothed(_ pts: [TrendPoint], around day: String, halfWidth: Int) -> (value: Double, value2: Double?)? {
        guard let c = SeriesDay.number(day) else { return nil }
        let near = pts.filter { p in SeriesDay.number(p.day).map { abs($0 - c) <= halfWidth } ?? false }
        guard let v = median(near.map(\.value)) else { return nil }
        let second = near.compactMap(\.value2)
        return (v, second.isEmpty ? nil : median(second))
    }

    /// How many days around a day a noisy daily value is smoothed over (resting pulse and overnight HRV vary day to day).
    public static func halfWidth(_ card: Card) -> Int { card == .restingPulse || card == .hrv ? 3 : 0 }

    // MARK: The sentence

    public static func figure(_ v: Double, decimals: Int) -> String { Sv.text(v, decimals: decimals) }

    /// "lägre" / "högre" / "oförändrat" — only words for the direction, never better or worse.
    public static func direction(now: Double, then: Double, decimals: Int) -> String {
        let f = pow(10.0, Double(decimals))
        let diff = (now * f).rounded() / f - (then * f).rounded() / f
        if abs(diff) < 0.5 / f { return "oförändrat" }
        return diff > 0 ? "högre" : "lägre"
    }

    private static func gap(now: Double, then: Double, decimals: Int) -> String {
        let f = pow(10.0, Double(decimals))
        return figure(abs((now * f).rounded() / f - (then * f).rounded() / f), decimals: decimals)
    }

    /// "Vilopuls 46 slag/min · 3 lägre än för ett år sedan". With a value older than a week, its day stands in the line.
    public static func sentence(name: String, unit: String, decimals: Int, now: Double, nowDay: String, today: String, then: Double?) -> String {
        var s = "\(name) \(figure(now, decimals: decimals)) \(unit)"
        if let age = SeriesDay.between(nowDay, today), age > 7 { s += " (\(nowDay))" }
        guard let then else { return s + " · inget värde från för ett år sedan att jämföra med" }
        let word = direction(now: now, then: then, decimals: decimals)
        if word == "oförändrat" { return s + " · oförändrat mot för ett år sedan" }
        return s + " · \(gap(now: now, then: then, decimals: decimals)) \(word) än för ett år sedan"
    }

    /// "Blodtryck 124/78 mmHg · övre 2 lägre, undre oförändrat mot för ett år sedan".
    public static func pressureSentence(upper: Double, lower: Double, day: String, today: String, thenUpper: Double?, thenLower: Double?) -> String {
        var s = "Blodtryck \(figure(upper, decimals: 0))/\(figure(lower, decimals: 0)) mmHg"
        if let age = SeriesDay.between(day, today), age > 7 { s += " (\(day))" }
        guard let tu = thenUpper, let tl = thenLower else { return s + " · inget värde från för ett år sedan att jämföra med" }
        func part(_ label: String, _ now: Double, _ then: Double) -> String {
            let w = direction(now: now, then: then, decimals: 0)
            return w == "oförändrat" ? "\(label) oförändrat" : "\(label) \(gap(now: now, then: then, decimals: 0)) \(w)"
        }
        let u = part("övre", upper, tu), l = part("undre", lower, tl)
        return s + " · \(u), \(l) mot för ett år sedan"
    }

    /// The one sentence for a card from the line it is read from. Nil when the line has no points.
    public static func summary(card: Card, line: TrendLine, today: String) -> String? {
        guard let last = line.last else { return nil }
        let hw = halfWidth(card)
        guard let now = smoothed(line.points, around: last.day, halfWidth: hw) else { return nil }
        let past = yearAgo(line.points, from: last.day)
        let then = past.flatMap { smoothed(line.points, around: $0.day, halfWidth: hw) }
        if card == .bloodPressure {
            return pressureSentence(upper: now.value, lower: now.value2 ?? 0, day: last.day, today: today, thenUpper: then?.value, thenLower: then?.value2)
        }
        return sentence(name: card.name, unit: card.unit, decimals: card.decimals, now: now.value, nowDay: last.day, today: today, then: then?.value)
    }

    // MARK: Thinning for charts

    /// A device line: daily dots for the last year, weekly medians before that. Points sorted by day.
    public static func thinned(_ pts: [TrendPoint], newest: String, keepDays: Int = 365) -> [TrendPoint] {
        guard let n = SeriesDay.number(newest) else { return pts }
        var recent: [TrendPoint] = []
        var weeks: [Int: [TrendPoint]] = [:]
        for p in pts {
            guard let d = SeriesDay.number(p.day) else { continue }
            if n - d <= keepDays { recent.append(p) }
            else { weeks[Int((Double(d - 4) / 7).rounded(.down)), default: []].append(p) }
        }
        let old: [TrendPoint] = weeks.keys.sorted().compactMap { w in
            let group = weeks[w] ?? []
            guard let v = median(group.map(\.value)) else { return nil }
            let v2 = median(group.compactMap(\.value2))
            // The middle of the week (Monday + 3), so a weekly dot sits where its week sits.
            return TrendPoint(day: SeriesDay.text(w * 7 + 4 + 3), value: v, value2: v2, weekly: true)
        }
        return old + recent
    }

    // MARK: Lines — one method per line

    private static func typedName(_ setting: String) -> String { setting.isEmpty ? "Skrivet av mig" : "Skrivet av mig · \(setting)" }

    /// The lines of a card with ONE value per dot (not blood pressure): the chosen device series as one line, and the typed
    /// values as one line per setting. Records of removed measurements are expected to be left out by the caller.
    public static func lines(kind: MeasureKind, measurements: [Measurement], series: [Series], newest: String? = nil) -> [TrendLine] {
        var out: [TrendLine] = []
        for s in series where s.kind == kind.rawValue && !s.isEmpty {
            let pts = s.points.map { TrendPoint(day: $0.day, value: $0.value) }
            out.append(TrendLine(id: "device|\(s.source)", name: s.source, isDevice: true, source: s.source, setting: "",
                                 points: thinned(pts, newest: newest ?? s.lastDay ?? Day.today)))
        }
        let typed = measurements.filter { $0.kind == kind.rawValue && !$0.isRemoved && Day.isExact($0.day) }
        for setting in Set(typed.map(\.setting)).sorted() {
            let pts = typed.filter { $0.setting == setting }.sorted { ($0.day, $0.time) < ($1.day, $1.time) }
                .map { TrendPoint(day: $0.day, time: $0.time, value: $0.value, recordID: $0.id) }
            out.append(TrendLine(id: "typed|\(setting)", name: typedName(setting), isDevice: false, source: "", setting: setting, points: pts))
        }
        return out
    }

    /// Blood pressure: upper and lower together. A typed reading pairs its two records by day, time and setting; a device
    /// reading pairs its two series by day. Home, clinic and each device stay apart.
    public static func pressureLines(measurements: [Measurement], systolic: [Series], diastolic: [Series]) -> [TrendLine] {
        var out: [TrendLine] = []
        for s in systolic where s.kind == MeasureKind.systolic.rawValue && !s.isEmpty {
            guard let d = diastolic.first(where: { $0.source == s.source && $0.person == s.person }) else { continue }
            let pts: [TrendPoint] = s.points.compactMap { p in d.value(on: p.day).map { TrendPoint(day: p.day, value: p.value, value2: $0) } }
            if !pts.isEmpty { out.append(TrendLine(id: "device|\(s.source)", name: s.source, isDevice: true, source: s.source, setting: "", points: thinned(pts, newest: s.lastDay ?? Day.today))) }
        }
        let live = measurements.filter { !$0.isRemoved && Day.isExact($0.day) }
        let up = live.filter { $0.kind == MeasureKind.systolic.rawValue }, low = live.filter { $0.kind == MeasureKind.diastolic.rawValue }
        for setting in Set(up.map(\.setting)).sorted() {
            var pts: [TrendPoint] = []
            for u in up where u.setting == setting {
                guard let l = low.first(where: { $0.setting == setting && $0.day == u.day && $0.time == u.time && $0.meta.personID == u.meta.personID }) else { continue }
                pts.append(TrendPoint(day: u.day, time: u.time, value: u.value, value2: l.value, recordID: u.id))
            }
            pts.sort { ($0.day, $0.time) < ($1.day, $1.time) }
            if !pts.isEmpty { out.append(TrendLine(id: "typed|\(setting)", name: typedName(setting), isDevice: false, source: "", setting: setting, points: pts)) }
        }
        return out
    }

    /// The line a card's sentence is read from: the one with the newest value (a device line before a typed one on a tie,
    /// home before the rest).
    public static func primary(_ lines: [TrendLine]) -> TrendLine? {
        lines.filter { !$0.points.isEmpty }.max { a, b in
            let ka = (a.last!.day, a.isDevice ? 1 : 0, a.setting == "Hemma" ? 1 : 0), kb = (b.last!.day, b.isDevice ? 1 : 0, b.setting == "Hemma" ? 1 : 0)
            return ka < kb
        }
    }
}

// MARK: - Which ONE source a measure is read from

public enum SeriesChoice {
    /// The measures Garmin gives (resting pulse, overnight HRV, VO2max; weight when a Garmin scale is used).
    public static func garminCan(_ kind: MeasureKind) -> Bool { [.restingPulse, .hrv, .vo2max, .weight].contains(kind) }

    /// The default: Garmin for resting pulse, HRV and VO2max when the person has a Garmin key (or Garmin values are held);
    /// weight from Garmin only when Garmin weighings are held; everything else Apple Hälsa.
    public static func defaultSource(kind: MeasureKind, hasGarminKey: Bool, heldFromGarmin: Bool) -> String {
        switch kind {
        case .restingPulse, .hrv, .vo2max: return (hasGarminKey || heldFromGarmin) ? SeriesSource.garmin : SeriesSource.apple
        case .weight: return heldFromGarmin ? SeriesSource.garmin : SeriesSource.apple
        default: return SeriesSource.apple
        }
    }
}
