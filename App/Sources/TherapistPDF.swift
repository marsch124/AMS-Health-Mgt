import Foundation
import CoreGraphics
import CoreText
import HealthCore
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// "Visa för behandlaren" as ONE clean A4 page: black and grey on white, the pain line over 12 months and the last five
/// treatments, as written. Same drawing approach as `SummaryPDF`.
enum TherapistPDF {
    static let pageWidth = SummaryPDF.pageWidth, pageHeight = SummaryPDF.pageHeight
    static let margin = SummaryPDF.margin
    private static let months = ["jan", "feb", "mar", "apr", "maj", "jun", "jul", "aug", "sep", "okt", "nov", "dec"]

    /// The finished PDF, or nil when the system could not make one.
    static func make(data: KroppsvardTherapistData, person: String, today: String = Day.today) -> Data? {
        let w = pageWidth - 2 * margin
        let out = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        guard let consumer = CGDataConsumer(data: out),
              let ctx = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle as String: "Kroppsvård — för behandlaren, \(person)", kCGPDFContextCreator as String: "AMS Health Mgt"] as CFDictionary) else { return nil }
        ctx.beginPDFPage(nil)
        ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(box)
        func text(_ t: NSAttributedString, x: CGFloat = margin, width: CGFloat = w, top y: CGFloat) -> CGFloat {
            let h = SummaryPDF.height(t, width: width)
            let frame = CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(t), CFRange(location: 0, length: 0),
                                                 CGPath(rect: CGRect(x: x, y: pageHeight - y - h, width: width, height: h), transform: nil), nil)
            CTFrameDraw(frame, ctx)
            return h
        }
        func rule(at y: CGFloat) {
            ctx.setStrokeColor(CGColor(gray: 0, alpha: 1)); ctx.setLineWidth(1)
            ctx.move(to: CGPoint(x: margin, y: pageHeight - y)); ctx.addLine(to: CGPoint(x: pageWidth - margin, y: pageHeight - y)); ctx.strokePath()
        }
        var y = margin
        y += text(SummaryPDF.attr(person, 16, bold: true), top: y)
        y += text(SummaryPDF.attr("Kroppsvård — för behandlaren", 12.5, bold: true), top: y)
        y += text(SummaryPDF.attr("Gjord \(today)", 11, grey: 0.25), top: y) + 4
        rule(at: y); y += 12

        // The pain line, 12 months, 0–10.
        y += text(SummaryPDF.attr("Smärta senaste 12 månaderna", 12.5, bold: true), top: y) + 4
        let plotX = margin + 24, plotW = w - 30, plotH: CGFloat = 150
        let plotTop = y + 6
        func yy(_ v: Int) -> CGFloat { plotTop + plotH * (1 - CGFloat(v) / 10) }
        if data.points.isEmpty {
            y += text(SummaryPDF.attr("Ingen smärta inskriven senaste 12 månaderna.", 11), top: y) + 6
        } else {
            let end = Day.date(today) ?? Date(), start = Day.date(Day.adding(today, years: -1) ?? today) ?? end.addingTimeInterval(-365 * 86400)
            let span = max(1, end.timeIntervalSince(start))
            func xx(_ d: Date) -> CGFloat { plotX + plotW * CGFloat(min(1, max(0, d.timeIntervalSince(start) / span))) }
            ctx.setLineWidth(0.5)
            for v in [0, 5, 10] {
                ctx.setStrokeColor(CGColor(gray: v == 0 ? 0 : 0.75, alpha: 1))
                ctx.move(to: CGPoint(x: plotX, y: pageHeight - yy(v))); ctx.addLine(to: CGPoint(x: plotX + plotW, y: pageHeight - yy(v))); ctx.strokePath()
                _ = text(SummaryPDF.attr("\(v)", 10, grey: 0.25, align: .right), x: margin, width: 20, top: yy(v) - 6)
            }
            // Month ticks and labels.
            var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "UTC") ?? .current
            var d = cal.date(from: cal.dateComponents([.year, .month], from: start)).flatMap { cal.date(byAdding: .month, value: 1, to: $0) } ?? start
            while d <= end {
                let x = xx(d)
                ctx.setStrokeColor(CGColor(gray: 0, alpha: 1))
                ctx.move(to: CGPoint(x: x, y: pageHeight - yy(0))); ctx.addLine(to: CGPoint(x: x, y: pageHeight - yy(0) - 3)); ctx.strokePath()
                let m = cal.component(.month, from: d)
                _ = text(SummaryPDF.attr(months[m - 1], 10, grey: 0.25, align: .center), x: x - 14, width: 28, top: yy(0) + 4)
                d = cal.date(byAdding: .month, value: 1, to: d) ?? end.addingTimeInterval(1)
            }
            let pts: [CGPoint] = data.points.compactMap { p in Day.date(p.day).map { CGPoint(x: xx($0), y: pageHeight - yy(p.pain)) } }
            ctx.setStrokeColor(CGColor(gray: 0, alpha: 1)); ctx.setLineWidth(1.2)
            if let f = pts.first { ctx.move(to: f); pts.dropFirst().forEach { ctx.addLine(to: $0) }; ctx.strokePath() }
            ctx.setFillColor(CGColor(gray: 0, alpha: 1))
            for p in pts { ctx.fillEllipse(in: CGRect(x: p.x - 2.5, y: p.y - 2.5, width: 5, height: 5)) }
            y = yy(0) + 20
        }
        y += text(SummaryPDF.attr("0–10, som personen själv känner det", 11, grey: 0.25), top: y) + 12

        // The last five treatments.
        y += text(SummaryPDF.attr("Senaste fem behandlingarna", 12.5, bold: true), top: y) + 4
        if data.lastFive.isEmpty { y += text(SummaryPDF.attr("Inga behandlingar inskrivna.", 11), top: y) }
        for v in data.lastFive {
            for line in lines(v) {
                let t = NSMutableAttributedString(attributedString: SummaryPDF.attr(line.0, 11, bold: line.1, grey: line.1 ? 0 : 0.2))
                y += text(t, top: y) + 1
            }
            y += 7
        }

        // Footer.
        let foot = SummaryPDF.attr(Disclaimer.line, 11, grey: 0.15)
        let fh = SummaryPDF.height(foot, width: w)
        let fy = pageHeight - margin - fh - 8
        rule(at: fy)
        _ = text(foot, top: fy + 5)
        ctx.endPDFPage(); ctx.closePDF()
        return out as Data
    }

    /// What one treatment prints: (text, bold). First line: day, kind, who. Then zones, pain, and what was done.
    static func lines(_ v: TimelineEntry) -> [(String, Bool)] {
        let head = [v.day, VisitKind.of(v.kind).word, v.contact].filter { !$0.isEmpty }.joined(separator: " · ")
        var out: [(String, Bool)] = [(head, true)]
        let facts = [v.bodyZones.isEmpty ? "" : BodyZone.words(v.bodyZones), KroppsvardRules.painText(v).isEmpty ? "" : "Smärta " + KroppsvardRules.painText(v)]
            .filter { !$0.isEmpty }.joined(separator: " · ")
        if !facts.isEmpty { out.append((facts, false)) }
        let done = [v.title, RichNote.plain(v.text)].filter { !$0.isEmpty }.joined(separator: ": ")
        if !done.isEmpty { out.append((done, false)) }
        return out
    }

    /// Opens the system's print dialog (Mac: also "Spara som PDF"). true = it opened.
    @MainActor static func print(_ data: Data, jobName: String) -> Bool { SummaryPDF.print(data, jobName: jobName) }
}
