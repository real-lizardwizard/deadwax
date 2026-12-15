import Foundation

/// The reading's timbre and level (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"), the prototype's `analyse`
/// as written (index.html:233-255), one step a hop: each band's level and its rise (the flux, and the low bands' for
/// punch); brightness, the bands' amplitude centroid; noisiness, their geometric mean over bands 6-35 against the
/// arithmetic over all 40; the low, mid and high shares; a peak falling 4 dB/s, 55 dB above the floor it sets; eight
/// rings of five bands each; level; punch. Two departures, ruled: the rise is over `rise` steps (2 hops, 20 ms, against
/// the prototype's one frame of 16.7 ms), and brightness and noisiness HOLD under the -95 dB gate, where the prototype
/// let silence read as noisy (every band at the floor alike). `fold` isn't ported: nothing read it.
public struct SoundFeatures: Sendable {
    /// Each band's level in dB, as the last step left it.
    public private(set) var db = [Float](repeating: -140, count: SoundBands.count)
    public private(set) var ring = SIMD8<Float>()
    public private(set) var low = 0.0, mid = 0.0, high = 0.0, bright = 0.4, noisy = 0.2, level = 0.0, peakDb = -40.0
    /// The last step's flux (the bands' rises, summed), and punch: the low bands' rise, held with 0.22 s.
    public private(set) var flux = 0.0, punch = 0.0
    public let rise: Int
    /// each band's 0-1 level of the last `rise` steps
    private var past: [Float], at = 0, fresh = false

    public init(rise: Int = 2) {
        self.rise = rise
        past = [Float](repeating: 0, count: rise * SoundBands.count)
    }

    /// After a break: the next step rises from itself, so the seam makes no onset.
    public mutating func restart() { fresh = true }

    /// One step over each bin's power, `dt` seconds after the last.
    public mutating func step(_ bands: SoundBands, _ power: UnsafeMutableBufferPointer<Float>, dt: Double) {
        var flux = 0.0, lowFlux = 0.0, sumE = 0.0, sumIE = 0.0, sumLog = 0.0, count = 0.0, top = -200.0
        var lo = 0.0, mi = 0.0, hi = 0.0
        let n = SoundBands.count
        for b in 0..<n {
            let mean = bands.mean(b, power), d = 10 * log10(mean + 1e-14), v = unit((d + 100) / 100)
            (db[b], top) = (Float(d), Swift.max(top, d))
            let up = fresh ? 0 : Swift.max(0, v - Double(past[at * n + b]))
            (flux, lowFlux) = (flux + up, b < 10 ? lowFlux + up : lowFlux)
            for r in fresh ? 0..<rise : at..<at + 1 { past[r * n + b] = Float(v) }
            let e = mean.squareRoot()
            (sumE, sumIE) = (sumE + e, sumIE + e * Double(b))
            if b >= 6 && b < n - 4 { (sumLog, count) = (sumLog + log(e + 1e-9), count + 1) }
            if b < 12 { lo += e } else if b < 27 { mi += e } else { hi += e }
        }
        (at, fresh, self.flux) = ((at + 1) % rise, false, flux)
        // the level reference follows the song, so quiet and loud songs both fill the picture
        peakDb = Swift.max(top, peakDb - 4 * dt)
        let floor = peakDb - 55, up = 1 - exp(-dt / 0.035), down = 1 - exp(-dt / 0.28)
        for r in 0..<8 {
            var s = 0.0
            for b in r * 5..<r * 5 + 5 { s += unit((Double(db[b]) - floor) / 55) }
            let target = Double(Float(s / 5)), now = Double(ring[r])
            ring[r] = Float(now + (target - now) * (target > now ? up : down))
        }
        let total = lo + mi + hi + 1e-9, ease = 1 - exp(-dt / 0.18)
        low += (lo / total - low) * ease
        mid += (mi / total - mid) * ease
        high += (hi / total - high) * ease
        if top > -95 {
            bright += (unit(sumIE / (sumE + 1e-9) / Double(n - 1) * 1.9 - 0.25) - bright) * ease
            noisy += (unit(exp(sumLog / Swift.max(1, count)) / (sumE / Double(n) + 1e-9) * 1.4) - noisy) * ease
        }
        level += (unit((top - floor) / 55) * (top > -95 ? 1 : 0) - level) * ease
        punch = Swift.max(punch * exp(-dt / 0.22), unit(lowFlux / 1.2))
    }

    private func unit(_ v: Double) -> Double { Swift.min(1, Swift.max(0, v)) }
}
