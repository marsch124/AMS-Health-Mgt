import SwiftUI
import HealthCore
#if os(macOS)
import AppKit
#else
import UIKit
#endif

// The pictures of "Så fungerar det": one picture of the real screen per part, day and night as two assets
// (`guide-<part>-light`, `guide-<part>-dark`), numbered circles drawn over it from GuideMarks.json, and the part's
// lines beside them. A missing picture shows a quiet frame. Format of GuideMarks.json: see Docs/GUIDE-PICTURES.md.

/// Where the numbered circles stand, read once from GuideMarks.json (empty until the picture helper fills it).
enum GuideCircles {
    struct Picture: Decodable {
        /// The picture's size in points; circle positions are in this frame.
        let size: [Double]
        /// [number, x, y] — number n is the circle that belongs to line n of the part.
        let marks: [[Double]]
        var natural: CGSize { CGSize(width: size.first ?? 0, height: size.count > 1 ? size[1] : 0) }
        func place(_ n: Int) -> CGPoint? { marks.first { $0.count == 3 && Int($0[0]) == n }.map { CGPoint(x: $0[1], y: $0[2]) } }
        var numbers: [Int] { marks.compactMap { $0.first.map(Int.init) } }
    }

    static let all: [String: Picture] = {
        guard let url = Bundle.main.url(forResource: "GuideMarks", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let read = try? JSONDecoder().decode([String: Picture].self, from: data) else { return [:] }
        return read
    }()

    static func circles(for key: String) -> Picture? { all[key].flatMap { $0.natural.width > 0 ? $0 : nil } }
}

enum GuideAssets {
    /// The asset for a part in the current look, or nil when the picture has not been added yet.
    static func name(_ part: Guide.Part, _ scheme: ColorScheme) -> String? {
        let n = part.pictureName + (scheme == .dark ? "-dark" : "-light")
        #if os(macOS)
        return NSImage(named: n) != nil ? n : nil
        #else
        return UIImage(named: n) != nil ? n : nil
        #endif
    }
}

extension Guide.Part {
    func tint(_ scheme: ColorScheme) -> Color { module.isEmpty ? Color.primary : Modules.module(module).ink(scheme) }
}

/// The numbered circle: black on day, white on night, with a thin ring so it shows on any picture.
struct GuideNumber: View {
    let n: Int
    var size: CGFloat = 20
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let dark = scheme == .dark
        Text(verbatim: String(n))
            .font(.footnote.weight(.bold))
            .foregroundStyle(dark ? Color.black : Color.white)
            .frame(width: size, height: size)
            .background(Circle().fill(dark ? Color.white : Color(white: 0.12)))
            .overlay(Circle().stroke(dark ? Color.black.opacity(0.55) : Color.white, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

/// The part's picture with its circles; a quiet frame when the asset is missing.
struct GuidePicture: View {
    let part: Guide.Part
    var fill = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Look.corner, style: .continuous)
        let circles = GuideCircles.circles(for: part.key)
        Group {
            if let asset = GuideAssets.name(part, scheme) {
                Image(asset).resizable().interpolation(.high)
                    .aspectRatio(circles.map { $0.natural.width / max($0.natural.height, 1) }, contentMode: .fit)
                    .overlay {
                        if let circles {
                            GeometryReader { g in
                                let scale = g.size.width / max(circles.natural.width, 1)
                                ForEach(circles.numbers, id: \.self) { n in
                                    if let p = circles.place(n) { GuideNumber(n: n, size: fill ? 26 : 20).position(x: p.x * scale, y: p.y * scale) }
                                }
                            }
                        }
                    }
            } else {
                // The picture helper adds the asset later; until then a calm frame says so.
                VStack(spacing: 6) {
                    Image(systemName: part.symbol).font(.title2)
                    Text("Bilden kommer").font(.footnote)
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 110)
                .background(Color.secondary.opacity(0.08))
            }
        }
        .frame(maxWidth: fill ? .infinity : 340)
        .clipShape(shape)
        .overlay(shape.stroke(Color.secondary.opacity(0.35), lineWidth: 1))
        .accessibilityHidden(true)
    }
}

/// A part's lines: the circle before a line that has one on the picture, otherwise a dot in the part's colour.
struct GuideLines: View {
    let part: Guide.Part
    var big = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let numbers = Set(GuideCircles.circles(for: part.key)?.numbers ?? [])
        VStack(alignment: .leading, spacing: big ? 8 : 6) {
            ForEach(Array(part.lines.enumerated()), id: \.offset) { i, line in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if numbers.contains(i + 1) { GuideNumber(n: i + 1, size: big ? 26 : 20) }
                    else { Circle().fill(part.tint(scheme)).frame(width: 6, height: 6).offset(y: -2).frame(width: big ? 26 : 20) }
                    Text(line).font(big ? .body : .subheadline).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}
