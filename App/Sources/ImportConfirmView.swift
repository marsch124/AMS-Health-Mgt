import SwiftUI
import HealthCore

/// One read value of a paper, whatever kind of record it became.
enum ImportLine: Identifiable {
    case dose(VaccineDose), lab(LabValue), visit(TimelineEntry)
    var id: String { switch self { case .dose(let d): d.id; case .lab(let l): l.id; case .visit(let v): v.id } }
    var meta: Meta { switch self { case .dose(let d): d.meta; case .lab(let l): l.meta; case .visit(let v): v.meta } }
    var unsure: String { meta.source?.unsure ?? "" }
    var title: String {
        switch self {
        case .dose(let d): return [d.product, d.doseLabel].filter { !$0.isEmpty }.joined(separator: ", ")
        case .lab(let l): return l.analysis
        case .visit(let v): return v.title
        }
    }
    /// The value beside its name, as printed.
    var value: String {
        switch self {
        case .dose(let d): return [Day.shown(d.day), d.batch.isEmpty ? "" : "batchnummer \(d.batch)"].filter { !$0.isEmpty }.joined(separator: " · ")
        case .lab(let l): return [l.printed + (l.unit.isEmpty ? "" : " " + l.unit), l.rangePrinted.isEmpty ? "inget intervall tryckt" : "labbets intervall \(l.rangePrinted)", Day.shown(l.sampleDay)].joined(separator: " · ")
        case .visit(let v): return [Day.shown(v.day), v.cost.map { "betalt \(Sv.kronor($0))" } ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
        }
    }

    static func of(paper id: String, in data: AppData) -> [ImportLine] {
        func from<T: Record>(_ list: [T]) -> [T] { list.filter { !$0.isRemoved && $0.meta.source?.paperID == id } }
        let all = from(data.doses).map(ImportLine.dose) + from(data.labs).map(ImportLine.lab) + from(data.timeline).map(ImportLine.visit)
        // Unsure lines first, then in the order they stand on the page.
        return all.sorted { a, b in
            if a.unsure.isEmpty != b.unsure.isEmpty { return !a.unsure.isEmpty }
            let sa = a.meta.source, sb = b.meta.source
            return ((sa?.page ?? 0), (sa?.y ?? 0)) < ((sb?.page ?? 0), (sb?.y ?? 0))
        }
    }
}

/// Check one paper: whose it is, every value beside a cut-out of the original page, then confirm them all.
/// Nothing is ever confirmed on the reader's word alone — only this button does it.
struct ImportConfirmView: View {
    let paperID: String
    @EnvironmentObject private var store: Store
    @ObservedObject private var engine = ImportEngine.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var editing: ImportLine?
    private let m = Modules.module("dokument")

    var body: some View {
        let paper = store.data.paper(paperID)
        let lines = ImportLine.of(paper: paperID, in: store.data)
        let open = lines.filter { $0.meta.provenance == .documentUnconfirmed }
        NavigationStack {
            Form {
                if let paper {
                    if let other = ReadingMap.suggestedPerson(paper, among: store.data.livePeople) {
                        Section {
                            Text("Papperet verkar vara \(ReadingMap.genitive(other.name)). Flytta dit?").font(.headline)
                            Text("Namnet på papperet är ett annat än det som valdes vid importen. Inget flyttas utan att du väljer.").font(.footnote).foregroundStyle(.secondary)
                            Button { move(to: other.id) } label: { Text("Flytta till \(other.name)") }
                                .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("confirm-move-suggested")
                            Button("Nej, låt det vara kvar hos \(store.name(of: paper.meta.personID))") { dropNameQuestion() }
                                .frame(minHeight: 44).accessibilityIdentifier("confirm-keep-person")
                        }
                        .accessibilityIdentifier("confirm-other-name")
                    }
                    Section {
                        Picker("Vems är det här?", selection: Binding(get: { paper.meta.personID }, set: { move(to: $0) })) {
                            ForEach(store.data.livePeople) { p in Text(p.name).tag(p.id) }
                        }
                        .pickerStyle(.inline).labelsHidden()
                        .accessibilityIdentifier("confirm-person")
                    } header: { PartHeading(text: "Vems är det här?", module: m) }
                    footer: { Text("Förbockad: den som valdes vid importen.") }

                    Section {
                        Text(paper.summary.isEmpty ? paper.title : paper.summary).font(.subheadline)
                        HStack(spacing: 8) {
                            if !paper.day.isEmpty { Text(verbatim: Day.shown(paper.day)).font(.footnote).foregroundStyle(.secondary) }
                            if !paper.whoIssued.isEmpty { Text(paper.whoIssued).font(.footnote).foregroundStyle(.secondary) }
                            PaperLink(paperID: paper.id)
                        }
                        ForEach(paper.unclear, id: \.self) { u in Label(u, systemImage: Mark.unconfirmed.symbol).font(.footnote) }
                    } header: { PartHeading(text: paper.title, module: m) }

                    Section {
                        if lines.isEmpty { Text("Inga värden lästes ur det här papperet.").foregroundStyle(.secondary) }
                        ForEach(lines) { line in row(line) }
                    } header: {
                        PartHeading(text: "\(lines.count) \(lines.count == 1 ? "värde" : "värden") · \(open.count) ej bekräftade", module: m)
                    } footer: {
                        Text("Jämför varje värde med utklippet ur originalet. Tryck på utklippet för att se hela sidan, och på ”Ändra” för att rätta ett värde.")
                    }
                }
            }
            .formStyle(.grouped)
            .pictureScroll()
            .navigationTitle("Bekräfta värden")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .safeAreaInset(edge: .bottom) {
                if !open.isEmpty {
                    Button { confirmAll(open) } label: { Text("Bekräfta alla \(open.count) värden") }
                        .buttonStyle(MainButtonStyle(module: m))
                        .padding(.horizontal, Look.side).padding(.vertical, 8).background(.bar)
                        .accessibilityIdentifier("confirm-all")
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Senare") { dismiss() }.accessibilityIdentifier("confirm-later") }
            }
            .sheet(item: Binding(get: { editing.map { EditBox(line: $0) } }, set: { editing = $0?.line })) { box in ImportEditLine(line: box.line) }
        }
        .accessibilityIdentifier("confirm-view")
        #if os(macOS)
        .macSheetFrame(minWidth: 720, minHeight: 640)
        #endif
    }

    @ViewBuilder private func row(_ line: ImportLine) -> some View {
        let text = VStack(alignment: .leading, spacing: 2) {
            Text(line.title).font(.headline)
            Text(line.value).font(.body.monospacedDigit())
            if !line.unsure.isEmpty { Label(line.unsure, systemImage: Mark.unconfirmed.symbol).font(.footnote).foregroundStyle(.secondary) }
            AdaptiveRow(spacing: 8) {
                MarkLabel(mark: line.meta.provenance.mark)
                if line.meta.provenance == .documentUnconfirmed {
                    Button("Ändra") { editing = line }.buttonStyle(.borderless).frame(minHeight: 44).accessibilityIdentifier("confirm-edit")
                }
            }
        }
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) { text; line.meta.source.map { CutOutView(source: $0) } }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    text.frame(maxWidth: .infinity, alignment: .leading)
                    line.meta.source.map { CutOutView(source: $0).frame(maxWidth: 260) }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(line.title), \(line.value), \(line.meta.provenance.label)\(line.unsure.isEmpty ? "" : ", osäker: \(line.unsure)")")
        .accessibilityIdentifier("confirm-row")
    }

    /// "Vems är det här?" changed: the paper and every value from it move to that person.
    private func dropNameQuestion() {
        guard let p = store.data.paper(paperID) else { return }
        store.put(ReadingMap.withoutNameQuestion(p), in: \.papers, action: "namnfrågan besvarad")
    }

    private func move(to person: String) {
        guard let current = store.data.paper(paperID), current.meta.personID != person else { return }
        var p = ReadingMap.withoutNameQuestion(current)
        p.meta.personID = person
        store.put(p, in: \.papers, action: "flyttad till \(store.name(of: person))")
        for line in ImportLine.of(paper: paperID, in: store.data) {
            switch line {
            case .dose(var d): d.meta.personID = person; store.put(d, in: \.doses, action: "flyttad")
            case .lab(var l): l.meta.personID = person; store.put(l, in: \.labs, action: "flyttad")
            case .visit(var v): v.meta.personID = person; store.put(v, in: \.timeline, action: "flyttad")
            }
        }
    }

    private func confirmAll(_ open: [ImportLine]) {
        for line in open {
            switch line {
            case .dose(let d): store.confirm(d.id, in: \.doses)
            case .lab(let l): store.confirm(l.id, in: \.labs)
            case .visit(let v): store.confirm(v.id, in: \.timeline)
            }
        }
        engine.noteConfirmed(open.count)
        if var p = store.data.paper(paperID) { p.status = .confirmed; store.put(p, in: \.papers, action: "bekräftad") }
        store.showToast("\(open.count) värden bekräftade")
        dismiss()
    }
}

private struct EditBox: Identifiable { let line: ImportLine; var id: String { line.id } }

/// Correct one read value. Avbryt leaves it as read; Spara keeps the person's words (still "ej bekräftad" until confirmed).
struct ImportEditLine: View {
    let line: ImportLine
    @EnvironmentObject private var store: Store
    @ObservedObject private var engine = ImportEngine.shared
    @Environment(\.dismiss) private var dismiss
    @State private var a = ""
    @State private var b = ""
    @State private var c = ""
    @State private var d = ""
    @State private var e = ""

    var body: some View {
        NavigationStack {
            Form {
                if let s = line.meta.source { Section("Originalet") { CutOutView(source: s) } }
                switch line {
                case .lab:
                    Section("Värdet som det står tryckt") {
                        TextField("Analys (med prefix, t.ex. fP-Glukos)", text: $a).multilineTextAlignment(.leading).macTypingRow("Analys (med prefix, t.ex. fP-Glukos)")
                        TextField("Värde (t.ex. 0,5 eller <5)", text: $b).multilineTextAlignment(.leading).macTypingRow("Värde (t.ex. 0,5 eller <5)")
                        TextField("Enhet", text: $c).multilineTextAlignment(.leading).macTypingRow("Enhet")
                        TextField("Labbets intervall", text: $d).multilineTextAlignment(.leading).macTypingRow("Labbets intervall")
                        TextField("Provtagningsdatum (ÅÅÅÅ-MM-DD)", text: $e).multilineTextAlignment(.leading).macTypingRow("Provtagningsdatum (ÅÅÅÅ-MM-DD)")
                    }
                case .dose:
                    Section("Dosen som den står på kortet") {
                        TextField("Vaccin", text: $a).multilineTextAlignment(.leading).macTypingRow("Vaccin")
                        TextField("Datum (ÅÅÅÅ-MM-DD)", text: $b).multilineTextAlignment(.leading).macTypingRow("Datum (ÅÅÅÅ-MM-DD)")
                        TextField("Dos (t.ex. Dos 2, Påfyllnadsdos)", text: $c).multilineTextAlignment(.leading).macTypingRow("Dos (t.ex. Dos 2, Påfyllnadsdos)")
                        TextField("Batchnummer", text: $d).multilineTextAlignment(.leading).macTypingRow("Batchnummer")
                    }
                case .visit:
                    Section("Besöket som det står på papperet") {
                        TextField("Vad", text: $a).multilineTextAlignment(.leading).macTypingRow("Vad")
                        TextField("Datum (ÅÅÅÅ-MM-DD)", text: $b).multilineTextAlignment(.leading).macTypingRow("Datum (ÅÅÅÅ-MM-DD)")
                        TextField("Betalt (kr)", text: $c).multilineTextAlignment(.leading).macTypingRow("Betalt (kr)")
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Ändra värde")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Spara") { save() }.saveKey().accessibilityIdentifier("edit-save") }
            }
            .onAppear(perform: fill)
        }
        #if os(macOS)
        .macSheetFrame(minWidth: 480, minHeight: 420)
        #endif
    }

    private func fill() {
        switch line {
        case .lab(let l): a = l.analysis; b = l.printed; c = l.unit; d = l.rangePrinted; e = l.sampleDay
        case .dose(let x): a = x.product; b = x.day; c = x.doseLabel; d = x.batch
        case .visit(let v): a = v.title; b = v.day; c = v.cost.map { Sv.text($0) } ?? ""
        }
    }

    private func save() {
        let t = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines) }
        switch line {
        case .lab(var l):
            var before = l; before.meta.source?.unsure = ""
            l.analysis = t(a); l.printed = t(b); l.unit = t(c); l.rangePrinted = t(d); l.sampleDay = t(e)
            let n = Sv.number(l.printed), r = Sv.range(l.rangePrinted)
            l.number = n.value; l.comparator = n.comparator; l.rangeLow = r.low; l.rangeHigh = r.high
            l.meta.source?.unsure = ""
            keep(l, before, in: \.labs)
        case .dose(var x):
            var before = x; before.meta.source?.unsure = ""
            x.product = t(a); x.day = t(b); x.doseLabel = t(c); x.batch = t(d); x.meta.source?.unsure = ""
            keep(x, before, in: \.doses)
        case .visit(var v):
            var before = v; before.meta.source?.unsure = ""
            v.title = t(a); v.day = t(b); v.cost = Sv.number(t(c)).value; v.meta.source?.unsure = ""
            keep(v, before, in: \.timeline)
        }
        dismiss()
    }

    /// A changed value counts as a correction (the private accuracy figure); an unchanged one only loses its "osäker".
    private func keep<T: Record>(_ after: T, _ sameAsRead: T, in path: WritableKeyPath<AppData, [T]>) {
        if after != sameAsRead { store.put(after, in: path, action: "rättad"); engine.noteCorrection(after.id) }
        else if line.unsure.isEmpty == false { store.put(after, in: path, action: "kontrollerad") }
    }
}
