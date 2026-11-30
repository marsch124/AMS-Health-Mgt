import SwiftUI
import QuickLook
import HealthCore

// Other lanes call these two by name; the names and arguments stay.

/// The paperclip "Original": one tap opens the original paper (Quick Look), from anywhere in the app.
struct PaperLink: View {
    let paperID: String
    @EnvironmentObject private var store: Store
    @State private var url: URL?

    var body: some View {
        let paper = store.data.paper(paperID)
        Button {
            guard let paper else { return }
            // Asks iCloud for the file first when it is not on this device yet.
            _ = store.papers.read(paper)
            url = store.papers.url(of: paper)
        } label: { MarkLabel(mark: .original) }
        .buttonStyle(.borderless)
        .frame(minWidth: 44, minHeight: 44)
        .disabled(paper == nil || paper?.file.isEmpty == true)
        .quickLookPreview($url)
        .accessibilityLabel("Öppna originalet\(paper.map { ", \($0.title)" } ?? "")")
        .accessibilityIdentifier("paper-link")
    }
}

/// The cut-out of the original page a value was read from, shown beside the value. The whole page when there is
/// no spot; a tap shows the page bigger with the spot outlined. Rendered on the device from the original file.
struct CutOutView: View {
    let source: SourceRef
    @EnvironmentObject private var store: Store
    @State private var page: CGImage?
    @State private var tried = false
    @State private var zoom = false

    var body: some View {
        Group {
            if let page, let cut = crop(page) {
                Button { zoom = true } label: {
                    Image(decorative: cut, scale: 1).resizable().interpolation(.high).scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: source.hasSpot ? 80 : 220)
                        .background(Color.white)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(.quaternary))
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Utklipp ur originalet: \(source.printed). Tryck för att se hela sidan.")
                .accessibilityIdentifier("cutout")
            } else if tried {
                Text(source.printed.isEmpty ? "Originalet finns inte på den här enheten." : source.printed)
                    .font(.footnote.monospaced()).foregroundStyle(.secondary)
            } else {
                ProgressView().frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .task(id: source.paperID + "#\(source.page)") { await load() }
        .sheet(isPresented: $zoom) { if let page { CutOutPageView(page: page, source: source) } }
    }

    private func load() async {
        if let have = PageCache.shared.image(paperID: source.paperID, page: source.page) { page = have; tried = true; return }
        guard let paper = store.data.paper(source.paperID), let bytes = store.papers.read(paper) else { tried = true; return }
        let n = source.page
        let img = await Task.detached(priority: .userInitiated) { ImportPages.render(bytes, pages: n...n, maxSide: 1800).first }.value
        if let img { PageCache.shared.keep(img, paperID: source.paperID, page: n) }
        page = img
        tried = true
    }

    /// The spot with a little room around it; the whole page when there is no spot.
    private func crop(_ img: CGImage) -> CGImage? {
        guard source.hasSpot else { return img }
        let W = CGFloat(img.width), H = CGFloat(img.height)
        let pad = 0.015
        let r = CGRect(x: (source.x - pad) * W, y: (source.y - pad) * H, width: (source.w + 2 * pad) * W, height: (source.h + 2 * pad) * H)
            .intersection(CGRect(x: 0, y: 0, width: W, height: H))
        return r.isEmpty ? img : img.cropping(to: r.integral)
    }
}

/// The whole page, bigger, with the spot outlined. Pinch or the buttons to zoom.
struct CutOutPageView: View {
    let page: CGImage
    let source: SourceRef
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var scale: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ScrollView([.horizontal, .vertical]) {
                    let w = geo.size.width * scale * pinch
                    let h = w * CGFloat(page.height) / CGFloat(page.width)
                    Image(decorative: page, scale: 1).resizable().interpolation(.high).frame(width: w, height: h)
                        .background(Color.white)
                        .overlay(alignment: .topLeading) {
                            if source.hasSpot {
                                Rectangle().stroke(Modules.module("dokument").ink(scheme), lineWidth: 3)
                                    .frame(width: source.w * w, height: source.h * h).offset(x: source.x * w, y: source.y * h)
                            }
                        }
                }
                .gesture(MagnifyGesture().updating($pinch) { v, s, _ in s = v.magnification }.onEnded { v in scale = min(5, max(1, scale * v.magnification)) })
            }
            .navigationTitle("Sida \(source.page)")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .safeAreaInset(edge: .bottom) {
                Text(source.hasSpot ? "Ramen visar var värdet står. Nyp eller använd knapparna för att zooma." : "Hela sidan. Nyp eller använd knapparna för att zooma.")
                    .font(.footnote).foregroundStyle(.secondary).padding(8).frame(maxWidth: .infinity).background(.bar)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Klar") { dismiss() }.keyboardShortcut(.cancelAction) }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button { scale = max(1, scale / 1.5) } label: { Label("Mindre", systemImage: "minus.magnifyingglass") }.keyboardShortcut("-", modifiers: .command)
                    Button { scale = min(5, scale * 1.5) } label: { Label("Större", systemImage: "plus.magnifyingglass") }.keyboardShortcut("+", modifiers: .command)
                }
            }
        }
        #if os(macOS)
        .macSheetFrame(minWidth: 640, minHeight: 720)
        #endif
    }
}
