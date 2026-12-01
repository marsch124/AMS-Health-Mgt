import Foundation

// Invented body-care treatments, pain notes and home exercises (0.7). Clinics are called "Exempel"; days move with today.
// "v_kiro1" is made in Sample.swift (an old, Notion-style visit without zones) and keeps its id.
public extension Sample {
    static func addKroppsvard(to d: inout AppData, today: String = Day.today) {
        let ago = { (n: Int) in Day.adding(today, days: -n) ?? today }
        func t(_ id: String, _ n: Int, _ kind: String, _ title: String, _ text: String, zones: [String], before: Int? = nil, after: Int? = nil, next: String = "",
               cost: Double? = nil, status: String = "klar", who: String = erik, contact: String = "Exempel Kiropraktik") -> TimelineEntry {
            TimelineEntry(id: id, meta: meta(who), day: n >= 0 ? ago(n) : (Day.adding(today, days: -n) ?? today), kind: kind, title: title, text: text, contact: contact,
                          cost: cost, status: status, bodyZones: zones, painBefore: before, painAfter: after, nextDay: next)
        }
        d.timeline += [
            t("v_kropp1", 300, "kiropraktor", "Kiropraktor, ländrygg", "Justering L5. Råd om att resa sig ofta.", zones: ["landrygg"], before: 6, after: 3, next: "battre", cost: 650),
            t("v_kropp2", 180, "fysioterapi", "Fysioterapeut, höger axel", "Tester av axeln. Fick två övningar.", zones: ["axel-h", "skuldra-h"], before: 4, after: 3, next: "samma",
              cost: 300, contact: "Exempel Fysio"),
            t("v_kropp3", 90, "massage", "Massage, nacke och skuldror", "Djupmassage, 50 minuter.", zones: ["nacke", "skuldra-h", "skuldra-v"], before: 5, after: 2, next: "battre",
              cost: 795, contact: "Exempel Massage"),
            t("v_kropp4", 40, "kiropraktor", "Kiropraktor, ländrygg", "Justering L4–L5 och bäcken.", zones: ["landrygg", "sate-h"], before: 7, after: 4, next: "battre", cost: 650),
            t("v_kropp5", 1, "kiropraktor", "Kiropraktor, ländrygg", "Uppföljning. Mjukdelsbehandling.", zones: ["landrygg"], before: 7, after: 3, cost: 650),
            t("v_kropp6", -12, "kiropraktor", "Kiropraktor, uppföljning", "", zones: ["landrygg"], status: "bokad"),
            t("v_kropp_m1", 60, "massage", "Massage, axlar", "Klassisk massage.", zones: ["skuldra-h", "skuldra-v", "nacke"], before: 4, after: 1, next: "battre",
              cost: 695, who: maria, contact: "Exempel Massage"),
        ]
        d.painNotes += [
            PainNote(id: "pain1", meta: meta(erik), day: ago(20), zone: "landrygg", pain: 5, note: "Efter lång bilresa."),
            PainNote(id: "pain2", meta: meta(erik), day: ago(10), zone: "kna-v", pain: 3, note: "Efter löprundan."),
            PainNote(id: "pain3", meta: meta(erik), day: ago(500), zone: "fot-h", pain: 6, note: "Hälsporre."),
        ]
        d.exercises += [
            Exercise(id: "ex_cat", meta: meta(erik), name: "Katten och kon", howTo: "På alla fyra. Runda ryggen uppåt, sänk den sedan långsamt. Andas lugnt.",
                     amount: "10 gånger", perDay: 2, zones: ["landrygg"], visitID: "v_kropp4", givenBy: "Exempel Kiropraktik", startDay: ago(40),
                     doneDays: [ago(6), ago(5), ago(3), ago(2), ago(1)]),
            Exercise(id: "ex_band", meta: meta(erik), name: "Utåtrotation med gummiband", howTo: "Armbågen mot sidan, vrid underarmen utåt mot bandet.",
                     amount: "3 × 12", perDay: 1, zones: ["axel-h"], visitID: "v_kropp2", givenBy: "Exempel Fysio", startDay: ago(180), endDay: ago(100),
                     doneDays: [ago(120), ago(119)]),
            Exercise(id: "ex_chin", meta: meta(maria), name: "Hakindrag", howTo: "Sitt rakt, dra hakan bakåt utan att böja nacken.",
                     amount: "10 gånger", perDay: 3, zones: ["nacke"], visitID: "v_kropp_m1", givenBy: "Exempel Massage", startDay: ago(60), doneDays: [ago(1)]),
        ]
    }
}
