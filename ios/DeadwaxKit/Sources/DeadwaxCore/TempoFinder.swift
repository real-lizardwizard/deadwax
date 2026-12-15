import Foundation

/// The reading's tempo (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): the prototype's `findTempo` ported
/// AS WRITTEN (index.html:265-293), App Design's ruling - every 50 hops, the curve's autocorrelation; each lag of 30-110
/// slots (200 to 54.5 BPM) scored with its double and its bar under a prior around 118 BPM; held unless another clearly
/// beats it. What that does is pinned by VisualTempoTests: above about 167 BPM an even pulse reads as its half after
/// about 8 s, a dotted line may pass for the beat for its first 3.5 s or so, random onsets can lock, and a tempo changing
/// inside a song takes about 10 s to follow (a new song calls `reset`). Float stores and Double sums where the
/// prototype has its Float32Arrays and numbers, so a replay of its own vectors decides alike (VisualVectorTests).
public final class TempoFinder {
    /// The phase's correction, in slots. The prototype's +4 was its analyser's; with none, this reading's beat lands on
    /// a click track's clicks at 48 and 192 kHz (1.6 ms early; with 4, 42 ms early - VisualTempoTests).
    public static let lag = 0.0
    public private(set) var bpm = 110.0, confidence = 0.0, locked = false
    private(set) var candidate = 0.0, seen = 0
    public let lag: Double
    /// the curve, its mean taken out; its autocorrelation; each lag's score
    private let x = UnsafeMutableBufferPointer<Float>.allocate(capacity: OnsetCurve.count)
    private let ac = UnsafeMutableBufferPointer<Float>.allocate(capacity: 442)
    private let sc = UnsafeMutableBufferPointer<Float>.allocate(capacity: 121)

    public init(lag: Double = TempoFinder.lag) {
        self.lag = lag
        for b in [x, ac, sc] { b.initialize(repeating: 0) }
    }

    deinit { for b in [x, ac, sc] { b.deallocate() } }

    /// A new song (the prototype's `resetTempo`): unlocked; the tempo and the candidate kept.
    public func reset() { (confidence, locked, seen) = (0, false, 0) }

    /// The tempo from the curve, given the beat count as it stands; when locked, the phase's error against that count.
    public func find(_ curve: OnsetCurve, beat: Double) -> Double? {
        let n = OnsetCurve.count, x = self.x, ac = self.ac, sc = self.sc
        var m = 0.0
        for i in 0..<n { (x[i], m) = (curve.oldest(i), m + Double(curve.oldest(i))) }
        m /= Double(n)
        guard m >= 1e-5 else { (confidence, locked) = (0, false); return nil }
        for i in 0..<n { x[i] = Float(Double(x[i]) - m) }
        for l in 1...441 {
            var s = 0.0
            for t in l..<n { s += Double(x[t]) * Double(x[t - l]) }
            ac[l] = Float(s / Double(n - l))
        }
        var best = 0.0, bestL = 0, sum = 0.0, count = 0.0
        for l in 30...110 {
            let w = exp(-0.5 * pow(log2(6_000 / Double(l) / 118) / 0.7, 2))
            sc[l] = Float((Double(ac[l]) + at(Double(2 * l)) + at(Double(4 * l))) * w)
            (sum, count) = (sum + abs(Double(sc[l])), count + 1)
            if Double(sc[l]) > best { (best, bestL) = (Double(sc[l]), l) }
        }
        guard bestL > 0 else { confidence = 0; return nil }
        let a = Double(sc[bestL - 1]), c = Double(sc[bestL + 1]), bend = 2 * (a - 2 * best + c)
        let found = 6_000 / (Double(bestL) + Swift.min(0.5, Swift.max(-0.5, (a - c) / (bend != 0 && !bend.isNaN ? bend : 1))))
        confidence = Swift.min(1, Swift.max(0, best / (sum / count + 1e-9) / 6))
        guard confidence >= 0.3 else { locked = false; return nil }
        let heldL = Int(JSMath.round(6_000 / bpm))
        let held = locked && heldL >= 30 && heldL <= 110
            ? Swift.max(Swift.max(Double(sc[heldL - 1]), Double(sc[heldL])), Double(sc[heldL + 1])) : 0
        if abs(found - bpm) / bpm < 0.04 {
            (bpm, seen, locked) = (bpm + (found - bpm) * 0.25, 0, true)
        } else if held > 0.82 * best {
            seen = 0
        } else if abs(found - candidate) / (candidate != 0 ? candidate : 1) < 0.04 {
            seen += 1
            if seen >= (locked ? 6 : 3) { (bpm, seen, locked) = (found, 0, true) }
        } else {
            (candidate, seen) = (found, 1)
        }
        guard locked else { return nil }
        // where the beats fall: the offset whose every period's slot holds the most onset
        let period = 6_000 / bpm
        var phase = 0.0, most = -1.0, ph = 0.0
        while ph < period {
            var s = 0.0, k = 0.0, i = JSMath.round(Double(n - 1) - ph)
            while i >= 0 {
                (s, k) = (s + Double(x[Int(i)]), k + 1)
                i = JSMath.round(Double(n - 1) - ph - k * period)
            }
            if s > most { (most, phase) = (s, ph) }
            ph += 1
        }
        let error = (phase + lag) / period - (beat - beat.rounded(.down))
        return error - JSMath.round(error)
    }

    /// The autocorrelation at a lag, 0 outside it; and the prototype's `at` (index.html:272), its skip of `ac[i + 1]` at
    /// a whole lag included.
    private func near(_ i: Int) -> Double { i >= 0 && i < ac.count ? Double(ac[i]) : 0 }

    private func at(_ p: Double) -> Double {
        let i = Int(p.rounded(.down)), f = p - Double(i)
        return Swift.max(Swift.max(near(i - 1), Double(ac[i]) * (1 - f) + near(i + 1) * f), near(i + 2))
    }
}
