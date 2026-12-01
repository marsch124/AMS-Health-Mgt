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
    @State private var showAll = false
    @State private var width: CGFloat = 700
    @Environment(\.dynamicTypeSize) private var typeSize
    private let m = Modules.module("dokument")

    private var papers: [Paper] {
        let all = store.data.papers(for: store.personFilter)
        let q = search.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return all }
        return all.filter { p in [p.title, p.whoIssued, p.summary, p.searchText, p.originalName].contains { $0.localizedStandardContains(q) } }
    }

    private var wide: Bool { width >= 560 && !typeSize.isAccessibilitySize }

    var body: some View {
        // Newest first; papers without a day last.
        let list = papers.sorted { ($0.day.isEmpty ? "0" : $0.day) > ($1.day.isEmpty ? "0" : $1.day) }
        let everything = store.data.of(store.data.papers, store.personFilter)
        let todo = list.filter { (($0.status == .waiting || $0.status == .failed) && !$0.keptUnread) || !$0.unclear.isEmpty }
        let waiting = engine.waitingIDs.count
        let unconfirmed = everything.reduce(0) { $0 + store.data.valueCounts(ofPaper: $1.id).unconfirmed }
        let searching = !search.trimmingCharacters(in: .whitespaces).isEmpty
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                topRow(count: everything.count, todo: todo.count, unconfirmed: unconfirmed)
                if everything.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Ta in ditt första dokument").font(.headline)
                        Text("Labbsvar, utskrifter från 1177, vaccinationskort och kvitton. Allt sparas direkt och läses sedan i lugn och ro.").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12).vaccinCardLook()
                }
                // Mac (0.7.2): all papers on the left, "Att göra klart" beside them.
                MacColumns(sideFirst: true) {
                    allCard(list: list, searching: searching)
                } side: {
                if !todo.isEmpty {
                    VaccinCard(module: m, symbol: "pencil", title: "Att göra klart · \(todo.count)") {
                        VStack(alignment: .leading, spacing: 0) {
                            if waiting > 0 && engine.hasKey && engine.readingOn {
                                Button { engine.readAllWaiting() } label: { Label("Läs väntande (\(waiting))", systemImage: Mark.reading.symbol) }
                                    .buttonStyle(MainButtonStyle(module: m)).padding(12).accessibilityIdentifier("dokument-read-waiting")
                                Divider()
                            }
                            ForEach(todo) { p in
                                todoRow(p).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 12).padding(.vertical, 6)
                                Divider()
                            }
                            Text("Papper som inte är lästa, inte gick att läsa eller maskera, eller har bitar som ingen kunde läsa.")
                                .font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 6)
                        }
                    }
                }
                }
            }
            .padding(.horizontal, Look.side).padding(.bottom, 24)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        }
        .searchable(text: $search, prompt: "Sök i titel, utfärdare och text")
        .pictureScroll()
        .navigationTitle("Dokument")
        .sheet(item: Binding(get: { confirming.map { PaperRef(id: $0) } }, set: { confirming = $0?.id })) { ref in ImportConfirmView(paperID: ref.id) }
        .sheet(isPresented: $showImport) { ImportTray() }
        .onAppear { engine.attach(store); engine.keyChanged() }
    }

    // MARK: All papers (the main column on the Mac)

    @ViewBuilder private func allCard(list: [Paper], searching: Bool) -> some View {
        if !list.isEmpty {
            let open = searching || showAll
            VaccinCard(module: m, symbol: "doc.text", title: "Alla dokument · \(list.count)") {
                VStack(spacing: 0) {
                    if wide {
                        HStack(spacing: 10) {
                            Text("Datum").frame(width: 92, alignment: .leading)
                            Text("Dokument").frame(maxWidth: .infinity, alignment: .leading)
                            Text("Status").frame(width: 200, alignment: .leading)
                            Text("Original").frame(width: 80, alignment: .leading)
                        }
                        .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 12).padding(.vertical, 4).accessibilityHidden(true)
                        Divider()
                    }
                    ForEach(open ? list : Array(list.prefix(15))) { p in
                        paperRow(p).padding(.horizontal, 12).padding(.vertical, 6)
                        Divider()
                    }
                    if !searching && list.count > 15 {
                        MoreButton(word: showAll ? "Visa färre" : "Visa alla \(list.count)", open: showAll) { showAll.toggle() }
                    }
                }
            }
        } else if searching {
            Text("Inget dokument innehåller ”\(search)”.").foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private func topRow(count: Int, todo: Int, unconfirmed: Int) -> some View {
        let tiles = HStack(spacing: 8) {
            VaccinTile(value: "\(count)", word: "dokument", id: "dokument-list")
            VaccinTile(value: "\(todo)", word: "att göra klart", tint: todo == 0 ? .primary : Look.missing(scheme), id: "dokument-tile-todo")
            VaccinTile(value: "\(unconfirmed)", word: "värden ej bekräftade", id: "dokument-tile-unconfirmed")
        }
        .fixedSize(horizontal: false, vertical: true)
        let add = Button { showImport = true } label: { Label(Mark.importing.word, systemImage: Mark.importing.symbol).padding(.horizontal, 14) }
            .buttonStyle(MainButtonStyle(module: m))
            .accessibilityIdentifier("dokument-import")
        if wide { HStack(spacing: 8) { tiles; add.frame(width: 190) } } else { VStack(spacing: 8) { tiles; add } }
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
        let line = countLine(p)
        let caption = [p.whoIssued, store.showsBoth ? store.name(of: p.meta.personID) : ""].filter { !$0.isEmpty }.joined(separator: " · ")
        return DoseLine(wide: wide, day: p.day, main: Text(p.title.isEmpty ? p.originalName : p.title), caption: caption, tw: 200, lw: 80,
                        third: {
                            VStack(alignment: .leading, spacing: 1) {
                                MarkLabel(mark: statusMark(p))
                                if !line.isEmpty { Text(line).font(.footnote).foregroundStyle(.secondary) }
                                if unconfirmed > 0 {
                                    Button("Bekräfta värden") { confirming = p.id }.buttonStyle(.borderless).font(.footnote.weight(.semibold))
                                        .foregroundStyle(m.ink(scheme)).accessibilityIdentifier("dokument-confirm")
                                }
                            }
                        },
                        last: { PaperCount(paperIDs: [p.id], word: "Öppna") })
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
                    .buttonStyle(.borderless).font(.footnote.weight(.semibold)).foregroundStyle(m.ink(scheme)).frame(minHeight: 30)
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
