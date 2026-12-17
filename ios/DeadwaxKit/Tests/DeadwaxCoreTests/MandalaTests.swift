import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizers' Mandala, V3c (notes/ios.md "Mac visualizers, V3c: the Mandala (16 Dec)"): its motion held to the
/// approved prototype's `drawMand` frame by frame until the beat passes 64 (Fixtures/visualizer/visualizer-vectors.json);
/// a pause, the reader's reset, several quarter beats in a frame and another drawing shown between; the sound's rows;
/// the uniforms' layout and the shaders' source.
@Suite struct MandalaTests {
    let fixture: JSONValue

    init() throws { fixture = try Fixtures.json("visualizer/visualizer-vectors.json") }

    /// The exporter's `mandalaInput`, made the same way: frame f's dt, tempo, beat jump, and reading (each a Float).
    static func input(_ f: Int) -> (dt: Double, bpm: Double, jump: Double, reading: VisualReading) {
        let dt: Double = f >= 500 && f < 530 ? 0 : f == 450 ? 0.25 : f == 400 ? 0.1 : f >= 300 && f < 320 ? 1.0 / 120 : 1.0 / 60
        let punch: Double = f % 23 == 0 ? 0.9 : f % 23 == 1 ? 0.4 : 0
        var r = VisualReading()
        (r.level, r.punch) = (Float(Double(f * 37 % 101) / 100), Float(punch))
        (r.noisy, r.bright) = (Float(Double(f * 13 % 89) / 88), Float(Double(f * 7 % 97) / 96))
        (r.low, r.high) = (Float(Double(f * 11 % 83) / 82), Float(Double(f * 5 % 79) / 78))
        return (dt, f < 1_000 ? 150 : 96, f == 600 ? 1.3 : 0, r)
    }

    /// A remake's uniforms in the exporter's MAND_FEED order, and the show's in MAND_SHOW's.
    static func numbers(_ u: MandalaMotion.Feed) -> [Double] {
        let b = u.bend, all: [Float] = [b.zoom, b.rot, b.swirl, b.petal, b.ripple, b.time, b.n, u.decay, u.cut, u.thin, u.waveR,
                                        u.waveAmp, u.waveGain, u.specAmp, u.polyR, u.polyA, u.polyGain, u.dotR, u.dotA, u.dotGain]
        return (all + [u.c0.x, u.c0.y, u.c0.z, u.c1.x, u.c1.y, u.c1.z, u.c2.x, u.c2.y, u.c2.z]).map { Double($0) }
    }

    static func numbers(_ u: MandalaMotion.Show) -> [Double] {
        let b = u.bend, all: [Float] = [u.gain, b.zoom, b.rot, b.swirl, b.petal, b.ripple, b.time, b.n, u.na, u.nb, u.mix, u.fade]
        return all.map { Double($0) }
    }

    /// `drawMand` frame by frame: each frame's remakes as many, then every uniform of each remake and of the show the
    /// prototype's Float32 (the fixture's 9 digits name one Float each) - all but a few equal, none more than 1e-6 apart
    /// (exp's and sin's last bit) - through the morphs (four), a change of tempo, frames of 1/120 s, 0.1 s and 0.25 s
    /// (three remakes, the rest dropped), a pause and a jump of 1.3 beats.
    @Test func theMotionIsDrawMands() throws {
        let frames = fixture["mandala"]?["frames"]?.array ?? [], motion = MandalaMotion()
        motion.colours = (fixture["mandala"]?["cover"]?.array ?? []).map { VisualVectorTests.numbers($0) }.map { CoverColours.RGB($0[0], $0[1], $0[2]) }
        var beat = 0.0, worst = 0.0, remakes = 0, unequal = 0, uniforms = 0
        #expect(frames.count > 1_500 && motion.colours.count == 3)
        for (f, frame) in frames.enumerated() {
            let made = Self.input(f)
            var r = made.reading
            beat += made.dt * made.bpm / 60 + made.jump   // as the exporter's `+=`: the sum added
            (r.bpm, r.beat) = (made.bpm, beat)
            motion.step(r, dt: made.dt)
            let draws = (frame.array ?? []).map { VisualVectorTests.numbers($0) }
            #expect(draws.count == motion.remakes + 1 && draws.last?.first == 1, "frame \(f): \(draws.count - 1) remakes, not \(motion.remakes)")
            guard draws.count == motion.remakes + 1 else { continue }
            for (i, want) in draws.enumerated() {
                let mine = i < motion.remakes ? Self.numbers(motion.feeds[i]) : Self.numbers(motion.show)
                #expect(want.count == mine.count + 1, "frame \(f), draw \(i)")
                for (a, b) in zip(want.dropFirst(), mine) {
                    worst = Swift.max(worst, abs(a - b) / Swift.max(1, abs(a)))
                    (unequal, uniforms) = (unequal + (Float(a) == Float(b) ? 0 : 1), uniforms + 1)
                }
            }
            remakes += motion.remakes
        }
        print("Mandala motion: \(frames.count) frames, \(remakes) remakes, beat \(beat), form \(motion.formAt), "
              + "\(unequal) of \(uniforms) uniforms unequal, worst \(worst)")
        #expect(worst < 1e-6 && unequal * 1_000 < uniforms && motion.formAt == 4 && remakes > 400, "worst \(worst), form \(motion.formAt)")
    }

    /// The frame's reading, through VisualFrame: `tap` read to each of `ends`, the Mandala shown.
    static func show(_ frame: VisualFrame, _ tap: MadeTap, _ ends: [Int], dt: Double = 1.0 / 60, _ each: (Int) -> Void = { _ in }) {
        for end in ends {
            tap.window(to: end) { frame.read($0, shows: 0, dt: dt, shown: .mandala) }
            each(end)
        }
    }

    /// (a) A pause holds the picture: sound, then 3 s of the same window (nothing new) - from 0.1 s on (VisualFrame.still,
    /// a frame allowed) nothing is remade and the show's uniforms stand, as index's dt of 0; sound again remakes.
    @Test func aPauseHoldsThePicture() {
        let tap = MadeTap(MadeSignals.clicks(bpm: 120, seconds: 4, rate: 48_000), rate: 48_000), frame = VisualFrame()
        Self.show(frame, tap, tap.ends(every: 800, to: 96_000))
        var shows: [MandalaMotion.Show] = [], remade: [Int] = [], after = 0
        Self.show(frame, tap, [Int](repeating: 96_000, count: 180)) { (_: Int) -> Void in
            shows.append(frame.mandala.show)
            remade.append(frame.mandala.remakes)
        }
        #expect(remade.dropFirst(7).allSatisfy { $0 == 0 } && shows.dropFirst(7).allSatisfy { $0 == shows[7] })
        Self.show(frame, tap, tap.ends(every: 800, from: 96_000, to: 104_000)) { (_: Int) -> Void in after += frame.mandala.remakes }
        #expect(after >= 2, "sound again remade \(after)")
    }

    /// (c) The reader's reset (a new song: the cover's engineState.key) mid-cycle, a remake past the last quarter beat and
    /// a frame short of the next: the beat goes on (1b), so no morph and no stamp comes of it - the form, the stamps and
    /// the quarter stand, and nothing remade is stamped.
    @Test func theReadersResetMakesNoMorphOrStamp() {
        let tap = MadeTap(MadeSignals.clicks(bpm: 120, seconds: 30, rate: 48_000), rate: 48_000), frame = VisualFrame()
        var reset = false
        Self.show(frame, tap, tap.ends(every: 800)) { (end: Int) -> Void in
            let m = frame.mandala, b = frame.reader.last.beat, q = b * 4 - (b * 4).rounded(.down), c = b.truncatingRemainder(dividingBy: 16)
            guard !reset, end > 480_000, q > 0.55, q < 0.75, c > 6, c < 10 else { return }
            let kept = (m.formAt, m.polygons, m.quarter)
            frame.reader.reset()
            reset = true
            tap.window(to: end + 800) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .mandala) }
            let step = frame.reader.last.beat - b, stamped = (0..<m.remakes).contains { (i: Int) -> Bool in m.feeds[i].waveGain + m.feeds[i].polyGain + m.feeds[i].dotGain > 0 }
            print("Mandala at the reader's reset: beat \(b), then \(frame.reader.last.beat); form \(m.formAt), stamps \(m.polygons)")
            #expect(step >= 0 && step < 0.1 && kept == (m.formAt, m.polygons, m.quarter) && !stamped, "beat \(b) to \(b + step)")
        }
        #expect(reset)
    }

    /// (d) A frame that crosses several quarter beats stamps once, by the newest (index's): the ring and the polygon of
    /// beat 2 once, beat 1's never; the next frame, in the same quarter, nothing.
    @Test func severalQuartersInOneFrameStampOnce() {
        let motion = MandalaMotion()
        var r = VisualReading()
        var stamps: [(wave: Bool, poly: Bool, dot: Bool)] = []
        for beat in [0.1, 2.1, 2.15] {
            r.beat = beat
            motion.step(r, dt: MandalaMotion.step)
            stamps.append((motion.feeds[0].waveGain > 0, motion.feeds[0].polyGain > 0, motion.feeds[0].dotGain > 0))
        }
        #expect(motion.remakes == 1 && motion.polygons == 1 && motion.quarter == 8)
        #expect(!stamps[0].wave && !stamps[0].poly && stamps[1].wave && stamps[1].poly && !stamps[1].dot && !stamps[2].wave && !stamps[2].poly)
    }

    /// (e) Another drawing shown leaves the Mandala as it was (the App's host keeps its pictures): its motion, show and
    /// stamps stand while the Spectrum is shown for 5 s, and go on from there.
    @Test func anotherDrawingLeavesTheMandalaAsItWas() {
        let tap = MadeTap(MadeSignals.clicks(bpm: 120, seconds: 12, rate: 48_000), rate: 48_000), frame = VisualFrame()
        Self.show(frame, tap, tap.ends(every: 800, to: 192_000))
        let m = frame.mandala, left = (m.show, m.formAt, m.polygons, m.quarter)
        for end in tap.ends(every: 800, from: 192_000, to: 432_000) { tap.window(to: end) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .spectrum) } }
        #expect(left == (m.show, m.formAt, m.polygons, m.quarter))
        var remade = 0
        Self.show(frame, tap, tap.ends(every: 800, from: 432_000, to: 440_000)) { (_: Int) -> Void in remade += m.remakes }
        #expect(remade >= 2)
    }

    /// The sound's rows (WaveRows, `mandAudio` searched from the newest): a 100 Hz sine's row starts on its rising crossing
    /// nearest the newest frames, levelled to its peak; frames before the newest break are 0 (128); the rings eased across,
    /// bass first, as index's; 192 kHz's lengths four times 48's.
    @Test(arguments: [48_000.0, 192_000]) func theRowsAreMandAudiosFromTheNewest(rate: Double) {
        let rows = WaveRows(rate: rate), k = Int(rate / 48_000)
        var tap = MadeTap(MadeSignals.sine(100, amplitude: 0.5, seconds: 1, rate: rate), rate: rate)
        let end = tap.count - 37 * k, rings = SIMD8<Float>(0, 0.1, 0.2, 0.35, 0.5, 0.6, 0.8, 1)
        #expect(rows.points == 256 && rows.per == 3 * k && rows.span == 1_976 * k && rows.bytes.count == 512)
        tap.window(to: end) { rows.take($0, rings: rings) }
        // index's search, from the newest frames back: the rising crossing at or before the row's own, then its 256
        let sound = tap.left, room = 768 * k
        var at = end - room
        while !(sound[at - 1] < 0 && sound[at] >= 0) { at -= 1 }
        let top = (at..<at + room).reduce(0.02) { Swift.max($0, abs(Double(sound[$1]))) }
        let want = (0..<256).map { (i: Int) -> UInt8 in
            let mean = (0..<3 * k).reduce(0.0) { $0 + Double(sound[at + i * 3 * k + $1]) } / Double(3 * k)
            return UInt8(Swift.min(255, Swift.max(0, JSMath.round(128 + 127 * (mean / (top + 0.06))))))
        }
        #expect(Array(rows.bytes[0..<256]) == want && end - at >= room && end - at <= room + Int(rate / 100), "the row \(end - at) frames old")
        #expect(want[0] >= 128 && want[0] <= 131 && want[1] > want[0] && (want.max() ?? 0) > 236)
        #expect(rows.bytes[256] == 0 && rows.bytes[511] == 255)
        for i in [37, 128, 200] {
            let q = Double(i) / 255 * 7, j = Int(q), f = q - Double(j)
            #expect(Double(rows.bytes[256 + i]) == JSMath.round(255 * (Double(rings[j]) * (1 - f) + Double(rings[j + 1]) * f)))
        }
        tap.breaks = [end - 500 * k]
        tap.window(to: end) { rows.take($0) }
        #expect(rows.bytes[0..<(256 - 500 / 3 - 1)].allSatisfy { $0 == 128 } && rows.bytes[0..<256].contains { $0 != 128 })
    }

    /// The uniforms laid out as the shaders' structs (MSL's float4, float2 and float alignments): Feed 144 bytes, Show 56 -
    /// their sizes, so all the shader reads is handed over.
    @Test func theUniformsAreLaidOutAsTheShaders() {
        typealias Feed = MandalaMotion.Feed
        typealias Show = MandalaMotion.Show
        #expect(MemoryLayout<Feed>.size == 144 && MemoryLayout<Show>.size == 56)
        #expect(MemoryLayout<Feed>.stride == 144 && MemoryLayout<Feed>.offset(of: \.res) == 48 && MemoryLayout<Feed>.offset(of: \.bend) == 56)
        #expect(MemoryLayout<Feed>.offset(of: \.decay) == 84 && MemoryLayout<Feed>.offset(of: \.dotGain) == 132)
        #expect(MemoryLayout<Show>.stride == 56 && MemoryLayout<Show>.offset(of: \.bend) == 8 && MemoryLayout<Show>.offset(of: \.gain) == 36)
        #expect(MemoryLayout<Show>.offset(of: \.mix) == 52 && MemoryLayout<MandalaMotion.Bend>.stride == 28)
    }

    /// The shaders' source: index's GLSL as MSL, its GLSL-isms written out (DeadwaxAudioTests compiles and draws it).
    @Test func theShadersAreIndexs() {
        let s = VisualShaders.feedback
        let names: [String] = ["vertex Place mandalaVertex(", "fragment float4 mandalaFeed(", "fragment float4 mandalaShow(", "constant float PI = 3.14159265;",
                                "float2(uv.x, 1.0 - uv.y)", "clamp(u * float(n) - 0.5, 0.0, float(n - 1))", "row(sound, 0, 0.02 + x * 0.36, 256)", "row(sound, 256, x, 256)"]
        for name in names { #expect(s.contains(name), "\(name)") }
        let glsls: [String] = ["mod(", "smoothstep(", "atan(", "texture2D(", "vec2", "vec3", "gl_FragColor"]
        for glsl in glsls { #expect(!s.contains(glsl), "\(glsl)") }
    }
}
