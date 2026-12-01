import Foundation

// Invented Mind lines (0.8). Days move with today. No real person, no real clinic ("Exempel").
public extension Sample {
    static func addSinne(to d: inout AppData, today: String = Day.today) {
        let ago = { (n: Int) in Day.adding(today, days: -n) ?? today }
        func n(_ id: String, _ days: Int, _ time: String, _ kind: String, _ feeling: String = "", _ text: String = "", who: String = erik) -> MindNote {
            MindNote(id: id, meta: meta(who), day: ago(days), time: time, kind: kind, feeling: feeling, text: text)
        }
        d.mindNotes += [
            n("mind_f1", 0, "08:10", "kansla", "okej"),
            n("mind_f2", 2, "21:40", "kansla", "lite-tungt", "Mycket på jobbet."),
            n("mind_f3", 3, "07:55", "kansla", "bra"),
            n("mind_f4", 6, "19:20", "kansla", "riktigt-bra", "Långpromenad i solen."),
            n("mind_f5", 9, "22:05", "kansla", "tungt"),
            // A rich note (0.8.1): heading, bold word, two bullets and an action line.
            n("mind_d1", 1, "21:30", "dagbok", "", "# Inför samtalet\nSov **dåligt**. Tankarna snurrade kring presentationen på fredag.\n- Promenad efter jobbet\n- Ingen skärm efter nio\n- [ ] Boka tid hos sjukgymnasten"),
            n("mind_d2", 5, "20:15", "dagbok", "", "Bra samtal med en vän. Kändes lättare efteråt."),
            n("mind_d3", 12, "22:00", "dagbok", "", "Testade andningsövningen från samtalet. Hjälpte lite."),
            n("mind_s1", 30, "", "stress", "", "Många möten i rad"),
            n("mind_s2", 30, "", "stress", "", "För lite sömn"),
            n("mind_l1", 30, "", "lugn", "", "Promenad utan telefon"),
            n("mind_l2", 30, "", "lugn", "", "Andas 4–6 i fem minuter"),
            n("mind_l3", 20, "", "lugn", "", "Bastu"),
            n("mind_mf1", 1, "18:00", "kansla", "bra", who: maria),
        ]
        d.formScores += [
            FormScore(id: "form1", meta: meta(erik), day: ago(70), form: "PHQ-9", total: 11, place: "Exempel Vårdcentral"),
            FormScore(id: "form2", meta: meta(erik), day: ago(14), form: "PHQ-9", total: 7, place: "Exempel Samtalsmottagning"),
            FormScore(id: "form3", meta: meta(erik), day: ago(14), form: "GAD-7", total: 6, place: "Exempel Samtalsmottagning"),
        ]
        func t(_ id: String, _ days: Int, _ title: String, _ text: String, status: String = "klar") -> TimelineEntry {
            TimelineEntry(id: id, meta: meta(erik), day: days >= 0 ? ago(days) : (Day.adding(today, days: -days) ?? today), kind: "samtal",
                          title: title, text: text, contact: "Exempel Samtalsmottagning", cost: days >= 0 ? 200 : nil, status: status)
        }
        d.timeline += [
            t("v_samtal1", 28, "Samtal, psykolog", "Första samtalet. Pratade om sömn och stress."),
            t("v_samtal2", 14, "Samtal, psykolog", "Gick igenom andningsövning. Fyllde i PHQ-9 och GAD-7."),
            t("v_samtal3", -7, "Samtal, psykolog", "", status: "bokad"),
        ]
    }
}
