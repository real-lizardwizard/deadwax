import Foundation

/// The Spectrum's levels (notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)"), the prototype's `buildBars`
/// and `feedBars` as written (index.html:373-401): `count` slices from 32 Hz to 18 kHz on a log scale, the low ones read
/// from the long FFT (fine in pitch), the high from the short (quick); each up at once (18 ms), down over `fall`, a cap
/// holding its peak 2.8 falls, then falling; 58 dB shown under a reference falling 3 dB/s. Float stores, as the
/// prototype's Float32Arrays. Read from the reader's `spectrum`, the newest sound's; allocates only as it is made.
public struct SpectrumBars: Sendable {
    /// Each slice: whether it reads the long FFT, its edges in that FFT's bins, its centre in Hz.
    public struct Slice: Equatable, Sendable { public let long: Bool, a: Double, b: Double, f: Double }
    public let slices: [Slice]
    /// The highest slice's top, Hz: 18 kHz, or under the Nyquist.
    public let top: Double
    /// Each slice's level and cap, 0 to 1.
    public private(set) var now: [Float], cap: [Float]
    private var held: [Float], db: [Float], loudest = -200.0
    public private(set) var ref = -30.0

    public init(count n: Int, rate: Double, long: Int, short: Int) {
        let top = Swift.min(18_000, rate / 2 * 0.95), hzLong = rate / Double(long), hzShort = rate / Double(short)
        slices = (0..<n).map { (b: Int) -> Slice in
            let f0 = 32 * pow(top / 32, Double(b) / Double(n)), f1 = 32 * pow(top / 32, Double(b + 1) / Double(n))
            let l = (f1 - f0) / hzShort < 2, hz = l ? hzLong : hzShort
            return Slice(long: l, a: f0 / hz, b: f1 / hz, f: (f0 * f1).squareRoot())
        }
        self.top = top
        (now, cap, held, db) = ([Float](repeating: 0, count: n), [Float](repeating: 0, count: n),
                                [Float](repeating: 0.2, count: n), [Float](repeating: 0, count: n))
    }

    /// (V4b) Detail changed: `count` slices taking `was`'s levels, caps, dB and reference by place (index.html:381-383,
    /// `barWas`), each cap held 0.2 s - so a drag never drops the curve to nothing, paused or playing.
    public init(count n: Int, rate: Double, long: Int, short: Int, carrying was: SpectrumBars) {
        self.init(count: n, rate: rate, long: long, short: short)
        for b in 0..<n {
            let q = Swift.min(was.now.count - 1, Int((Double(b) / Double(n) * Double(was.now.count)).rounded(.down)))
            (now[b], cap[b], db[b]) = (was.now[q], was.cap[q], was.db[q])
        }
        (loudest, ref) = (was.loudest, was.ref)
    }

    /// One frame, `dt` s after the last, from each FFT's power per bin.
    public mutating func feed(short: UnsafeMutableBufferPointer<Float>, long: UnsafeMutableBufferPointer<Float>, dt: Double,
                              fall: Double) {
        var top = -200.0
        for (b, s) in slices.enumerated() {
            let data = s.long ? long : short, last = data.count - 2
            var p = 0.0
            if s.b - s.a >= 1 {
                let from = Int(JSMath.round(s.a))
                for i in Swift.max(1, from)..<Swift.max(Swift.max(1, from), Swift.min(last, Swift.max(from + 1, Int(JSMath.round(s.b))))) {
                    p += Double(data[i])
                }
            } else {
                let c = Swift.max(1, (s.a + s.b) / 2), i = Swift.min(last, Int(c.rounded(.down))), f = c - Double(i)
                let d = 10 * log10(Double(data[i])) * (1 - f) + 10 * log10(Double(data[i + 1])) * f
                p = pow(10, Swift.max(-140, d) / 10)
            }
            db[b] = Float(10 * log10(p + 1e-14) + (s.b - s.a >= 1 ? 0 : 10 * log10(Swift.max(0.05, s.b - s.a))))
            top = Swift.max(top, Double(db[b]))
        }
        loudest = top
        step(dt: dt, fall: fall)
    }

    /// A frame with nothing new, `dt` s after the last: everything moves on as the same sound fed again would move it.
    public mutating func step(dt: Double, fall: Double) {
        ref = Swift.max(loudest, ref - 3 * dt, -60)
        let up = 1 - exp(-dt / 0.018), down = 1 - exp(-dt / fall)
        for b in now.indices {
            let v = level(b), was = Double(now[b])
            now[b] = Float(was + (v - was) * (v > was ? up : down))
            if now[b] >= cap[b] {
                (cap[b], held[b]) = (now[b], Float(2.8 * fall))
            } else {
                let h = Double(held[b]) - dt
                held[b] = Float(h)
                if h < 0 { cap[b] = Float(Swift.max(Double(now[b]), Double(cap[b]) - dt * 0.088 / fall)) }
            }
        }
    }

    /// (V4c) Pressed in a pause: the last sound at full ease - each level and its cap at once, under the reference as it
    /// was (raised to the sound if under it), as the Wave keeps its held peak.
    public mutating func settle(short: UnsafeMutableBufferPointer<Float>, long: UnsafeMutableBufferPointer<Float>, fall: Double) {
        feed(short: short, long: long, dt: 0, fall: fall)   // measured; no time passes, so only the reference moves
        for b in now.indices { (now[b], held[b]) = (Float(level(b)), Float(2.8 * fall)); cap[b] = now[b] }
    }

    /// Slice `b`'s level for its dB now: 58 dB under the reference, 0 to 1.
    private func level(_ b: Int) -> Double { Swift.min(1, Swift.max(0, (Double(db[b]) - (ref - 58)) / 58)) }
}
