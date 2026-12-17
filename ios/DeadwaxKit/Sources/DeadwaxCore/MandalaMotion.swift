import Foundation

/// The Mandala's motion (notes/ios.md "Mac visualizers, V3c: the Mandala (16 Dec)"), index's `drawMand` less its WebGL
/// (index.html:701-753): the clock, the spin, the morph (every 16 beats the next form, eased into, its mirrors faded in
/// over 2.5 s), the stamps (by the newest quarter beat alone), then the remakes on a 1/20 s clock, three a frame at most
/// (the first `remakes` of `feeds`), and the show pass's (`show`); the App sets `res`. A frame of 0 s moves nothing.
public final class MandalaMotion {
    /// The bend over a stretch of time, laid out as the shaders' `Bend` - and `Feed` and `Show` as theirs.
    public struct Bend: Equatable, Sendable { public var zoom: Float = 1, rot: Float = 0, swirl: Float = 0, petal: Float = 0, ripple: Float = 0, time: Float = 0, n: Float = 8 }
    public struct Feed: Equatable, Sendable {
        public var c0 = SIMD4<Float>(), c1 = SIMD4<Float>(), c2 = SIMD4<Float>(), res = SIMD2<Float>(), bend = Bend(), decay: Float = 1
        public var cut: Float = 0, thin: Float = 0, waveR: Float = 0, waveAmp: Float = 0, waveGain: Float = 0, specAmp: Float = 0
        public var polyR: Float = 0, polyA: Float = 0, polyGain: Float = 0, dotR: Float = 0, dotA: Float = 0, dotGain: Float = 0
        var end = SIMD2<Float>()   // MSL's padding made real: its size the shader's 144 bytes, all of them handed over
    }
    public struct Show: Equatable, Sendable { public var res = SIMD2<Float>(), bend = Bend(), gain: Float = 2.4, fade: Float = 1, na: Float = 8, nb: Float = 8, mix: Float = 1 }
    /// index's FORMS: zoom, rot, swirl, petal and ripple (lanes 0-4), and the mirrors.
    static let forms: [(bend: SIMD8<Double>, folds: Int)] = [(SIMD8(0.85, 0.10, 0, 0, 0, 0, 0, 0), 8), (SIMD8(0.70, -0.06, 0, 1, 0, 0, 0, 0), 6),
        (SIMD8(0.60, 0.22, 1.3, 0, 0.2, 0, 0, 0), 12), (SIMD8(0.80, 0.04, -0.5, 0.4, 1, 0, 0, 0), 5), (SIMD8(0.90, -0.14, 0.7, -1, 0.4, 0, 0, 0), 10),
        (SIMD8(0.75, 0.16, -1.0, 0.6, 0, 0, 0, 0), 7)]
    public static let step = 1.0 / 20   // index's M_STEP: every remake blurs the picture a little
    public var colours = CoverColours.purple   // the cover's three (CoverColours.of), Purple with none
    public var paint = VisualOptions.Colour.cover   // (V4b) its Colour: stamps to come take it, those stamped keep theirs
    public private(set) var feeds = [Feed](repeating: Feed(), count: 3), remakes = 0, show = Show()
    private(set) var formAt = 0, cycle: Int?, quarter: Int?, polygons = 0   // the form, the cycle, the newest quarter beat, the stamps
    private var hue = 0.0, spin = 0.0, clock = 0.0, acc = 0.0, foldA = 8, foldB = 8, foldMix = 1.0, wave = false, poly = false
    private var now = SIMD8<Double>(0.85, 0.1, 0, 0, 0, 0, 0, 0), bend = SIMD8<Double>(0.8, 0, 0, 0, 0, 0, 0, 0), dot = false, asked = false

    public init() {}

    /// (V4b) Morph Now (index's `mMorph`, :888, :716): the next form at the next frame that moves - the cycle the beat's
    /// own then, so the four-bar morph after it comes at the next four bars, not doubled.
    public func morphNow() { asked = true }

    /// One frame, `dt` s after the last, from the reading.
    public func step(_ r: VisualReading, dt: Double) {
        remakes = 0
        guard dt > 0 else { return }
        let ci = Int((r.beat / 16).rounded(.down)), q4 = Int((r.beat * 4).rounded(.down)), morph = ci != (cycle ?? ci) || asked, stamp = q4 != (quarter ?? q4)
        (clock, spin, cycle, quarter, asked) = (clock + dt, spin + dt * r.bpm / 60, ci, q4, false)
        if morph {   // the next form: its new shapes stamped with its count at once
            formAt += 1
            let to = Self.forms[formAt % 6].folds
            if to != foldB { (foldA, foldB, foldMix) = (foldB, to, 0) }
        }
        foldMix = Swift.min(1, foldMix + dt / 2.5)
        now += (Self.forms[formAt % 6].bend - now) * (1 - exp(-dt / 1.6))
        (bend[0], bend[1]) = (now[0] * (0.7 + 0.6 * Double(r.level)) + 1.2 * Double(r.punch), now[1] * (r.bpm / 112))
        (bend[2], bend[3], bend[4]) = (now[2] + 0.8 * Double(r.noisy) * sin(clock * 0.7), now[3] * 0.5, now[4] * 0.45)
        if stamp {   // the ring four times a beat, a polygon on the beat, sparks on the off-beat
            wave = true
            if q4 % 4 == 0 { (poly, polygons) = (true, polygons + 1) } else if q4 % 4 == 2 { dot = true }
        }
        acc += dt
        while acc >= Self.step {
            acc -= Self.step
            if remakes == 3 { acc = 0; break }
            remake(r, Double.pi / Double(foldB))
        }
        (show.bend, show.fade, show.na, show.nb) = (bent(acc), Float(exp(-acc / 1.5)), Float(foldA), Float(foldB))
        show.mix = Float(foldMix * foldMix * (3 - 2 * foldMix))
    }

    /// A remake's uniforms; the polygon's shape by the stamp (a polygon, the same turned, two stars).
    private func remake(_ r: VisualReading, _ w: Double) {
        let (low, level, bright) = (Double(r.low), Double(r.level), Double(r.bright)), k = polygons % 4
        let sharp = k == 0 ? 0 : k == 1 ? w : k == 2 ? -0.35 : w + 0.36, turn: Double = sharp < 0 ? -1 : sharp > w ? 1 : 0
        var f = Feed()
        (f.bend, f.decay, f.cut, f.thin) = (bent(Self.step), Float(exp(-Self.step / 1.5)), Float(2.4 / 255), Float(0.017 + (0.007 - 0.017) * bright))
        (f.waveR, f.waveAmp, f.waveGain) = (Float(0.30 + 0.10 * low), Float(0.05 + 0.20 * level), wave ? Float(0.6 + 0.4 * level) : 0)
        (f.specAmp, f.polyR, f.polyGain) = (0.55, Float(0.10 + 0.05 * low), poly ? 1 : 0)
        f.polyA = Float(Swift.min(1.1, Swift.max(-0.9, sharp + turn * 0.7 * bright)))
        (f.dotR, f.dotA, f.dotGain) = (0.20, polygons % 2 == 1 ? Float(w) : 0, dot ? Float(0.35 + 0.65 * Double(r.high)) : 0)
        if wave || poly { hue += 0.09 }   // each stamp a step round the colours, so neighbouring rings differ
        (f.c0, f.c1, f.c2) = (colour(hue), colour(hue + 0.33), colour(hue + 0.66))
        (feeds[remakes], remakes, wave, poly, dot) = (f, remakes + 1, false, false, false)
    }

    private func bent(_ t: Double) -> Bend {
        Bend(zoom: Float(exp(-bend[0] * t)), rot: Float(bend[1] * t), swirl: Float(bend[2] * t), petal: Float(bend[3] * t),
             ripple: Float(bend[4] * t), time: Float(spin * .pi), n: Float(foldB))
    }

    private func colour(_ t: Double) -> SIMD4<Float> { SIMD4(SIMD3<Float>(CoverColours.palRGB(t, paint, colours)), 1) }
}
