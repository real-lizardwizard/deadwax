import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizers' Burst, V3d (notes/ios.md "Mac visualizers, V3d: the Burst (16 Dec)"): its motion held to the
/// approved prototype's `drawBurst` frame by frame until the beat passes 64 (Fixtures/visualizer/visualizer-vectors.json),
/// the four-a-frame drop and a pause among them; a pause through VisualFrame, and the cover's colours taken in one; its
/// own line, kept apart from the Mandala's rows both ways and paused; the line from the newest frames; the window holding
/// every row at every rate, 8 kHz up; the uniforms' layout and the shaders' source.
@Suite struct BurstTests {
    let fixture: JSONValue

    init() throws { fixture = try Fixtures.json("visualizer/visualizer-vectors.json") }

    /// A remake's uniforms in the exporter's BURST_FEED order, and the show's in BURST_SHOW's.
    static func numbers(_ u: BurstMotion.Feed) -> [Double] {
        let g = u.go, all: [Float] = [g.rate, g.rot, g.swirl, g.amp, g.turn, u.decay, u.band]
        return all.map { Double($0) }
    }

    static func numbers(_ u: BurstMotion.Show) -> [Double] {
        let g = u.go, all: [Float] = [g.rate, g.rot, g.swirl, g.amp, g.turn, u.thin, u.p0.x, u.p0.y, u.p0.z, u.p1.x, u.p1.y, u.p1.z,
                                      u.p2.x, u.p2.y, u.p2.z]
        return all.map { Double($0) }
    }

    /// `drawBurst` frame by frame over the Mandala's inputs (MandalaTests.input): each frame's remakes as many, then every
    /// uniform of each remake and of the show the prototype's Float32, none more than 1e-6 apart - through frames of 1/120 s
    /// (a remake every other frame), 0.1 s and 0.25 s (four remakes, the rest dropped), a pause, a change of tempo and a
    /// jump of the beat, with the cover the page's first (index's default, Cover).
    @Test func theMotionIsDrawBursts() throws {
        let frames = fixture["burst"]?["frames"]?.array ?? [], motion = BurstMotion()
        motion.colours = (fixture["mandala"]?["cover"]?.array ?? []).map { VisualVectorTests.numbers($0) }.map { CoverColours.RGB($0[0], $0[1], $0[2]) }
        var beat = 0.0, worst = 0.0, remakes = 0, dropped = 0, unequal = 0, uniforms = 0
        #expect(frames.count > 1_500 && motion.colours.count == 3)
        for (f, frame) in frames.enumerated() {
            let made = MandalaTests.input(f)
            var r = made.reading
            beat += made.dt * made.bpm / 60 + made.jump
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
            (remakes, dropped) = (remakes + motion.remakes, dropped + (motion.remakes == 4 ? 1 : 0))
        }
        print("Burst motion: \(frames.count) frames, \(remakes) remakes, \(dropped) frames of four, \(unequal) of \(uniforms) uniforms unequal, worst \(worst)")
        #expect(worst < 1e-6 && unequal * 1_000 < uniforms && dropped == 2 && remakes > 1_700, "worst \(worst)")
    }

    /// The frame's reading, through VisualFrame: `tap` read to each of `ends`, `shown` shown.
    static func show(_ frame: VisualFrame, _ tap: MadeTap, _ ends: [Int], _ shown: VisualFrame.Shown = .burst, _ each: (Int) -> Void = { _ in }) {
        for end in ends {
            tap.window(to: end) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: shown) }
            each(end)
        }
    }

    /// A pause holds the picture: sound, then 3 s of the same window (nothing new) - from 0.1 s on (VisualFrame.still, a
    /// frame allowed) nothing is remade and the show's uniforms and the line stand; sound again remakes.
    @Test func aPauseHoldsTheBurst() throws {
        let tap = MadeTap(MadeSignals.dotted(seconds: 4, rate: 48_000, kick: true), rate: 48_000), frame = VisualFrame()
        Self.show(frame, tap, tap.ends(every: 800, to: 96_000))
        let line = Array(try #require(frame.line).bytes)
        var shows: [BurstMotion.Show] = [], remade: [Int] = [], after = 0
        Self.show(frame, tap, [Int](repeating: 96_000, count: 180)) { (_: Int) -> Void in
            shows.append(frame.burst.show)
            remade.append(frame.burst.remakes)
        }
        #expect(remade.dropFirst(7).allSatisfy { $0 == 0 } && shows.dropFirst(7).allSatisfy { $0 == shows[7] })
        let still = Array(try #require(frame.line).bytes)
        #expect(still == line && line.contains { $0 != 128 })
        Self.show(frame, tap, tap.ends(every: 800, from: 96_000, to: 104_000)) { (_: Int) -> Void in after += frame.burst.remakes }
        #expect(after >= 8, "sound again remade \(after)")
    }

    /// (The review, ruled) A pause still takes the cover's colours, as index works out `base` every frame
    /// (index.html:860): p0, p1 and p2 follow `colours` - p1 the new colour, p0 a tenth of it, p2 85% of the way to
    /// white - while the flight, the hue and the remakes stand. With the colours as they were, a pause changes nothing.
    @Test func aPauseTakesTheCoversColours() {
        let motion = BurstMotion(), r = MandalaTests.input(30).reading
        for f in 0..<30 { motion.step(MandalaTests.input(f).reading, dt: 1.0 / 60) }
        let before = motion.show
        motion.step(r, dt: 0)
        #expect(motion.show == before && motion.remakes == 0)
        let blue: CoverColours.RGB = [51, 102, 204], base = blue / 255   // three of one colour: the same at any hue
        motion.colours = [blue, blue, blue]
        motion.step(r, dt: 0)
        #expect(motion.show.p1 == SIMD4(SIMD3<Float>(base), 1) && motion.show.p0 == SIMD4(SIMD3<Float>(base * 0.10), 1))
        #expect(motion.show.p2 == SIMD4(SIMD3<Float>(base + (1 - base) * 0.85), 1) && motion.show.p1 != before.p1)
        #expect(motion.show.go == before.go && motion.show.res == before.res && motion.show.thin == before.thin && motion.remakes == 0)
        motion.colours = CoverColours.purple   // back: the hue stood, so the show is as it was
        motion.step(r, dt: 0)
        #expect(motion.show == before)
    }

    /// Keys 4 and 5 back and forth: the Burst's line and the Mandala's rows are each their own (ruled: index's burstAudio
    /// and mandAudio, 512 x 2 frames and 256 x 3), neither touched while the other is shown; paused, a switch draws each
    /// from its own sound, its show as it was left.
    @Test func theBurstAndTheMandalaKeepTheirOwnSound() throws {
        let tap = MadeTap(MadeSignals.dotted(seconds: 6, rate: 48_000, kick: true), rate: 48_000), frame = VisualFrame()
        Self.show(frame, tap, tap.ends(every: 800, to: 96_000))
        let line = Array(try #require(frame.line).bytes), show = frame.burst.show
        Self.show(frame, tap, tap.ends(every: 800, from: 96_000, to: 192_000), .mandala)
        let rows = Array(try #require(frame.rows).bytes)
        let kept = Array(try #require(frame.line).bytes)
        #expect(kept == line && frame.burst.show == show && line.count == 512 && rows.count == 512 && line != rows)
        for shown in [VisualFrame.Shown.burst, .mandala, .burst, .mandala] {   // paused: the same window
            Self.show(frame, tap, [Int](repeating: 192_000, count: 30), shown)
            let (now, mandala) = (Array(try #require(frame.line).bytes), Array(try #require(frame.rows).bytes))
            #expect(now == line && mandala == rows, "\(shown), paused")
        }
    }

    /// The line (WaveRows, `burstAudio` searched from the newest, ruled for the Mandala's): a 100 Hz sine's 512 points from
    /// its rising crossing nearest the newest frames, each the mean of two frames over the peak + 0.05, as index's; no
    /// rings; 192 kHz's lengths four times 48's.
    @Test(arguments: [48_000.0, 192_000]) func theLineIsBurstAudiosFromTheNewest(rate: Double) {
        let line = WaveRows(rate: rate, points: 512, per: 2, floor: 0.05, rings: false), k = Int(rate / 48_000)
        let tap = MadeTap(MadeSignals.sine(100, amplitude: 0.5, seconds: 1, rate: rate), rate: rate), end = tap.count - 37 * k
        #expect(line.points == 512 && line.per == 2 * k && line.span == 1_976 * k && line.bytes.count == 512)
        tap.window(to: end) { line.take($0) }
        let sound = tap.left, room = 1_024 * k
        var at = end - room
        while !(sound[at - 1] < 0 && sound[at] >= 0) { at -= 1 }
        let top = (at..<at + room).reduce(0.02) { Swift.max($0, abs(Double(sound[$1]))) }
        let want = (0..<512).map { (i: Int) -> UInt8 in
            let mean = (0..<2 * k).reduce(0.0) { $0 + Double(sound[at + i * 2 * k + $1]) } / Double(2 * k)
            return UInt8(Swift.min(255, Swift.max(0, JSMath.round(128 + 127 * (mean / (top + 0.05))))))
        }
        #expect(Array(line.bytes) == want && end - at >= room && end - at <= room + Int(rate / 100), "the line \(end - at) frames old")
        #expect(want[0] >= 128 && want[0] <= 131 && (want.max() ?? 0) > 236)
    }

    /// (Ruled) The window each row is handed always holds its room and its search, `points x per + span + 1` frames, at
    /// 44.1, 48, 96 and 192 kHz, even held back as far as HeardPlace holds (`keep: sizes.long`): the Mandala's 768 + 1,976
    /// and the Burst's 1,024 + 1,976, times the rate's scale. (`take` returns, the row as it was, only at `points x per + 1`
    /// frames or fewer; short of `+ span + 1` it still fills the row, its crossing searched over less.) And (the review)
    /// at 16 and 8 kHz, where the scale is 0.25: `per` is 1, never 0 (a 0/0 the row's every byte), the row a sine's - not
    /// flat - and 751 and 1,007 frames of sizes.long's 2,048.
    @Test(arguments: [8_000.0, 16_000, 44_100, 48_000, 96_000, 192_000]) func theWindowHoldsEveryRow(rate: Double) throws {
        let sizes = SoundSizes(rate: rate), tap = MadeTap(MadeSignals.sine(100, amplitude: 0.5, seconds: 2, rate: rate), rate: rate)
        let rows = [WaveRows(rate: rate), WaveRows(rate: rate, points: 512, per: 2, floor: 0.05, rings: false)]
        var place = HeardPlace()
        let count = tap.window(to: tap.count) { (w: SoundWindow) -> Int in
            let held = SoundWindow(rate: w.rate, left: w.left, right: w.right, end: w.end, since: w.since, renderSample: nil, renderHost: 0, received: 0)
            let cut = place.cut(held, shows: 0, latency: 100, secondsPerTick: 1e-9, keep: sizes.long)
            for made in rows { made.take(cut) }
            return cut.left.count
        }
        for made in rows {
            let row = Array(made.bytes[0..<made.points]), wide = Int(row.max() ?? 0) - Int(row.min() ?? 0)
            #expect(made.points * made.per + made.span + 1 <= count && made.per >= 1 && wide > 200, "\(rate): \(made.points), \(wide) wide")
        }
        #expect(count == sizes.long && place.hold > 0 && sizes.long <= VisualTapWindow.frames)
    }

    /// The uniforms laid out as the shaders' structs: Feed 40 bytes, Show 80 - their sizes, so all the shader reads is
    /// handed over.
    @Test func theUniformsAreLaidOutAsTheShaders() {
        typealias Feed = BurstMotion.Feed
        typealias Show = BurstMotion.Show
        #expect(MemoryLayout<Feed>.size == 40 && MemoryLayout<Feed>.stride == 40 && MemoryLayout<Show>.size == 80 && MemoryLayout<Show>.stride == 80)
        #expect(MemoryLayout<Feed>.offset(of: \.go) == 8 && MemoryLayout<Feed>.offset(of: \.decay) == 28 && MemoryLayout<Feed>.offset(of: \.band) == 32)
        #expect(MemoryLayout<Show>.offset(of: \.res) == 48 && MemoryLayout<Show>.offset(of: \.go) == 56 && MemoryLayout<Show>.offset(of: \.thin) == 76)
        #expect(MemoryLayout<BurstMotion.Go>.stride == 20)
    }

    /// The shaders' source: index's GLSL as MSL, the line's span from each pass's own `res` (ruled), a row 512 long.
    @Test func theShadersAreIndexs() {
        let s = VisualShaders.feedback
        let names: [String] = ["fragment float4 burstFeed(", "fragment float4 burstShow(", "struct BurstFeed { float2 res; Go g; float decay, band; };",
                               "row(sound, 0, 0.02 + 0.96 * clamp(x / span * 0.5 + 0.5, 0.0, 1.0), 512)", "waveLine(sound, p, u.g, length(u.res) / m, u.band)",
                               "waveLine(sound, p, u.g, length(u.res) / m, u.thin)", "1.0 - ease(thin * 0.35, thin,"]
        for name in names { #expect(s.contains(name), "\(name)") }
        #expect(!s.contains("uSpan") && !s.contains("smoothstep("))
    }
}
