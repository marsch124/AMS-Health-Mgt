import SwiftUI
import HealthCore

/// One medicine: every field with its label ONLY when it is filled (an old record with just a name, a substance, a dose and dates
/// looks calm), where it came from, its papers, the cases it belongs to, and the last 14 days of intakes.
struct LakemedelDetailView: View {
    let medicineID: String
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var editing: MedicineEdit?
    @State private var stopping = false
    @State private var width: CGFloat = 700
    private let m = Modules.module("lakemedel")
    private let facts = LakemedelFacts.shared

    private var med: Medicine? { store.data.medicines.first { $0.id == medicineID && !$0.isRemoved } }
    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }

    var body: some View {
        ScrollView {
            if let med {
                content(med).padding(.horizontal, Look.side).padding(.bottom, 24)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            } else {
                ContentUnavailableView("Läkemedlet finns inte längre", systemImage: m.symbol)
            }
        }
        .navigationTitle(med?.name ?? "Läkemedel")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(item: $editing) { LakemedelForm(existing: $0.medicine) }
        .sheet(isPresented: $stopping) { if let med { LakemedelStopSheet(medicine: med) } }
        .accessibilityIdentifier("lakemedel-detail")
    }

    @ViewBuilder private func content(_ med: Medicine) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: LakemedelRules.title(med)).font(.title2.weight(.semibold)).foregroundStyle(m.ink(scheme)).accessibilityIdentifier("lakemedel-detail-name")
                AdaptiveRow(spacing: 10) {
                    VisaProvenance(meta: med.meta)
                    Text(med.inUse ? "Används nu" : "Används inte nu").font(.footnote).foregroundStyle(.secondary)
                    if !med.paperIDs.isEmpty { PaperCount(paperIDs: med.paperIDs, word: "Original") }
                }
            }
            if med.timeCritical, let problem = store.medicineReminderProblem { Text(problem).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("lakemedel-detail-reminder-problem") }
            actions(med)
            fieldsCard(med)
            intakeCard(med)
            sourceNote(med)
        }
    }

    // MARK: Fields — a label only when there is something to say

    private func rows(_ med: Medicine) -> [(String, String)] {
        func v(_ s: String) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        let cases = store.data.conditions.filter { med.conditionIDs.contains($0.id) && !$0.isRemoved }.map(\.name).joined(separator: ", ")
        var out: [(String, String)] = [
            ("Gäller", store.showsBoth ? store.name(of: med.meta.personID) : ""),
            ("Sort", MedicineKind.word(med.kind)),
            ("Handelsnamn", v(med.tradeName)), ("Substans", v(med.substance)), ("Form", v(med.form)), ("Förpackning", v(med.package)),
            ("Dos", v(med.dosage)), ("Anvisning", v(med.instructions)),
            ("När", LakemedelRules.momentsText(med)),
            ("Påminnelse", med.timeCritical && med.slots.contains { LakemedelRules.clockSlot($0) != nil } ? "Vid klockslaget" : ""),
            ("Varför", v(med.reason)), ("Område", v(med.area)), ("Effekt", v(med.effect)),
            ("Skrev ut eller rekommenderade", v(med.prescriber)),
            ("Startdag", med.startDay.isEmpty ? "" : Day.shown(med.startDay)),
            ("Slutdag", med.endDay.isEmpty ? "" : Day.shown(med.endDay)),
            ("Slutade för att", med.inUse ? "" : v(med.stopReason)),
            ("Uttag kvar", med.withdrawalsLeft.map(String.init) ?? ""),
            ("Giltig till", med.validUntil.isEmpty ? "" : Day.shown(med.validUntil)),
            ("ATC-kod", v(med.atc)), ("Varunummer", v(med.productNumber)),
            ("Hör till ärende", cases),
            ("Anteckning", med.note.trimmingCharacters(in: .whitespacesAndNewlines)),
        ]
        out.removeAll { $0.1.isEmpty }
        return out
    }

    @ViewBuilder private func noteOrText(_ med: Medicine, _ r: (String, String)) -> some View {
        if r.0 == "Anteckning" {
            RichNoteView(text: r.1, module: m, context: "Läkemedel · " + med.name) { new in var x = med; x.note = new; store.put(x, in: \.medicines) }
        } else {
            Text(verbatim: r.1).font(.subheadline)
        }
    }

    private func fieldsCard(_ med: Medicine) -> some View {
        VaccinCard(module: m, symbol: "pills", title: "Uppgifter") {
            VStack(spacing: 0) {
                ForEach(Array(rows(med).enumerated()), id: \.offset) { _, r in
                    CardLine {
                        Group {
                            if wide {
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Text(r.0).font(.subheadline).foregroundStyle(.secondary).frame(width: 190, alignment: .leading)
                                    noteOrText(med, r).frame(maxWidth: .infinity, alignment: .leading)
                                }
                            } else {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(r.0).font(.footnote).foregroundStyle(.secondary)
                                    noteOrText(med, r)
                                }
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    // MARK: Senaste intag

    @ViewBuilder private func intakeCard(_ med: Medicine) -> some View {
        let list = LakemedelRules.recentIntakes(store.data, medicine: med.id)
        if !list.isEmpty || (med.inUse && (!med.slots.isEmpty || med.asNeeded)) {
            VaccinCard(module: m, symbol: "checklist", title: "Senaste intag", trailing: "14 dagar", titleID: "lakemedel-intakes") {
                VStack(spacing: 0) {
                    if list.isEmpty {
                        CardLine { Text("Inga intag de senaste 14 dagarna.").font(.subheadline).foregroundStyle(.secondary) }
                    }
                    ForEach(list) { i in
                        CardLine {
                            AdaptiveRow(spacing: 10) {
                                Text(verbatim: Day.shown(i.day)).font(.subheadline.weight(.semibold)).monospacedDigit().frame(minWidth: 92, alignment: .leading)
                                Text(verbatim: LakemedelRules.momentWord(i.slot)).font(.subheadline).frame(minWidth: 110, alignment: .leading)
                                MarkLabel(mark: LakemedelRules.mark(forStatus: i.status), word: i.status == "tagit" ? LakemedelRules.statusWord(i) : LakemedelRules.mark(forStatus: i.status).word)
                                if !i.why.isEmpty { Text(verbatim: i.why).font(.footnote).foregroundStyle(.secondary) }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
    }

    // MARK: Buttons

    /// Ändra / Sluta använda / Sök på FASS as small outlined buttons right under the title, so they are in sight.
    @ViewBuilder private func actions(_ med: Medicine) -> some View {
        AdaptiveRow(spacing: 8) {
            SmallButton(word: "Ändra", module: m, symbol: "pencil") { editing = MedicineEdit(medicine: med) }.frame(minHeight: 44).accessibilityIdentifier("lakemedel-edit")
            if med.inUse {
                SmallButton(word: "Sluta använda", module: m, symbol: "stop.circle") { stopping = true }.frame(minHeight: 44).accessibilityIdentifier("lakemedel-stop")
            } else {
                SmallButton(word: "Börja använda igen", module: m, symbol: "arrow.clockwise.circle") { resume(med) }.frame(minHeight: 44).accessibilityIdentifier("lakemedel-resume")
            }
            if let url = LakemedelRules.fassURL(med.name) {
                PartLink(destination: url) {
                    Text("Sök på FASS").font(.footnote.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 3)
                        .secondLook(m.ink(scheme), radius: 8)
                        .contentShape(Rectangle())
                }
                .tint(m.ink(scheme)).frame(minHeight: 44).accessibilityIdentifier("lakemedel-fass")
            }
        }
    }

    @ViewBuilder private func sourceNote(_ med: Medicine) -> some View {
        if LakemedelRules.fassURL(med.name) != nil, let f = facts.fact("fass") {
            VStack(alignment: .leading, spacing: 2) {
                Text(f.text).font(.footnote).foregroundStyle(.secondary)
                Text(f.sourceLine).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func resume(_ med: Medicine) {
        var x = med; x.inUse = true; x.endDay = ""
        store.put(x, in: \.medicines)
        Task { await LakemedelNotifier.reschedule(store) }
    }
}

// MARK: - "Sluta använda" and "Hoppa över" (small sheets)

/// The day it stopped (today to begin with) and, if the person wants, why. Sets "används" off; nothing is deleted.
struct LakemedelStopSheet: View {
    @Environment(\.colorScheme) private var scheme
    let medicine: Medicine
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var day = Day.today
    @State private var why = ""
    private var normalized: String? { VaccineRules.normalizedDay(day) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        TextField("Slutdag: 2026-11-30", text: $day).multilineTextAlignment(.leading).accessibilityIdentifier("lakemedel-stop-day").macTypingRow("Slutdag: 2026-11-30")
                            #if os(iOS)
                            .keyboardType(.numbersAndPunctuation)
                            #endif
                        Button("Idag") { day = Day.today }
                    }
                    if !day.isEmpty && normalized == nil { Text("Skriv ÅÅÅÅ-MM-DD, ÅÅÅÅ-MM eller bara ÅÅÅÅ.").font(.footnote).foregroundStyle(.secondary) }
                    TextField("Varför? (valfritt)", text: $why, axis: .vertical).multilineTextAlignment(.leading).lineLimit(1...4).accessibilityIdentifier("lakemedel-stop-why").macTypingRow("Varför? (valfritt)")
                } footer: { Text(verbatim: LakemedelRules.title(medicine)).font(.footnote) }
            }
            .groupedFormLook().navigationTitle("Sluta använda")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("lakemedel-stop-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().disabled(normalized == nil).accessibilityIdentifier("lakemedel-stop-save") }
            }
        }
        .tint(Modules.module("lakemedel").ink(scheme))
        .macSheetFrame(minWidth: 420, minHeight: 280)
        .accessibilityIdentifier("lakemedel-stop-sheet")
    }

    private func save() {
        guard let d = normalized else { return }
        var x = medicine
        x.inUse = false; x.endDay = d; x.stopReason = why.trimmingCharacters(in: .whitespacesAndNewlines)
        store.put(x, in: \.medicines)
        Task { await LakemedelNotifier.reschedule(store) }
        dismiss()
    }
}

/// "Hoppa över" asks "Varför?" — optional.
struct LakemedelSkipSheet: View {
    @Environment(\.colorScheme) private var scheme
    let medicine: Medicine
    let slot: String
    let day: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var why = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Varför? (valfritt)", text: $why, axis: .vertical).multilineTextAlignment(.leading).lineLimit(1...4).accessibilityIdentifier("lakemedel-skip-why").macTypingRow("Varför? (valfritt)")
                } header: { Text(verbatim: "\(LakemedelRules.title(medicine)) · \(slot)") } footer: { Text("Det du skriver står bredvid raden och i listan över intag.").font(.footnote) }
            }
            .groupedFormLook().navigationTitle("Varför?")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("lakemedel-skip-cancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Spara", action: save).saveKey().accessibilityIdentifier("lakemedel-skip-save") }
            }
        }
        #if os(iOS)
        .presentationDetents([.medium])
        #endif
        .tint(Modules.module("lakemedel").ink(scheme))
        .macSheetFrame(minWidth: 380, minHeight: 240)
        .accessibilityIdentifier("lakemedel-skip-sheet")
    }

    private func save() {
        store.put(LakemedelRules.makeIntake(medicine: medicine, slot: slot, day: day, status: "hoppat", why: why, by: store.operatorName), in: \.intakes)
        dismiss()
    }
}
