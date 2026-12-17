import Foundation

/// The Burst's motion (notes/ios.md "Mac visualizers, V3d: the Burst (16 Dec)"), index's `drawBurst` less its WebGL
/// (index.html:832-866): the line turned with the tempo, leaning as it goes; the flight outward (faster with a hit and the
/// level), turned, swirled more by a noisy sound; the remakes on a 1/60 s clock, four a frame at most (the first `remakes`
/// of `feeds`), and the show's - the flight since the last remake carried on, the cover's colour three ways (index's
/// default, Cover). The App sets `res`. A frame of 0 s moves nothing but the colours, which follow `colours` (index.html:860).
public final class BurstMotion {
    /// The flight over a stretch of time and where the line is, laid out as the shaders' `Go` - and `Feed` and `Show` as theirs.
    public struct Go: Equatable, Sendable { public var rate: Float = 0, rot: Float = 0, swirl: Float = 0, amp: Float = 0, turn: Float = 0 }
    public struct Feed: Equatable, Sendable {
        public var res = SIMD2<Float>(), go = Go(), decay: Float = 1, band: Float = 0
        var end: Float = 0   // MSL's padding made real: its size the shader's 40 bytes, all of them handed over
    }
    public struct Show: Equatable, Sendable { public var p0 = SIMD4<Float>(), p1 = SIMD4<Float>(), p2 = SIMD4<Float>(), res = SIMD2<Float>(), go = Go(), thin: Float = 0.007 }
    public static let step = 1.0 / 60   // index's B_STEP: remade every frame, so the trail is a filled fan
    public var colours = CoverColours.purple   // the cover's three (CoverColours.of), Purple with none
    public var paint = VisualOptions.Colour.cover   // (V4b) its Colour: the whole picture's at the next frame (it holds brightness alone)
    public private(set) var feeds = [Feed](repeating: Feed(), count: 4), remakes = 0, show = Show()
    private var acc = 0.0, hue = 0.0, clock = 0.0, turn = 0.0, go = SIMD3<Double>(1.2, 0, 0)

    public init() {}

    /// One frame, `dt` s after the last, from the reading.
    public func step(_ r: VisualReading, dt: Double) {
        remakes = 0
        defer {   // (the review, ruled) every frame, a pause's too: index works out `base` outside its clock (index.html:860)
            let base = CoverColours.palRGB(hue, paint, colours)
            (show.p0, show.p1, show.p2) = (SIMD4(SIMD3<Float>(base * 0.10), 1), SIMD4(SIMD3<Float>(base), 1), SIMD4(SIMD3<Float>(base + (1 - base) * 0.85), 1))
        }
        guard dt > 0 else { return }
        (clock, hue) = (clock + dt, hue + dt * 0.02)
        turn += dt * (r.bpm / 110) * (0.10 + 0.22 * sin(clock * 0.19))
        go = SIMD3<Double>(0.9 + 0.7 * Double(r.level) + 2.2 * Double(r.punch), 0.35 * sin(clock * 0.13 + 1), (0.9 + 1.2 * Double(r.noisy)) * sin(clock * 0.17))
        acc += dt
        while acc >= Self.step {
            acc -= Self.step
            if remakes == 4 { acc = 0; break }
            (feeds[remakes].go, feeds[remakes].decay, feeds[remakes].band) = (flight(Self.step, r), Float(exp(-Self.step / 1.1)), Float(0.012 + 0.03 * Double(r.punch)))
            remakes += 1
        }
        show.go = flight(acc, r)
    }

    /// The flight for a stretch of `t` s, the line's height and its turn.
    private func flight(_ t: Double, _ r: VisualReading) -> Go {
        Go(rate: Float(go.x * t), rot: Float(go.y * t), swirl: Float(go.z * t), amp: Float(0.06 + 0.26 * Double(r.level)), turn: Float(turn))
    }
}
