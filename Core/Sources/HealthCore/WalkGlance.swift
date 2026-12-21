import Foundation

/// 1.5.9: the figure AMS Health Mgt sends to AMS Walk Through's Board — one small file, `Documents/Glance/health.json`
/// in Walk Through's iCloud container (contract: Walk Through's `GlanceFile`). Pure: `make` builds it, the app writes it.
/// 🚨 No medicine name, no visit title and no note ever goes in it: only counts, clock times and days. Both people together.
public struct WalkGlanceFile: Codable, Equatable {
    public var tile = "health"
    public var figure: String
    public var line: String
    public var dots: [Int]?
    public var doneToday: Bool
    public var needsYou: Bool
    public var details: [String]
    /// The time the next timed dose not yet taken falls due; Walk Through lights "Needs you" from then on (the clock moves, the file does not).
    public var needsYouFrom: String?
    public var updated: String
    public var day: String

    /// The Board figure for `day`. Medicines due today (taken of all, as dots), what is open, overdue lines on the Idag strip,
    /// prescriptions running out and the next booked visit. Always a file: a day with nothing due says "Nothing due".
    public static func make(_ data: AppData, today: String = Day.today, now: Date = Date()) -> WalkGlanceFile {
        let lines = LakemedelRules.dueToday(data, person: "", today: today)
        let taken = lines.filter { $0.state == .taken }.count
        let skipped = lines.filter { $0.state == .skipped }.count
        let open = lines.filter { $0.state == .open || $0.state == .later }
        let clock = LakemedelRules.clock(now)
        // A fixed time that has come and is not ticked = act now. A routine ("Efter frukost") has no time, so it never alarms by itself.
        let late = open.filter { $0.isClock && $0.slot <= clock }
        let overdueItems = Today.items(data, person: "", today: today).filter(\.overdue).count
        let rx = data.livePeople.reduce(0) { $0 + LakemedelRules.prescriptionsSoon(data, person: $1.id, today: today).count }
        let visit = data.of(data.timeline, "").filter { Visa.isPlanned($0, today: today) && Day.isExact($0.day) && $0.day >= today }
            .sorted { ($0.day, $0.id) < ($1.day, $1.id) }.first

        var details: [String] = []
        if !lines.isEmpty { details.append("Medicines: \(taken) of \(lines.count) taken") }
        if let n = late.first { details.append("Overdue: \(late.count) since \(n.slot)") }
        else if let n = open.first(where: \.isClock) { details.append("Next dose: \(n.slot)") }
        else if !open.isEmpty { details.append("Open: \(open.count) without a time") }
        if skipped > 0 { details.append("Skipped today: \(skipped)") }
        if overdueItems > 0 { details.append("Overdue on Today: \(overdueItems)") }
        if rx > 0 { details.append("Prescriptions running out: \(rx)") }
        if let v = visit { details.append("Next visit: " + shortDay(v.day, today: today)) }

        let figure: String, line: String
        if lines.isEmpty {
            figure = "Nothing due"
            line = visit.map { "Next visit " + shortDay($0.day, today: today) } ?? "No medicines due today"
        } else {
            figure = "\(taken) of \(lines.count)"
            line = open.isEmpty ? (skipped > 0 ? "All handled, \(skipped) skipped" : "All taken today")
                                : (late.isEmpty ? "Next \(open.first(where: \.isClock)?.slot ?? "later today")" : "\(late.count) overdue")
        }
        let next = open.first(where: { $0.isClock && $0.slot > clock }).flatMap { LakemedelRules.moment(day: today, time: $0.slot) }
        let done = open.isEmpty && overdueItems == 0
        return WalkGlanceFile(figure: figure, line: line, dots: lines.isEmpty ? nil : [lines.count, taken], doneToday: done,
                              needsYou: !late.isEmpty || overdueItems > 0, details: Array(details.prefix(5)), needsYouFrom: next.map { ISO8601DateFormatter().string(from: $0) },
                              updated: ISO8601DateFormatter().string(from: now), day: today)
    }

    /// "today", "tomorrow" or "4 Jan".
    static func shortDay(_ day: String, today: String) -> String {
        if day == today { return "today" }
        if let t = Day.adding(today, days: 1), day == t { return "tomorrow" }
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        let p = day.split(separator: "-")
        guard p.count == 3, let m = Int(p[1]), (1...12).contains(m), let d = Int(p[2]) else { return day }
        return "\(d) \(months[m - 1])"
    }
}
