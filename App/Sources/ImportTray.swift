import SwiftUI
import UniformTypeIdentifiers
import HealthCore
#if os(iOS)
import UIKit
import VisionKit
#else
import AppKit
#endif

/// Bring papers in: pick many files, drop them, paste, or scan with the camera. Every original is saved untouched
/// and filed at once; reading runs two at a time in the background, and this sheet can be closed meanwhile.
struct ImportTray: View {
    @EnvironmentObject private var store: Store
    @ObservedObject private var engine = ImportEngine.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var person = ""
    @State private var picking = false
    @State private var scanning = false
    @State private var dropping = false
    private let m = Modules.module("dokument")

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Vems papper?", selection: $person) {
                        ForEach(store.data.livePeople) { p in Text(p.name).lineLimit(nil).fixedSize(horizontal: false, vertical: true).tag(p.id) }
                    }
                    .lineLimit(nil).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("import-person")
                } footer: {
                    Text("Papperet hamnar hos den du väljer här. Står någon annans namn på papperet frågar appen innan det flyttas.")
                }

                Section {
                    Button { picking = true } label: { Label("Välj filer", systemImage: "doc.badge.plus") }
                        .buttonStyle(MainButtonStyle(module: m))
                        .keyboardShortcut("o", modifiers: .command)
                        .accessibilityIdentifier("import-choose-files")
                        .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                    #if os(iOS)
                    if VNDocumentCameraViewController.isSupported {
                        Button { scanning = true } label: { Label("Skanna med kameran", systemImage: "doc.viewfinder") }
                            .frame(minHeight: 44).accessibilityIdentifier("import-scan")
                    }
                    #endif
                    Button { paste() } label: { Label("Klistra in", systemImage: "doc.on.clipboard") }
                        .frame(minHeight: 44)
                        .keyboardShortcut("v", modifiers: .command)
                        .accessibilityIdentifier("import-paste")
                } footer: {
                    Text("PDF och bilder, gärna många på en gång: utskrifter från 1177, skärmbilder, labbsvar, vaccinationskort, kvitton. Du kan också släppa filer här.")
                }

                if !engine.hasKey || !engine.readingOn {
                    Section {
                        Label(engine.hasKey ? "Läsningen är avstängd. Papperen sparas och väntar — slå på den i Inställningar › Läsning."
                                            : "Inte läst — lägg in en nyckel i Inställningar › Läsning. Papperen sparas ändå och väntar.",
                              systemImage: Mark.waiting.symbol)
                            .font(.footnote)
                            .accessibilityIdentifier("import-no-key")
                    }
                }

                if !engine.items.isEmpty {
                    Section {
                        ForEach(engine.items.reversed()) { item in ImportTrayRow(item: item) }
                    } header: {
                        PartHeading(text: "Den här gången (\(engine.items.count))", module: m)
                    } footer: {
                        Text("Två papper läses åt gången. Du kan stänga fönstret — läsningen fortsätter. Allt som läses sparas som ”ej bekräftad” tills någon av er har kontrollerat det.")
                    }
                }
            }
            .overlay {
                if dropping {
                    RoundedRectangle(cornerRadius: Look.corner).stroke(m.ink(scheme), style: StrokeStyle(lineWidth: 3, dash: [8]))
                        .overlay(Label("Släpp filerna för att ta in dem", systemImage: "tray.and.arrow.down").font(.headline).foregroundStyle(m.ink(scheme)))
                        .padding(8).allowsHitTesting(false)
                }
            }
            .onDrop(of: [.fileURL, .pdf, .image], isTargeted: $dropping) { providers in drop(providers); return true }
            .formStyle(.grouped)
            .pictureScroll()
            .navigationTitle("Importera")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Klar") { dismiss() }.keyboardShortcut(.cancelAction).accessibilityIdentifier("import-done") }
            }
            .fileImporter(isPresented: $picking, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { engine.add(urls: urls, person: person) }
            }
            #if os(iOS)
            .fullScreenCover(isPresented: $scanning) {
                ImportScanner { pdf in
                    scanning = false
                    if let pdf { engine.add(pdf, name: "Skanning " + Day.today, ext: "pdf", person: person) }
                }.ignoresSafeArea()
            }
            #endif
        }
        .accessibilityIdentifier("import-tray")
        .onAppear {
            engine.attach(store)
            engine.keyChanged()
            if person.isEmpty { person = store.personForNew.isEmpty ? (store.data.livePeople.first?.id ?? "") : store.personForNew }
        }
        #if os(macOS)
        .macSheetFrame(minWidth: 520, minHeight: 560)
        #endif
    }

    private func drop(_ providers: [NSItemProvider]) {
        let who = person
        for p in providers {
            if p.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                _ = p.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in engine.add(urls: [url], person: who) }
                }
                continue
            }
            let type = p.hasItemConformingToTypeIdentifier(UTType.pdf.identifier) ? UTType.pdf : UTType.image
            let name = p.suggestedName ?? "Dokument"
            p.loadDataRepresentation(forTypeIdentifier: type.identifier) { data, _ in
                guard let data else { return }
                Task { @MainActor in engine.add(data, name: name, ext: type == .pdf ? "pdf" : "jpg", person: who) }
            }
        }
    }

    private func paste() {
        let stamp = "Inklistrat " + Day.today
        #if os(iOS)
        let pb = UIPasteboard.general
        if let d = pb.data(forPasteboardType: UTType.pdf.identifier) { engine.add(d, name: stamp, ext: "pdf", person: person) }
        else if let urls = pb.urls, urls.contains(where: \.isFileURL) { engine.add(urls: urls.filter(\.isFileURL), person: person) }
        else if let imgs = pb.images, !imgs.isEmpty { for i in imgs { if let d = i.pngData() { engine.add(d, name: stamp, ext: "png", person: person) } } }
        else { store.showToast("Inget dokument eller bild att klistra in.") }
        #else
        let pb = NSPasteboard.general
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty { engine.add(urls: urls, person: person) }
        else if let d = pb.data(forType: .pdf) { engine.add(d, name: stamp, ext: "pdf", person: person) }
        else if let tiff = pb.data(forType: .tiff) ?? pb.data(forType: .png), let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {
            engine.add(png, name: stamp, ext: "png", person: person)
        } else { store.showToast("Inget dokument eller bild att klistra in.") }
        #endif
    }
}

/// One file in the tray: its name, a mark with its word, and what happens next.
struct ImportTrayRow: View {
    let item: ImportEngine.Item
    @EnvironmentObject private var store: Store
    @ObservedObject private var engine = ImportEngine.shared

    var body: some View {
        let paper = item.paperID.flatMap { store.data.paper($0) }
        let state = ImportTrayRow.state(item: item, paper: paper, reading: item.paperID.map(engine.reading.contains) ?? false, data: store.data)
        VStack(alignment: .leading, spacing: 2) {
            Text(paper?.title ?? item.name).font(.body).lineLimit(2)
            AdaptiveRow(spacing: 8) {
                MarkLabel(mark: state.mark, word: state.word)
                if store.showsBoth, let paper { Text(store.name(of: paper.meta.personID)).font(.footnote).foregroundStyle(.secondary) }
            }
            if !state.detail.isEmpty { Text(state.detail).font(.footnote).foregroundStyle(.secondary) }
            if state.mark == .failed, let id = paper?.id {
                Button("Försök igen") { engine.retry(id) }.frame(minHeight: 44).accessibilityIdentifier("import-retry")
            }
            if state.mark == .unmasked, let id = paper?.id { SafetyUnmaskedChoice(paperID: id) }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("import-row")
    }

    static func state(item: ImportEngine.Item, paper: Paper?, reading: Bool, data: AppData) -> (mark: Mark, word: String, detail: String) {
        if item.duplicate { return (.duplicate, Mark.duplicate.word, "Samma fil togs in tidigare och togs inte in igen.") }
        if !item.problem.isEmpty { return (.failed, Mark.failed.word, item.problem) }
        guard let paper else { return (.failed, Mark.failed.word, "Dokumentet finns inte längre.") }
        if reading || paper.status == .reading { return (.reading, Mark.reading.word, "Läses på enheten och av Claude …") }
        switch paper.status {
        case .waiting: return (.waiting, Mark.waiting.word, paper.failure)
        case .failed:
            if paper.couldNotMask { return (.unmasked, Mark.unmasked.word, paper.failure) }
            if paper.keptUnread { return (.keptUnread, Mark.keptUnread.word, paper.failure) }
            return (.failed, Mark.failed.word, paper.failure)
        case .filed, .confirmed:
            let n = data.valueCounts(ofPaper: paper.id).total
            return (.done, "Klar (\(n) \(n == 1 ? "värde" : "värden"))", paper.unclear.isEmpty ? paper.summary : "\(paper.unclear.count) oklara bitar väntar under Att göra klart.")
        case .reading: return (.reading, Mark.reading.word, "")
        }
    }
}

#if os(iOS)
/// Apple's document camera; the pages become one PDF (the original that is saved).
struct ImportScanner: UIViewControllerRepresentable {
    let done: (Data?) -> Void
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController(); vc.delegate = context.coordinator; return vc
    }
    func updateUIViewController(_ vc: VNDocumentCameraViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let done: (Data?) -> Void
        init(done: @escaping (Data?) -> Void) { self.done = done }
        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            guard scan.pageCount > 0 else { done(nil); return }
            let first = scan.imageOfPage(at: 0)
            let bounds = CGRect(origin: .zero, size: first.size)
            let pdf = UIGraphicsPDFRenderer(bounds: bounds).pdfData { ctx in
                for i in 0..<scan.pageCount {
                    let img = scan.imageOfPage(at: i)
                    ctx.beginPage(withBounds: CGRect(origin: .zero, size: img.size), pageInfo: [:])
                    img.draw(in: CGRect(origin: .zero, size: img.size))
                }
            }
            done(pdf)
        }
        func documentCameraViewControllerDidCancel(_ c: VNDocumentCameraViewController) { done(nil) }
        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFailWithError error: Error) { done(nil) }
    }
}
#endif
