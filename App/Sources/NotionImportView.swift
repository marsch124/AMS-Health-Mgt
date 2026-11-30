import SwiftUI
import UniformTypeIdentifiers
import HealthCore

/// Settings › Importera från Notion — three plain steps on one page, then a result page.
/// The colour is the timeline's, because that is where the old notes land.
struct NotionImportView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @StateObject private var model = NotionImportModel()
    @State private var picking = false
    private let module = Modules.module("tidslinje")
    /// true when it is pushed inside another NavigationStack (`-open:notion`): a nested stack there pops itself at once.
    var embedded = false

    var body: some View {
        Group {
            if embedded { page } else { NavigationStack { page } }
        }
        .macSheetFrame(minWidth: 420, minHeight: 520)
        .tint(module.ink(scheme))
    }

    private var page: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: Look.gap) {
                    if let result = model.result { resultPage(result) } else { steps }
                }
                .padding(Look.side)
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Importera från Notion")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if model.result == nil { Button("Avbryt") { dismiss() }.accessibilityIdentifier("notion-cancel") }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if model.result != nil { Button("Klar") { dismiss() }.accessibilityIdentifier("notion-done") }
                }
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.folder]) { r in
                if case .success(let url) = r { model.load(folder: url, people: store.data.livePeople) }
            }
            .onAppear {
                if RunMode.isUITest, ProcessInfo.processInfo.arguments.contains("-notionSample"), model.export == nil { model.loadSample(people: store.data.livePeople) }
            }
    }

    // MARK: The three steps

    @ViewBuilder private var steps: some View {
        PartHeading(text: "1  Välj mappen Notion-export", module: module)
        Text("Välj hela mappen som heter Notion-export — den som innehåller filen notion-export.json och mappen files. Välj mappen, inte en fil.")
            .font(.subheadline).fixedSize(horizontal: false, vertical: true)
        Button { picking = true } label: {
            Label(model.export == nil ? "Välj mappen" : "Välj en annan mapp", systemImage: "folder")
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered).tint(module.ink(scheme)).accessibilityIdentifier("notion-pick-folder")
        if let p = model.problem {
            Text(p).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("notion-problem")
        }
        if model.export != nil {
            Label("Mapp vald: \(model.folderName)", systemImage: "checkmark.circle.fill").font(.footnote).accessibilityIdentifier("notion-folder-chosen")
            who
            preview
        }
    }

    @ViewBuilder private var who: some View {
        PartHeading(text: "2  Vem är vem?", module: module)
        Text("I Notion står en kort beteckning för var och en av er på raderna. Säg vem av er varje beteckning är.").font(.subheadline)
        ForEach(model.export?.people.keys.sorted() ?? [], id: \.self) { key in
            HStack {
                Text(key).font(.headline).frame(minWidth: 34, alignment: .leading)
                if let name = model.export?.people[key], !name.isEmpty { Text("(\(name) i Notion)").font(.footnote).foregroundStyle(.secondary) }
                Spacer(minLength: 8)
                Picker(key, selection: Binding(get: { model.map[key] ?? "" }, set: { model.map[key] = $0 })) {
                    ForEach(store.data.livePeople) { Text($0.name).tag($0.id) }
                }
                .labelsHidden().accessibilityIdentifier("notion-map-\(key)")
            }
            .frame(minHeight: 44)
        }
    }

    @ViewBuilder private var preview: some View {
        let plan = model.plan(store)
        PartHeading(text: "3  Titta och importera", module: module)
        if let plan {
            let people = store.data.livePeople.map(\.id) + [""]
            VStack(alignment: .leading, spacing: 10) {
                ForEach(people, id: \.self) { pid in
                    let rows = plan.counts.filter { $0.personID == pid }
                    if !rows.isEmpty { personBlock(pid, rows) }
                }
            }
            .accessibilityIdentifier("notion-preview")
            if plan.todo.isEmpty == false {
                Label("\(plan.todo.count) att göra klart efteråt", systemImage: Mark.due.symbol).font(.footnote)
            }
            if plan.totalUntouched > 0 {
                Text("\(plan.totalUntouched) ändrade i appen, lämnade orörda").font(.footnote).foregroundStyle(.secondary)
            }
            Text("Notion ändras inte. Appen läser bara filen.").font(.footnote).foregroundStyle(.secondary)
            Button { model.run(store) } label: { Text("Importera") }
                .buttonStyle(MainButtonStyle(module: module)).accessibilityIdentifier("notion-import")
        }
    }

    private func personBlock(_ pid: String, _ rows: [NotionCountRow]) -> some View {
        let found = rows.map { "\($0.found) \($0.kind.plural)" }.joined(separator: ", ")
        let new = rows.reduce(0) { $0 + $1.new }, same = rows.reduce(0) { $0 + $1.unchanged }, changed = rows.reduce(0) { $0 + $1.changed }
        var parts = ["\(new) nya", "\(same) oförändrade"]
        if changed > 0 { parts.append("\(changed) ändrade i Notion") }
        return VStack(alignment: .leading, spacing: 2) {
            Text(pid.isEmpty ? "Gemensamt" : store.name(of: pid)).font(.headline)
            Text("Hittade " + found).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            Text(parts.joined(separator: ", ")).font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: The result

    @ViewBuilder private func resultPage(_ r: NotionResult) -> some View {
        if r.nothingNew {
            Label("Inget nytt", systemImage: Mark.done.symbol).font(.headline).accessibilityIdentifier("notion-nothing-new")
            Text("Allt i filen finns redan i appen.").font(.subheadline)
        } else {
            Label("Klart", systemImage: Mark.done.symbol).font(.headline).accessibilityIdentifier("notion-result")
            let lines = NotionKind.allCases.compactMap { k in (r.written[k] ?? 0) > 0 ? "\(r.written[k]!) \(k.plural)" : nil }
            Text("Importerade " + lines.joined(separator: ", ") + ".").font(.subheadline).fixedSize(horizontal: false, vertical: true)
            if r.papersAdded > 0 { Text("\(r.papersAdded) bilagor kopierades till pappersmappen.").font(.subheadline) }
        }
        if r.changedInNotion > 0 { Text("\(r.changedInNotion) var ändrade i Notion och uppdaterades.").font(.subheadline) }
        if r.untouched > 0 { Text("\(r.untouched) ändrade i appen, lämnade orörda.").font(.subheadline) }
        if !r.missingFiles.isEmpty {
            PartHeading(text: "Bilagor som saknades (\(r.missingFiles.count))", module: module)
            ForEach(r.missingFiles, id: \.self) { Text($0).font(.footnote) }
            Text("Resten importerades. Lägg filerna i mappen och importera igen.").font(.footnote).foregroundStyle(.secondary)
        }
        if !r.todo.isEmpty {
            PartHeading(text: "Att göra klart (\(r.todo.count))", module: module)
            Text("Det här gick inte att läsa ur anteckningarna. Det är lämnat tomt — ingenting är gissat.").font(.footnote).foregroundStyle(.secondary)
            ForEach(r.todo.indices, id: \.self) { i in
                let t = r.todo[i]
                VStack(alignment: .leading, spacing: 0) {
                    Text(t.title.isEmpty ? "Utan rubrik" : t.title).font(.subheadline)
                    Text("Saknas: " + t.missing.joined(separator: ", ")).font(.footnote).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            .accessibilityIdentifier("notion-todo")
        }
        Text("Notion ändrades inte.").font(.footnote).foregroundStyle(.secondary).padding(.top, 8).accessibilityIdentifier("notion-unchanged-note")
    }
}
