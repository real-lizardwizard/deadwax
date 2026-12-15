import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizers' reading (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): the tempo, the prototype's
/// rule as written (App Design's ruling), on made sound through the whole reading. Where the rule is known to read
/// something other than the tempo played, these PIN what it reads, and when.
@Suite struct VisualTempoTests {
    struct Sample: CustomStringConvertible {
        let t: Double, bpm: Double, locked: Bool, confidence: Double
        var description: String { locked ? String(format: "%.1f", bpm) : "-" }
        func reads(_ tempo: Double, within share: Double = 0.01) -> Bool { locked && abs(bpm / tempo - 1) < share }
    }

    /// The reading at each tempo find (every 0.5 s of sound), read a tenth of a second at a time; `reset` at a frame.
    static func trace(_ tap: MadeTap, reset: Int? = nil, reader: VisualReader = VisualReader()) -> [Sample] {
        var out: [Sample] = [], ends = tap.ends(every: Int(tap.stretches[0].rate / 10))
        if let reset { ends = (ends.filter { $0 < reset } + [reset] + ends.filter { $0 > reset }) }
        tap.read(reader, at: ends) { (end: Int, r: VisualReading) -> Void in
            if end == reset { reader.reset() }
            if Int((r.seconds * 100).rounded()) % 50 == 0 && out.last?.t != r.seconds {
                out.append(Sample(t: r.seconds, bpm: r.bpm, locked: r.locked, confidence: r.confidence))
            }
        }
        return out
    }

    static func clicks(_ bpm: Double, rate: Double, seconds: Double = 20) -> MadeTap {
        MadeTap(MadeSignals.clicks(bpm: bpm, seconds: seconds, rate: rate), rate: rate)
    }

    @Test func clickTracksReadTheirTempoBy10sAndHoldIt() {
        for (bpm, rate) in [(90.0, 48_000.0), (120, 48_000), (150, 48_000), (120, 44_100), (120, 192_000)] {
            let trace = Self.trace(Self.clicks(bpm, rate: rate))
            print("Visual tempo, clicks at \(bpm) BPM, \(Int(rate)) Hz: \(trace)")
            #expect(trace.filter { $0.t >= 10 }.allSatisfy { $0.reads(bpm) }, "\(bpm) at \(rate): \(trace)")
            #expect(!trace.contains { $0.reads(bpm / 2, within: 0.04) || $0.reads(bpm * 2, within: 0.04) }, "\(bpm) at \(rate)")
        }
    }

    /// What the rule as written reads where it doesn't read the tempo played: `first` until `until`, then `then` from
    /// `from` on, locked by 2.5 s and never anything else (the measured turns, each pin a half second either side).
    static func pin(_ trace: [Sample], first: Double, until: Double, then: Double, from: Double) -> Bool {
        trace.filter { $0.t >= 2.5 }.allSatisfy(\.locked)
            && trace.allSatisfy { !$0.locked || $0.reads(first, within: 0.02) || $0.reads(then, within: 0.02) }
            && trace.filter { $0.t <= until }.allSatisfy { !$0.locked || $0.reads(first, within: 0.02) }
            && trace.filter { $0.t >= from }.allSatisfy { $0.reads(then) }
    }

    /// PINNED, the rule as written (ruled): an even pulse above about 167 BPM scores as its half, which wins once the
    /// long lags have history - 174 reads 173.4 from 2 s, then 87.1 from 8.5 s, and keeps it.
    @Test func a174ClickTrackReadsItsHalfFromAbout8s() {
        let trace = Self.trace(Self.clicks(174, rate: 48_000))
        print("Visual tempo, clicks at 174 BPM: \(trace)")
        #expect(Self.pin(trace, first: 174, until: 7.5, then: 87, from: 9), "\(trace)")
    }

    /// PINNED (ruled: "a 90 BPM case with eighth notes as strong as its beats"): it is an even pulse at 180, and reads so
    /// - 179.5 to 179.8 from 2 s - then 90.0 from 8 s.
    @Test func ninetyInEvenEighthsReads180ThenItsTempoFrom8s() {
        let trace = Self.trace(MadeTap(MadeSignals.clicks(bpm: 180, seconds: 20, rate: 48_000), rate: 48_000))
        print("Visual tempo, 90 in even eighths: \(trace)")
        #expect(Self.pin(trace, first: 180, until: 7, then: 90, from: 8.5), "\(trace)")
    }

    /// PINNED (ruled): the demo's dotted bass passes for 150 (its own rhythm, 149.0; 148.1 over a softer kick) from 2 s
    /// to 5 s, then reads 112 from 5.5 s - so for 3.5 s, inside the ruling's "at most about 4 s".
    @Test func aDottedLinePassesFor150AtFirstThenReads112() {
        for kick in [false, true] {
            let trace = Self.trace(MadeTap(MadeSignals.dotted(seconds: 20, rate: 48_000, kick: kick), rate: 48_000))
            print("Visual tempo, the dotted bass\(kick ? " over a softer kick" : ""): \(trace)")
            #expect(Self.pin(trace, first: 150, until: 4.5, then: 112, from: 6), "\(trace)")
            #expect(trace.filter { $0.reads(150, within: 0.02) }.count <= 8, "150 for at most 4 s: \(trace)")
        }
    }

    @Test func aNewSongFindsItsTempoWithin6s() {
        let tap = MadeTap(MadeSignals.sum(MadeSignals.clicks(bpm: 120, seconds: 10, rate: 48_000),
                                          MadeSignals.clicks(bpm: 128, seconds: 20, rate: 48_000, from: 10)), rate: 48_000)
        let trace = Self.trace(tap, reset: 480_000)
        print("Visual tempo, 120 then 128 with a reset: \(trace)")
        #expect(trace.filter { $0.t >= 16 }.allSatisfy { $0.reads(128) }, "\(trace)")
        #expect(trace.filter { $0.t >= 8 && $0.t < 10 }.allSatisfy { $0.reads(120) }, "\(trace)")
    }

    /// The phase: the beat count's error at each click from 8 s, once locked (ms, + early), read a hop at a time.
    static func phase(bpm: Double, rate: Double, lag: Double) -> [Double] {
        let tap = clicks(bpm, rate: rate), hop = Int(rate / 100), period = 60 / bpm
        var errors: [Double] = []
        tap.read(VisualReader(lag: lag), at: tap.ends(every: hop)) { (end: Int, r: VisualReading) -> Void in
            let t = Double(end) / rate, j = (t / period).rounded()
            guard r.locked, t >= 8, abs(t - j * period) < 0.0001 else { return }
            errors.append((r.beat - r.beat.rounded()) * period * 1_000)
        }
        return errors
    }

    /// The lag that replaces the prototype's +4 (TempoFinder.lag): with it, the beat lands on the clicks.
    @Test func thePhaseLandsOnTheClicks() {
        for rate in [48_000.0, 192_000] {
            for lag in [TempoFinder.lag, 4] {
                let e = Self.phase(bpm: 120, rate: rate, lag: lag)
                let mean = e.reduce(0, +) / Double(Swift.max(1, e.count)), worst = e.map(abs).max() ?? 0
                print("Visual phase, 120 at \(Int(rate)), lag \(lag): \(e.count) clicks, mean \(mean) ms, worst \(worst) ms")
                if lag == TempoFinder.lag { #expect(e.count >= 20 && worst < 5, "\(rate): \(e)") }
            }
        }
    }
}
