import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizers' reading (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)") held to the approved
/// prototype's own analysis: Fixtures/visualizer/visualizer-vectors.json, written by
/// ios/scripts/export-visualizer-vectors.cjs from the page (its sha256 named in the file; the page isn't in the repo).
/// Values within a tolerance - Node's Math against libm rules out bits - and decisions equal.
@Suite struct VisualVectorTests {
    let fixture: JSONValue

    init() throws { fixture = try Fixtures.json("visualizer/visualizer-vectors.json") }

    /// A number as the fixture holds it (a null as NaN).
    static func number(_ v: JSONValue?) -> Double {
        switch v {
        case .number(let n)?: return n
        case .bool(let b)?: return b ? 1 : 0
        default: return .nan
        }
    }

    static func numbers(_ v: JSONValue?) -> [Double] { (v?.array ?? []).map { number($0) } }

    @Test func theFixtureIsTheApprovedPages() {
        #expect(fixture["made_from"]?["deadwax-plans/visualizers/index.html"]?.string
                    == "d482bd5cce96617d50c35dda0d6545064e91e2f6cbf01f6200188e7a3a1ce1e2")
        #expect(fixture["made_by"]?.string == "ios/scripts/export-visualizer-vectors.cjs")
    }

    @Test func theBandsEdgesAreBuildBands() {
        let rows = fixture["bands"]?.array ?? []
        #expect(rows.count == 6)
        for row in rows {
            let rate = row["rate"]?.double ?? 0, size = Int(row["size"]?.double ?? 0), want = Self.numbers(row["edges"])
            let edges = SoundBands(rate: rate, size: size).edges
            #expect(edges.count == 41 && zip(edges, want).allSatisfy { abs($0 / $1 - 1) < 1e-9 }, "\(rate) / \(size)")
        }
    }

    /// export-visualizer-vectors.cjs `madeSpectrum`: frame f's dB at each of n bins.
    static func madeSpectrum(_ f: Int, _ n: Int) -> [Float] {
        var s = UInt32(truncatingIfNeeded: f * 7_919 + 1)
        return (0..<n).map { (i: Int) -> Float in
            s = MadeSignals.lcg(s)
            let jitter = Double(s % 1_000) / 100
            if f < 30 { return Float(-60 + jitter) }
            if f < 60 {
                let h = Int(JSMath.round(Double(i) / 40)), off = abs(i - 40 * h)
                return h >= 1 && h <= 4 && off <= 1 ? Float(-20 - 6 * Double(h - 1) - 12 * Double(off)) : Float(-110 + jitter)
            }
            if f < 90 { return i >= 1 && i <= 12 ? Float(-20 - 6 * Double((f - 60) % 15) + jitter) : Float(-90 + jitter) }
            if f < 120 { return Float(-30 - 3 * Double(31 - UInt32(Swift.max(1, i)).leadingZeroBitCount) + jitter) }
            return -.infinity
        }
    }

    /// `analyse` frame by frame against SoundFeatures stepped with the prototype's one-frame rise; brightness and
    /// noisiness HOLD under the gate (ruled), where the prototype's move - so they're held to it only until then.
    @Test func theFeaturesAreAnalyses() {
        let runs = fixture["features"]?.array ?? []
        #expect(runs.count == 3)
        for run in runs {
            let rate = run["rate"]?.double ?? 0, size = Int(run["size"]?.double ?? 0), dt = run["dt"]?.double ?? 0
            let bands = SoundBands(rate: rate, size: size), power = UnsafeMutableBufferPointer<Float>.allocate(capacity: size / 2)
            defer { power.deallocate() }
            var features = SoundFeatures(rise: 1), held: (Double, Double)?
            for (f, frame) in (run["frames"]?.array ?? []).enumerated() {
                for (i, db) in Self.madeSpectrum(f, size / 2).enumerated() { power[i] = Float(pow(10, Swift.max(-140, Double(db)) / 10)) }
                features.step(bands, power, dt: dt)
                let at = "\(Int(rate)) Hz, frame \(f)"
                if let db = frame["db"] {
                    #expect(zip(features.db, Self.numbers(db)).allSatisfy { abs(Double($0) - $1) < 0.01 }, "\(at): the bands")
                }
                #expect(abs(features.flux - (frame["flux"]?.double ?? .nan)) < 1e-5 * Swift.max(1, features.flux), "\(at): flux")
                let F = Self.numbers(frame["F"]), mine = [features.low, features.mid, features.high, features.bright,
                                                         features.noisy, features.level, features.peakDb, features.punch]
                let gated = f >= 120
                for (k, name) in ["low", "mid", "high", "bright", "noisy", "level", "peakDb", "punch"].enumerated()
                    where !(gated && (name == "bright" || name == "noisy")) {
                    #expect(abs(mine[k] - F[k]) < (name == "peakDb" ? 1e-4 : 1e-6), "\(at): \(name) \(mine[k]) against \(F[k])")
                }
                if gated {
                    held = held ?? (features.bright, features.noisy)
                    #expect(held! == (features.bright, features.noisy), "\(at): held under the gate")
                }
                #expect(zip((0..<8).map { Double(features.ring[$0]) }, Self.numbers(frame["ring"])).allSatisfy { abs($0 - $1) < 1e-5 },
                        "\(at): the rings")
            }
            // the prototype's own let silence move them: brightness toward 0.7, noisiness toward 1
            let last = Self.numbers(run["frames"]?.array?.last?["F"])
            #expect(abs(last[4] - features.noisy) > 0.05, "\(rate): the prototype's noisiness moved in silence, ours held")
        }
    }

    /// export-visualizer-vectors.cjs `madeCurve`: 2,000 slots, each onset a 3-slot pulse (0.35, 1, 0.45), scaled.
    static func madeCurve(_ name: String) -> [Double] {
        var slots = [Double](repeating: 0, count: 2_000)
        func pulse(_ c: Int, _ g: Double) { for (d, v) in [(0, 0.35), (1, 1.0), (2, 0.45)] where c + d < 2_000 { slots[c + d] += v * g } }
        func clicks(_ bpm: Double, _ from: Int, _ to: Int) {
            for j in 0... {
                let c = from + Int((Double(j) * 6_000 / bpm + 0.5).rounded(.down))
                if c >= to { return }
                pulse(c, 1)
            }
        }
        if name.hasPrefix("clicks "), let bpm = Double(name.dropFirst(7)) {
            clicks(bpm, 0, 2_000)
        } else if name.hasPrefix("dotted 112") {
            for step in 0..<150 {
                let c = Int((Double(step) * 1_500 / 112 + 0.5).rounded(.down))
                if [0, 3, 6, 8, 11, 14].contains(step % 16) { pulse(c, 1) }
                if name != "dotted 112" && step % 4 == 0 { pulse(c, 0.5) }
            }
        } else if name == "random 8%" {
            var s: UInt32 = 2_024
            for i in 0..<2_000 {
                s = MadeSignals.lcg(s)
                if s % 100 < 8 { slots[i] = Double((s >> 8) % 1_000) / 1_000 }
            }
        } else if name == "120 then 128 at 10 s" {
            clicks(120, 0, 1_000)
            clicks(128, 1_000, 2_000)
        }
        return slots
    }

    /// `findTempo` every 50 slots, its T after each call, against TempoFinder with the prototype's +4.
    @Test func theTempoIsFindTempos() {
        let cases = fixture["tempo"]?.array ?? []
        #expect(cases.count == 10)
        for row in cases {
            let name = row["name"]?.string ?? "", slots = Self.madeCurve(name), calls = row["calls"]?.array ?? []
            let finder = TempoFinder(lag: 4)
            var curve = OnsetCurve(), call = 0
            for (i, slot) in slots.enumerated() {
                curve.put(Float(slot))
                guard (i + 1) % 50 == 0 else { continue }
                let pend = finder.find(curve, beat: Double(call) * 0.37), want = Self.numbers(calls[call]), at = "\(name), call \(call)"
                #expect(abs(finder.bpm / want[0] - 1) < 1e-6 && abs(finder.confidence - want[1]) < 1e-6, "\(at): \(finder.bpm), \(finder.confidence)")
                #expect(finder.locked == (want[2] == 1) && finder.seen == Int(want[4]), "\(at): locked \(finder.locked), seen \(finder.seen)")
                #expect(abs(finder.candidate - want[3]) < 1e-6 * Swift.max(1, want[3]), "\(at): candidate")
                #expect((pend == nil) == want[5].isNaN && (pend.map { abs($0 - want[5]) < 1e-6 } ?? true), "\(at): pend \(String(describing: pend))")
                call += 1
            }
            #expect(call == calls.count && call == 40)
        }
    }

    /// The calibration: the prototype's punch at 60 fps over its spectra from a stand-in analyser - each kick's peak, its
    /// mean over eight placings of the frames against the kicks - against this reading's from its own clock (hops of
    /// 10 ms, the rise over two): within 20%.
    @Test func punchIsCalibratedToTheProtoypes() {
        let k = fixture["kicks"], amplitudes = Self.numbers(k?["kicks"]), placings = (k?["peaks"]?.array ?? []).map { Self.numbers($0) }
        let rate = k?["rate"]?.double ?? 0, tap = MadeTap(MadeSignals.kicks(amplitudes, noise: k?["noise"]?.double ?? 0, rate: rate), rate: rate)
        var mine: [(t: Double, punch: Double)] = []
        tap.read(VisualReader(), at: tap.ends(every: Int(rate / 100))) { mine.append((Double($0) / rate, Double($1.punch))) }
        #expect(placings.count == 8 && amplitudes.count == 6)
        for j in amplitudes.indices {
            let from = 0.15 + 0.5 * Double(j), ours = mine.filter { $0.t >= from && $0.t < from + 0.5 }.map { $0.punch }.max() ?? 0
            let theirs = placings.map { $0[j] }, page = theirs.reduce(0, +) / Double(theirs.count)
            print("Visual punch, kick \(j) at \(amplitudes[j]): the prototype's \(page) (\(theirs.min()!) to \(theirs.max()!)), this reading's \(ours)")
            #expect(abs(ours / page - 1) <= 0.2, "kick \(j): \(ours) against \(page)")
        }
    }
}
