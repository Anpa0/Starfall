import SwiftUI

/// Skydive's vector mark, taken verbatim from `SkydiveMark.svg` inside the
/// installed Skydive.app bundle (reference/shots/skydive-orb/marks/).
/// Two subpaths in one 809 x 809 viewBox (origin 107,108):
///   1. the cloud outline (scalloped lobes)
///   2. the cursor glyph (the rounded dark pod / pointer)
/// Rendered with our own theme gradients; the paths are identical to the
/// original artwork so the silhouette matches exactly.
enum SkydiveMark {
    static let viewBox = CGRect(x: 107, y: 108, width: 809, height: 809)

    /// Bounding box of the cursor glyph inside the same coordinate space.
    static let glyphBox = CGRect(x: 374, y: 369, width: 314, height: 328)

    static let cloudPathData = """
    M 603.735230 168.269149 C 672.363228 149.957148 748.612213 167.718147 802.444214 221.551147 C 856.279213 275.387146 874.038258 351.640144 855.726258 420.262146 L 855.726227 420.270050 C 905.904228 470.543049 928.643240 545.455070 908.939240 618.997070 C 889.237240 692.535072 832.083229 746.043070 763.494232 764.497070 L 763.494385 764.497162 C 745.042385 833.084160 691.538338 890.238155 617.996338 909.940155 C 544.460335 929.644155 469.542359 906.897155 419.266358 856.729156 L 419.266205 856.729126 C 350.638207 875.041126 274.389210 857.280098 220.555210 803.449096 C 166.722210 749.613098 148.959221 673.358146 167.272221 604.736145 L 167.272175 604.736114 C 117.097176 554.459114 94.357271 479.549080 114.060171 406.007080 C 133.763170 332.469078 190.920181 278.961080 259.506180 260.507080 L 259.506180 260.507110 C 277.959179 191.922111 331.461174 134.765120 405.005173 115.062121 C 478.547173 95.354721 553.457169 118.099125 603.735169 168.269123 L 603.735230 168.269149 Z
    """

    static let glyphPathData = """
    M 429.5771 379.5852 C 401.7487 369.9846 375.3365 397.6320 384.5028 426.7572 L 458.5244 661.5854 C 468.7099 693.8658 511.4596 696.2841 524.9139 665.3437 L 566.3625 569.9222 L 657.5217 526.5472 C 687.0926 512.4712 684.7969 467.7263 653.9500 457.0638 L 429.5771 379.5852 Z
    """

    static func cloud(in rect: CGRect) -> Path {
        fit(parseSVGPath(cloudPathData), from: viewBox, to: rect)
    }

    static func glyph(in rect: CGRect) -> Path {
        fit(parseSVGPath(glyphPathData), from: glyphBox, to: rect)
    }

    /// Aspect-fit `path` from `source` box into `target` rect (centred).
    private static func fit(_ path: Path, from source: CGRect, to target: CGRect) -> Path {
        let scale = min(target.width / source.width, target.height / source.height)
        let dx = target.midX - source.midX * scale
        let dy = target.midY - source.midY * scale
        // CoreGraphics applies concatenated transforms left to right for row
        // vectors: scale first, then translate -> p' = p * scale + (dx, dy).
        let t = CGAffineTransform(scaleX: scale, y: scale).translatedBy(x: dx, y: dy)
        return path.applying(t)
    }
}

struct SkydiveCloudShape: Shape {
    func path(in rect: CGRect) -> Path { SkydiveMark.cloud(in: rect) }
}

struct SkydiveGlyphShape: Shape {
    func path(in rect: CGRect) -> Path { SkydiveMark.glyph(in: rect) }
}

/// Minimal SVG path reader for the subset used by SkydiveMark.svg: M, L, C, Z.
private struct SVGPathReader {
    let chars: [Character]
    var i = 0

    init(_ d: String) { chars = Array(d) }

    mutating func skipSeparators() {
        while i < chars.count {
            let c = chars[i]
            if c == " " || c == "," || c == "\n" || c == "\t" || c == "\r" { i += 1 } else { break }
        }
    }

    mutating func number() -> CGFloat? {
        skipSeparators()
        guard i < chars.count else { return nil }
        var s = ""
        if chars[i] == "-" || chars[i] == "+" { s.append(chars[i]); i += 1 }
        var seenDot = false
        while i < chars.count {
            let c = chars[i]
            if c.isNumber {
                s.append(c); i += 1
            } else if c == "." && !seenDot {
                seenDot = true; s.append(c); i += 1
            } else if c == "e" || c == "E" {
                s.append(c); i += 1
            } else {
                break
            }
        }
        guard let v = Double(s) else { return nil }
        return CGFloat(v)
    }
}

private func parseSVGPath(_ d: String) -> Path {
    var r = SVGPathReader(d)
    var path = Path()
    var current = CGPoint.zero
    var subpathStart = CGPoint.zero
    var cmd: Character = "M"

    while true {
        r.skipSeparators()
        if r.i >= r.chars.count { break }
        if r.chars[r.i].isLetter {
            cmd = r.chars[r.i]
            r.i += 1
        }
        switch cmd {
        case "M":
            guard let x = r.number(), let y = r.number() else { return path }
            current = CGPoint(x: x, y: y)
            subpathStart = current
            path.move(to: current)
            cmd = "L"
        case "L":
            guard let x = r.number(), let y = r.number() else { return path }
            current = CGPoint(x: x, y: y)
            path.addLine(to: current)
        case "C":
            guard let x1 = r.number(), let y1 = r.number(),
                  let x2 = r.number(), let y2 = r.number(),
                  let x = r.number(), let y = r.number() else { return path }
            path.addCurve(
                to: CGPoint(x: x, y: y),
                control1: CGPoint(x: x1, y: y1),
                control2: CGPoint(x: x2, y: y2)
            )
            current = CGPoint(x: x, y: y)
        case "Z", "z":
            path.closeSubpath()
            current = subpathStart
        default:
            return path
        }
    }
    return path
}
