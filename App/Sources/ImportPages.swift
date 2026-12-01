import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Vision
import HealthCore

/// Pages of a paper as pictures, read on the device, with every personnummer painted black before anything is sent.
/// The original file is never changed: everything here works on copies in memory.
enum ImportPages {
    /// What leaves the device for one paper, and what stays.
    struct Prepared {
        /// Masked JPEG pages — the only thing ever sent.
        var jpegs: [Data] = []
        /// The text Apple's on-device reader found (personnummer replaced) — saved for searching, never sent.
        var text = ""
        /// How many black boxes were painted (personnummer, the rest of a labelled line, the address).
        var masked = 0
        /// Pages (1-based) the device could not read — reading threw, or found almost no text. Such a paper is
        /// never sent without the person's own choice (L3: masking fails closed).
        var unreadablePages: [Int] = []
        /// Pages in the whole file (only the first `ReadingPrompt.maxPages` are sent).
        var pageCount = 0
    }

    static func isPDF(_ data: Data) -> Bool { data.prefix(5) == Data("%PDF-".utf8) }

    static func pageCount(_ data: Data) -> Int {
        if isPDF(data) { return CGDataProvider(data: data as CFData).flatMap { CGPDFDocument($0) }?.numberOfPages ?? 0 }
        return CGImageSourceCreateWithData(data as CFData, nil).map { CGImageSourceGetCount($0) } ?? 0
    }

    /// Pages `first…` (1-based) as pictures whose long side is at most `maxSide` px. White behind a PDF page.
    static func render(_ data: Data, pages: ClosedRange<Int>, maxSide: CGFloat = 2000) -> [CGImage] {
        if isPDF(data) {
            guard let doc = CGDataProvider(data: data as CFData).flatMap({ CGPDFDocument($0) }) else { return [] }
            return pages.clamped(to: 1...max(1, doc.numberOfPages)).compactMap { i in doc.page(at: i).flatMap { draw($0, maxSide: maxSide) } }
        }
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return [] }
        let n = CGImageSourceGetCount(src)
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: maxSide,
                                     kCGImageSourceCreateThumbnailWithTransform: true]
        return pages.clamped(to: 1...max(1, n)).compactMap { i in i <= n ? CGImageSourceCreateThumbnailAtIndex(src, i - 1, opts as CFDictionary) : nil }
    }

    private static func draw(_ page: CGPDFPage, maxSide: CGFloat) -> CGImage? {
        let box = page.getBoxRect(.cropBox)
        let rot = ((page.rotationAngle % 360) + 360) % 360
        let (pw, ph) = rot % 180 == 0 ? (box.width, box.height) : (box.height, box.width)
        guard pw > 0, ph > 0 else { return nil }
        let s = maxSide / max(pw, ph)
        let w = Int((pw * s).rounded()), h = Int((ph * s).rounded())
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.scaleBy(x: s, y: s)
        // The page's own turn (/Rotate) is clockwise as shown.
        switch rot {
        case 90: ctx.translateBy(x: 0, y: ph); ctx.rotate(by: -.pi / 2)
        case 180: ctx.translateBy(x: pw, y: ph); ctx.rotate(by: .pi)
        case 270: ctx.translateBy(x: pw, y: 0); ctx.rotate(by: .pi / 2)
        default: break
        }
        ctx.translateBy(x: -box.minX, y: -box.minY)
        ctx.drawPDFPage(page)
        return ctx.makeImage()
    }

    /// Reads the page on the device (Swedish, accurate, no "correction" that could change a digit) and finds
    /// everything to hide with `Masking.hits`. Boxes are in Vision's frame: 0…1, origin bottom-left.
    /// `readable` is false when reading threw or found almost no text: then nothing on the page can be trusted as hidden.
    static func recognize(_ image: CGImage) -> (text: String, boxes: [CGRect], readable: Bool) {
        let req = VNRecognizeTextRequest()
        req.recognitionLevel = .accurate
        req.recognitionLanguages = ["sv-SE"]
        req.usesLanguageCorrection = false
        do { try VNImageRequestHandler(cgImage: image, options: [:]).perform([req]) } catch { return ("", [], false) }
        let seen: [(obs: VNRecognizedTextObservation, top: VNRecognizedText)] = (req.results ?? []).compactMap { o in o.topCandidates(1).first.map { (o, $0) } }
        let texts = seen.map { s in
            TextBox(s.top.string, x: Double(s.obs.boundingBox.minX), y: Double(s.obs.boundingBox.minY), w: Double(s.obs.boundingBox.width), h: Double(s.obs.boundingBox.height))
        }
        let hits = Masking.hits(in: texts)
        var boxes: [CGRect] = []
        var lines = texts.map(\.text)
        for h in hits {
            let s = seen[h.box]
            // The exact characters when Vision can say; the whole box otherwise — never nothing.
            if let r = h.range { boxes.append((try? s.top.boundingBox(for: r))?.boundingBox ?? s.obs.boundingBox) } else { boxes.append(s.obs.boundingBox) }
        }
        // The searchable text keeps none of what was hidden (it is synced, though never sent).
        for (i, t) in texts.enumerated() {
            let mine = hits.filter { $0.box == i }
            if mine.contains(where: { $0.range == nil }) { lines[i] = "[dolt]"; continue }
            var line = t.text
            for h in mine.sorted(by: { $0.range!.lowerBound > $1.range!.lowerBound }) {
                line.replaceSubrange(h.range!, with: h.kind == .personnummer ? "[personnummer]" : "[dolt]")
            }
            lines[i] = line
        }
        return (lines.joined(separator: "\n"), boxes, Masking.pageReadable(texts))
    }

    /// The text boxes Vision finds on one page, as the receipt reader wants them (0…1, origin bottom-left). Nil = reading threw.
    /// Same settings as `recognize`: Swedish, accurate, no "correction" that could change a digit. Never masked: only the
    /// device sees these (a receipt sent to Claude goes through `recognize` + `blackOut` first).
    static func textBoxes(_ image: CGImage) -> [TextBox]? {
        let req = VNRecognizeTextRequest()
        req.recognitionLevel = .accurate
        req.recognitionLanguages = ["sv-SE"]
        req.usesLanguageCorrection = false
        do { try VNImageRequestHandler(cgImage: image, options: [:]).perform([req]) } catch { return nil }
        return (req.results ?? []).compactMap { o in
            o.topCandidates(1).first.map { TextBox($0.string, x: Double(o.boundingBox.minX), y: Double(o.boundingBox.minY), w: Double(o.boundingBox.width), h: Double(o.boundingBox.height)) }
        }
    }

    /// A copy of the page with black boxes (a little larger than the text) over the given spots.
    static func blackOut(_ image: CGImage, boxes: [CGRect]) -> CGImage {
        guard !boxes.isEmpty, let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return image }
        let W = CGFloat(image.width), H = CGFloat(image.height)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: W, height: H))
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
        for b in boxes {
            // Bitmap contexts are bottom-left too, like Vision.
            ctx.fill(CGRect(x: b.minX * W, y: b.minY * H, width: b.width * W, height: b.height * H).insetBy(dx: -0.006 * W, dy: -0.25 * b.height * H))
        }
        return ctx.makeImage() ?? image
    }

    static func jpeg(_ image: CGImage, quality: Double = 0.82) -> Data? {
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(dest) ? out as Data : nil
    }

    /// Everything before sending, off the main thread: render, read on the device, black out, compress.
    static func prepare(_ data: Data) -> Prepared {
        var p = Prepared()
        p.pageCount = pageCount(data)
        guard p.pageCount > 0 else { return p }
        var texts: [String] = []
        for (i, page) in render(data, pages: 1...min(p.pageCount, ReadingPrompt.maxPages)).enumerated() {
            let seen = recognize(page)
            texts.append(seen.text)
            if !seen.readable { p.unreadablePages.append(i + 1) }
            p.masked += seen.boxes.count
            if let j = jpeg(blackOut(page, boxes: seen.boxes)) { p.jpegs.append(j) }
        }
        p.text = texts.joined(separator: "\n\n")
        return p
    }
}

/// Rendered pages for the cut-outs, kept in memory while the app runs (never written anywhere).
final class PageCache: @unchecked Sendable {
    static let shared = PageCache()
    private let cache = NSCache<NSString, CGImage>()
    init() { cache.countLimit = 24 }
    func image(paperID: String, page: Int) -> CGImage? { cache.object(forKey: "\(paperID)#\(page)" as NSString) }
    func keep(_ img: CGImage, paperID: String, page: Int) { cache.setObject(img, forKey: "\(paperID)#\(page)" as NSString) }
}
