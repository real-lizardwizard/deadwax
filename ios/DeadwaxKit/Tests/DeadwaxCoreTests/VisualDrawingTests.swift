import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizers' first drawings, V3a (notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)"): the
/// picture placed at what the ear hears, a reader come back late, the Wave's newest trigger on made sound, the Spectrum's
/// levels and the colours held to the approved prototype's own (Fixtures/visualizer/visualizer-vectors.json), and a
/// frame's cost.
@Suite struct VisualDrawingTests {
    let fixture: JSONValue

    init() throws { fixture = try Fixtures.json("visualizer/visualizer-vectors.json") }

    /// Host ticks of a nanosecond here.
    static let tick = 1e-9

    /// The window of `sound` to `end` - 65,536 frames at most - `since` frames after its last break, its render host time.
    static func window<T>(_ sound: [Float], to end: Int, since: Int? = nil, rate: Double = 48_000, host: UInt64?,
                          _ body: (SoundWindow) -> T) -> T {
        sound.withUnsafeBufferPointer { (all: UnsafeBufferPointer<Float>) -> T in
            let n = Swift.min(end, 65_536), w = UnsafeBufferPointer(rebasing: all[end - n..<end])
            return body(SoundWindow(rate: rate, left: w, right: w, end: Int64(end), since: Swift.min(n, since ?? n),
                                    renderSample: nil, renderHost: host, received: 0))
        }
    }

    // MARK: the heard placement

    @Test func theWindowEndsAtTheFrameHeard() {
        let sound = [Float](repeating: 0, count: 200_000)
        var place = HeardPlace()
        // its end heard 10 ms + 20 ms after the frame shows: 30 ms back, 1,440 frames at 48 kHz
        let cut = Self.window(sound, to: 96_000, host: 1_010_000_000) { (w: SoundWindow) -> (Int64, Int, Int, UInt64?) in
            let c = place.cut(w, shows: 1_000_000_000, latency: 0.02, secondsPerTick: Self.tick, keep: 8_192)
            return (c.end, c.left.count, c.since, c.renderHost)
        }
        #expect(cut.0 == 96_000 - 1_440 && cut.1 == 65_536 - 1_440 && cut.2 == 65_536 - 1_440 && place.hold == 1_440)
        #expect(cut.3 == 1_010_000_000 - 30_000_000, "its render host time moved back with it")
        // no render host time: no hold
        var bare = HeardPlace()
        let end = Self.window(sound, to: 96_000, host: nil) {
            bare.cut($0, shows: 1_000_000_000, latency: 0.02, secondsPerTick: Self.tick, keep: 8_192).end
        }
        #expect(end == 96_000 && bare.hold == 0)
        // a window ahead of the ear never leads it: no frame made up
        var late = HeardPlace()
        let shown = Self.window(sound, to: 96_000, host: 1_000_000_000) {
            late.cut($0, shows: 1_100_000_000, latency: 0.02, secondsPerTick: Self.tick, keep: 8_192).end
        }
        #expect(shown == 96_000 && late.hold == 0)
    }

    /// 60 frames a second at 48 kHz, the render 12 ms ahead of each frame with 3 ms of jitter, the output's latency
    /// 20 ms +-5 ms of jitter, then 200 ms from frame 100 and 20 ms again from 200: the cut end never goes back, and a
    /// reader of the cut windows never takes one as a tap begun again.
    @Test func theHeldEndNeverGoesBackWhateverTheLatencyDoes() {
        let tap = MadeTap(MadeSignals.dotted(seconds: 6, rate: 48_000, kick: true), rate: 48_000)
        var place = HeardPlace(), s: UInt32 = 9, ends: [Int64] = [], holds: [Int] = []
        let reader = VisualReader()
        for f in 0..<300 {
            s = MadeSignals.lcg(s)
            let jitter = Double(s % 1_000) / 1_000 - 0.5, end = 8_192 + 800 * f, shows = UInt64(f) * 16_666_667
            let latency = f >= 100 && f < 200 ? 0.2 : 0.02 + 0.01 * jitter
            let host = shows + UInt64(12_000_000 + 3_000_000 * jitter)
            tap.window(to: end) { (w: SoundWindow) -> Void in
                let timed = SoundWindow(rate: w.rate, left: w.left, right: w.right, end: w.end, since: w.since,
                                        renderSample: nil, renderHost: host, received: 0)
                let cut = place.cut(timed, shows: shows, latency: latency, secondsPerTick: Self.tick, keep: 8_192)
                _ = reader.read(cut)
                (ends, holds) = (ends + [cut.end], holds + [place.hold])
            }
        }
        #expect(zip(ends, ends.dropFirst()).allSatisfy { $0 <= $1 }, "the cut end never went back")
        #expect(reader.plans == 1 && reader.lost == 0 && reader.hops == Int(ends.last!) / 480, "the reader never began again")
        // the jump up: held still until the ear caught up - (212 - 32) ms of frames at 800 a frame, about 11 frames
        let still = (100..<200).prefix { ends[$0] == ends[99] }.count
        #expect(still >= 9 && still <= 12, "held still for \(still) frames")
        #expect(abs(holds[190] - 10_176) < 200, "then 212 ms back: \(holds[190])")
        // and down again: a step forward at once, to about 32 ms back
        #expect(abs(holds[200] - 1_536) < 400 && ends[200] - ends[199] > 8_000, "\(holds[200]), \(ends[200] - ends[199])")
    }

    @Test func atABreakThePictureStepsToItAndWaits() {
        let sound = [Float](repeating: 0, count: 200_000), b = 100_000
        var place = HeardPlace(), ends: [Int64] = []
        for end in [b - 800, b + 500, b + 1_300, b + 2_100] {
            Self.window(sound, to: end, since: end > b ? end - b : nil, host: 1_010_000_000) { (w: SoundWindow) -> Void in
                ends.append(place.cut(w, shows: 1_000_000_000, latency: 0.02, secondsPerTick: Self.tick, keep: 8_192).end)
            }
        }
        #expect(ends == [Int64(b - 800 - 1_440), Int64(b), Int64(b), Int64(b + 2_100 - 1_440)])
    }

    /// AirPlay's 2 s: held back only as far as the history leaves after the long FFT; the picture leads by the rest.
    @Test(arguments: [48_000.0, 192_000])
    func theHoldIsCappedByTheHistory(rate: Double) {
        let sound = [Float](repeating: 0, count: 300_000), long = SoundSizes(rate: rate).long
        var place = HeardPlace()
        let end = Self.window(sound, to: 300_000, rate: rate, host: 1_000_000_000) {
            place.cut($0, shows: 1_000_000_000, latency: 2, secondsPerTick: Self.tick, keep: long).end
        }
        #expect(place.hold == 65_536 - long && end == Int64(300_000 - 65_536 + long))
        print("Heard placement at \(Int(rate)) Hz: 2 s asked, \(place.hold) frames held (\(Double(place.hold) / rate) s)")
    }

    @Test func aTapBegunAgainStartsAgain() {
        let sound = [Float](repeating: 0, count: 300_000)
        var place = HeardPlace()
        let ends = [200_000, 30_000].map { (end: Int) -> Int64 in
            Self.window(sound, to: end, host: 1_010_000_000) {
                place.cut($0, shows: 1_000_000_000, latency: 0.02, secondsPerTick: Self.tick, keep: 8_192).end
            }
        }
        #expect(ends == [200_000 - 1_440, 30_000 - 1_440])
    }

    // MARK: a reader come back late

    /// Clicks at 120 to 21 s, then silence; the reader reads to 10 s, then not until 25 s - at 48 kHz 1,367 hops gone.
    @Test(arguments: [48_000.0, 192_000])
    func aReaderFarBehindStartsAgainPastTheGap(rate: Double) {
        let tap = MadeTap(MadeSignals.sum(MadeSignals.clicks(bpm: 120, seconds: 21, rate: rate),
                                          [Float](repeating: 0, count: Int(rate * 25))), rate: rate)
        let reader = VisualReader(), end = Int(rate * 25), n = SoundSizes(rate: rate).short
        tap.read(reader, at: tap.ends(every: Int(rate / 60), to: Int(rate * 10)))
        let (bpm, beat, locked) = (reader.tempo.bpm, reader.clock.beat, reader.tempo.locked)
        let clock = ContinuousClock(), took = clock.measure { _ = tap.window(to: end) { reader.read($0) } }
        // the hops whose short FFT begins before the window's first frame: hop(j) - n < end - 65,536
        let gone = (100 * (end - 65_536 + n - 1) + 49) / Int(rate) - 1_000
        #expect(locked && abs(bpm / 120 - 1) < 0.01, "locked at 10 s: \(bpm)")
        #expect(reader.lost == gone && reader.starts == 1 && reader.hops == 2_500 && (rate != 48_000 || gone == 1_367),
                "lost \(reader.lost) of \(gone)")
        #expect(reader.curve.slots.allSatisfy { $0 == 0 }, "the curve emptied, and only silence read since")
        #expect(!reader.tempo.locked && reader.tempo.bpm == bpm, "the lock gone, the tempo kept")
        #expect(abs(reader.clock.beat - (beat + 1_500 * 0.01 * bpm / 60)) < 1e-9, "the beat on at the kept tempo")
        print("A late read at \(Int(rate)) Hz: \(took) (\(gone) hops gone, \(2_500 - 1_000 - gone) read)")
    }

    /// (Review) Steady clicks after the gap too, read where no tempo find falls - 192 kHz, the 30 hops after it - so a
    /// kept lock, or a curve not emptied, would show.
    @Test func aStartAgainEmptiesTheCurveAndLetsTheLockGo() {
        let rate = 192_000.0, tap = MadeTap(MadeSignals.clicks(bpm: 120, seconds: 26, rate: rate, from: 0.25), rate: rate)
        let reader = VisualReader()
        tap.read(reader, at: tap.ends(every: 3_200, to: 1_920_000))
        let (bpm, beat) = (reader.tempo.bpm, reader.clock.beat)
        #expect(reader.tempo.locked && abs(bpm / 120 - 1) < 0.01, "locked at 10 s: \(bpm)")
        _ = tap.window(to: 2_540 * 1_920) { reader.read($0) }
        // gone: hop(j) - 8,192 < the window's first frame, to j = 2,510; read 2,511-2,540 - no 50th, so no tempo find -
        // with the click at 25.25 s (hop 2,525) among them
        #expect(reader.lost == 1_510 && reader.starts == 1 && reader.hops == 2_540, "lost \(reader.lost)")
        #expect(!reader.tempo.locked && reader.tempo.bpm == bpm, "the lock gone, the tempo kept")
        #expect((0..<1_170).allSatisfy { reader.curve.oldest($0) == 0 } && (1_170..<1_200).contains { reader.curve.oldest($0) > 0 },
                "the curve emptied, then the click after the gap")
        #expect(abs(reader.clock.beat - (beat + 1_540 * 0.01 * bpm / 60)) < 1e-9, "the beat on at the kept tempo")
    }

    /// The edge: 1,199 gone hops are walked one by one, 1,200 are skipped in one step.
    @Test func rightAtTheEdge() {
        let tap = MadeTap(MadeSignals.clicks(bpm: 120, seconds: 24, rate: 48_000), rate: 48_000)
        let clock = ContinuousClock()
        #if DEBUG
        let samples = 1
        #else
        let samples = 5
        #endif
        for (end, gone) in [(1_119_488, 1_199), (1_119_489, 1_200)] {
            // the best of several: each late read by a reader of its own read to 10 s, each first read by a new one
            var took = Duration.seconds(1), first = Duration.seconds(1)
            for _ in 0..<samples {
                let reader = VisualReader(), fresh = VisualReader()
                tap.read(reader, at: tap.ends(every: 4_800, to: 480_000))
                let (lost, beat) = (reader.lost, reader.clock.beat)
                took = Swift.min(took, clock.measure { _ = tap.window(to: end) { reader.read($0) } })
                #expect(reader.lost - lost == gone && reader.starts == (gone >= 1_200 ? 1 : 0), "\(gone): \(reader.lost - lost)")
                #expect(reader.clock.beat > beat, "the beat never goes back")
                // beside it, what any reader's first read of the same window costs: its every hop
                first = Swift.min(first, clock.measure { _ = tap.window(to: end) { fresh.read($0) } })
            }
            print("A late read, \(gone) hops gone: \(took); a new reader's first read of the window: \(first) (the best of \(samples))")
            #if !DEBUG
            // the gap costs nothing: starting again costs what reading the window's own hops does
            #expect(gone < 1_200 || took < first * 1.5, "\(took) against \(first)")
            #endif
        }
    }

    // MARK: the Wave's newest trigger

    /// Reads every `piece` frames of `sound` at `rate` into a trace, `dt` apart; each frame's trigger and line handed on.
    static func trace(_ sound: [Float], rate: Double, piece: Int, dt: Double, span: Int? = nil,
                      _ each: (Int, WaveTrace) -> Void = { _, _ in }) -> WaveTrace {
        let trace = WaveTrace(rate: rate, span: span), tap = MadeTap(sound, rate: rate)
        for end in stride(from: 8_192, through: sound.count, by: piece) {
            tap.window(to: end) { trace.feed($0, dt: dt) }
            each(end, trace)
        }
        return trace
    }

    @Test(arguments: [(440.0, 48_000.0), (40, 48_000), (440, 192_000)])
    func theWaveStandsStillOnASteadyTone(hz: Double, rate: Double) {
        let sound = MadeSignals.sine(hz, seconds: 2, rate: rate)
        var last: [Float]?, moved: Float = 0, ages: [Int] = []
        _ = Self.trace(sound, rate: rate, piece: Int(rate / 60), dt: 1.0 / 60) { (end: Int, t: WaveTrace) -> Void in
            let line = Array(t.line(0))
            if end > Int(rate / 2), let last { moved = Swift.max(moved, zip(line, last).map { abs($0 - $1) }.max() ?? 0) }
            (last, ages) = (line, ages + [end - Int(t.start) - t.width])
        }
        let scale = SoundSizes(rate: rate).scale, (lo, hi) = (300 * scale, 1_500 * scale)
        // a crossing falls between samples: up to one sample's step, where a scrolling wave would move by up to 2
        #expect(moved < 0.1, "the line moved by \(moved) from frame to frame")
        #expect(abs(last![0]) < 0.1 && last![8] > last![0], "it begins at a rising crossing: \(last![0]), \(last![8])")
        #expect(ages.allSatisfy { Double($0) >= lo && Double($0) <= hi }, "its newest frame 6-31 ms old: \(ages.min()!)-\(ages.max()!)")
    }

    /// The prototype's own span searches its whole 8,192: on a steady tone it draws older sound than the newest span.
    @Test func thePrototypesSpanDrawsOlderSound() {
        let sound = MadeSignals.sine(440, seconds: 1, rate: 48_000)
        var newest: [Int] = [], old: [Int] = []
        _ = Self.trace(sound, rate: 48_000, piece: 800, dt: 1.0 / 60) { newest.append($0 - Int($1.start)) }
        _ = Self.trace(sound, rate: 48_000, piece: 800, dt: 1.0 / 60, span: WaveTrace.prototypeSpan) { old.append($0 - Int($1.start)) }
        let mean = { (a: [Int]) in Double(a.reduce(0, +)) / Double(a.count) / 48 }
        #expect(newest.max()! <= 2_780 && mean(old) > mean(newest) + 20, "newest \(mean(newest)) ms, prototype's \(mean(old)) ms")
        print("The Wave's age (its first frame) on 440 Hz: newest span \(mean(newest)) ms, the prototype's \(mean(old)) ms")
    }

    /// A kick in silence: the line flat before it, the kick drawn from inside the newest span while it sounds.
    @Test func aKickIsDrawnFromTheNewestSound() {
        var sound = [Float](repeating: 0, count: 48_000)
        MadeSignals.kick(into: &sound, at: 24_000, amplitude: 0.8, rate: 48_000)
        var before: Float = 0, during: Float = 0, ages: [Int] = []
        _ = Self.trace(sound, rate: 48_000, piece: 800, dt: 1.0 / 60) { (end: Int, t: WaveTrace) -> Void in
            let top = t.line(0).map(abs).max() ?? 0
            if end < 24_000 { before = Swift.max(before, top) }
            if end > 26_000 && end < 34_000 { (during, ages) = (Swift.max(during, top), ages + [end - Int(t.start) - t.width]) }
        }
        #expect(before < 0.01 && during > 0.5, "flat \(before), then \(during)")
        #expect(ages.allSatisfy { $0 >= 300 && $0 <= 1_500 }, "\(ages)")
    }

    @Test func theTrailIsKeptOnTime() {
        let tap = MadeTap(MadeSignals.sine(220, seconds: 4, rate: 48_000), rate: 48_000), sound = Array(tap.left.prefix(144_000))
        // 120 frames a second: 60 shapes a second kept, as at 60 - one a frame there
        let fast = Self.trace(sound, rate: 48_000, piece: 400, dt: 1.0 / 120), slow = Self.trace(sound, rate: 48_000, piece: 800, dt: 1.0 / 60)
        let frames = (144_000 - 8_192) / 800 + 1
        #expect(abs(fast.pushes - slow.pushes) <= 1 && slow.pushes == frames, "\(fast.pushes), \(slow.pushes) of \(frames)")
        var alphas: [Double] = []
        fast.trail(0) { alphas.append($1) }
        #expect(alphas.count <= 16 && alphas.count >= 14 && zip(alphas, alphas.dropFirst()).allSatisfy { $0 < $1 }, "\(alphas)")
        // a stall: a tenth of a second at once keeps one shape - and the half second after it at 120 Hz no more than its 30
        let pushed = fast.pushes
        tap.window(to: 148_800) { fast.feed($0, dt: 0.1) }
        #expect(fast.pushes == pushed + 1)
        for end in stride(from: 149_200, through: 172_800, by: 400) { tap.window(to: end) { fast.feed($0, dt: 1.0 / 120) } }
        #expect(fast.pushes - pushed - 1 >= 29 && fast.pushes - pushed - 1 <= 31, "\(fast.pushes - pushed - 1) after the stall")
        // nothing new: the trail ages away, the line settles where the newest sound put it and holds (its time counted:
        // framesWithNothingNewCountTheirTime)
        fast.feed(nil, dt: 0.3)
        var left = 0
        fast.trail(0) { _, _ in left += 1 }
        let line = Array(fast.line(0))
        fast.feed(nil, dt: 0.3)
        #expect(left == 0 && zip(fast.line(0), line).allSatisfy { abs($0 - $1) < 1e-4 } && line.map(abs).max()! > 0.5)
    }

    /// (Review) A frame with nothing new counts its time: at 120 Hz with every other frame bringing nothing, 60 shapes a
    /// second; and it moves the line (the ease, the peak's fall) as the same sound brought again would.
    @Test func framesWithNothingNewCountTheirTime() {
        var sound = MadeSignals.sine(220, amplitude: 0.1, seconds: 3, rate: 48_000)
        for i in 48_000..<96_000 { sound[i] *= 6 }
        let tap = MadeTap(sound, rate: 48_000), halves = WaveTrace(rate: 48_000), twice = WaveTrace(rate: 48_000)
        var frames = 0, worst: Float = 0
        for end in stride(from: 8_192, through: 128_192, by: 800) {
            tap.window(to: end) { (w: SoundWindow) -> Void in
                halves.feed(w, dt: 1.0 / 120)
                twice.feed(w, dt: 1.0 / 120)
                twice.feed(w, dt: 1.0 / 120)
            }
            halves.feed(nil, dt: 1.0 / 120)
            frames += 1
            worst = Swift.max(worst, zip(halves.line(0), twice.line(0)).map { abs($0 - $1) }.max() ?? 0)
        }
        #expect(abs(halves.pushes - frames) <= 1, "\(halves.pushes) shapes in \(frames) sixtieths")
        #expect(worst < 1e-5, "the line apart from the same sound fed twice by \(worst)")
    }

    /// (Review) The Spectrum's levels count the time of frames with nothing new: blocks of 1,024 frames drawn at 120 Hz
    /// (about 39% of frames fresh) fall after the sound stops as an all-fresh run's do.
    @Test func theLevelsFallOnFramesWithNothingNew() {
        let noise = MadeSignals.noise(48_000, seed: 3, amplitude: 0.5)
        let tap = MadeTap(noise + [Float](repeating: 0, count: 48_000), rate: 48_000)
        var tops: [[Float]] = [[], []]
        for (run, block) in [1, 1_024].enumerated() {
            let frame = VisualFrame()
            for f in 1...240 {
                let end = f * 400 / block * block
                tap.window(to: Swift.max(block, end)) { frame.read($0, shows: 0, dt: 1.0 / 120, shown: .spectrum) }
                tops[run].append(frame.bars?.now.max() ?? 0)
            }
        }
        // 0.2 s after the sound stops (frame 144), and on to 0.5 s
        let gaps = (144..<180).map { abs(tops[0][$0] - tops[1][$0]) }
        print("Levels 0.2 s after the sound stops: all fresh \(tops[0][143]), blocks of 1,024 \(tops[1][143])")
        #expect(gaps.max()! < 0.08, "apart by \(gaps.max()!)")
    }

    /// (Review) Nothing before the newest break is drawn: after Listen goes off and on, the window's older sound is
    /// another listening's. 1 s of loud noise, a break, then 500 frames of silence: the Spectrum's FFTs and the Wave's
    /// line see only silence.
    @Test func nothingBeforeTheNewestBreakIsDrawn() {
        var tap = MadeTap(MadeSignals.noise(48_000, seed: 5, amplitude: 0.8) + [Float](repeating: 0, count: 48_000), rate: 48_000)
        tap.breaks = [48_000]
        let reader = VisualReader(), trace = WaveTrace(rate: 48_000)
        reader.wants = .spectrum
        tap.window(to: 48_500) { (w: SoundWindow) -> Void in
            _ = reader.read(w)
            trace.feed(w, dt: 1.0 / 60)
        }
        let s = reader.spectrum!, loudest = (s.short.max() ?? 0, s.long.max() ?? 0), drawn = trace.line(0).map(abs).max() ?? 0
        #expect(loudest.0 < 1e-13 && loudest.1 < 1e-13 && drawn == 0, "the spectrum's loudest \(loudest), the line's \(drawn)")
    }

    /// (Review 2) A pause: sound dying away, then 5 s with nothing new - the window as it was at 60 Hz, none at 120 (the
    /// nil path) - each drawing counts at most a tenth of a second of it, then holds exactly, its trail alone fading, as
    /// the prototype's does; sound again carries on, with no burst of shapes.
    @Test(arguments: [60.0, 120.0]) func aPauseHoldsBothDrawings(fps: Double) {
        let piece = Int(48_000 / fps), dt = 1 / fps, firm = Int((0.1 * fps).rounded(.up)) + 1
        var sound = MadeSignals.noise(96_000, seed: 7, amplitude: 0.5)
        for i in 0..<48_000 { sound[i] *= Float(exp(-Double(i) / 14_400)) }
        let tap = MadeTap(sound, rate: 48_000)
        for shown: VisualFrame.Shown in [.spectrum, .wave(prototypeSpan: false, twoLines: false)] {
            let frame = VisualFrame()
            for end in stride(from: piece, through: 48_000, by: piece) { tap.window(to: end) { frame.read($0, shows: 0, dt: dt, shown: shown) } }
            let state = { (frame.bars?.now ?? [], frame.bars?.cap ?? [], frame.bars?.ref ?? 0, frame.trace.map { Array($0.line(0)) } ?? []) }
            var held = state(), moved: [Int] = []
            for f in 1...Int(5 * fps) {
                if fps == 60 { tap.window(to: 48_000) { frame.read($0, shows: 0, dt: dt, shown: shown) } } else { frame.read(nil, shows: 0, dt: dt, shown: shown) }
                if f == firm { held = state() }
                let now = state()
                if f > firm && (now.0 != held.0 || now.1 != held.1 || now.2 != held.2 || now.3 != held.3) { moved.append(f) }
            }
            var left = 0
            frame.trace?.trail(0) { _, _ in left += 1 }
            #expect(moved.isEmpty && left == 0, "\(shown) at \(fps) Hz: moved at \(moved.prefix(3)) of \(moved.count) frames; \(left) shapes left")
            let pushed = frame.trace?.pushes ?? 0
            for end in stride(from: 48_000 + piece, through: 72_000, by: piece) { tap.window(to: end) { frame.read($0, shows: 0, dt: dt, shown: shown) } }
            let again = state(), shapes = (frame.trace?.pushes ?? 0) - pushed
            #expect(again.0 != held.0 && again.2 > held.2 || again.3 != held.3, "\(shown) at \(fps) Hz: carries on")
            #expect(frame.trace == nil || (shapes >= 28 && shapes <= 32), "\(shown) at \(fps) Hz: \(shapes) shapes in the half second after")
        }
    }

    // MARK: the prototype's own: the Spectrum's levels, the colours

    /// export-visualizer-vectors.cjs `madeBarsDb`: frame f's dB at n bins, the long analyser's (0) or the short's (1).
    static func madeBarsDb(_ f: Int, _ n: Int, _ which: Int) -> [Float] {
        var s = UInt32(truncatingIfNeeded: f * 7_919 + 1 + which * 31)
        return (0..<n).map { (i: Int) -> Float in
            s = MadeSignals.lcg(s)
            let jitter = Double(s % 1_000) / 100
            if f < 20 { return Float(-50 + jitter) }
            if f < 40 { return -140 }
            if f < 60 { return abs(i - Int(JSMath.round(Double(n) / 10))) <= 2 ? Float(-10 - jitter) : Float(-120 + jitter) }
            if f < 75 { return Double(i) < Double(n) / 16 ? Float(-20 + jitter) : Float(-100 + jitter) }
            return -140
        }
    }

    @Test func theSpectrumsLevelsAreFeedBars() {
        let runs = fixture["bars"]?.array ?? []
        #expect(runs.count == 10)
        for run in runs {
            let rate = run["rate"]?.double ?? 0, long = Int(run["long"]?.double ?? 0), short = Int(run["short"]?.double ?? 0)
            let n = Int(run["bars"]?.double ?? 0), fall = run["fall"]?.double ?? 0, refs = VisualVectorTests.numbers(run["refs"])
            var bars = SpectrumBars(count: n, rate: rate, long: long, short: short)
            let lp = UnsafeMutableBufferPointer<Float>.allocate(capacity: long / 2), sp = UnsafeMutableBufferPointer<Float>.allocate(capacity: short / 2)
            defer { lp.deallocate(); sp.deallocate() }
            var snapshots = (run["snapshots"]?.array ?? []).makeIterator(), next = snapshots.next(), worst = 0.0
            for f in 0..<90 {
                for (i, db) in Self.madeBarsDb(f, long / 2, 0).enumerated() { lp[i] = Float(pow(10, Swift.max(-140, Double(db)) / 10)) }
                for (i, db) in Self.madeBarsDb(f, short / 2, 1).enumerated() { sp[i] = Float(pow(10, Swift.max(-140, Double(db)) / 10)) }
                bars.feed(short: sp, long: lp, dt: 1.0 / 60, fall: fall)
                #expect(abs(bars.ref - refs[f]) < 1e-4, "\(n) at \(fall) s, frame \(f): the reference")
                if let at = next, Int(at["frame"]?.double ?? -1) == f {
                    for (mine, want) in [(bars.now, at["now"]), (bars.cap, at["cap"])] {
                        worst = zip(mine, VisualVectorTests.numbers(want)).reduce(worst) { Swift.max($0, abs(Double($1.0) - $1.1)) }
                    }
                    next = snapshots.next()
                }
            }
            #expect(next == nil && worst < 2e-5, "\(Int(rate)) Hz, Detail \(n), Decay \(fall) s: worst \(worst)")
        }
    }

    @Test func theCoversColoursAreReadCovers() throws {
        let covers = fixture["covers"]?.array ?? []
        #expect(covers.count == 5)
        for cover in covers {
            let px = try #require(Data(base64Encoded: cover["pixels"]?.string ?? "")).map { $0 }
            let mine = CoverColours.of(px), want = (cover["colours"]?.array ?? []).map { VisualVectorTests.numbers($0) }
            #expect(px.count == 16_384 && mine.count == 3 && zip(mine, want).allSatisfy { $0.x == $1[0] && $0.y == $1[1] && $0.z == $1[2] },
                    "cover \(cover["cover"]?.double ?? -1): \(mine) against \(want)")
            for (k, m) in (cover["mix"]?.array ?? []).enumerated() {
                let got = CoverColours.mix(Double(k) / 64, mine), w = VisualVectorTests.numbers(m)
                #expect(abs(got.x - w[0]) < 1e-6 && abs(got.y - w[1]) < 1e-6 && abs(got.z - w[2]) < 1e-6)
            }
        }
        // a grey cover gives greys (the third), and no cover is Purple's three
        #expect(CoverColours.of([UInt8](repeating: 128, count: 16_384)) == [[232, 232, 238], [150, 150, 168], [255, 255, 255]])
        #expect(VisualFrame().reader.spectrum == nil && CoverColours.purple[0] == [124, 58, 237])
    }

    @Test func thePalettesArePal() {
        for row in fixture["palettes"]?.array ?? [] {
            let which = Int(row["which"]?.double ?? -1)
            for (k, rgb) in (row["rgb"]?.array ?? []).enumerated() {
                let w = VisualVectorTests.numbers(rgb), got = CoverColours.palette(Double(k) / 64, which)
                #expect(got == CoverColours.RGB(w[0], w[1], w[2]), "\(which) at \(k)/64")
            }
        }
    }

    // MARK: a frame

    @Test func aFrameReadsOnceAndFeedsOnlyWhatIsShown() {
        let tap = MadeTap(MadeSignals.dotted(seconds: 3, rate: 48_000, kick: true), rate: 48_000), frame = VisualFrame()
        for end in stride(from: 800, through: 48_000, by: 800) { tap.window(to: end) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .spectrum) } }
        // (V4c) the first window marks the opening, a break at its end: the reader's hops from frame 800, not 0
        #expect(frame.bars != nil && frame.trace == nil && frame.reader.spectrum != nil && frame.reader.hops == 98)
        let bars = frame.bars!.now
        for end in stride(from: 48_800, through: 96_000, by: 800) {
            tap.window(to: end) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .wave(prototypeSpan: false, twoLines: true)) }
        }
        #expect(frame.bars!.now == bars && frame.trace?.lines == 2 && frame.reader.spectrum == nil && frame.reader.hops == 198)
        let trace = frame.trace
        tap.window(to: 96_800) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: .wave(prototypeSpan: true, twoLines: true)) }
        #expect(frame.trace !== trace && frame.trace?.span == WaveTrace.prototypeSpan)
    }

    /// A frame's read and feed, 60 a second over 20 s of music, the Spectrum, the Wave and the Spectrograph (V3b): mean,
    /// 99th percentile and worst printed; in a release build the mean and the 99th held to 2 ms (the 99th, as V2a's cost:
    /// a tempo find's).
    @Test(arguments: [48_000.0, 192_000])
    func theCostOfAFrame(rate: Double) {
        let tap = MadeTap(MadeSignals.dotted(seconds: 20, rate: rate, kick: true), rate: rate), clock = ContinuousClock()
        for shown in [VisualFrame.Shown.spectrum, .wave(prototypeSpan: false, twoLines: false), .spectrograph, .mandala, .burst] {
            let frame = VisualFrame()
            var times: [Double] = []
            for end in tap.ends(every: Int(rate / 60)) {
                let took = clock.measure { tap.window(to: end) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: shown) } }
                times.append(Double(took.components.seconds) * 1_000 + Double(took.components.attoseconds) / 1e15)
            }
            let rest = times.dropFirst().sorted(), mean = rest.reduce(0, +) / Double(rest.count), p99 = rest[rest.count * 99 / 100]
            print("Visual frame at \(Int(rate)) Hz, \(shown): " + String(format: "mean %.4f ms, 99th %.4f ms, worst %.4f ms, the first %.3f ms",
                  mean, p99, rest.last ?? 0, times[0]))
            #if !DEBUG
            #expect(mean < 2 && p99 < 2, "mean \(mean), 99th \(p99)")
            #endif
        }
    }
}
