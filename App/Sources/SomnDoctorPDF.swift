import Foundation
import CoreGraphics
import CoreText
import HealthCore

/// "Visa för läkaren" (Sömn) as A4 pages: black and grey on white, the same blocks as the screen, as many pages as needed,
/// each with the person, the day and "sida N". Same drawing approach as `KostDoctorPDF`.
@MainActor
enum SomnDoctorPDF {
    static let pageWidth = SummaryPDF.pageWidth, pageHeight = SummaryPDF.pageHeight
    static let margin = SummaryPDF.margin

    /// The finished PDF, or nil when the system could not make one.
    static func make(_ page: SleepDoctorPage, person: String, today: String = Day.today) -> Data? {
        let w = pageWidth - 2 * margin
        let out = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        guard let consumer = CGDataConsumer(data: out),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle as String: "Sömn — för läkaren, \(person)", kCGPDFContextCreator as String: "AMS Health Mgt"] as CFDictionary) else { return nil }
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
            // A problem comes as one string with its "Provat:" lines under it.
            for l in lines { for part in l.components(separatedBy: "\n") { line(part) } }
        }

        newPage()
        line("Sömn — för läkaren", 18, bold: true, after: 2)
        line(person + " · " + today, 11, grey: 0.25, after: 4)
        rule(at: y); y += 6
        block("Sömn, senaste 30 nätterna" + (page.nights > 0 ? " · \(page.nights) nätter" : ""), page.summary, none: "Inga nätter från Garmin att visa.")
        block("Sömnproblem och vad jag provat", page.problems, none: "Inga sömnproblem inskrivna.")
        block("Snarkning och andning", page.snoring, none: "Inga anteckningar om snarkning.")
        block("Hjälpmedel och utredningar", page.aids, none: "Inga hjälpmedel inskrivna.")
        block("Läkemedel för sömn i bruk", page.medicines, none: "Inga läkemedel för sömn i bruk.")

        let foot = SummaryPDF.attr(SleepRules.footer + " " + Disclaimer.line, 10.5, grey: 0.15)
        if y + SummaryPDF.height(foot, width: w) + 16 > bottom { newPage() }
        y += 6; rule(at: y); y += 5
        y += text(foot, top: y)
        footer()
        ctx.endPDFPage(); ctx.closePDF()
        return out as Data
    }
}
