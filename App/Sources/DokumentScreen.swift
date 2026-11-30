import SwiftUI
import HealthCore

/// The person's papers: what each one is, how far it has come, and what is left to finish ("Att göra klart").
struct DokumentScreen: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var engine = ImportEngine.shared
    @Environment(\.colorScheme) private var scheme
    @State private var search = ""
    @State private var confirming: String?
    @State private var showImport = false
    private let m = Modules.module("dokument")

    private var papers: [Paper] {
        let all = store.data.papers(for: store.personFilter)
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return all }
        return all.filter { p in [p.title, p.whoIssued, p.summary, p.searchText, p.originalName].contains { $0.localizedStandardContains(q) } }
    }

    var body: some View {
        let list = papers
        let todo = list.filter { (($0.status == .waiting || $0.status == .failed) && !$0.keptUnread) || !$0.unclear.isEmpty }
        let waiting = engine.waitingIDs.count
        Form {
            if store.data.of(store.data.papers, store.personFilter).isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Ta in ditt första dokument").font(.headline)
                        Text("Labbsvar, utskrifter från 1177, vaccinationskort och kvitton. Allt sparas direkt och läses sedan i lugn och ro.").font(.subheadline).foregroundStyle(.secondary)
                        Button { showImport = true } label: { Label(Mark.importing.word, systemImage: Mark.importing.symbol) }
                            .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("dokument-first-import")
                    }.padding(.vertical, 6)
                }
            }
            if !todo.isEmpty {
                Section {
                    if waiting > 0 && engine.hasKey && engine.readingOn {
                        Button { engine.readAllWaiting() } label: { Label("Läs väntande (\(waiting))", systemImage: Mark.reading.symbol) }
                            .buttonStyle(MainButtonStyle(module: m)).accessibilityIdentifier("dokument-read-waiting")
                    }
                    ForEach(todo) { p in todoRow(p) }
                } header: { PartHeading(text: "Att göra klart (\(todo.count))", module: m) }
                footer: { Text("Papper som inte är lästa, inte gick att läsa eller maskera, eller har bitar som ingen kunde läsa.") }
                .accessibilityIdentifier("dokument-todo")
            }
            if !list.isEmpty {
                Section {
                    ForEach(list) { p in paperRow(p) }
                } header: { PartHeading(text: "Alla dokument (\(list.count))", module: m) }
            } else if !search.isEmpty {
                Text("Inget dokument innehåller ”\(search)”.").foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .accessibilityIdentifier("dokument-list")
        .searchable(text: $search, prompt: "Sök i titel, utfärdare och text")
        .pictureScroll()
        .navigationTitle("Dokument")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { showImport = true } label: { Label(Mark.importing.word, systemImage: Mark.importing.symbol) }
                    .labelStyle(.titleAndIcon)
                    .accessibilityIdentifier("dokument-import")
            }
        }
        .sheet(item: Binding(get: { confirming.map { PaperRef(id: $0) } }, set: { confirming = $0?.id })) { ref in ImportConfirmView(paperID: ref.id) }
        .sheet(isPresented: $showImport) { ImportTray() }
        .onAppear { engine.attach(store); engine.keyChanged() }
    }

    private func statusMark(_ p: Paper) -> Mark {
        if engine.reading.contains(p.id) { return .reading }
        switch p.status {
        case .waiting: return .waiting
        case .reading: return .reading
        case .filed: return .unconfirmed
        case .confirmed: return .confirmed
        case .failed: return p.couldNotMask ? .unmasked : p.keptUnread ? .keptUnread : .failed
        }
    }

    private func countLine(_ p: Paper) -> String {
        let c = store.data.valueCounts(ofPaper: p.id)
        guard c.total > 0 else { return "" }
        return "\(c.total) \(c.total == 1 ? "värde" : "värden")" + (c.unconfirmed > 0 ? " · \(c.unconfirmed) ej bekräftade" : "")
    }

    private func paperRow(_ p: Paper) -> some View {
        let unconfirmed = store.data.valueCounts(ofPaper: p.id).unconfirmed
        return VStack(alignment: .leading, spacing: 2) {
            Text(p.title.isEmpty ? p.originalName : p.title).font(.headline)
            HStack(spacing: 6) {
                if !p.day.isEmpty { Text(verbatim: Day.shown(p.day)) }
                if !p.whoIssued.isEmpty { Text(p.whoIssued) }
                if store.showsBoth { Text(store.name(of: p.meta.personID)) }
            }.font(.footnote).foregroundStyle(.secondary)
            AdaptiveRow(spacing: 10) {
                MarkLabel(mark: statusMark(p))
                let line = countLine(p)
                if !line.isEmpty { Text(line).font(.footnote) }
            }
            HStack(spacing: 12) {
                PaperLink(paperID: p.id)
                if unconfirmed > 0 {
                    Button("Bekräfta värden") { confirming = p.id }.buttonStyle(.borderless).frame(minHeight: 44)
                        .foregroundStyle(m.ink(scheme)).accessibilityIdentifier("dokument-confirm")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(p.title), \(Day.shown(p.day)), \(p.whoIssued), \(statusMark(p).word), \(countLine(p))")
        .accessibilityIdentifier("dokument-row")
    }

    @ViewBuilder private func todoRow(_ p: Paper) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            AdaptiveRow(spacing: 8) {
                Text(p.title.isEmpty ? p.originalName : p.title).font(.subheadline.weight(.semibold))
                MarkLabel(mark: statusMark(p))
            }
            if (p.status == .waiting || p.status == .failed), !p.failure.isEmpty { Text(p.failure).font(.footnote).foregroundStyle(.secondary) }
            if p.couldNotMask {
                SafetyUnmaskedChoice(paperID: p.id)
            } else if p.status == .failed && !p.keptUnread {
                Button("Försök igen") { engine.retry(p.id) }.buttonStyle(.borderless).frame(minHeight: 44).accessibilityIdentifier("dokument-retry")
            }
            ForEach(p.unclear, id: \.self) { u in
                VStack(alignment: .leading, spacing: 0) {
                    Label(u, systemImage: Mark.unconfirmed.symbol).font(.footnote)
                    AdaptiveRow(spacing: 16) {
                        Button("Löst") { drop(u, from: p, action: "löst") }.accessibilityIdentifier("unclear-resolve")
                        Button("Stryk") { drop(u, from: p, action: "struken") }.accessibilityIdentifier("unclear-dismiss")
                        if store.data.valueCounts(ofPaper: p.id).unconfirmed > 0 { Button("Se värdena") { confirming = p.id } }
                    }
                    .buttonStyle(.borderless).font(.footnote).frame(minHeight: 44)
                }
            }
            if !p.unclear.isEmpty { Text("”Löst” när du har rättat det, ”Stryk” när det inte spelar någon roll.").font(.caption).foregroundStyle(.secondary) }
        }
        .padding(.vertical, 2)
    }

    private func drop(_ line: String, from p: Paper, action: String) {
        guard var x = store.data.paper(p.id) else { return }
        x.unclear.removeAll { $0 == line }
        store.put(x, in: \.papers, action: action)
    }
}

private struct PaperRef: Identifiable { let id: String }
