import AppKit
import CoreGraphics

// Draws the app icon (his pick "A", 30 Nov 2026): two halves of one heart that never touch — two people, one
// health — a white hand-drawn line on flat midnight blue #24356B. 24-point grid, one 1.9 stroke, round ends,
// no fill, opaque (TestFlight refuses transparency). The app icon is hand-drawn because Apple's licence does not
// allow SF Symbols in app icons; every icon INSIDE the app is an SF Symbol.
// Run from the repo:  swift Tools/make-icon.swift
let blue = CGColor(red: 0x24 / 255.0, green: 0x35 / 255.0, blue: 0x6B / 255.0, alpha: 1)
func heart(_ ctx: CGContext) {
    // The two halves stand 1.5 apart (measured between the edges of their strokes), so they read as two at every size.
    func half(_ dx: CGFloat, mirror: Bool) {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: (mirror ? 24 - x : x) + dx, y: y) }
        let p = CGMutablePath()
        p.move(to: pt(11.2, 19.2))
        p.addCurve(to: pt(4.2, 9.9), control1: pt(7.5, 16.4), control2: pt(4.2, 13.6))
        p.addCurve(to: pt(8.5, 5.4), control1: pt(4.2, 7.3), control2: pt(6.2, 5.4))
        p.addCurve(to: pt(11.2, 6.7), control1: pt(9.7, 5.4), control2: pt(10.6, 5.9))
        ctx.addPath(p); ctx.strokePath()
    }
    half(-0.9, mirror: false)
    half(0.9, mirror: true)
}
/// `tile`: the part of the canvas the coloured tile fills (1 = edge to edge, for iPhone; the Mac tile is smaller and rounded).
func draw(size: Int, tile: CGFloat, rounded: Bool, alpha: Bool) -> CGImage {
    let cs = CGColorSpaceCreateDeviceRGB()
    let info = alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: info)!
    let side = CGFloat(size) * tile, inset = (CGFloat(size) - side) / 2
    let rect = CGRect(x: inset, y: inset, width: side, height: side)
    ctx.setFillColor(blue)
    if rounded { ctx.addPath(CGPath(roundedRect: rect, cornerWidth: side * 0.2237, cornerHeight: side * 0.2237, transform: nil)); ctx.fillPath() } else { ctx.fill(rect) }
    let share: CGFloat = 0.66, s = side * share / 24, off = inset + (side - 24 * s) / 2
    ctx.translateBy(x: off, y: CGFloat(size) - off + s * 0.3)   // flip so the 24 grid reads top-down like an SVG; nudged to sit optically centred
    ctx.scaleBy(x: s, y: -s)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.setLineWidth(1.9); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    heart(ctx)
    return ctx.makeImage()!
}
let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
func write(_ img: CGImage, _ name: String) { try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name)) }
write(draw(size: 1024, tile: 1, rounded: false, alpha: false), "icon-1024.png")
for (name, px) in [("mac-16", 16), ("mac-16@2x", 32), ("mac-32", 32), ("mac-32@2x", 64), ("mac-128", 128), ("mac-128@2x", 256), ("mac-256", 256), ("mac-256@2x", 512), ("mac-512", 512), ("mac-512@2x", 1024)] {
    write(draw(size: px, tile: 0.805, rounded: true, alpha: true), name + ".png")
}
print("wrote icons to", dir.path)
