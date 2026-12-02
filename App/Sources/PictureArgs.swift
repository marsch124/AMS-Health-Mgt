import SwiftUI
import HealthCore
#if os(macOS)
import AppKit
#endif

/// Test-only picture arguments (active only with `-uiTesting`): they put a screen that sits one tap deeper on the
/// window, so it can be photographed without clicking. See Docs/PICTURE-ARGS.md for the list.
///   -show:<key>    a sheet or a deeper screen (keys below)     -person:erik|maria|both   who is shown
///   -size:1100x700 the window's size (Mac)
enum PictureArgs {
    static var show: String? { RunMode.isUITest ? RunMode.value("show") : nil }
    static var person: String? { RunMode.isUITest ? RunMode.value("person") : nil }

    /// Keys that open as a real sheet over the app (so the sheet's own size and buttons are seen).
    static let sheetKeys: Set<String> = [
        "doseForm", "doseEdit", "card", "quarterly", "blodAdd", "blodEdit", "blodResearch", "trendAdd", "measureEdit",
        "contactForm", "profileEdit", "visitDetail", "visitEdit", "visitNew", "import", "confirm", "cutout", "settings",
        "recovery", "exportOpen", "notionSheet", "erase", "letterEdit", "importDemo", "doseBulk",
        "medForm", "medEdit", "medSkip", "medStop",
        "arendeForm", "arendeStep", "arendeQuestion", "arendeAnswer", "arendeDiary", "arendeAfter", "arendeLink", "arendeVisitNew",
        "tandWork", "tandWorkEdit", "tandTooth", "tandSupport",
        "kroppTreatment", "kroppTreatmentEdit", "kroppPain", "kroppExercise", "kroppReminder", "kroppTherapist",
        "sinneNote", "sinneScore", "sinneTalk", "sinnePrep", "sinneForCare",
        "allergiForm", "allergiFormEdit", "allergiPen", "allergiPlan", "allergiCardEdit", "nodkort", "nodkortLocked", "medicalID",
        "kostnadPayment", "kostnadPaymentEdit", "reimbursement", "kvittoReview", "vardExport", "arligtBevis", "arligtBevisKlar",
        "hudMark", "hudMarkForm", "hudFlare", "hudSunburn", "hudSunscreen", "hudSkinType", "hudDoctor", "hudCompare",
        "kostMeal", "kostPlan", "kostDiet", "kostDoctor", "kostPhoto",
        "somnProblem", "somnSnore", "somnAid", "somnDoctor", "somnGoal",
        "horselTest", "horselAid", "horselEar", "horselNoise", "horselDoctor", "horselTone",
        "ogonTest", "ogonGlasses", "ogonProblem", "ogonScreen", "ogonDoctor", "ogonSight",
    ]

    /// Applies "-person:" once the store exists.
    @MainActor static func apply(to store: Store) {
        guard let p = person else { return }
        switch p {
        case "both": store.show(person: DeviceSettings.both)
        case "erik": store.show(person: Sample.erik)
        case "maria": store.show(person: Sample.maria)
        default: break
        }
    }

    /// "-size:1100x700": the window is set to this content size (the owner's small Mac).
    static func applySize() {
        #if os(macOS)
        guard RunMode.isUITest, let s = RunMode.value("size") else { return }
        let parts = s.split(separator: "x").compactMap { Double($0) }
        guard parts.count == 2 else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            NSApp.windows.first(where: { $0.isVisible || $0.canBecomeMain })?.setContentSize(NSSize(width: parts[0], height: parts[1]))
        }
        #endif
    }
}

struct PictureTarget: Identifiable { let id: String }

/// The sheet for a `-show:` key.
struct PictureSheet: View {
    let key: String
    @EnvironmentObject private var store: Store
    private var mod: Module { Modules.module("kontakter") }
    private var erik: String { store.data.livePeople.first?.id ?? "" }
    /// The prescription medicine of the sample (two moments, a reminder), else the first one.
    private var pictureMedicine: Medicine? { store.data.medicines.first { $0.id == "med_rx1" && !$0.isRemoved } ?? store.data.medicines.first { !$0.isRemoved } }

    var body: some View {
        switch key {
        case "doseForm": DoseForm(existing: nil)
        case "doseEdit": DoseForm(existing: store.data.doses.first { $0.given && !$0.isRemoved })
        case "doseBulk": DoseBulkForm()
        case "card": VaccinCardView(personID: erik)
        case "quarterly": LifestyleFormView()
        case "blodAdd": BlodEditView(existing: nil)
        case "blodEdit": BlodEditView(existing: store.data.labs.first { !$0.isRemoved })
        case "blodResearch": if let v = store.data.labs.first(where: { !$0.isRemoved && $0.isOutside }) ?? store.data.labs.first { BlodResearchSheet(value: v) }
        case "trendAdd": EnheterMeasureForm(card: nil, editing: nil)
        case "contactForm": if let c = store.data.contacts.first(where: { !$0.isRemoved }) { KontaktEditView(contact: c, module: Modules.module("kontakter")).visaSheetFrame() }
        case "profileEdit": if let p = store.data.livePeople.first { ProfilEditView(person: p, module: Modules.module("profil")).visaSheetFrame() }
        case "visitDetail": if let e = store.data.timeline.first(where: { !$0.isRemoved }) { TidslinjeDetailView(entryID: e.id, module: Modules.module("tidslinje")) { _ in } }
        case "visitEdit": if let e = store.data.timeline.first(where: { !$0.isRemoved }) { TidslinjeEditView(entry: e, module: Modules.module("tidslinje")).visaSheetFrame() }
        case "visitNew": TidslinjeEditView(entry: TimelineEntry(meta: Meta(personID: store.personForNew, provenance: .typed), day: Day.today, kind: "annat", status: "klar"), module: Modules.module("tidslinje")).visaSheetFrame()
        case "import": ImportTray()
        case "importDemo": ImportTrayDemo()
        case "confirm": ImportConfirmView(paperID: store.data.papers.first { $0.id == "paper_lab26" }?.id ?? store.data.papers.first?.id ?? "")
        case "settings": SettingsView()
        case "recovery": RecoverySheetView()
        case "exportOpen": ExportOpenView()
        case "notionSheet": NotionImportView()
        case "medForm": LakemedelForm(existing: nil)
        case "medEdit": if let med = pictureMedicine { LakemedelForm(existing: med) }
        case "medSkip": if let med = pictureMedicine { LakemedelSkipSheet(medicine: med, slot: "20:00", day: Day.today) }
        case "medStop": if let med = pictureMedicine { LakemedelStopSheet(medicine: med) }
        case "tandWork": TandvardWorkForm()
        case "tandWorkEdit": if let w = store.data.dentalWorks.first(where: { $0.id == "dw_crown36" && !$0.isRemoved }) { TandvardWorkForm(existing: w) }
        case "tandTooth": TandvardToothSheet(personID: erik, fdi: 36)
        case "tandSupport": TandvardSupportSheet(personID: erik)
        case "kroppTreatment": KroppsvardTreatmentForm()
        case "kroppTreatmentEdit": if let v = store.data.timeline.first(where: { $0.id == "v_kropp4" && !$0.isRemoved }) { KroppsvardTreatmentForm(existing: v) }
        case "kroppPain": KroppsvardPainSheet(personID: erik, zone: "landrygg")
        case "kroppExercise": if let e = store.data.exercises.first(where: { $0.id == "ex_cat" && !$0.isRemoved }) { KroppsvardExerciseForm(existing: e) }
        case "kroppReminder": KroppsvardReminderSheet(personID: erik)
        case "kroppTherapist": KroppsvardTherapistView(personID: erik)
        case "sinneNote": SinneNoteForm(personID: erik, kind: "dagbok")
        case "sinneScore": if let f = store.data.formScores.first(where: { $0.id == "form2" && !$0.isRemoved }) { SinneFormScoreForm(existing: f, personID: erik) }
        case "sinneTalk": SinneTalkForm(personID: erik)
        case "sinnePrep": SinnePrepView(personID: erik)
        case "sinneForCare": SinneForCareView(personID: erik)
        case "allergiForm": AllergiForm(personID: erik)
        case "allergiFormEdit": if let a = store.data.allergies.first(where: { $0.id == "al_geting" && !$0.isRemoved }) { AllergiForm(existing: a) }
        case "allergiPen": if let pen = store.data.pens.first(where: { $0.id == "pen_e1" && !$0.isRemoved }) { AllergiPenForm(existing: pen) }
        case "reimbursement": ReimbursementView()
        case "vardExport": VardExportView(personID: erik)
        case "arligtBevis": ArligtBevisView()
        case "arligtBevisKlar": ArligtBevisView(preset: ProofReport(day: Day.today, copyReadBack: true, records: 412, papers: 141, same: 128, present: 11, notDownloaded: ["Labbsvar 2019-06-12", "Kvitto Exempelapoteket"]))
        case "kvittoReview": KvittoReview(batch: KvittoBatch(files: [KvittoFile(bytes: Data(), ext: "jpg"), KvittoFile(bytes: Data(), ext: "jpg")]), preview: KvittoSample.outcomes(), startHighlight: "amount")
        case "kostnadPayment": PaymentForm(personID: erik)
        case "kostnadPaymentEdit": if let p = store.data.payments.first(where: { $0.id == "pay_e1" && !$0.isRemoved }) { PaymentForm(existing: p) }
        case "hudMark": HudMarkView(markID: "mark_skuldra")
        case "hudCompare": HudMarkView(markID: "mark_skuldra", scrollToCompare: true)
        case "hudMarkForm": if let mk = store.data.skinMarks.first(where: { $0.id == "mark_skuldra" && !$0.isRemoved }) { SkinMarkForm(existing: mk) }
        case "hudFlare": if let f = store.data.skinFlares.first(where: { $0.id == "flare_eksem" && !$0.isRemoved }) { SkinFlareForm(existing: f) }
        case "hudSunburn": if let b = store.data.sunburns.first(where: { $0.id == "burn1" && !$0.isRemoved }) { SunburnForm(existing: b) }
        case "hudSunscreen": if let s = store.data.sunscreens.first(where: { $0.id == "sun1" && !$0.isRemoved }) { SunscreenForm(existing: s) }
        case "hudSkinType": SkinTypeSheet(personID: erik)
        case "hudDoctor": HudDoctorView(personID: erik)
        case "kostMeal": if let x = store.data.meals.first(where: { $0.id == "meal_e4" && !$0.isRemoved }) { MealForm(existing: x) }
        case "kostPhoto": if let x = store.data.meals.first(where: { $0.id == "meal_e2" && !$0.isRemoved }) { MealForm(existing: x) }
        case "kostPlan": FoodPlanForm(personID: erik, startFrom: KostRules.plan(store.data, person: erik)?.lines ?? [])
        case "kostDiet": if let x = store.data.diets.first(where: { $0.id == "diet_erik" && !$0.isRemoved }) { DietForm(existing: x) }
        case "kostDoctor": KostDoctorView(personID: erik)
        case "somnProblem": if let x = store.data.sleepProblems.first(where: { $0.id == "sleepp_erik_1" && !$0.isRemoved }) { SleepProblemForm(existing: x) }
        case "somnSnore": if let x = store.data.snoreNotes.first(where: { $0.id == "snore_erik_1" && !$0.isRemoved }) { SnoreForm(existing: x) }
        case "somnAid": if let x = store.data.sleepAids.first(where: { $0.id == "sleepa_erik_2" && !$0.isRemoved }) { SleepAidForm(existing: x) }
        case "somnDoctor": SomnDoctorView(personID: erik, nights: Sample.nights())
        case "somnGoal": SleepGoalForm(personID: erik)
        case "horselTest": if let x = store.data.hearingTests.first(where: { $0.id == "hearing_erik_2" && !$0.isRemoved }) { HearingTestForm(existing: x) }
        case "horselAid": if let x = store.data.hearingAids.first(where: { $0.id == "hearaid_erik_1" && !$0.isRemoved }) { HearingAidForm(existing: x) }
        case "horselEar": if let x = store.data.earProblems.first(where: { $0.id == "ear_erik_1" && !$0.isRemoved }) { EarProblemForm(existing: x) }
        case "horselNoise": if let x = store.data.noiseNotes.first(where: { $0.id == "noise_erik_1" && !$0.isRemoved }) { NoiseForm(existing: x) }
        case "horselDoctor": HorselDoctorView(personID: erik)
        case "horselTone": ToneCheckSheet(personID: erik)
        case "ogonTest": if let x = store.data.eyeTests.first(where: { $0.id == "eyetest_erik_2" && !$0.isRemoved }) { EyeTestForm(existing: x) }
        case "ogonGlasses": if let x = store.data.glasses.first(where: { $0.id == "glasses_erik_1" && !$0.isRemoved }) { GlassesForm(existing: x) }
        case "ogonProblem": if let x = store.data.eyeProblems.first(where: { $0.id == "eyeprob_erik_1" && !$0.isRemoved }) { EyeProblemForm(existing: x) }
        case "ogonScreen": if let x = store.data.screenNotes.first(where: { $0.id == "screen_erik_1" && !$0.isRemoved }) { ScreenForm(existing: x) }
        case "ogonDoctor": OgonDoctorView(personID: erik)
        case "ogonSight": SightCheckSheet(personID: erik)
        case "allergiPlan": AllergiPlanSheet(personID: erik)
        case "allergiCardEdit": AllergiCardEditForm(personID: erik)
        case "nodkort": NodkortView(personID: erik)
        case "nodkortLocked": NodkortView(personID: erik, locked: true)
        case "medicalID": MedicalIDGuide(personID: erik)
        case "erase": if let p = store.data.livePeople.first { EraseConfirmView(person: p) { } }
        case "letterEdit": if let l = store.data.letters.first(where: { !$0.isRemoved }) { LivslangdLetterEditor(letter: l) }
        case let k where k.hasPrefix("arende"): ArendenPictureSheet(key: k)
        default: Text("Okänd bild: \(key)")
        }
    }
}

/// A deeper screen for a `-show:` key, shown in the detail column in place of the part.
struct PictureScreen: View {
    let key: String
    @EnvironmentObject private var store: Store
    private var erik: String { store.personFilter.isEmpty ? (store.data.livePeople.first?.id ?? "") : store.personFilter }

    var body: some View {
        switch key {
        case "blod": BlodScreen()
        case "blodDetail": if let v = store.data.labs.filter({ !$0.isRemoved && $0.key == "hba1c" }).max(by: { $0.sampleDay < $1.sampleDay }) ?? store.data.labs.first(where: { !$0.isRemoved }) { BlodDetailView(valueID: v.id) }
        case "hjarta": LivslangdHjartaScreen(personID: erik)
        case "bio": LivslangdBioScreen(personID: erik)
        case "checklist": LivslangdChecklistScreen()
        case "trends": TrendsScreen()
        case "trendDetail": TrendDetailView(card: .weight, personID: erik)
        case "trendDetailPulse": TrendDetailView(card: .restingPulse, personID: erik)
        case "medDetail": if let med = store.data.medicines.first(where: { $0.id == "med_rx1" && !$0.isRemoved }) ?? store.data.medicines.first(where: { !$0.isRemoved }) { LakemedelDetailView(medicineID: med.id) }
        case "guide": GuideView()
        case "whatsnew": WhatsNewView()
        case "changelog": ChangeLogView()
        case "personEditor": if let p = store.data.livePeople.first { PersonEditor(person: p, isNew: false) }
        case "personNew": PersonEditor(person: Person(meta: Meta(personID: ""), order: 5), isNew: true)
        case "arendeCase": ArendenPictureTarget.caseFolder(store)
        case "arendePrep": ArendenPictureTarget.prep(store)
        case "lock": LockView { }
        case "waiting": WaitingView()
        case let k where k.hasPrefix("settings:"): SettingsPart(name: String(k.dropFirst(9)))
        default: Text("Okänd bild: \(key)")
        }
    }
}

/// One Settings section on its own, so a long Form can be photographed part by part.
struct SettingsPart: View {
    let name: String
    var body: some View {
        Form {
            switch name {
            case "people": SettingsPeopleSection()
            case "device": SettingsDeviceSection(); SettingsLockSection()
            case "papers": SettingsPapersSection(); SettingsCloudSection()
            case "backups": SettingsBackupsSection(); SettingsExportSection()
            case "log": SettingsLogSection(); SettingsRemindersSection()
            case "reading": ReadingSettingsSection(); DevicesSettingsSection()
            case "about": SettingsAboutSection()
            // The two guide pictures: the same sections as the real Settings sheet, one after the other.
            case "trygg": SettingsBackupsSection(); SettingsLockSection(); SettingsCloudSection()   // the copies first: the picture must show "Årligt bevis"
            case "paminnelser": SettingsRemindersSection()
            default: Text("Okänd del")
            }
        }.formStyle(.grouped).navigationTitle("Inställningar")
    }
}


/// "-scroll:bottom" or "-scroll:<points>" scrolls the page it is attached to once it has appeared, so the lower half of a
/// long page can be photographed. Does nothing outside `-uiTesting`.
struct PictureScroll: ViewModifier {
    @State private var position = ScrollPosition(edge: .top)
    func body(content: Content) -> some View {
        if RunMode.isUITest, let v = RunMode.value("scroll") {
            content.scrollPosition($position)
                .task {
                    try? await Task.sleep(for: .seconds(2.5))
                    if v == "bottom" { position.scrollTo(edge: .bottom) } else if let y = Double(v) { position.scrollTo(y: y) }
                }
        } else { content }
    }
}

extension View {
    func pictureScroll() -> some View { modifier(PictureScroll()) }
}

/// The import tray with three files in three states (Läses, Väntar, Klar) for the guide picture. Invented papers only.
struct ImportTrayDemo: View {
    @EnvironmentObject private var store: Store
    @State private var ready = false
    var body: some View {
        Group { if ready { ImportTray() } else { Color.clear } }
            .task {
                let who = store.personForNew
                func paper(_ id: String, _ title: String, _ status: Paper.Status) -> Paper {
                    Paper(id: id, meta: Meta(personID: who, provenance: .typed), title: title, kind: "labbsvar", day: "2026-11-27", file: "Exempel/\(title).pdf",
                          originalName: "\(title).pdf", pages: 1, status: status, summary: "", module: "livslangd", whoIssued: "Provlabbet Öst")
                }
                store.putAll([paper("demo_reading", "Labbsvar november 2026", .reading), paper("demo_waiting", "Kvitto tandläkare", .waiting)], in: \.papers, action: "bild")
                ImportEngine.shared.attach(store)
                ImportEngine.shared.pictureDemo([
                    .init(name: "Labbsvar november 2026.pdf", paperID: "demo_reading"),
                    .init(name: "Kvitto tandläkare.pdf", paperID: "demo_waiting"),
                    .init(name: "provsvar.pdf", paperID: "paper_lab25"),
                ], reading: ["demo_reading"])
                ready = true
            }
    }
}
