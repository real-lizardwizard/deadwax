import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizers' reading (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): the reader's sound clock -
/// the same bits however often it reads, and two readers apart - its breaks, lost hops, a new rate, its plans, its cost.
@Suite struct VisualReaderTests {
    /// The demo's dotted bass over its kick, 12 s: something for every part of the reading to do.
    static func music(rate: Double, seconds: Double = 12) -> MadeTap {
        MadeTap(MadeSignals.dotted(seconds: seconds, rate: rate, kick: true), rate: rate)
    }

    /// Ends for random pieces of 1 to `most` frames that never cross a multiple of `mark`.
    static func randomEnds(_ count: Int, most: Int, mark: Int, seed: UInt32) -> [Int] {
        var ends: [Int] = [], at = 0, s = seed
        while at < count {
            s = MadeSignals.lcg(s)
            at = Swift.min(count, at + 1 + Int(s % UInt32(most)), (at / mark + 1) * mark)
            ends.append(at)
        }
        return ends
    }

    /// The readings at each multiple of `mark`, and the reader as it ended.
    static func marks(_ tap: MadeTap, at ends: [Int], mark: Int) -> ([Int: VisualReading], VisualReader) {
        let reader = VisualReader()
        var out: [Int: VisualReading] = [:]
        tap.read(reader, at: ends) { (end: Int, r: VisualReading) -> Void in if end % mark == 0 || end == tap.count { out[end] = r } }
        return (out, reader)
    }

    @Test(arguments: [48_000.0, 192_000])
    func theSameSoundReadsTheSameHoweverOftenItIsRead(rate: Double) {
        let tap = Self.music(rate: rate, seconds: rate > 100_000 ? 6 : 12), mark = Int(rate / 10)
        let (tens, a) = Self.marks(tap, at: tap.ends(every: mark), mark: mark)
        for (pieces, ends) in [("60", tap.ends(every: Int(rate / 60))), ("120", tap.ends(every: Int(rate / 120))),
                               ("random", Self.randomEnds(tap.count, most: Int(rate / 25), mark: mark, seed: 11)),
                               ("10 again", tap.ends(every: mark))] {
            let (other, b) = Self.marks(tap, at: ends, mark: mark)
            #expect(other.count == tens.count && other == tens, "read \(pieces) a second")
            #expect(b.curve.slots == a.curve.slots && b.curve.at == a.curve.at && b.hops == a.hops, "read \(pieces) a second")
        }
        let last = tens[tap.count]!
        print("Visual reading, \(Int(rate)) Hz read 10, 60, 120 a second and in random pieces: \(tens.count) marks the same; at "
              + "the end \(last.bpm) BPM, locked \(last.locked), beat \(last.beat), \(a.hops) hops")
        #expect(a.curve.slots.contains { $0 > 0 } && last.beat > 0 && a.lost == 0)
        let beats = tens.keys.sorted().map { tens[$0]!.beat }
        #expect(zip(beats, beats.dropFirst()).allSatisfy { $0 <= $1 }, "the beat never goes back")
    }

    /// The same across a break and a new rate, neither on any read's frame (review, 15 Dec): the old rate's hops are
    /// finished to its last frame, and a hop before a break is read, whichever read first sees the break.
    @Test func theSameSoundReadsTheSameAcrossABreakAndANewRate() {
        let drop = 145_211, change = 289_577, old = MadeSignals.dotted(seconds: 6.1, rate: 48_000, kick: true)
        var tap = MadeTap(Array(old[..<change]) + MadeSignals.dotted(seconds: 6, rate: 96_000, kick: true), rate: 48_000)
        (tap.stretches, tap.breaks) = ([(0, 48_000), (change, 96_000)], [drop])
        let mark = 4_800, marks = tap.ends(every: mark), (tens, a) = Self.marks(tap, at: marks, mark: mark)
        for every in [800, 400, 7_000, 0] {
            let ends = every == 0 ? Self.randomEnds(tap.count, most: 1_920, mark: mark, seed: 5)
                : Array(Set(tap.ends(every: every) + marks)).sorted()
            let (other, b) = Self.marks(tap, at: ends, mark: mark)
            #expect(other == tens, "every \(every): \(tens.keys.filter { other[$0] != tens[$0] }.count) of \(tens.count) differ")
            #expect(b.curve.slots == a.curve.slots && b.hops == a.hops && b.lost == a.lost, "every \(every): \(b.hops) hops")
        }
        print("Visual reading across a break and 48 to 96 kHz, read every 4,800, 800, 400, 7,000 frames and in random pieces: "
              + "\(tens.count) marks the same; \(a.hops) hops, \(a.lost) lost, \(a.plans) plans")
        // 603 hops of 480 to the new rate's first frame, then 600 of 960
        #expect(a.hops == 1_203 && a.lost == 0 && a.plans == 2)
    }

    /// VisualTap.latest's answer of what's fresh is the tap's, used up by whichever reader asked first.
    final class SharedTap {
        let tap: MadeTap
        var end = 0, seen = 0
        init(_ tap: MadeTap) { self.tap = tap }
        func latest(_ read: (SoundWindow) -> Void) -> Bool {
            tap.window(to: end, read)
            defer { seen = end }
            return end > seen
        }
    }

    @Test func twoReadersNeverStarveEachOther() {
        let rate = 48_000.0, music = Self.music(rate: rate), shared = SharedTap(music)
        let drawing = VisualReader(), debug = VisualReader()
        var drawn: [VisualReading] = [], said: [VisualReading] = [], tapSaidFresh = 0
        for end in music.ends(every: 800) {
            shared.end = end
            // a drawing reads every 60th of a second; Debug every tenth, after it, so the tap's own fresh is used up
            _ = shared.latest { drawn.append(drawing.read($0)) }
            if end % 4_800 == 0 || end == music.count {
                if shared.latest({ said.append(debug.read($0)) }) { tapSaidFresh += 1 }
            }
        }
        #expect(tapSaidFresh == 0, "the tap told Debug nothing was new")
        #expect(said.allSatisfy { $0.fresh } && drawn.allSatisfy { $0.fresh }, "each reader saw its own new sound")
        let (alone, _) = Self.marks(music, at: music.ends(every: 4_800), mark: 4_800)
        #expect(said == music.ends(every: 4_800).map { alone[$0]! }, "Debug read as it does alone")
        #expect(drawn.last == said.last, "and the drawing's reader reached the same reading")
        // a read with nothing new says so, and changes nothing
        let again = music.window(to: music.count) { debug.read($0) }
        #expect(!again.fresh && again.beat == said.last?.beat)
    }

    @Test func aBreakMakesNoOnset() {
        let rate = 48_000.0, quiet = MadeSignals.noise(Int(rate * 3), seed: 5, amplitude: 0.001)
        let loud = MadeSignals.noise(Int(rate * 3), seed: 6, amplitude: 0.5)
        var tap = MadeTap(quiet + loud, rate: rate)
        let newest = { (reader: VisualReader) -> Float in (1_170..<1_200).map { reader.curve.oldest($0) }.max() ?? 0 }
        let joined = VisualReader(), broken = VisualReader()
        tap.read(joined, at: tap.ends(every: 4_800, to: 158_400))
        tap.breaks = [144_000]
        tap.read(broken, at: tap.ends(every: 4_800, to: 158_400))
        print("Visual break: the newest onset across a join \(newest(joined)), across a break \(newest(broken))")
        #expect(newest(joined) > 1 && newest(broken) < 0.1 * newest(joined))
        // the 4 hops whose frames lie across it are 0 slots, and the 5th rises from itself; none is lost
        #expect((1_170..<1_175).map { broken.curve.oldest($0) } == [0, 0, 0, 0, 0] && broken.lost == 0)
        #expect((1_170..<1_175).map { joined.curve.oldest($0) }.max()! > 1)
    }

    @Test func hopsLostAreCountedAsGapsAndTheTempoHolds() {
        let rate = 192_000.0, late = Array(MadeTap([0], rate: rate).ends(every: 96_000, from: 1_968_000, to: 3_840_000).dropLast())
        // a tenth of a second at a time to 10.25 s, then every half second, between the clicks: the window holds 0.34 s;
        // then again with a break among each late read's new frames, inside its window (a drop comes with lateness)
        for breaks in [[], late.map { $0 - 20_000 }] {
            var tap = MadeTap(MadeSignals.clicks(bpm: 120, seconds: 20, rate: rate), rate: rate)
            tap.breaks = breaks
            let reader = VisualReader()
            var readings: [VisualReading] = []
            tap.read(reader, at: tap.ends(every: 19_200, to: 1_968_000) + tap.ends(every: 96_000, from: 1_968_000)) { readings.append($1) }
            let last = readings.last!
            print("Visual lost hops at 192 kHz, read every 0.5 s, \(breaks.count) breaks: \(last.lost) lost of \(reader.hops); "
                  + "\(last.bpm) BPM, locked \(last.locked)")
            // each of the 19 half-second reads finds the oldest 20 of its 50 hops gone: (96,000 - 65,536 + 8,192) / 1,920
            #expect(last.lost == 19 * 20 && reader.hops == 2_000, "\(breaks.count) breaks")
            #expect(readings.filter { $0.seconds >= 10 }.allSatisfy { $0.locked && abs($0.bpm / 120 - 1) < 0.01 })
        }
    }

    @Test func aNewRateKeepsTheTempoAndTheBeat() {
        let left = MadeSignals.clicks(bpm: 120, seconds: 10, rate: 48_000) + MadeSignals.clicks(bpm: 120, seconds: 10, rate: 96_000)
        var tap = MadeTap(left, rate: 48_000)
        tap.stretches.append((480_000, 96_000))
        let reader = VisualReader()
        var readings: [VisualReading] = []
        tap.read(reader, at: tap.ends(every: 4_800, to: 480_000) + tap.ends(every: 9_600, from: 480_000)) { readings.append($1) }
        print("Visual new rate: \(readings[99].bpm) BPM at 10 s, \(readings.last!.bpm) at 20 s; \(reader.plans) plans")
        #expect(reader.plans == 2 && reader.hops == 2_000 && reader.lost == 0)
        #expect(readings.filter { $0.seconds >= 8 }.allSatisfy { $0.locked && abs($0.bpm / 120 - 1) < 0.01 })
        #expect(zip(readings, readings.dropFirst()).allSatisfy { $0.beat < $1.beat })
        // nothing of the 48 kHz sound after the break: 4 hops of 960 lie across it (0 slots), the 5th rises from itself
        #expect(Array(reader.curve.slots[1_000...1_004]) == [0, 0, 0, 0, 0] && reader.curve.slots.allSatisfy { $0.isFinite })
    }

    @Test func debugsRows() {
        #expect(VisualReadingWords.rows(nil) == ["Tempo", "Brightness", "Noisiness", "Bass"].map { InfoRow(label: $0, value: "Nothing yet") })
        var r = VisualReading()
        #expect(VisualReadingWords.rows(r) == [InfoRow(label: "Tempo", value: "Finding the beat", note: "confidence 0.00, hops lost 0"),
                                               InfoRow(label: "Brightness", value: "0.40"), InfoRow(label: "Noisiness", value: "0.20"),
                                               InfoRow(label: "Bass", value: "0.00")])
        (r.locked, r.bpm, r.confidence, r.lost, r.bright, r.noisy, r.low) = (true, 111.6, 0.876, 3, 0.71, 1, 0.3)
        #expect(VisualReadingWords.rows(r) == [InfoRow(label: "Tempo", value: "112 BPM", note: "confidence 0.88, hops lost 3"),
                                               InfoRow(label: "Brightness", value: "0.71"), InfoRow(label: "Noisiness", value: "1.00"),
                                               InfoRow(label: "Bass", value: "0.30")])
    }

    /// A rate that isn't one (review, 15 Dec): no bands, nothing read, no hang (a hop of 0 frames never ends).
    @Test func aRateThatIsntOneReadsNothing() {
        for rate in [0.0, .nan, -48_000, .infinity] {
            let bands = SoundBands(rate: rate, size: 2_048), power = UnsafeMutableBufferPointer<Float>.allocate(capacity: 1_024)
            defer { power.deallocate() }
            power.initialize(repeating: 1)
            #expect((0..<SoundBands.count).allSatisfy { bands.mean($0, power) == 0 }, "\(rate)")
            let reader = VisualReader(), read = MadeTap(MadeSignals.noise(9_600, seed: 3, amplitude: 0.5), rate: rate)
                .window(to: 9_600) { reader.read($0) }
            #expect(!read.fresh && reader.hops == 0 && reader.plans == 0, "\(rate)")
        }
    }

    /// Debug's rows (review, 15 Dec): nothing while Listen is off, nor from the tap's history as it comes on - only the
    /// sound it brings, as a reader of that sound alone reads it.
    @Test func debugReadsOnlyWhatListenBrings() {
        var tap = Self.music(rate: 48_000, seconds: 4)
        tap.breaks = [144_000]   // Listen's first block breaks from the history
        let reader = VisualReader(), alone = VisualReader()
        let off = tap.window(to: 96_000) { reader.read($0, listening: false) }
        let on = tap.window(to: 144_000) { reader.read($0, listening: true) }
        #expect(off == nil && on == nil && reader.hops == 0, "nothing new: the history isn't read")
        let brought = tap.window(to: 148_800) { reader.read($0, listening: true) }
        #expect(brought != nil && brought == tap.window(to: 148_800) { alone.read($0) } && reader.hops == 10)
        #expect(tap.window(to: 153_600) { reader.read($0, listening: false) } == nil && reader.hops == 10, "off again")
    }

    @Test func plansAreMadeOnceARate() {
        let tap = Self.music(rate: 44_100, seconds: 3), reader = VisualReader()
        tap.read(reader, at: tap.ends(every: 735))
        #expect(reader.plans == 1 && reader.hops == 300)
    }

    /// The cost of a read, 60 a second over 20 s of music: mean, 99th percentile and worst printed; in a release build the
    /// mean and the 99th percentile held to the ruling's 2 ms. The 99th, not the worst: a tempo find is one read in 30, so
    /// the 99th is a tempo find's, while the worst of 1,199 is one preemption when the machine is shared (4.5 ms with the
    /// whole package running at once). The worst on a quiet machine is measured by hand (notes/ios.md). A debug build only
    /// prints; ios.yml runs Core's tests in debug.
    @Test(arguments: [48_000.0, 192_000])
    func theCostOfARead(rate: Double) {
        let tap = Self.music(rate: rate, seconds: 20), reader = VisualReader(), clock = ContinuousClock()
        var times: [Double] = []
        for end in tap.ends(every: Int(rate / 60)) {
            let took = clock.measure { _ = tap.window(to: end) { reader.read($0) } }
            times.append(Double(took.components.seconds) * 1_000 + Double(took.components.attoseconds) / 1e15)
        }
        let rest = times.dropFirst().sorted(), mean = rest.reduce(0, +) / Double(rest.count), p99 = rest[rest.count * 99 / 100]
        print("Visual cost at \(Int(rate)) Hz, 60 reads a second: " + String(format: "mean %.4f ms, 99th %.4f ms, worst %.4f ms, ",
              mean, p99, rest.last ?? 0) + String(format: "the first %.3f ms; ", times[0]) + "\(rest.count) reads, \(reader.hops) hops")
        #if !DEBUG
        #expect(mean < 2 && p99 < 2, "mean \(mean), 99th \(p99)")
        #endif
    }
}
