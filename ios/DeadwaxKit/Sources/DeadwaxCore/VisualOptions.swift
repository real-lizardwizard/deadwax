import Foundation

/// The Mac visualizer's options (notes/ios.md "Mac visualizers, V4b: the options (17 Dec)"): the prototype's own names,
/// ranges and starting values (index.html:68-91, :128-129), each drawing its own, and whether the bar's row is open.
/// Kept on this Mac as one value under `key`: each field missing, unknown or out of range reads as its default, the
/// others kept, so a later build may add fields. Every drawing reads them from here (VisualFrame's `options`).
public struct VisualOptions: Codable, Equatable, Sendable {
    /// The Spectrum's, the Mandala's and the Burst's Colour (index's 3, 0, 1, 2); the Wave's; the words are each one's name.
    public enum Colour: String, Codable, CaseIterable, Sendable { case cover = "Cover", purple = "Purple", rainbow = "Rainbow", ember = "Ember" }
    public enum WaveColour: String, Codable, CaseIterable, Sendable { case cover = "Cover", purple = "Purple", bySound = "By Sound" }
    public static let key = "macVisualizerOptions", speeds = [40, 90, 180]
    public var bars = false, detail = 112, spectrumDecay = 48, spectrumColour = Colour.cover, peaks = true
    public var waveDecay = 42, twoLines = false, waveColour = WaveColour.cover
    public var linear = false, ramp = SpectrographColumn.Ramp.magma, speed = 90
    public var mandalaColour = Colour.cover, burstColour = Colour.cover, open = false

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func take<T: Decodable>(_ key: CodingKeys, _ field: inout T, _ fits: (T) -> Bool = { (_: T) -> Bool in true }) {
            if let v = try? c.decodeIfPresent(T.self, forKey: key), fits(v) { field = v }
        }
        take(.bars, &bars); take(.detail, &detail) { (8...256).contains($0) }; take(.spectrumDecay, &spectrumDecay) { (0...100).contains($0) }
        take(.spectrumColour, &spectrumColour); take(.peaks, &peaks); take(.waveDecay, &waveDecay) { (0...100).contains($0) }
        take(.twoLines, &twoLines); take(.waveColour, &waveColour); take(.linear, &linear); take(.ramp, &ramp); take(.open, &open)
        take(.speed, &speed) { Self.speeds.contains($0) }; take(.mandalaColour, &mandalaColour); take(.burstColour, &burstColour)
    }

    /// The kept value - none, or not an object, every default - and the value to keep.
    public static func read(_ data: Data?) -> VisualOptions { data.flatMap { try? JSONDecoder().decode(Self.self, from: $0) } ?? Self() }
    public var data: Data { (try? JSONEncoder().encode(self)) ?? Data() }

    /// Reset: drawing `tab`'s options (the strip's 0-4) at their defaults, nothing else - never the row's `open`.
    public func reset(_ tab: Int) -> VisualOptions {
        var o = self, d = VisualOptions()
        switch tab {
        case 0: (o.bars, o.detail, o.spectrumDecay, o.spectrumColour, o.peaks) = (d.bars, d.detail, d.spectrumDecay, d.spectrumColour, d.peaks)
        case 1: (o.waveDecay, o.twoLines, o.waveColour) = (d.waveDecay, d.twoLines, d.waveColour)
        case 2: (o.linear, o.ramp, o.speed) = (d.linear, d.ramp, d.speed)
        case 3: o.mandalaColour = d.mandalaColour
        default: o.burstColour = d.burstColour
        }
        return o
    }

    /// The Spectrum's fall, s (index.html:128): 0.03 x (1/0.03)^(v/100), 0.03 to 1 - 0.16 at 48.
    public var fall: Double { 0.03 * pow(1 / 0.03, Double(spectrumDecay) / 100) }
    /// The Wave's trail, s (index.html:540): (v/100)^2 x 1.5, 0 to 1.5 - 0.26 at 42.
    public var trail: Double { let v = Double(waveDecay) / 100; return v * v * 1.5 }

    /// A decay's words (index.html:896), "Off" under 0.005 s; and VoiceOver's, "0.16 seconds".
    public static func words(_ t: Double, spoken: Bool = false) -> String { t < 0.005 ? "Off" : String(format: t < 1 ? "%.2f" : "%.1f", t) + (spoken ? " seconds" : " s") }

    /// The Spectrum's colours across it (index.html:403-408), evenly spaced: Cover's three (the song's, Purple's with
    /// none), Purple's and Ember's triples, Rainbow's seven stops.
    public static func across(_ c: Colour, cover: [CoverColours.RGB]) -> [CoverColours.RGB] {
        switch c {
        case .cover: cover
        case .purple: CoverColours.purple
        case .rainbow: (0...6).map { (k: Int) -> CoverColours.RGB in CoverColours.palette(0.72 - 0.72 * Double(k) / 6, 1) }
        case .ember: CoverColours.ember
        }
    }

    /// Bar `b` of `n` across a view `w` points wide at `d` pixels a point (index.html:413, :418-419), in points: its left
    /// and width on whole pixels, a gap of 16% of its slot between, a pixel at least.
    public static func bar(_ b: Int, of n: Int, across w: Double, scale d: Double) -> (x: Double, width: Double) {
        let pad = 18 * d, slot = (w * d - pad * 2) / Double(n), gap = Swift.max(d, JSMath.round(slot * 0.16)), width = Swift.max(d, slot - gap)
        return (JSMath.round(pad + Double(b) * slot + gap / 2) / d, JSMath.round(width) / d)
    }

    /// By Sound's colour a frame (index.html:551-553): the low, middle and high rings' cubes weighted toward three
    /// colours, eased over 0.12 s by the frame's time.
    public static func bySound(_ was: CoverColours.RGB, _ ring: SIMD8<Float>, dt: Double) -> CoverColours.RGB {
        let r = SIMD8<Double>(ring), lo = pow((r[0] + r[1] + r[2]) / 3, 3), mi = pow((r[3] + r[4] + r[5]) / 3, 3) * 1.2
        let hi = pow((r[6] + r[7]) / 2, 3) * 1.6, t = lo + mi + hi + 1e-6
        let to = CoverColours.RGB(lo * 112 + mi * 244 + hi * 150, lo * 72 + mi * 114 + hi * 240, lo * 255 + mi * 182 + hi * 255) / t
        return was + (to - was) * (1 - exp(-dt / 0.12))
    }
}
