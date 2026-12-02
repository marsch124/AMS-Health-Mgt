import SwiftUI
import ImageIO
import UniformTypeIdentifiers
import CoreGraphics
import HealthCore
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

// 1.1 Hud (lane "foto") — picture plumbing with no UI: decode, scale, encode, read a stored file, and the invented
// sample pictures. Nothing here touches the main thread's state, so a view may call it from a detached task.

enum HudPix {
    /// Decodes picture bytes (JPEG/HEIC/PNG), applies the EXIF turn, and scales so the long side is at most `maxPixel`.
    static func decode(_ data: Data, maxPixel: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceThumbnailMaxPixelSize: maxPixel, kCGImageSourceShouldCacheImmediately: true]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }

    static func encode(_ image: CGImage, quality: Double = 0.85) -> Data? {
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(dest) ? out as Data : nil
    }

    /// Reads a picked file (security-scoped, coordinated: it may be in iCloud).
    static func readFile(_ url: URL) -> Data? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        var bytes: Data?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in bytes = try? Data(contentsOf: u) }
        return bytes
    }

    /// A stored photo as a picture; nil while the file is not here yet (iCloud is then asked to fetch it).
    static func load(file: String, home: URL, maxPixel: Int) -> CGImage? {
        if file.hasPrefix("sample/") { return sample(file) }
        let url = home.appendingPathComponent("Hudfoton").appendingPathComponent(file)
        guard FileManager.default.fileExists(atPath: url.path) else {
            try? FileManager.default.startDownloadingUbiquitousItem(at: url)
            return nil
        }
        var bytes: Data?
        var err: NSError?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &err) { u in bytes = try? Data(contentsOf: u) }
        guard let bytes else { return nil }
        return decode(bytes, maxPixel: maxPixel)
    }

    static func make(_ cg: CGImage) -> HudImage {
        #if canImport(UIKit)
        return UIImage(cgImage: cg)
        #else
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
        #endif
    }

    // MARK: Invented sample pictures (no real skin anywhere)

    private struct LCG {
        var s: UInt64
        mutating func next() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double(s >> 33) / Double(1 << 31) }
    }

    /// "sample/mark-a.jpg" … "mark-d", "flare": a soft brown slightly irregular oval on a warm skin-tone background with faint
    /// texture; mark-b a little larger than mark-a with one uneven edge; "flare" a reddish dry patch.
    static func sample(_ file: String) -> CGImage? {
        let name = ((file as NSString).lastPathComponent as NSString).deletingPathExtension
        let size = 1200
        guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let space = CGColorSpaceCreateDeviceRGB()
        func color(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor { CGColor(colorSpace: space, components: [r, g, b, a])! }
        let S = CGFloat(size)

        // Warm skin tone, a gentle light fall-off.
        if let g = CGGradient(colorsSpace: space, colors: [color(0.91, 0.73, 0.60), color(0.84, 0.64, 0.50)] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: S), end: CGPoint(x: S, y: 0), options: [])
        }
        var rng = LCG(s: 7 + UInt64(name.unicodeScalars.reduce(0) { $0 + Int($1.value) }))
        for _ in 0..<2600 {   // faint pores and texture
            let x = rng.next() * Double(S), y = rng.next() * Double(S), r = 0.8 + rng.next() * 2.2
            ctx.setFillColor(rng.next() < 0.5 ? color(0.55, 0.38, 0.28, 0.07) : color(1, 0.92, 0.84, 0.07))
            ctx.fillEllipse(in: CGRect(x: x, y: y, width: r, height: r))
        }

        let c = CGPoint(x: S * 0.5, y: S * 0.5)
        func blob(radius: Double, bump: Double, bumpAt: Double, phase: Double, sx: Double, sy: Double) -> CGPath {
            let p = CGMutablePath()
            let n = 96
            for i in 0...n {
                let t = Double(i) / Double(n) * 2 * .pi
                var r = radius * (1 + 0.05 * sin(2 * t + phase) + 0.04 * sin(3 * t + phase * 1.7) + 0.02 * sin(5 * t + phase * 0.6))
                let d = atan2(sin(t - bumpAt), cos(t - bumpAt))
                r += radius * bump * exp(-d * d / 0.12)
                let pt = CGPoint(x: c.x + CGFloat(r * cos(t) * sx), y: c.y + CGFloat(r * sin(t) * sy))
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
            return p
        }

        switch name {
        case "flare":
            // A reddish dry patch: soft red edge, paler flaky middle, a few light flakes.
            let patch = blob(radius: 330, bump: 0.10, bumpAt: 0.8, phase: 1.3, sx: 1.1, sy: 0.85)
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 60, color: color(0.78, 0.25, 0.22, 0.55))
            ctx.setFillColor(color(0.80, 0.36, 0.31, 0.62)); ctx.addPath(patch); ctx.fillPath()
            ctx.restoreGState()
            ctx.setFillColor(color(0.86, 0.50, 0.44, 0.45)); ctx.addPath(blob(radius: 230, bump: 0.05, bumpAt: 2, phase: 0.4, sx: 1.1, sy: 0.85)); ctx.fillPath()
            for _ in 0..<420 {
                let a = rng.next() * 2 * .pi, d = sqrt(rng.next()) * 300
                let x = Double(c.x) + cos(a) * d * 1.05, y = Double(c.y) + sin(a) * d * 0.8, w = 3 + rng.next() * 9
                ctx.setFillColor(color(0.97, 0.88, 0.82, 0.55)); ctx.fillEllipse(in: CGRect(x: x, y: y, width: w, height: w * 0.6))
            }
        default:
            // The mole. Variants by name; "b" is a little larger with one uneven edge.
            let v: (r: Double, bump: Double, at: Double, phase: Double, dark: Double)
            switch name {
            case "mark-b": v = (158, 0.20, 0.9, 2.1, 0.40)
            case "mark-c": v = (118, 0.0, 0, 0.7, 0.46)
            case "mark-d": v = (96, 0.05, 3.9, 3.3, 0.52)
            default: v = (140, 0.0, 0, 0.3, 0.42)     // mark-a
            }
            let path = blob(radius: v.r, bump: v.bump, bumpAt: v.at, phase: v.phase, sx: 1.12, sy: 0.92)
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 26, color: color(0.30, 0.17, 0.10, 0.45))
            ctx.setFillColor(color(v.dark * 1.45, v.dark * 0.85, v.dark * 0.55)); ctx.addPath(path); ctx.fillPath()
            ctx.restoreGState()
            // A slightly lighter, softer middle so it does not look flat.
            ctx.setFillColor(color(v.dark * 1.7, v.dark * 1.05, v.dark * 0.72, 0.55))
            ctx.addPath(blob(radius: v.r * 0.55, bump: 0, bumpAt: 0, phase: v.phase + 1, sx: 1.1, sy: 0.9)); ctx.fillPath()
        }
        return ctx.makeImage()
    }
}

extension Image {
    init(hud image: HudImage) {
        #if canImport(UIKit)
        self.init(uiImage: image)
        #else
        self.init(nsImage: image)
        #endif
    }
}
