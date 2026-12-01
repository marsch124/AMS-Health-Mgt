import Foundation
import CoreGraphics
import CoreText
import HealthCore

/// "Skriv ut" on the emergency card: ONE A4 page, black and grey on white, the same content and order as the card —
/// the allergies largest, then the small cards in two columns (left column first), the footer and "Utskriven ÅÅÅÅ-MM-DD".
/// Built only from `EmergencyCard` and `NodkortLayout`, like the screen. When a long card would not fit, everything is
/// drawn a little smaller (never below 70 %) — it stays one page to fold into a wallet or a bag.
enum NodkortPDF {
    static let pageWidth = SummaryPDF.pageWidth, pageHeight = SummaryPDF.pageHeight
    static let margin = SummaryPDF.margin
    static let gap: CGFloat = 12

    static func make(_ c: EmergencyCard, today: String = Day.today) -> Data? {
        var scale: CGFloat = 1
        while scale > 0.7, layout(c, today: today, scale: scale, ctx: nil) > pageHeight - margin { scale -= 0.05 }
        let out = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        guard let consumer = CGDataConsumer(data: out),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle as String: "Nödkort \(c.name)", kCGPDFContextCreator as String: "AMS Health Mgt"] as CFDictionary) else { return nil }
        ctx.beginPDFPage(nil)
        ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(box)
        _ = layout(c, today: today, scale: scale, ctx: ctx)
        ctx.endPDFPage(); ctx.closePDF()
        return out as Data
    }

    /// Measures (ctx nil) or draws the page; returns how far down the content reaches, footer included.
    private static func layout(_ c: EmergencyCard, today: String, scale s: CGFloat, ctx: CGContext?) -> CGFloat {
        let w = pageWidth - 2 * margin
        func attr(_ t: String, _ size: CGFloat, bold: Bool = false, grey: CGFloat = 0) -> NSAttributedString { SummaryPDF.attr(t, size * s, bold: bold, grey: grey) }
        @discardableResult
        func text(_ t: NSAttributedString, x: CGFloat = margin, width: CGFloat = w, top y: CGFloat) -> CGFloat {
            let h = SummaryPDF.height(t, width: width)
            if let ctx {
                let frame = CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(t), CFRange(location: 0, length: 0),
                                                     CGPath(rect: CGRect(x: x, y: pageHeight - y - h, width: width, height: h), transform: nil), nil)
                CTFrameDraw(frame, ctx)
            }
            return h
        }
        func rule(at y: CGFloat, width lw: CGFloat) {
            guard let ctx else { return }
            ctx.setStrokeColor(CGColor(gray: 0, alpha: 1)); ctx.setLineWidth(lw)
            ctx.move(to: CGPoint(x: margin, y: pageHeight - y)); ctx.addLine(to: CGPoint(x: pageWidth - margin, y: pageHeight - y)); ctx.strokePath()
        }

        // The head: the band of the screen, in black on white.
        var y = margin
        y += text(attr("NÖDKORT", 10, bold: true, grey: 0.3), top: y)
        y += text(attr(c.name.isEmpty ? EmergencyCard.notFilled : c.name, 22, bold: true), top: y)
        for line in NodkortLayout.headLines(c) { y += text(attr(line, 12), top: y) }
        y += 5; rule(at: y, width: 2); y += 10

        // The allergies: the largest text on the page.
        y += text(attr("Överkänslighet", 12.5, bold: true), top: y) + 3
        if c.allergies.isEmpty && !c.noKnownDrugAllergies { y += text(attr(EmergencyCard.notFilled, 16, grey: 0.3), top: y) + 3 }
        for a in c.allergies {
            let t = NSMutableAttributedString()
            if a.anaphylaxis { t.append(attr("ANAFYLAXI ", 16, bold: true)) }
            t.append(attr(a.substance, 18, bold: true))
            let detail = NodkortLayout.allergyDetail(a)
            if !detail.isEmpty { t.append(attr("   " + detail, 12)) }
            y += text(t, top: y) + 3
        }
        if c.noKnownDrugAllergies { y += text(attr(EmergencyCard.noDrugAllergies, 16, bold: true), top: y) + 3 }
        y += 8

        // The small cards, two columns, read top to bottom, left column first.
        let colW = (w - gap) / 2, pad: CGFloat = 8
        func drawBox(_ b: NodkortBox, x: CGFloat, top: CGFloat) -> CGFloat {
            var by = top + pad
            by += text(attr(b.heading, 11, bold: true, grey: 0.25), x: x + pad, width: colW - 2 * pad, top: by) + 2
            let size: CGFloat = b.small ? 11 : 12
            for item in b.items {
                let t = NSMutableAttributedString(attributedString: attr(item.main, size, bold: item.bold, grey: item.grey ? 0.35 : 0))
                if !item.detail.isEmpty { t.append(attr("  " + item.detail, size, grey: 0.35)) }
                by += text(t, x: x + pad, width: colW - 2 * pad, top: by)
                if !item.phone.isEmpty { by += text(attr(item.phone, size), x: x + pad, width: colW - 2 * pad, top: by) }
                by += 2
            }
            by += pad - 2
            if let ctx {
                ctx.setStrokeColor(CGColor(gray: 0.6, alpha: 1)); ctx.setLineWidth(0.75)
                ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: pageHeight - by, width: colW, height: by - top), cornerWidth: 6, cornerHeight: 6, transform: nil))
                ctx.strokePath()
            }
            return by - top
        }
        let cols = NodkortLayout.columns(NodkortLayout.boxes(c))
        var ly = y, ry = y
        for b in cols.left { ly += drawBox(b, x: margin, top: ly) + 8 }
        for b in cols.right { ry += drawBox(b, x: margin + colW + gap, top: ry) + 8 }
        y = max(ly, ry) + 4

        // Footer.
        rule(at: y, width: 0.75); y += 5
        y += text(attr(EmergencyCard.footer, 10, grey: 0.25), top: y)
        y += text(attr("Utskriven \(today)", 10, grey: 0.25), top: y)
        return y
    }
}
