import SwiftUI
import CoreGraphics
import HealthCore

// 1.2 Kost (lane "foto") — picture plumbing for meal photos, and the invented sample plates drawn in code.
// Reuses HudPix for decode/encode/readFile/make; only the folder and the sample drawings differ.

enum KostPix {
    static func folder(home: URL) -> URL { home.appendingPathComponent("Kostfoton") }

    /// A stored meal photo as a picture; nil while the file is not here yet (iCloud is then asked to fetch it).
    static func load(file: String, home: URL, maxPixel: Int) -> CGImage? {
        if file.hasPrefix("sample/") { return sample(file) }
        let url = folder(home: home).appendingPathComponent(file)
        guard FileManager.default.fileExists(atPath: url.path) else {
            try? FileManager.default.startDownloadingUbiquitousItem(at: url)
            return nil
        }
        var bytes: Data?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in bytes = try? Data(contentsOf: u) }
        guard let bytes else { return nil }
        return HudPix.decode(bytes, maxPixel: maxPixel)
    }

    private struct LCG {
        var s: UInt64
        mutating func next() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double(s >> 33) / Double(1 << 31) }
    }

    /// "sample/plate-a.jpg" (greens, egg, potatoes), "plate-b" (porridge with berries), "plate-c" (a glass and a biscuit):
    /// invented, flat colours on a light table, a white plate seen from above.
    static func sample(_ file: String) -> CGImage? {
        let name = ((file as NSString).lastPathComponent as NSString).deletingPathExtension
        let size = 1200
        guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let space = CGColorSpaceCreateDeviceRGB()
        func color(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor { CGColor(colorSpace: space, components: [r, g, b, a])! }
        let S = CGFloat(size)
        let c = CGPoint(x: S / 2, y: S / 2)
        var rng = LCG(s: 11 + UInt64(name.unicodeScalars.reduce(0) { $0 + Int($1.value) }))

        // Table: a calm light wood, faint grain.
        ctx.setFillColor(color(0.86, 0.78, 0.66)); ctx.fill(CGRect(x: 0, y: 0, width: S, height: S))
        for i in 0..<60 {
            ctx.setFillColor(color(0.70, 0.60, 0.48, 0.07))
            ctx.fill(CGRect(x: 0, y: CGFloat(i) * S / 60 + CGFloat(rng.next() * 8), width: S, height: 2 + CGFloat(rng.next() * 3)))
        }
        func disc(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ col: CGColor, shadow: Bool = false) {
            ctx.saveGState()
            if shadow { ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: color(0, 0, 0, 0.28)) }
            ctx.setFillColor(col); ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            ctx.restoreGState()
        }
        func plate(_ r: CGFloat) {
            disc(c.x, c.y, r, color(0.97, 0.97, 0.95), shadow: true)
            disc(c.x, c.y, r * 0.78, color(0.93, 0.93, 0.91))
        }

        switch name {
        case "plate-b":
            // A bowl of porridge with berries and a few seeds.
            disc(c.x, c.y, 430, color(0.30, 0.45, 0.62), shadow: true)
            disc(c.x, c.y, 380, color(0.93, 0.89, 0.80))
            disc(c.x, c.y, 330, color(0.88, 0.80, 0.66))
            for _ in 0..<26 {
                let a = rng.next() * 2 * .pi, d = sqrt(rng.next()) * 250
                disc(c.x + CGFloat(cos(a) * d), c.y + CGFloat(sin(a) * d), 24 + CGFloat(rng.next() * 12), color(0.45, 0.16, 0.30))
            }
            for _ in 0..<40 {
                let a = rng.next() * 2 * .pi, d = sqrt(rng.next()) * 280
                disc(c.x + CGFloat(cos(a) * d), c.y + CGFloat(sin(a) * d), 6, color(0.55, 0.42, 0.28))
            }
        case "plate-c":
            // A glass of water seen from above and a plain biscuit on a small plate.
            disc(c.x - 250, c.y + 60, 170, color(0.97, 0.97, 0.95), shadow: true)
            disc(c.x - 250, c.y + 60, 105, color(0.84, 0.66, 0.40))
            for _ in 0..<30 { disc(c.x - 250 + CGFloat((rng.next() - 0.5) * 180), c.y + 60 + CGFloat((rng.next() - 0.5) * 180), 4, color(0.62, 0.44, 0.24)) }
            disc(c.x + 250, c.y - 60, 150, color(0.78, 0.88, 0.95, 0.9), shadow: true)
            disc(c.x + 250, c.y - 60, 115, color(0.88, 0.94, 0.98, 0.85))
            disc(c.x + 220, c.y - 30, 30, color(1, 1, 1, 0.55))
        default:
            // plate-a: greens, a halved egg, three potatoes.
            plate(440)
            for _ in 0..<70 {
                let a = rng.next() * 2 * .pi, d = sqrt(rng.next()) * 150
                disc(c.x - 130 + CGFloat(cos(a) * d), c.y + 90 + CGFloat(sin(a) * d), 26 + CGFloat(rng.next() * 16),
                     color(0.25 + rng.next() * 0.12, 0.55 + rng.next() * 0.15, 0.25))
            }
            disc(c.x + 140, c.y + 120, 78, color(0.98, 0.97, 0.92)); disc(c.x + 140, c.y + 120, 38, color(0.97, 0.76, 0.22))
            disc(c.x + 90, c.y - 130, 62, color(0.88, 0.72, 0.42)); disc(c.x + 190, c.y - 90, 54, color(0.86, 0.69, 0.40)); disc(c.x + 20, c.y - 190, 50, color(0.89, 0.74, 0.45))
            for _ in 0..<14 { disc(c.x + 90 + CGFloat((rng.next() - 0.5) * 250), c.y - 130 + CGFloat((rng.next() - 0.5) * 150), 4, color(0.30, 0.50, 0.25)) }
        }
        return ctx.makeImage()
    }
}
