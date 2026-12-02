import SwiftUI
import HealthCore

/// One mark and its photos over time (1.1): the photos oldest → newest, two of them side by side, and — only when the
/// person has a Claude key and reading is on — "Jämför med Claude". The app never judges a mark: it shows the photos,
/// the person's own words and Claude's plain list of what differs, always with the fixed footer under it.
struct HudMarkView: View {
    let markID: String
    /// Picture argument "hudCompare": the page starts scrolled to the comparison.
    var scrollToCompare = false

    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject private var engine = ImportEngine.shared
    private let m = Modules.module("hud")

    @State private var leftID: String?
    @State private var rightID: String?
    /// The thumb tapped: which side it goes to, or remove it.
    @State private var thumbAsked: SkinPhoto?
    @State private var editing = false
    @State private var asking = false
    @State private var busy = false
    @State private var problem = ""

    private var mark: SkinMark? { store.data.skinMarks.first { $0.id == markID && !$0.isRemoved } }
    private static let costLine = "En jämförelse kostar ungefär 0,30 kr."

    var body: some View {
        NavigationStack {
            Group {
                if let mark { content(mark) } else { ContentUnavailableView("Märket finns inte längre", systemImage: "circle.slash") }
            }
            .navigationTitle("Märke")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Klar") { dismiss() }.buttonStyle(.borderedProminent).tint(m.ink(scheme)).keyboardShortcut(.cancelAction).accessibilityIdentifier("hud-mark-done")
                }
            }
        }
        .tint(m.ink(scheme))
        .confirmationDialog("Foto \(thumbAsked.map { Day.shown($0.day) } ?? "")", isPresented: Binding(get: { thumbAsked != nil }, set: { if !$0 { thumbAsked = nil } }), titleVisibility: .visible) {
            if let p = thumbAsked {
                Button("Visa till vänster") { setLeft(p) }
                Button("Visa till höger") { setRight(p) }
                Button("Ta bort fotot", role: .destructive) { remove(p) }
                Button("Avbryt", role: .cancel) {}
            }
        }
        .macSheetFrame(minWidth: 560, minHeight: 620)
        .sheet(isPresented: $editing) { if let mark { SkinMarkForm(existing: mark) } }
        .accessibilityIdentifier("hud-mark-screen")
    }

    // MARK: Content

    @ViewBuilder private func content(_ mark: SkinMark) -> some View {
        let photos = HudRules.photos(mark: mark.id, store.data)
        let pair = chosenPair(photos)
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header(mark)
                    actions(mark, photos: photos)
                    photosCard(photos)
                    if photos.count >= 2 { sideBySide(pair, photos: photos) }
                    else { Text("Två foton behövs för att visa dem bredvid varandra och jämföra.").font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("hud-mark-needtwo") }
                    if let pair, pair.old.id != pair.new.id { compareBlock(pair).id("hud-compare") }
                    if !mark.note.isEmpty {
                        VaccinCard(module: m, symbol: "note.text", title: "Anteckning") { RichNoteView(text: mark.note, module: m).padding(12) }
                    }
                    endBlock(mark)
                    Text(Disclaimer.line).font(.footnote).foregroundStyle(.secondary).padding(.top, 4)
                }
                .padding(.horizontal, Look.side).padding(.bottom, 24)
            }
            .task {
                guard scrollToCompare else { return }
                try? await Task.sleep(for: .seconds(0.8))
                proxy.scrollTo("hud-compare", anchor: .top)
            }
        }
        .confirmationDialog("Skicka två foton till Claude?", isPresented: $asking, titleVisibility: .visible) {
            Button("Skicka och jämför") { Task { await runCompare() } }.accessibilityIdentifier("hud-mark-send")
            Button("Avbryt", role: .cancel) {}
        } message: {
            Text("Bara de två fotona skickas, med dagarna de togs. \(Self.costLine)")
        }
    }

    private func header(_ mark: SkinMark) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: mark.name.isEmpty ? "Märke" : mark.name).font(.title3.weight(.semibold)).foregroundStyle(m.ink(scheme)).accessibilityIdentifier("hud-mark-name")
            Text(verbatim: HudRules.placeLine(mark) + " · " + mark.view).font(.subheadline).foregroundStyle(.secondary)
            Text(verbatim: statusLine(mark)).font(.footnote).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func statusLine(_ mark: SkinMark) -> String {
        switch mark.status {
        case "": return "Följs sedan " + Day.shown(mark.firstDay)
        case "borttaget": return "Borttaget av vården" + (mark.endDay.isEmpty ? "" : " " + Day.shown(mark.endDay))
        default: return "Följs inte längre" + (mark.endDay.isEmpty ? "" : " sedan " + Day.shown(mark.endDay))
        }
    }

    private func actions(_ mark: SkinMark, photos: [SkinPhoto]) -> some View {
        HStack(spacing: 8) {
            HudPhotoButton(word: "Ta nytt foto", person: mark.meta.personID, markID: mark.id, ghost: HudRules.ghost(mark: mark.id, store.data), id: "hud-mark-photo", prominent: true)
            SmallButton(word: "Ändra", module: m, symbol: "pencil") { editing = true }.accessibilityIdentifier("hud-mark-edit").fixedSize()
        }
    }

    // MARK: Photos, oldest to newest

    private func photosCard(_ photos: [SkinPhoto]) -> some View {
        VaccinCard(module: m, symbol: "photo.on.rectangle", title: photos.isEmpty ? "Foton" : "Foton · \(photos.count)", titleID: "hud-mark-photos") {
            VStack(alignment: .leading, spacing: 6) {
                if photos.isEmpty {
                    Text("Inget foto än. Ta det första fotot; nästa gång visas det som ett spöke så att du kan ta det på samma sätt.").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 10) {
                            ForEach(photos) { p in thumb(p) }
                        }
                        .padding(.vertical, 2)
                    }
                    Text("Äldst till vänster. Tryck på ett foto för att välja vänster eller höger i jämförelsen.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .padding(12)
        }
    }

    private func thumb(_ p: SkinPhoto) -> some View {
        let isLeft = leftID == p.id, isRight = rightID == p.id
        // A plain button + a dialog: a Mac Menu draws its label image at full size and ignores the frame.
        return Button { thumbAsked = p } label: {
            VStack(spacing: 3) {
                HudPhotoView(photo: p, showDay: false).frame(width: 84, height: 84).clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(isLeft || isRight ? m.ink(scheme) : Color.clear, lineWidth: 3))
                Text(verbatim: Day.shown(p.day)).font(.caption2.weight(.semibold)).monospacedDigit().lineLimit(1).foregroundStyle(.primary)
                Text(verbatim: isLeft && isRight ? "Båda" : isLeft ? "Vänster" : isRight ? "Höger" : " ").font(.caption2).foregroundStyle(m.ink(scheme))
            }
            .frame(width: 84)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Foto \(p.day)")
        .accessibilityIdentifier("hud-mark-thumb-\(p.id)")
    }

    // MARK: Side by side

    /// The two photos shown: the person's choice, else the first and the latest. Older one on the left unless the person put it otherwise.
    private func chosenPair(_ photos: [SkinPhoto]) -> (old: SkinPhoto, new: SkinPhoto)? {
        guard photos.count >= 2 else { return nil }
        let l = photos.first { $0.id == leftID } ?? photos.first!
        let r = photos.first { $0.id == rightID } ?? photos.last!
        return (l, r)
    }
    private func setLeft(_ p: SkinPhoto) { leftID = p.id; if rightID == nil { rightID = HudRules.photos(mark: markID, store.data).last?.id } }
    private func setRight(_ p: SkinPhoto) { rightID = p.id; if leftID == nil { leftID = HudRules.photos(mark: markID, store.data).first?.id } }
    private func remove(_ p: SkinPhoto) {
        if leftID == p.id { leftID = nil }
        if rightID == p.id { rightID = nil }
        HudPhotos.remove(p, store: store)
    }

    private func sideBySide(_ pair: (old: SkinPhoto, new: SkinPhoto)?, photos: [SkinPhoto]) -> some View {
        VaccinCard(module: m, symbol: "photo.on.rectangle.angled", title: "Bredvid varandra", titleID: "hud-mark-pair") {
            Group {
                if let pair {
                    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
                    layout {
                        pane(pair.old, side: "Vänster", id: "hud-mark-left")
                        pane(pair.new, side: "Höger", id: "hud-mark-right")
                    }
                }
            }
            .padding(12)
        }
    }

    private func pane(_ p: SkinPhoto, side: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HudPhotoView(photo: p, showDay: false).frame(maxWidth: .infinity).clipShape(RoundedRectangle(cornerRadius: 8))
            Text(verbatim: "\(side) · \(Day.shown(p.day))").font(.footnote.weight(.semibold)).monospacedDigit()
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }

    // MARK: Claude

    @ViewBuilder private func compareBlock(_ pair: (old: SkinPhoto, new: SkinPhoto)) -> some View {
        // Claude always gets the older photo first.
        let (older, newer) = pair.old.day <= pair.new.day ? (pair.old, pair.new) : (pair.new, pair.old)
        let canAsk = engine.hasKey && engine.readingOn
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Button { problem = ""; asking = true } label: {
                    Group {
                        if busy { HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Claude jämför …") } }
                        else { Label("Jämför med Claude", systemImage: "sparkles") }
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(MainButtonStyle(module: m)).disabled(!canAsk || busy)
                .accessibilityIdentifier("hud-mark-compare")
                Text(verbatim: canAsk ? Self.costLine + " Du får fråga först; ingenting skickas innan." : "Kräver en Claude-nyckel och att läsningen är på (Inställningar › Läsning).")
                    .font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("hud-mark-costline")
                if !problem.isEmpty { Text(verbatim: problem).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("hud-mark-problem") }
            }
            if newer.isCompared && newer.comparedTo == older.id { resultCard(older: older, newer: newer) }
            else if newer.isCompared, let was = store.data.skinPhotos.first(where: { $0.id == newer.comparedTo }) {
                Text(verbatim: "Det finns en jämförelse av \(Day.shown(was.day)) och \(Day.shown(newer.day)). Välj de två fotona för att se den.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }

    private func resultCard(older: SkinPhoto, newer: SkinPhoto) -> some View {
        VaccinCard(module: m, symbol: "rectangle.split.2x1", title: "Claudes jämförelse", trailing: "\(Day.shown(older.day)) och \(Day.shown(newer.day))", titleID: "hud-mark-result-title") {
            VStack(alignment: .leading, spacing: 8) {
                MarkLabel(mark: .compared)
                if newer.changes.isEmpty {
                    Text("Claude beskrev ingen skillnad.").font(.subheadline).foregroundStyle(.secondary)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(newer.changes.enumerated()), id: \.offset) { _, c in
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text(verbatim: "•").foregroundStyle(m.ink(scheme))
                                Text(verbatim: c).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                }
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(["a", "b", "c", "d", "e"], id: \.self) { k in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(verbatim: HudFacts.shared.abcdeWord(k)).font(.subheadline)
                            Spacer(minLength: 8)
                            Text(verbatim: newer.abcde[k] ?? "kan inte ses").font(.subheadline.weight(.semibold))
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("hud-mark-abcde-\(k)")
                    }
                }
                Text(verbatim: SkinComparePrompt.footer).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("hud-mark-footer")
            }
            .padding(12)
        }
        .accessibilityIdentifier("hud-mark-result")
    }

    private func runCompare() async {
        let photos = HudRules.photos(mark: markID, store.data)
        guard let pair = chosenPair(photos), pair.old.id != pair.new.id else { return }
        let (older, newer) = pair.old.day <= pair.new.day ? (pair.old, pair.new) : (pair.new, pair.old)
        busy = true; problem = ""
        let result = await HudPhotos.compare(old: older, new: newer, store: store)
        busy = false
        if case .failure(let p) = result { problem = p.text }
    }

    // MARK: End of following

    @ViewBuilder private func endBlock(_ mark: SkinMark) -> some View {
        if mark.isFollowed {
            AdaptiveRow(spacing: 8) {
                SmallButton(word: "Sluta följa", module: m, symbol: "eye.slash") { setStatus(mark, "slutat") }.accessibilityIdentifier("hud-mark-stop")
                SmallButton(word: "Borttaget av vården", module: m, symbol: "cross.case") { setStatus(mark, "borttaget") }.accessibilityIdentifier("hud-mark-removed")
                Spacer(minLength: 0)
            }
        } else {
            AdaptiveRow(spacing: 8) {
                SmallButton(word: "Följ igen", module: m, symbol: "eye") { setStatus(mark, "") }.accessibilityIdentifier("hud-mark-follow")
                Spacer(minLength: 0)
            }
        }
    }

    private func setStatus(_ mark: SkinMark, _ status: String) {
        var x = mark
        x.status = status; x.endDay = status.isEmpty ? "" : Day.today
        store.put(x, in: \.skinMarks)
    }
}
