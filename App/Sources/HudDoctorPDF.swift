import Foundation
import CoreGraphics
import CoreText
import ImageIO
import HealthCore

/// "Visa för hudläkaren" as A4 pages: black and grey on white. Each mark gets a block with its first and latest photo side by
/// side (and Claude's notes with the fixed footer when there are any); a mark never splits across two pages. As many pages as
/// the photos need, each with the person, the day and "sida N". Same drawing approach as `TherapistPDF` / `SummaryPDF`.
@MainActor
enum HudDoctorPDF {
    static let pageWidth = SummaryPDF.pageWidth, pageHeight = SummaryPDF.pageHeight
    static let margin = SummaryPDF.margin

    /// The finished PDF, or nil when the system could not make one.
    static func make(_ page: HudDoctorPage, person: String, store: Store, today: String = Day.today) -> Data? {
        let w = pageWidth - 2 * margin
        let out = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        guard let consumer = CGDataConsumer(data: out),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle as String: "Hud — för hudläkaren, \(person)", kCGPDFContextCreator as String: "AMS Health Mgt"] as CFDictionary) else { return nil }
        let bottom = pageHeight - margin - 22      // room for the footer line
        var y = margin
        var pageNo = 0

        func text(_ t: NSAttributedString, x: CGFloat = margin, width: CGFloat = w, top: CGFloat) -> CGFloat {
            let h = SummaryPDF.height(t, width: width)
            let frame = CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(t), CFRange(location: 0, length: 0),
                                                 CGPath(rect: CGRect(x: x, y: pageHeight - top - h, width: width, height: h), transform: nil), nil)
            CTFrameDraw(frame, ctx)
            return h
        }
        func footer() {
            let t = SummaryPDF.attr("\(person) · \(today) · sida \(pageNo)", 10, grey: 0.3)
            _ = text(t, top: pageHeight - margin - 10)
        }
        func newPage() {
            if pageNo > 0 { footer(); ctx.endPDFPage() }
            pageNo += 1
            ctx.beginPDFPage(nil)
            ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(box)
            y = margin
        }
        func rule(at yy: CGFloat) {
            ctx.setStrokeColor(CGColor(gray: 0, alpha: 1)); ctx.setLineWidth(1)
            ctx.move(to: CGPoint(x: margin, y: pageHeight - yy)); ctx.addLine(to: CGPoint(x: pageWidth - margin, y: pageHeight - yy)); ctx.strokePath()
        }
        /// Starts a new page when `h` does not fit under the cursor.
        func need(_ h: CGFloat) { if y + h > bottom { newPage() } }
        func line(_ s: String, _ size: CGFloat = 11, bold: Bool = false, grey: CGFloat = 0, after: CGFloat = 2) {
            let t = SummaryPDF.attr(s, size, bold: bold, grey: grey)
            need(SummaryPDF.height(t, width: w))
            y += text(t, top: y) + after
        }
        func image(_ data: Data?, in frame: CGRect) {
            ctx.setFillColor(CGColor(gray: 0.93, alpha: 1)); ctx.fill(CGRect(x: frame.minX, y: pageHeight - frame.maxY, width: frame.width, height: frame.height))
            guard let data, let src = CGImageSourceCreateWithData(data as CFData, nil), let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
                _ = text(SummaryPDF.attr("Foto saknas", 10, grey: 0.4), x: frame.minX + 6, width: frame.width - 12, top: frame.minY + frame.height / 2 - 6)
                return
            }
            let ratio = CGFloat(cg.width) / CGFloat(max(cg.height, 1))
            var iw = frame.width, ih = iw / ratio
            if ih > frame.height { ih = frame.height; iw = ih * ratio }
            ctx.draw(cg, in: CGRect(x: frame.minX + (frame.width - iw) / 2, y: pageHeight - frame.minY - (frame.height + ih) / 2, width: iw, height: ih))
        }

        newPage()
        line("Hud — för hudläkaren", 18, bold: true, after: 2)
        line(person + " · " + today, 11, grey: 0.25, after: 4)
        rule(at: y); y += 8
        line("Hudtyp: " + page.skinType.replacingOccurrences(of: "Hudtyp ", with: ""), 11)
        line("Märken som följs: \(page.marks.count)", 11)
        line("Senaste hudläkarbesök: " + (page.lastDoctor.isEmpty ? "inget inskrivet" : page.lastDoctor), 11, after: 8)

        // Marks
        line("Märken", 12.5, bold: true, after: 4)
        if page.marks.isEmpty { line("Inga märken inskrivna.") }
        let gap: CGFloat = 12, pw = (w - gap) / 2, ph: CGFloat = 190
        for r in page.marks {
            let notes = r.compared
            let head = SummaryPDF.attr(r.mark.name, 11.5, bold: true)
            let place = SummaryPDF.attr(HudRules.placeLine(r.mark) + " · följs sedan " + r.mark.firstDay, 10.5, grey: 0.25)
            var h = SummaryPDF.height(head, width: w) + SummaryPDF.height(place, width: w) + 6
            if r.first != nil { h += ph + 16 } else { h += 14 }
            var noteLines: [String] = []
            if let c = notes {
                noteLines = ["Claudes jämförelse av två foton:"] + c.changes.map { "• " + $0 }
                noteLines.append(["a", "b", "c", "d", "e"].map { "\($0.uppercased()): \(c.abcde[$0] ?? "kan inte ses")" }.joined(separator: " · "))
                noteLines.append(SkinComparePrompt.footer)
                for n in noteLines { h += SummaryPDF.height(SummaryPDF.attr(n, 10.5), width: w) + 1 }
                h += 16
            }
            need(h + 10)
            y += text(head, top: y) + 1
            y += text(place, top: y) + 5
            if let first = r.first {
                image(HudPhotos.jpeg(first, store: store, maxSide: 900), in: CGRect(x: margin, y: y, width: pw, height: ph))
                if let latest = r.latest { image(HudPhotos.jpeg(latest, store: store, maxSide: 900), in: CGRect(x: margin + pw + gap, y: y, width: pw, height: ph)) }
                y += ph + 2
                _ = text(SummaryPDF.attr("Första · " + first.day, 10, grey: 0.25), width: pw, top: y)
                if let latest = r.latest { _ = text(SummaryPDF.attr("Senaste · " + latest.day, 10, grey: 0.25), x: margin + pw + gap, width: pw, top: y) }
                else { _ = text(SummaryPDF.attr("Bara ett foto än.", 10, grey: 0.25), x: margin + pw + gap, width: pw, top: y) }
                y += 14
            } else {
                line("Inget foto än.", 10.5, grey: 0.25)
            }
            if notes != nil {
                y += 2
                for n in noteLines {
                    let isFooter = n == SkinComparePrompt.footer
                    let t = SummaryPDF.attr(n, 10.5, grey: isFooter ? 0.3 : 0)
                    y += text(t, top: y) + 1
                }
                y += 4
            }
            y += 8
        }

        // Sunburns by year
        need(60)
        y += 4
        line("Solbrännor per år", 12.5, bold: true, after: 3)
        if page.sunburnsByYear.isEmpty { line("Inga solbrännor inskrivna.") }
        for s in page.sunburnsByYear { line(s) }
        y += 8

        // Flare-ups, last 12 months
        need(60)
        line("Besvär senaste 12 månaderna", 12.5, bold: true, after: 3)
        if page.flares.isEmpty { line("Inga besvär inskrivna senaste 12 månaderna.") }
        for f in page.flares {
            let places = f.flare.zones.isEmpty ? "" : BodyZone.words(f.flare.zones)
            let parts = [f.line, places].filter { !$0.isEmpty }.joined(separator: " · ")
            line(parts, 11, bold: true, after: 1)
            if !f.used.isEmpty { line("Använt: " + f.used, 10.5, grey: 0.2, after: 1) }
            y += 4
        }

        // The standing line under the last block.
        let foot = SummaryPDF.attr(Disclaimer.line, 10.5, grey: 0.15)
        need(SummaryPDF.height(foot, width: w) + 16)
        y += 6; rule(at: y); y += 5
        y += text(foot, top: y)
        footer()
        ctx.endPDFPage(); ctx.closePDF()
        return out as Data
    }
}
