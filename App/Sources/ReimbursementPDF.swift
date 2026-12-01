import Foundation
import CoreGraphics
import CoreText
import ImageIO
import HealthCore

/// "Kvitton för ersättning" as A4: a heading and a table of the costs (one row each, "Kvitto saknas" where no paper is filed),
/// then every receipt on its own page — a PDF's pages drawn as pages, a photo scaled to fit. Black on white, nothing under 10 pt.
/// Pure drawing; which rows there are comes from `ReimbursementRules` in the core. Print and share go through `SummaryPDF`.
enum ReimbursementPDF {
    static let pageWidth = SummaryPDF.pageWidth, pageHeight = SummaryPDF.pageHeight
    static let margin = SummaryPDF.margin

    /// One receipt to draw: the row it belongs to and the file's bytes.
    struct Receipt { var caption: String; var bytes: Data }

    /// The finished PDF, or nil when the system could not make one.
    /// `receiptBytes` gives the bytes of a paper id (nil = the file could not be read; that row is then said to be missing in the table).
    static func make(person: String, items: [CostItem], from: String, to: String, data: AppData, receiptBytes: (String) -> Data?, today: String = Day.today) -> Data? {
        let w = pageWidth - 2 * margin
        var receipts: [Receipt] = []
        var hasReceipt: [String: Bool] = [:]
        for i in items {
            var got = false
            for id in ReimbursementRules.paperIDs(of: i, in: data) {
                guard let b = receiptBytes(id) else { continue }
                receipts.append(Receipt(caption: i.day + " · " + i.title + " · " + KostnaderScreen.kr(i.amount), bytes: b)); got = true
            }
            hasReceipt[i.id] = got
        }

        let out = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        guard let consumer = CGDataConsumer(data: out),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle as String: "Kvitton för ersättning, \(person)", kCGPDFContextCreator as String: "AMS Health Mgt"] as CFDictionary) else { return nil }

        func text(_ t: NSAttributedString, x: CGFloat = margin, width: CGFloat = w, top y: CGFloat) -> CGFloat {
            let h = SummaryPDF.height(t, width: width)
            let frame = CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(t), CFRange(location: 0, length: 0),
                                                 CGPath(rect: CGRect(x: x, y: pageHeight - y - h, width: width, height: h), transform: nil), nil)
            CTFrameDraw(frame, ctx)
            return h
        }
        func rule(at y: CGFloat) {
            ctx.setStrokeColor(CGColor(gray: 0, alpha: 1)); ctx.setLineWidth(0.7)
            ctx.move(to: CGPoint(x: margin, y: pageHeight - y)); ctx.addLine(to: CGPoint(x: pageWidth - margin, y: pageHeight - y)); ctx.strokePath()
        }
        func newPage() { ctx.beginPDFPage(nil); ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(box) }

        // Table: Datum · Vad · Belopp · Kvitto
        let dayW: CGFloat = 62, amountW: CGFloat = 70, receiptW: CGFloat = 78
        let whatW = w - dayW - amountW - receiptW - 18
        let size: CGFloat = 10.5
        let bottom = pageHeight - margin - 18
        func header(_ first: Bool) -> CGFloat {
            var y = margin
            if first {
                y += text(SummaryPDF.attr("Kvitton för ersättning", 16, bold: true), top: y)
                y += text(SummaryPDF.attr(person, 12.5, bold: true), top: y) + 2
                y += text(SummaryPDF.attr(ReimbursementRules.heading(items, from: from, to: to), 11), top: y)
                y += text(SummaryPDF.attr("Gjord \(today). Beloppen är som de står i appen; kvittona följer efter listan.", 10, grey: 0.25), top: y) + 8
            }
            let hy = y
            _ = text(SummaryPDF.attr("Datum", size, bold: true), x: margin, width: dayW, top: hy)
            _ = text(SummaryPDF.attr("Vad", size, bold: true), x: margin + dayW + 6, width: whatW, top: hy)
            _ = text(SummaryPDF.attr("Belopp", size, bold: true, align: .right), x: margin + dayW + 6 + whatW + 6, width: amountW, top: hy)
            _ = text(SummaryPDF.attr("Kvitto", size, bold: true), x: margin + dayW + whatW + amountW + 18, width: receiptW, top: hy)
            rule(at: hy + 15)
            return hy + 19
        }
        newPage()
        var y = header(true)
        for i in items {
            let what = NSMutableAttributedString(attributedString: SummaryPDF.attr(i.title, size))
            let sub = [i.who, i.category.word].filter { !$0.isEmpty }.joined(separator: " · ")
            if !sub.isEmpty { what.append(SummaryPDF.attr("\n" + sub, 9.5, grey: 0.3)) }
            let h = max(SummaryPDF.height(what, width: whatW), 14) + 6
            if y + h > bottom { ctx.endPDFPage(); newPage(); y = header(false) }
            _ = text(SummaryPDF.attr(i.day, size), x: margin, width: dayW, top: y)
            _ = text(what, x: margin + dayW + 6, width: whatW, top: y)
            _ = text(SummaryPDF.attr(KostnaderScreen.kr(i.amount), size, align: .right), x: margin + dayW + 6 + whatW + 6, width: amountW, top: y)
            _ = text(SummaryPDF.attr(hasReceipt[i.id] == true ? "Följer" : "Kvitto saknas", size, bold: hasReceipt[i.id] != true), x: margin + dayW + whatW + amountW + 18, width: receiptW, top: y)
            y += h
        }
        if y + 24 > bottom { ctx.endPDFPage(); newPage(); y = margin }
        rule(at: y + 2)
        _ = text(SummaryPDF.attr("Summa \(Sv.kronor(KostnaderRules.total(items)))", size, bold: true, align: .right), top: y + 6)
        ctx.endPDFPage()

        // One page per receipt (a PDF with several pages gives several).
        for r in receipts {
            let pages = pagesOf(r.bytes)
            for (n, drawing) in pages.enumerated() {
                newPage()
                var cap = r.caption
                if pages.count > 1 { cap += " · sida \(n + 1) av \(pages.count)" }
                let ch = text(SummaryPDF.attr(cap, 10.5, bold: true), top: margin)
                let area = CGRect(x: margin, y: margin + ch + 8, width: w, height: pageHeight - 2 * margin - ch - 8)   // top-left origin
                drawing(ctx, area)
                ctx.endPDFPage()
            }
        }
        ctx.closePDF()
        return out as Data
    }

    /// How to draw each page of one receipt file into a top-left-origin area of the page.
    private typealias Drawing = (CGContext, CGRect) -> Void
    private static func pagesOf(_ bytes: Data) -> [Drawing] {
        if ImportPages.isPDF(bytes), let p = CGDataProvider(data: bytes as CFData), let doc = CGPDFDocument(p), doc.numberOfPages > 0 {
            return (1...doc.numberOfPages).compactMap { n in
                guard let page = doc.page(at: n) else { return nil }
                return { ctx, area in
                    let r = page.getBoxRect(.cropBox)
                    let rot = CGFloat(page.rotationAngle)
                    let turned = rot == 90 || rot == 270
                    let pw = turned ? r.height : r.width, ph = turned ? r.width : r.height
                    guard pw > 0, ph > 0 else { return }
                    let k = min(area.width / pw, area.height / ph, 1.5)
                    let fit = CGRect(x: area.minX, y: pageHeight - area.minY - ph * k, width: pw * k, height: ph * k)   // PDF y goes up
                    ctx.saveGState()
                    ctx.concatenate(page.getDrawingTransform(.cropBox, rect: fit, rotate: 0, preserveAspectRatio: true))
                    ctx.drawPDFPage(page)
                    ctx.restoreGState()
                }
            }
        }
        guard let src = CGImageSourceCreateWithData(bytes as CFData, nil), CGImageSourceGetCount(src) > 0 else { return [] }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceThumbnailMaxPixelSize: 2400]   // upright, and not larger than a page needs
        guard let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return [] }
        return [{ ctx, area in
            let iw = CGFloat(img.width), ih = CGFloat(img.height)
            guard iw > 0, ih > 0 else { return }
            let k = min(area.width / iw, area.height / ih)
            let rect = CGRect(x: area.minX, y: pageHeight - area.minY - ih * k, width: iw * k, height: ih * k)
            ctx.draw(img, in: rect)
        }]
    }

    /// The PDF as a file to share. The caller removes it when done.
    static func file(_ data: Data, person: String, from: String, to: String) -> URL? {
        let name = "Kvitton för ersättning \(person) \(from) – \(to).pdf".replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do { try data.write(to: url, options: .completeFileProtection); return url } catch { return nil }
    }
}
