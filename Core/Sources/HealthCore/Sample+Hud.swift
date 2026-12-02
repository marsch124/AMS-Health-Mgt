import Foundation

// Invented skin marks, photos, flare-ups, sunburns and sunscreens (1.1). Days move with today.
// Photo files are "sample/<name>.jpg": the app draws an invented mark in code for them (no real skin anywhere).
public extension Sample {
    static func addHud(to d: inout AppData, today: String = Day.today) {
        let ago = { (n: Int) in Day.adding(today, days: -n) ?? today }
        func photo(_ id: String, _ n: Int, mark: String = "", flare: String = "", burn: String = "", who: String = erik, sample: String, ghost: Bool = false) -> SkinPhoto {
            SkinPhoto(id: id, meta: meta(who), day: ago(n), markID: mark, flareID: flare, sunburnID: burn, file: "sample/\(sample).jpg", width: 1200, height: 1200, ghost: ghost)
        }
        d.skinMarks += [
            SkinMark(id: "mark_skuldra", meta: meta(erik), name: "Den mörka på skulderbladet", zone: "skuldra-v", view: "baksida", spot: "två cm under skulderbladets spets", firstDay: ago(400)),
            SkinMark(id: "mark_mage", meta: meta(erik), name: "Fläcken vid naveln", zone: "mage", view: "framsida", spot: "höger om naveln", firstDay: ago(400)),
            SkinMark(id: "mark_arm", meta: meta(erik), name: "Liten prick på underarmen", zone: "underarm-h", view: "framsida", firstDay: ago(200)),
            SkinMark(id: "mark_gammal", meta: meta(erik), name: "Vårtan på foten", zone: "fot-h", view: "framsida", firstDay: ago(900), status: "borttaget", endDay: ago(700), note: "Bortfrusen på vårdcentralen."),
            SkinMark(id: "mark_maria", meta: meta(maria), name: "Märket på ryggen", zone: "brostrygg", view: "baksida", firstDay: ago(150)),
        ]
        var later = photo("sp_skuldra3", 20, mark: "mark_skuldra", sample: "mark-b", ghost: true)
        later = SkinCompareReply(changes: ["Fläcken ser något större ut på foto 2, men avståndet kan skilja.", "Kanten upptill är lite mer ojämn."],
                                 abcde: ["a": "nej", "b": "ja", "c": "nej", "d": "kan inte ses", "e": "ja"])
            .applied(to: later, comparedTo: "sp_skuldra1", at: Date(timeIntervalSince1970: 1_790_000_000))
        d.skinPhotos += [
            photo("sp_skuldra1", 400, mark: "mark_skuldra", sample: "mark-a"),
            photo("sp_skuldra2", 200, mark: "mark_skuldra", sample: "mark-a", ghost: true),
            later,
            photo("sp_mage1", 400, mark: "mark_mage", sample: "mark-c"),
            photo("sp_mage2", 20, mark: "mark_mage", sample: "mark-c", ghost: true),
            photo("sp_arm1", 200, mark: "mark_arm", sample: "mark-d"),
            photo("sp_flare1", 12, flare: "flare_eksem", sample: "flare"),
            photo("sp_maria1", 150, mark: "mark_maria", who: maria, sample: "mark-c"),
        ]
        d.skinFlares += [
            SkinFlare(id: "flare_eksem", meta: meta(erik), day: ago(12), kind: "eksem", zones: ["underarm-h", "underarm-v"], score: 5, used: "Mjukgörande kräm morgon och kväll",
                      helped: "delvis", triggers: ["kyla", "stress"], note: "Kliar mest på kvällen."),
            SkinFlare(id: "flare_eksem_old", meta: meta(erik), day: ago(320), endDay: ago(300), kind: "eksem", zones: ["armbage-h"], score: 3, used: "Hydrokortisonkräm",
                      helped: "ja", triggers: ["kyla"]),
            SkinFlare(id: "flare_utslag", meta: meta(erik), day: ago(170), endDay: ago(165), kind: "utslag", zones: ["brost"], score: 2, helped: "", triggers: ["produkt"],
                      note: "Efter nytt tvättmedel."),
        ]
        d.sunburns += [
            Sunburn(id: "burn1", meta: meta(erik), day: ago(150), zones: ["axel-h", "axel-v", "nacke"], level: "sveda", place: "Exempelstranden"),
            Sunburn(id: "burn2", meta: meta(erik), day: ago(520), zones: ["brostrygg"], level: "rodnad", place: "Trädgården"),
            Sunburn(id: "burn3", meta: meta(maria), day: ago(140), zones: ["nacke"], level: "rodnad", place: "Exempelstranden"),
        ]
        d.sunscreens += [
            Sunscreen(id: "sun1", meta: meta(""), brand: "Exempelsol Sport", spf: 50, openedDay: ago(160), monthsAfterOpening: 12),
            Sunscreen(id: "sun2", meta: meta(erik), brand: "Exempelsol Ansikte", spf: 30, openedDay: ago(500), monthsAfterOpening: 12),
        ]
        if let i = d.people.firstIndex(where: { $0.id == erik }) { d.people[i].skinType = "2"; d.people[i].skinCheckDay = ago(20) }
        if let i = d.people.firstIndex(where: { $0.id == maria }) { d.people[i].skinType = "3" }
        d.timeline.append(TimelineEntry(id: "v_hud1", meta: meta(erik), day: ago(330), kind: "hudlakare", title: "Hudkoll, födelsemärken",
                                        text: "Alla märken undersökta med dermatoskop. Följ märket på skulderbladet.", contact: "Exempel Hudmottagning", cost: 300, status: "klar"))
    }
}
