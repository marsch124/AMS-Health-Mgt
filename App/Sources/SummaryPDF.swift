import Foundation
import CoreGraphics
import CoreText
import HealthCore
#if os(iOS)
import UIKit
#else
import AppKit
import PDFKit
#endif

/// Draws a `Summary` as A4: black on white, nothing under 11 pt, the same header on EVERY page (full name and
/// personnummer, or a blank to fill in by hand), the date printed, "sida 1 (1)", the statement that this is the
/// patient's own page, and the disclaimer at the foot. ONE page when it fits, else more. Pure drawing —
/// what is on the page comes from `Summary` in the core, where it is tested.
enum SummaryPDF {
    static let pageWidth: CGFloat = 595.28, pageHeight: CGFloat = 841.89
    static let margin: CGFloat = 40
    static let body: CGFloat = 11

    private struct Block {
        var text: NSAttributedString
        var before: CGFloat
        var keepWithNext = false
        var height: CGFloat = 0
    }

    static func font(_ size: CGFloat, bold: Bool = false) -> CTFont {
        CTFontCreateWithName((bold ? "Helvetica-Bold" : "Helvetica") as CFString, size, nil)
    }
    static func attr(_ s: String, _ size: CGFloat, bold: Bool = false, grey: CGFloat = 0, align: CTTextAlignment = .left) -> NSAttributedString {
        var a = align
        let style = withUnsafeMutablePointer(to: &a) { p -> CTParagraphStyle in
            var setting = CTParagraphStyleSetting(spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size, value: p)
            return CTParagraphStyleCreate(&setting, 1)
        }
        return NSAttributedString(string: s, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font(size, bold: bold),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: grey, alpha: 1),
            NSAttributedString.Key(kCTParagraphStyleAttributeName as String): style,
        ])
    }

    static func height(_ s: NSAttributedString, width: CGFloat) -> CGFloat {
        let fs = CTFramesetterCreateWithAttributedString(s)
        return ceil(CTFramesetterSuggestFrameSizeWithConstraints(fs, CFRange(location: 0, length: 0), nil, CGSize(width: width, height: .greatestFiniteMagnitude), nil).height)
    }

    /// true when the whole text fits on one line of the page.
    private static func oneLine(_ s: NSAttributedString) -> Bool {
        CTLineGetTypographicBounds(CTLineCreateWithAttributedString(s), nil, nil, nil) <= Double(pageWidth - 2 * margin)
    }

    private static func blocks(for s: Summary) -> [Block] {
        var out: [Block] = []
        let w = pageWidth - 2 * margin
        func add(_ t: NSAttributedString, before: CGFloat, keep: Bool = false) { out.append(Block(text: t, before: before, keepWithNext: keep, height: height(t, width: w))) }
        for sec in s.sections {
            add(attr(sec.title, 12.5, bold: true), before: 8, keep: true)
            if sec.lines.isEmpty { add(attr(sec.emptyNote, body), before: 3) }
            for l in sec.lines {
                let one = NSMutableAttributedString(attributedString: attr(l.text, body, bold: true))
                one.append(attr("  " + l.detail, body, grey: 0.25))
                if oneLine(one) { add(one, before: 3) } else {
                    add(attr(l.text, body, bold: true), before: 3, keep: true)
                    add(attr(l.detail, body, grey: 0.25), before: 0)
                }
            }
        }
        if s.showsHeredity { add(attr(Summary.heredityLine, body, bold: true), before: 10) }
        return out
    }

    /// The finished PDF, or nil when the system could not make one.
    static func data(for s: Summary) -> Data? {
        let w = pageWidth - 2 * margin
        let flow = blocks(for: s)
        // Header and footer are the same on every page, so measure them once.
        let header1 = attr(s.headerLine, 13, bold: true)
        let header2 = attr([s.ageLine, "utskrivet \(s.printedOn)"].filter { !$0.isEmpty }.joined(separator: " · "), body)
        let header3 = attr(Summary.statement, body, bold: true)
        let disclaimer = attr(Disclaimer.line, body, grey: 0.15)
        let headerH = height(header1, width: w) + height(header2, width: w) + height(header3, width: w) + 10
        let footerH = height(disclaimer, width: w) + 20
        let top = margin + headerH + 8, bottom = pageHeight - margin - footerH
        // Pages: a block never splits; a heading stays with what follows.
        var pages: [[(Block, CGFloat)]] = [[]]
        var y = top
        var i = 0
        while i < flow.count {
            var group = [flow[i]]
            while group.last!.keepWithNext, i + group.count < flow.count { group.append(flow[i + group.count]) }
            let need = group.enumerated().reduce(CGFloat(0)) { $0 + ($1.offset == 0 && pages[pages.count - 1].isEmpty ? 0 : $1.element.before) + $1.element.height }
            if y + need > bottom, !pages[pages.count - 1].isEmpty { pages.append([]); y = top }
            for (n, b) in group.enumerated() {
                let gap = pages[pages.count - 1].isEmpty ? 0 : b.before
                y += gap
                pages[pages.count - 1].append((b, y))
                y += b.height
                _ = n
            }
            i += group.count
        }
        let total = pages.count
        let out = NSMutableData()
        var box = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        guard let consumer = CGDataConsumer(data: out), let ctx = CGContext(consumer: consumer, mediaBox: &box, [kCGPDFContextTitle as String: "Sammanställning \(s.fullName)", kCGPDFContextCreator as String: "AMS Health Mgt"] as CFDictionary) else { return nil }
        for (n, page) in pages.enumerated() {
            ctx.beginPDFPage(nil)
            ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(box)
            func draw(_ t: NSAttributedString, atTop y: CGFloat) {
                let h = height(t, width: w)
                let frame = CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(t), CFRange(location: 0, length: 0),
                                                     CGPath(rect: CGRect(x: margin, y: pageHeight - y - h, width: w, height: h), transform: nil), nil)
                CTFrameDraw(frame, ctx)
            }
            var hy = margin
            draw(header1, atTop: hy); hy += height(header1, width: w)
            draw(header2, atTop: hy); hy += height(header2, width: w)
            draw(header3, atTop: hy); hy += height(header3, width: w) + 4
            ctx.setStrokeColor(CGColor(gray: 0, alpha: 1)); ctx.setLineWidth(1)
            ctx.move(to: CGPoint(x: margin, y: pageHeight - hy)); ctx.addLine(to: CGPoint(x: pageWidth - margin, y: pageHeight - hy)); ctx.strokePath()
            for (b, by) in page { draw(b.text, atTop: by) }
            let fy = pageHeight - margin - footerH + 6
            ctx.move(to: CGPoint(x: margin, y: pageHeight - fy)); ctx.addLine(to: CGPoint(x: pageWidth - margin, y: pageHeight - fy)); ctx.strokePath()
            draw(disclaimer, atTop: fy + 4)
            draw(attr(Summary.pageLabel(n + 1, of: total), body, align: .right), atTop: fy + 4 + height(disclaimer, width: w) + 2)
            ctx.endPDFPage()
        }
        ctx.closePDF()
        return out as Data
    }

    /// The PDF as a file to share (for a message to the clinic in 1177). The caller removes it when done.
    static func file(for s: Summary) -> URL? {
        guard let d = data(for: s) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(s.fileTitle) \(s.fullName) \(s.printedOn).pdf".replacingOccurrences(of: "/", with: "-"))
        do { try d.write(to: url, options: .completeFileProtection); return url } catch { return nil }
    }

    /// Opens the system's print dialog. true = it opened.
    @MainActor static func print(_ data: Data, jobName: String) -> Bool {
        #if os(iOS)
        guard UIPrintInteractionController.canPrint(data) else { return false }
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .general; info.jobName = jobName
        let c = UIPrintInteractionController.shared
        c.printInfo = info; c.printingItem = data
        c.present(animated: true, completionHandler: nil)
        return true
        #else
        guard let doc = PDFDocument(data: data) else { return false }
        let info = NSPrintInfo.shared.copy() as? NSPrintInfo ?? NSPrintInfo.shared
        info.paperSize = NSSize(width: pageWidth, height: pageHeight)
        guard let op = doc.printOperation(for: info, scalingMode: .pageScaleNone, autoRotate: true) else { return false }
        op.jobTitle = jobName
        op.showsPrintPanel = true
        op.run()
        return true
        #endif
    }
}
