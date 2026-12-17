import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizer's options, V4b (notes/ios.md "Mac visualizers, V4b: the options (17 Dec)"): the one kept value and
/// its tolerance, field by field; Reset; the defaults as today's constants; the formulas and words, the Bars, the levels
/// carried over a Detail change, Colour across, palRGB, By Sound, Morph Now and the Burst's colour held to the approved
/// prototype (Fixtures/visualizer/visualizer-vectors.json, "options"); and each option through VisualFrame, paused too.
@Suite struct VisualOptionsTests {
    let fixture: JSONValue

    init() throws { fixture = try Fixtures.json("visualizer/visualizer-vectors.json") }

    var vectors: JSONValue? { fixture["options"] }

    /// Every option away from its default, and the row open.
    static var changed: VisualOptions {
        var o = VisualOptions()
        (o.bars, o.detail, o.spectrumDecay, o.spectrumColour, o.peaks) = (true, 256, 0, .rainbow, false)
        (o.waveDecay, o.twoLines, o.waveColour, o.linear, o.ramp, o.speed) = (100, true, .bySound, true, .ice, 180)
        (o.mandalaColour, o.burstColour, o.open) = (.ember, .purple, true)
        return o
    }

    // MARK: the kept value

    /// The prototype's starting values (index.html:129), and today's constants bit for bit: the Spectrum's Detail and
    /// fall, the Wave's trail, the Spectrograph's speed; Cover across the Spectrum is the cover's three as they are.
    @Test func theDefaultsAreThePrototypesAndTodays() {
        let o = VisualOptions()
        #expect(!o.bars && o.detail == VisualFrame.detail && o.spectrumDecay == 48 && o.spectrumColour == .cover && o.peaks)
        #expect(o.waveDecay == 42 && !o.twoLines && o.waveColour == .cover && !o.linear && o.ramp == .magma && o.speed == 90)
        #expect(o.mandalaColour == .cover && o.burstColour == .cover && !o.open && VisualOptions.key == "macVisualizerOptions")
        #expect(o.fall == VisualFrame.fall && o.trail == 0.42 * 0.42 * 1.5 && o.trail == WaveTrace(rate: 48_000).decay)
        #expect(Double(o.speed) == SpectrographColumn.speed && VisualOptions.speeds == [40, 90, 180])
        #expect(VisualOptions.words(o.fall) == "0.16 s" && VisualOptions.words(o.trail) == "0.26 s")
        #expect(VisualOptions.words(o.fall, spoken: true) == "0.16 seconds" && VisualOptions.words(0, spoken: true) == "Off")
        #expect(VisualOptions.across(.cover, cover: CoverColours.ember) == CoverColours.ember)
        #expect(VisualOptions.Colour.allCases.map(\.rawValue) == ["Cover", "Purple", "Rainbow", "Ember"])
        #expect(VisualOptions.WaveColour.allCases.map(\.rawValue) == ["Cover", "Purple", "By Sound"])
        #expect(SpectrographColumn.Ramp.allCases.map(\.rawValue) == ["Magma", "Cover", "Purple", "Ice", "Grey"])
    }

    /// One value under one key: kept whole and read back; none, garbage or not an object, every default; each field
    /// missing, out of range, unknown or the wrong kind reads as its own default and leaves the others as kept; a field
    /// a later build adds is passed over.
    @Test func eachFieldIsTolerantOnItsOwn() throws {
        let all = Self.changed
        #expect(VisualOptions.read(all.data) == all && VisualOptions.read(nil) == VisualOptions())
        for junk in ["", "not json", "[1, 2]", "112", "null"] { #expect(VisualOptions.read(Data(junk.utf8)) == VisualOptions(), "\(junk)") }
        let kept = try #require(JSONSerialization.jsonObject(with: all.data) as? [String: Any])
        #expect(kept.count == 14)
        var later = kept
        later["glow"] = 3
        #expect(VisualOptions.read(try JSONSerialization.data(withJSONObject: later)) == all)
        let cases: [(String, Any, (inout VisualOptions) -> Void)] = [
            ("bars", "yes", { $0.bars = false }), ("detail", 7, { $0.detail = 112 }), ("detail", 257, { $0.detail = 112 }),
            ("detail", 112.5, { $0.detail = 112 }), ("spectrumDecay", -1, { $0.spectrumDecay = 48 }),
            ("spectrumColour", "Teal", { $0.spectrumColour = .cover }), ("peaks", "no", { $0.peaks = true }),
            ("waveDecay", 101, { $0.waveDecay = 42 }), ("twoLines", 2, { $0.twoLines = false }), ("waveColour", 3, { $0.waveColour = .cover }),
            ("linear", "Linear", { $0.linear = false }), ("ramp", "magma", { $0.ramp = .magma }), ("speed", 91, { $0.speed = 90 }),
            ("mandalaColour", "cover", { $0.mandalaColour = .cover }), ("burstColour", NSNull(), { $0.burstColour = .cover }),
            ("open", "true", { $0.open = false }),
        ]
        for one in cases {
            var want = all
            one.2(&want)
            var bad = kept, gone = kept
            bad[one.0] = one.1
            gone[one.0] = nil
            #expect(VisualOptions.read(try JSONSerialization.data(withJSONObject: bad)) == want, "\(one.0) as \(one.1)")
            #expect(VisualOptions.read(try JSONSerialization.data(withJSONObject: gone)) == want, "\(one.0) missing")
        }
    }

    /// Reset puts the shown drawing's options alone at their defaults - never another's, never the row's `open` - and
    /// is dimmed (nothing to do) while they are.
    @Test func resetIsTheShownDrawingsAlone() {
        let all = Self.changed, d = VisualOptions()
        var wants: [VisualOptions] = [all, all, all, all, all]
        (wants[0].bars, wants[0].detail, wants[0].spectrumDecay, wants[0].spectrumColour, wants[0].peaks) = (d.bars, d.detail, d.spectrumDecay, d.spectrumColour, d.peaks)
        (wants[1].waveDecay, wants[1].twoLines, wants[1].waveColour) = (d.waveDecay, d.twoLines, d.waveColour)
        (wants[2].linear, wants[2].ramp, wants[2].speed) = (d.linear, d.ramp, d.speed)
        (wants[3].mandalaColour, wants[4].burstColour) = (d.mandalaColour, d.burstColour)
        for tab in 0...4 {
            let reset = all.reset(tab)
            #expect(reset == wants[tab] && reset.open && reset.reset(tab) == reset && all.reset(tab) != all, "drawing \(tab)")
        }
        var open = VisualOptions()
        open.open = true
        #expect((0...4).allSatisfy { open.reset($0) == open })
    }

    // MARK: the prototype's own

    /// Decay at every whole step: the Spectrum's 0.03 x (1/0.03)^(v/100) s and the Wave's (v/100)^2 x 1.5 s - within
    /// the vectors' ten digits - and their words exactly, "Off" under 0.005 s (the Wave's 0 to 5).
    @Test func decaysFormulasAndWordsAreThePrototypes() {
        let rows = vectors?["decay"]?.array ?? []
        #expect(rows.count == 101)
        for (v, row) in rows.enumerated() {
            var o = VisualOptions()
            (o.spectrumDecay, o.waveDecay) = (v, v)
            let a = row.array ?? [], bar = a[1].double ?? -1, wave = a[3].double ?? -1
            #expect(abs(o.fall - bar) <= 1e-9 * bar && abs(o.trail - wave) <= 1e-9 * Swift.max(wave, 1e-3), "\(v)")
            #expect(VisualOptions.words(o.fall) == a[2].string && VisualOptions.words(o.trail) == a[4].string, "\(v): \(VisualOptions.words(o.trail))")
        }
        #expect(rows.filter { $0.array?[4].string == "Off" }.count == 6)
    }

    /// Bars at Detail 8 and 256, one and two pixels a point, as drawBars draws them on 1,280 x 700 points: each bar's left
    /// and width (Core's), and its top and height and each cap's place by the App's rules (VisualDrawn.spectrum) worked
    /// here - equal to the prototype's pixels.
    @Test func theBarsAreDrawBars() {
        let runs = vectors?["bars"]?.array ?? []
        #expect(runs.count == 4)
        for run in runs {
            let n = run["bars"]?.int ?? 0, d = run["scale"]?.double ?? 0, w = run["width"]?.double ?? 0, h = run["height"]?.double ?? 0
            let now = VisualVectorTests.numbers(run["now"]).map { Float($0) }, cap = VisualVectorTests.numbers(run["cap"]).map { Float($0) }
            let rects = (run["rects"]?.array ?? []).map { VisualVectorTests.numbers($0) }, caps = (run["caps"]?.array ?? []).map { VisualVectorTests.numbers($0) }
            let tall = h - 26 - 16, base = 16 + tall
            #expect(rects.count == n && caps.count == now.indices.filter { cap[$0] > 0.012 }.count)
            var c = caps.makeIterator()
            for b in 0..<n {
                let (x, width) = VisualOptions.bar(b, of: n, across: w, scale: d), v = Double(now[b]), high = Swift.max(1, v * tall)
                let want = rects[b], made = [x * d, (base - high) * d, width * d, high * d, 0.6 + 0.4 * v]
                #expect(zip(want, made).allSatisfy { abs($0 - $1) < 1e-6 }, "Detail \(n) at \(d): bar \(b) \(made) against \(want)")
                guard cap[b] > 0.012, let at = c.next() else { continue }
                let top = ((base - Double(cap[b]) * tall) * d).rounded() / d - 2
                #expect(abs(at[0] - x * d) < 1e-9 && abs(at[1] - top * d) < 1e-6 && abs(at[2] - width * d) < 1e-9 && at[3] == 2 * d, "cap \(b)")
            }
        }
    }

    /// Detail moved during play - 112 to 8, 256, 112 and 37 - carries each slice's level and cap over by place, every cap
    /// held 0.2 s, so the curve never drops to nothing: equal to the prototype's buildBars with barWas, and its feeding on.
    @Test func theLevelsCarryOverADetailChange() {
        let rows = vectors?["carried"]?.array ?? []
        #expect(rows.count == 5)
        var bars = SpectrumBars(count: 112, rate: 48_000, long: 8_192, short: 2_048), f = 0, worst = 0.0
        let lp = UnsafeMutableBufferPointer<Float>.allocate(capacity: 4_096), sp = UnsafeMutableBufferPointer<Float>.allocate(capacity: 1_024)
        defer { lp.deallocate(); sp.deallocate() }
        for (i, row) in rows.enumerated() {
            let to = row["to"]?.int ?? 0
            while f < row["frame"]?.int ?? 0 {
                for (k, db) in VisualDrawingTests.madeBarsDb(f, 4_096, 0).enumerated() { lp[k] = Float(pow(10, Swift.max(-140, Double(db)) / 10)) }
                for (k, db) in VisualDrawingTests.madeBarsDb(f, 1_024, 1).enumerated() { sp[k] = Float(pow(10, Swift.max(-140, Double(db)) / 10)) }
                bars.feed(short: sp, long: lp, dt: 1.0 / 60, fall: VisualFrame.fall)
                f += 1
            }
            if i < 4 { bars = SpectrumBars(count: to, rate: 48_000, long: 8_192, short: 2_048, carrying: bars) }
            // carried, never flat - the prototype's own by place: 112 to 37 takes every third slice, past the peak's two
            #expect(bars.now.count == to && bars.now.max()! > 0.02, "\(to): \(bars.now.max()!)")
            for (mine, want) in [(bars.now, row["now"]), (bars.cap, row["cap"])] {
                worst = zip(mine, VisualVectorTests.numbers(want)).reduce(worst) { Swift.max($0, abs(Double($1.0) - $1.1)) }
            }
        }
        #expect(worst < 2e-5, "worst \(worst)")
    }

    /// Colour across the Spectrum (acrossGradient): Cover's three, Purple's and Ember's triples at 0, 1/2 and 1, and
    /// Rainbow's seven stops at k/6 - pal's, rounded.
    @Test func colourAcrossIsAcrossGradients() {
        let rows = vectors?["across"]?.array ?? [], page: [CoverColours.RGB] = [[192, 132, 252], [244, 114, 182], [125, 211, 252]]
        let which: [Int: VisualOptions.Colour] = [3: .cover, 0: .purple, 1: .rainbow, 2: .ember]
        #expect(rows.count == 4)
        for row in rows {
            let colour = which[row["which"]?.int ?? -1] ?? .cover, mine = VisualOptions.across(colour, cover: page)
            let stops = (row["stops"]?.array ?? []).map { (s: JSONValue) -> CoverColours.RGB in
                let words = s.array?[1].string ?? "", parts = words.dropFirst(5).dropLast(3).split(separator: ",").map { Double($0) ?? -1 }
                return CoverColours.RGB(parts[0], parts[1], parts[2])
            }
            let places = (row["stops"]?.array ?? []).map { $0.array?[0].double ?? -1 }
            #expect(mine == stops && places.enumerated().allSatisfy { abs($0.element - Double($0.offset) / Double(stops.count - 1)) < 1e-9 }, "\(colour)")
        }
        #expect(VisualOptions.across(.rainbow, cover: page).count == 7)
    }

    /// palRGB, the Mandala's and the Burst's: Purple, Rainbow and Ember the cosine palettes unrounded, 0 to 1, and Cover
    /// the cover's blend over 255 - at t = k/8 to 10 (their hues run on).
    @Test func palRGBIsThePrototypes() {
        let rows = vectors?["palRGB"]?.array ?? [], page: [CoverColours.RGB] = [[192, 132, 252], [244, 114, 182], [125, 211, 252]]
        let which: [Int: VisualOptions.Colour] = [3: .cover, 0: .purple, 1: .rainbow, 2: .ember]
        var worst = 0.0
        #expect(rows.count == 4)
        for row in rows {
            let colour = which[row["which"]?.int ?? -1] ?? .cover
            for (k, rgb) in (row["rgb"]?.array ?? []).enumerated() {
                let w = VisualVectorTests.numbers(rgb), got = CoverColours.palRGB(Double(k) / 8, colour, page)
                worst = Swift.max(worst, abs(got.x - w[0]), abs(got.y - w[1]), abs(got.z - w[2]))
            }
        }
        #expect(worst < 1e-9, "worst \(worst)")
        // the rounded palette (the Rainbow's stops, the Spectrum's) unchanged by the shared cosine
        #expect(CoverColours.palette(0.72, 1) == CoverColours.RGB(104, 249, 29))
    }

    /// By Sound's ease frame by frame (index.html:551-555): toward the eight rings' three colours over 0.12 s of each
    /// frame's time; Cover sets it to the cover's first, Purple to (192, 132, 252), and By Sound eases on from there.
    @Test func bySoundIsThePrototypes() {
        let frames = vectors?["bySound"]?["frames"]?.array ?? []
        let cover = (vectors?["bySound"]?["cover"]?.array ?? []).map { VisualVectorTests.numbers($0) }.map { CoverColours.RGB($0[0], $0[1], $0[2]) }
        var was = CoverColours.RGB(192, 132, 252), worst = 0.0
        #expect(frames.count == 60 && cover.count == 3)
        for row in frames {
            let a = row.array ?? [], dt = a[0].double ?? 0, words = a[1].string ?? "", r = VisualVectorTests.numbers(a[2]), want = VisualVectorTests.numbers(a[3])
            let rings = SIMD8<Float>(Float(r[0]), Float(r[1]), Float(r[2]), Float(r[3]), Float(r[4]), Float(r[5]), Float(r[6]), Float(r[7]))
            was = words == "sound" ? VisualOptions.bySound(was, rings, dt: dt) : words == "cover" ? cover[0] : [192, 132, 252]
            worst = Swift.max(worst, abs(was.x - want[0]) / Swift.max(1, want[0]), abs(was.y - want[1]) / Swift.max(1, want[1]), abs(was.z - want[2]) / Swift.max(1, want[2]))
        }
        #expect(worst < 1e-9, "worst \(worst)")
    }

    /// A Mandala or a Burst run over MandalaTests' inputs against an `options` run of the fixture, `act` before each frame.
    static func replay<M>(_ frames: [JSONValue], _ motion: M, step: (M, VisualReading, Double) -> Void, act: (Int) -> Void,
                          uniforms: (M) -> [[Double]]) -> (worst: Double, unequal: Int, uniforms: Int, framesOff: Int) {
        var beat = 0.0, worst = 0.0, unequal = 0, count = 0, off = 0
        for (f, frame) in frames.enumerated() {
            let made = MandalaTests.input(f)
            var r = made.reading
            beat += made.dt * made.bpm / 60 + made.jump
            (r.bpm, r.beat) = (made.bpm, beat)
            act(f)
            step(motion, r, made.dt)
            let draws = (frame.array ?? []).map { VisualVectorTests.numbers($0) }, mine = uniforms(motion)
            guard draws.count == mine.count else { off += 1; continue }
            for (want, got) in zip(draws, mine) {
                for (a, b) in zip(want.dropFirst(), got) {
                    worst = Swift.max(worst, abs(a - b) / Swift.max(1, abs(a)))
                    (unequal, count) = (unequal + (Float(a) == Float(b) ? 0 : 1), count + 1)
                }
            }
        }
        return (worst, unequal, count, off)
    }

    /// Morph Now (mMorph) in Rainbow: pressed while playing, the next form at the next frame; pressed in the pause, at
    /// the first frame that moves (530) - and the four-bar morph between them at its own four bars (394), not doubled.
    /// Every uniform the prototype's, Rainbow's colours (palRGB unrounded) stamped into each remake.
    @Test func morphNowIsMMorph() throws {
        let frames = vectors?["mandala"]?["frames"]?.array ?? [], motion = MandalaMotion()
        let forms = (vectors?["mandala"]?["forms"]?.array ?? []).map { VisualVectorTests.numbers($0).map { Int($0) } }
        motion.paint = .rainbow
        var seen: [[Int]] = []
        let got = Self.replay(frames, motion, step: { $0.step($1, dt: $2) }, act: { (f: Int) -> Void in
            if f == 100 || f == 505 { motion.morphNow() }
            if f > 0, seen.last?[1] != motion.formAt { seen.append([f - 1, motion.formAt]) }
        }, uniforms: { (m: MandalaMotion) -> [[Double]] in (0..<m.remakes).map { MandalaTests.numbers(m.feeds[$0]) } + [MandalaTests.numbers(m.show)] })
        if seen.last?[1] != motion.formAt { seen.append([frames.count - 1, motion.formAt]) }
        #expect(forms == [[100, 1], [394, 2], [530, 3]] && seen.filter { $0[1] > 0 } == forms, "\(seen)")
        #expect(got.framesOff == 0 && got.worst < 1e-6 && got.unequal * 1_000 < got.uniforms, "\(got)")
    }

    /// The Burst in Ember, then Rainbow from frame 510 in the pause: its show's colours the prototype's, the whole
    /// picture's at that frame though nothing moves (ruled: its picture holds brightness alone).
    @Test func theBurstsColourIsThePrototypes() throws {
        let frames = vectors?["burst"]?["frames"]?.array ?? [], motion = BurstMotion()
        motion.paint = .ember
        var before = BurstMotion.Show(), at510 = BurstMotion.Show()
        let got = Self.replay(frames, motion, step: { $0.step($1, dt: $2) }, act: { (f: Int) -> Void in
            if f == 510 { (before, motion.paint) = (motion.show, .rainbow) }
        }, uniforms: { (m: BurstMotion) -> [[Double]] in
            if m.paint == .rainbow && at510.p1 == SIMD4<Float>() { at510 = m.show }
            return (0..<m.remakes).map { BurstTests.numbers(m.feeds[$0]) } + [BurstTests.numbers(m.show)]
        })
        #expect(got.framesOff == 0 && got.worst < 1e-6 && got.unequal * 1_000 < got.uniforms, "\(got)")
        #expect(MandalaTests.input(510).dt == 0 && before.go == at510.go && before.p1 != at510.p1)
    }

    // MARK: through VisualFrame

    /// `seconds` of noise at 48 kHz (1 s of silence after it) read in 800-frame blocks, `shown` shown; then `hold` frames
    /// of the same window (a pause).
    static func play(_ frame: VisualFrame, _ shown: VisualFrame.Shown, hold: Int = 0, seconds: Int = 1, amplitude: Float = 0.5) -> MadeTap {
        let tap = MadeTap(MadeSignals.noise(48_000 * seconds, seed: 11, amplitude: amplitude) + [Float](repeating: 0, count: 48_000), rate: 48_000)
        for end in stride(from: 800, through: 48_000 * seconds, by: 800) { tap.window(to: end) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: shown) } }
        for _ in 0..<hold { tap.window(to: 48_000 * seconds) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: shown) } }
        return tap
    }

    /// At the defaults, the Spectrum's levels are today's: a SpectrumBars of 112 fed the reader's spectra at VisualFrame.fall.
    @Test func theDefaultsDrawAsToday() {
        let tap = MadeTap(MadeSignals.dotted(seconds: 2, rate: 48_000, kick: true), rate: 48_000), frame = VisualFrame()
        var today: SpectrumBars?
        for end in stride(from: 800, through: 96_000, by: 800) {
            tap.window(to: end) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .spectrum) }
            guard let s = frame.reader.spectrum else { continue }
            if today == nil { today = SpectrumBars(count: 112, rate: 48_000, long: SoundSizes(rate: 48_000).long, short: SoundSizes(rate: 48_000).short) }
            today?.feed(short: s.short, long: s.long, dt: 1.0 / 60, fall: VisualFrame.fall)
        }
        #expect(frame.bars?.now == today?.now && frame.bars?.cap == today?.cap && frame.bars?.ref == today?.ref && frame.sound == nil)
        #expect(frame.mandala.paint == .cover && frame.burst.paint == .cover)
    }

    /// Detail moved in a pause: the new slices take the old ones' levels by place at once - never an empty curve.
    @Test func aDetailChangeInAPauseCarriesTheLevels() throws {
        let frame = VisualFrame()
        _ = Self.play(frame, .spectrum, hold: 30)
        let was = try #require(frame.bars)
        frame.options.detail = 8
        frame.read(nil, shows: 0, dt: 1.0 / 60, shown: .spectrum)
        let now = try #require(frame.bars)
        let places: [Int] = (0..<8).map { (b: Int) -> Int in b * 112 / 8 }
        #expect(now.now == places.map { was.now[$0] } && now.cap == places.map { was.cap[$0] })
        #expect(now.ref == was.ref && now.now.max()! > 0.3)
    }

    /// Decay is read each frame: after the sound stops, 0 (0.03 s) falls faster than 100 (1 s).
    @Test func decayIsReadEachFrame() {
        var tops: [Float] = []
        for decay in [0, 100] {
            let frame = VisualFrame()
            frame.options.spectrumDecay = decay
            let tap = Self.play(frame, .spectrum)
            for end in stride(from: 48_800, through: 60_000, by: 800) { tap.window(to: end) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .spectrum) } }
            tops.append(frame.bars?.now.max() ?? 0)
        }
        #expect(tops[0] < tops[1], "\(tops)")
    }

    /// The Wave's Decay changes the trail on the trace it has (room made for 1.5 s); "Off" draws no trail.
    @Test func theWavesDecayKeepsItsTrace() throws {
        let frame = VisualFrame(), shown = VisualFrame.Shown.wave(prototypeSpan: false, twoLines: false)
        frame.options.waveDecay = 100
        _ = Self.play(frame, shown, seconds: 2)
        let trace = try #require(frame.trace)
        var long = 0, none = 0
        trace.trail(0) { _, _ in long += 1 }
        for decay in [5, 0] {   // 0.00375 s and 0: both Off
            frame.options.waveDecay = decay
            frame.read(nil, shows: 0, dt: 1.0 / 60, shown: shown)
            trace.trail(0) { _, _ in none += 1 }
        }
        #expect(frame.trace === trace && trace.decay == 0 && long >= 25 && none == 0, "\(long) shapes drawn at 1.5 s")
    }

    /// Lines changed in a pause: the Wave made again takes the window's last sound at once, at full ease - not a flat line.
    @Test func linesMadeAgainInAPauseTakeTheLastSound() throws {
        let frame = VisualFrame()
        let tap = Self.play(frame, .wave(prototypeSpan: false, twoLines: false), hold: 30)
        tap.window(to: 48_000) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .wave(prototypeSpan: false, twoLines: true)) }
        let trace = try #require(frame.trace)
        #expect(trace.lines == 2 && trace.line(0).map(abs).max()! > 0.2 && trace.line(1).map(abs).max()! > 0.2)
    }

    /// (The fix round) A quiet song, its peak 0.05 - under a new trace's 0.2 - made again by Lines in a pause, both ways:
    /// drawn as high as before, the old trace's held peak carried (the prototype's one wPeak), not at a quarter of it.
    @Test func linesMadeAgainInAPauseKeepTheHeldPeak() throws {
        let frame = VisualFrame(), one = VisualFrame.Shown.wave(prototypeSpan: false, twoLines: false)
        let tap = Self.play(frame, one, hold: 30, seconds: 3, amplitude: 0.05)
        var high = try #require(frame.trace).line(0).map(abs).max()!
        #expect(high > 0.5, "the quiet song's line, settled: \(high)")
        for lines in [2, 1] {
            tap.window(to: 3 * 48_000) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .wave(prototypeSpan: false, twoLines: lines == 2)) }
            let trace = try #require(frame.trace), now = trace.line(lines - 1).map(abs).max()!
            #expect(trace.lines == lines && abs(now / high - 1) < 0.05, "Lines \(lines): \(now) against \(high)")
            high = now
        }
    }

    /// Scale changed in a pause: the picture begins again at once on the new scale; Speed's columns a second; Fast at 60
    /// and at 30 frames a second stays at or under `most` a frame, so `widest` holds.
    @Test func scaleAndSpeedThroughTheFrame() throws {
        let frame = VisualFrame()
        _ = Self.play(frame, .spectrograph, hold: 30)
        let was = try #require(frame.columns)
        frame.options.linear = true
        frame.read(nil, shows: 0, dt: 1.0 / 60, shown: .spectrograph)
        let now = try #require(frame.columns)
        #expect(was.log && !now.log && now.rate == was.rate && now.head == 0)
        for fps in [60.0, 30.0] {
            var c = SpectrographColumn(rate: 48_000, long: 8_192), each: [Int] = []
            for _ in 0..<120 {
                c.feed(nil, dt: 1 / fps, speed: 180)
                each.append(c.added)
            }
            #expect(each.max()! <= SpectrographColumn.most && abs(each.reduce(0, +) - Int(120 * 180 / fps)) <= 1, "Fast at \(fps): \(Set(each))")
        }
        #expect(SpectrographColumn.most == 8 && SpectrographColumn.widest == 2_016)
        let slow = VisualFrame(), tap = MadeTap(MadeSignals.noise(96_000, seed: 12, amplitude: 0.5), rate: 48_000)
        slow.options.speed = 40
        var added = 0
        for (k, end) in stride(from: 800, through: 96_000, by: 800).enumerated() {
            tap.window(to: end) { slow.read($0, shows: 0, dt: 1.0 / 60, shown: .spectrograph) }
            added += k >= 60 ? slow.columns?.added ?? 0 : 0
        }
        #expect(abs(added - 40) <= 1, "\(added) columns in a second at Slow")
    }

    /// The Wave's one colour: none for Cover (its three across), Purple's own, and By Sound eased each frame - in a
    /// pause too, toward the rings as they were left; the Mandala's and the Burst's Colour handed on each frame.
    @Test func theColoursThroughTheFrame() throws {
        let frame = VisualFrame(), shown = VisualFrame.Shown.wave(prototypeSpan: false, twoLines: false)
        frame.options.waveColour = .purple
        _ = Self.play(frame, shown)
        #expect(frame.sound == CoverColours.RGB(192, 132, 252))
        frame.options.waveColour = .bySound
        var seen: [CoverColours.RGB] = []
        for _ in 0..<60 {
            frame.read(nil, shows: 0, dt: 1.0 / 60, shown: shown)
            seen.append(try #require(frame.sound))
        }
        #expect(seen[0] != seen[1] && seen[58] != seen[1] && abs(seen[59].x - seen[58].x) < 0.1)
        frame.options.waveColour = .cover
        (frame.options.mandalaColour, frame.options.burstColour) = (.ember, .rainbow)
        frame.read(nil, shows: 0, dt: 1.0 / 60, shown: shown)
        #expect(frame.sound == nil && frame.mandala.paint == .ember && frame.burst.paint == .rainbow)
    }
}
