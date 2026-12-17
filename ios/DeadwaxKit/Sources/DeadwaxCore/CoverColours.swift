import Foundation

/// The drawings' colours (notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)"), the prototype's as written
/// (index.html:306-345, :402): three colours from the cover - drawn at 64 x 64, its pixels sorted by hue, the three
/// strongest hues that stand apart, each lifted to read on the dark page, a grey cover giving greys - and the palettes,
/// Purple, Rainbow and Ember. With no cover, Purple's three (ruled). 0-255 RGB, unrounded where the prototype is.
public enum CoverColours {
    public typealias RGB = SIMD3<Double>
    /// The cosine palettes: Purple, Rainbow, Ember (`PALS`); the three-stop triples across a drawing (`TRIPLES`).
    static let palettes: [[RGB]] = [[[0.56, 0.36, 0.72], [0.44, 0.36, 0.28], [1.0, 0.8, 0.6], [0.78, 0.18, 0.52]],
                                    [[0.5, 0.5, 0.5], [0.5, 0.5, 0.5], [1, 1, 1], [0.0, 0.33, 0.67]],
                                    [[0.60, 0.36, 0.26], [0.40, 0.34, 0.26], [1.0, 0.9, 0.7], [0.02, 0.12, 0.30]]]
    public static let purple: [RGB] = [[124, 58, 237], [192, 132, 252], [240, 171, 252]]
    public static let ember: [RGB] = [[220, 38, 38], [249, 115, 22], [252, 211, 77]]

    /// `pal(t, which)` for Purple (0), Rainbow (1) and Ember (2): each channel rounded, as the prototype's.
    public static func palette(_ t: Double, _ which: Int) -> RGB {
        let v = cosine(t, which)
        return RGB(JSMath.round(255 * unit(v.x)), JSMath.round(255 * unit(v.y)), JSMath.round(255 * unit(v.z)))
    }

    /// (V4b) `palRGB(t, which)` (index.html:667-670), the Mandala's and the Burst's: Cover's blend, else the palette
    /// unrounded - 0 to 1.
    public static func palRGB(_ t: Double, _ which: VisualOptions.Colour, _ three: [RGB]) -> RGB {
        guard which != .cover else { return mix(t, three) / 255 }   // and no array made a frame (VisualReaderAllocationTests)
        let v = cosine(t, which == .purple ? 0 : which == .rainbow ? 1 : 2)
        return RGB(unit(v.x), unit(v.y), unit(v.z))
    }

    static func cosine(_ t: Double, _ i: Int) -> RGB { let p = palettes[i]; return p[0] + p[1] * RGB(cos(2 * .pi * (p[2].x * t + p[3].x)), cos(2 * .pi * (p[2].y * t + p[3].y)), cos(2 * .pi * (p[2].z * t + p[3].z))) }

    /// `coverMix(t)`: round the three, each eased into the next.
    public static func mix(_ t: Double, _ three: [RGB]) -> RGB {
        let u = (t - t.rounded(.down)) * 3, i = Int(u.rounded(.down)) % 3, f = u - u.rounded(.down), k = f * f * (3 - 2 * f)
        return three[i] + (three[(i + 1) % 3] - three[i]) * k
    }

    /// `readCover`: the three colours of a 64 x 64 RGBA picture.
    public static func of(_ px: [UInt8]) -> [RGB] {
        let n = 24, tau = 2 * Double.pi
        var w = [Double](repeating: 0, count: n), x = w, y = w, s = w, l = w, all = 0.0
        for i in Swift.stride(from: 0, to: px.count - 3, by: 4) {
            let (h, sat, light) = hsl(Double(px[i]), Double(px[i + 1]), Double(px[i + 2])), chroma = sat * (1 - abs(2 * light - 1))
            if light < 0.06 { continue }
            let weight = pow(chroma, 1.5), b = Swift.min(n - 1, Int((h * Double(n)).rounded(.down)))
            (w[b], x[b], y[b]) = (w[b] + weight, x[b] + cos(h * tau) * weight, y[b] + sin(h * tau) * weight)
            (s[b], l[b], all) = (s[b] + sat * weight, l[b] + light * weight, all + weight)
        }
        if all / Double(px.count / 4) < 0.004 { return [[232, 232, 238], [150, 150, 168], [255, 255, 255]] }
        // JS's sort is stable: the heaviest first, ties in hue order
        let order = (0..<n).sorted { w[$0] > w[$1] || (w[$0] == w[$1] && $0 < $1) }
        var picked: [Int] = []
        for b in order {
            if picked.count == 3 || w[b] < 0.06 * w[order[0]] { break }
            if picked.allSatisfy({ Swift.min(abs($0 - b), n - abs($0 - b)) >= 3 }) { picked.append(b) }
        }
        var hues = picked.map { (b: Int) -> RGB in
            RGB(((atan2(y[b], x[b]) / tau) + 1).truncatingRemainder(dividingBy: 1), Swift.max(0.6, s[b] / w[b]),
                Swift.min(0.70, Swift.max(0.56, l[b] / w[b])))
        }
        if hues.count == 1 { hues.append(RGB((hues[0].x + 0.09).truncatingRemainder(dividingBy: 1), hues[0].y, 0.72)) }
        if hues.count == 2 { hues.append(RGB((hues[0].x + 0.96).truncatingRemainder(dividingBy: 1), hues[0].y * 0.8, 0.82)) }
        return hues.map { (q: RGB) -> RGB in
            let a = q.y * Swift.min(q.z, 1 - q.z)
            let f = { (m: Double) -> Double in
                let k = (m + q.x * 12).truncatingRemainder(dividingBy: 12)
                return JSMath.round(255 * (q.z - a * Swift.max(-1, Swift.min(k - 3, 9 - k, 1))))
            }
            return RGB(f(0), f(8), f(4))
        }
    }

    /// `hslOf`: hue, saturation and lightness, 0 to 1.
    static func hsl(_ r: Double, _ g: Double, _ b: Double) -> (Double, Double, Double) {
        let (r, g, b) = (r / 255, g / 255, b / 255), mx = Swift.max(r, g, b), mn = Swift.min(r, g, b), l = (mx + mn) / 2
        let d = mx - mn
        guard d > 1e-6 else { return (0, 0, l) }
        let sat = d / Swift.max(1e-6, 1 - abs(2 * l - 1))
        let h = mx == r ? ((g - b) / d + 6).truncatingRemainder(dividingBy: 6) : mx == g ? (b - r) / d + 2 : (r - g) / d + 4
        return (h / 6, Swift.min(1, sat), l)
    }

    static func unit(_ v: Double) -> Double { Swift.min(1, Swift.max(0, v)) }
}
