import Foundation
import CoreGraphics
import CoreText
import HealthCore

/// "Visa för dietisten" as A4 pages: black and grey on white, the same blocks as the screen, as many pages as the diary needs,
/// each with the person, the day and "sida N". Same drawing approach as `HudDoctorPDF` / `SummaryPDF`.
@MainActor
enum KostDoctorPDF {
    static let pageWidth = SummaryPDF.pageWidth, pageHeight = SummaryPDF.pageHeight
    static let margin = SummaryPDF.margin

    /// The finished PDF, or nil when the system could not make one.
    static func make(_ page: KostDoctorPage, person: String, today: String = Day.today) -> Data? {
        let w = pageWidth - 2 * margin
        let out = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        guard let consumer = CGDataConsumer(data: out),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle as String: "Kost — för dietisten, \(person)", kCGPDFContextCreator as String: "AMS Health Mgt"] as CFDictionary) else { return nil }
        let bottom = pageHeight - margin - 22
        var y = margin
        var pageNo = 0

        func text(_ t: NSAttributedString, x: CGFloat = margin, width: CGFloat = w, top: CGFloat) -> CGFloat {
            let h = SummaryPDF.height(t, width: width)
            let frame = CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(t), CFRange(location: 0, length: 0),
                                                 CGPath(rect: CGRect(x: x, y: pageHeight - top - h, width: width, height: h), transform: nil), nil)
            CTFrameDraw(frame, ctx)
            return h
        }
        func footer() { _ = text(SummaryPDF.attr("\(person) · \(today) · sida \(pageNo)", 10, grey: 0.3), top: pageHeight - margin - 10) }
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
        func line(_ s: String, _ size: CGFloat = 11, bold: Bool = false, grey: CGFloat = 0, after: CGFloat = 2) {
            let t = SummaryPDF.attr(s, size, bold: bold, grey: grey)
            if y + SummaryPDF.height(t, width: w) > bottom { newPage() }
            y += text(t, top: y) + after
        }
        func block(_ title: String, _ lines: [String], none: String) {
            if y + 50 > bottom { newPage() }
            y += 6
            line(title, 12.5, bold: true, after: 3)
            if lines.isEmpty && !none.isEmpty { line(none) }
            for l in lines { line(l) }
        }

        newPage()
        line("Kost — för dietisten", 18, bold: true, after: 2)
        line(person + " · " + today, 11, grey: 0.25, after: 4)
        rule(at: y); y += 6
        block("Min matplan" + (page.planSince.isEmpty ? "" : " · sedan " + page.planSince), page.plan.map { "• " + $0 }, none: "Ingen matplan inskriven.")
        block("Kost på ordination", page.diets, none: "Ingen kost på ordination inskriven.")
        block("Kosttillskott", page.supplements, none: "Inga kosttillskott inskrivna.")
        block("Näringsvärden", page.nutrients, none: "Inga näringsvärden i blodproverna.")
        block("Vikt", [page.weight], none: "")
        block("Dagbok, senaste 14 dagarna", page.diary, none: "Inga måltider skrivna.")
        if !page.symptomLine.isEmpty { y += 4; line("Det jag skrivit efter maten: " + page.symptomLine, 10.5, grey: 0.2) }

        let foot = SummaryPDF.attr(KostRules.planFooter + " " + Disclaimer.line, 10.5, grey: 0.15)
        if y + SummaryPDF.height(foot, width: w) + 16 > bottom { newPage() }
        y += 6; rule(at: y); y += 5
        y += text(foot, top: y)
        footer()
        ctx.endPDFPage(); ctx.closePDF()
        return out as Data
    }
}
