import Foundation

/// A feedback drawing's sound for its shader (notes/ios.md "Mac visualizers, V3c: the Mandala (16 Dec)"), index's
/// `mandAudio` (index.html:693-699): `points` bytes of the mono sound from a rising crossing - each the mean of `per`
/// frames over their peak + `floor`, 128 the middle - searched back from the NEWEST frames (ruled), and the Mandala's
/// eight rings across `points` more. Lengths scale with the rate; before the newest break, 0s. Allocates only when made.
public final class WaveRows {
    public let points: Int, per: Int, span: Int, floor: Double
    public let bytes: UnsafeMutableBufferPointer<UInt8>   // the waveform's row, then the rings': what the shader is handed

    public init(rate: Double, points: Int = 256, per: Int = 3, floor: Double = 0.06, rings: Bool = true) {
        let scale = SoundSizes(rate: rate).scale
        (self.points, self.per, span, self.floor) = (points, Swift.max(1, Int(Double(per) * scale)), Int(1_976 * scale), floor)   // (the review) 1 under 22.05 kHz, not 0
        bytes = .allocate(capacity: points * (rings ? 2 : 1))
        bytes.initialize(repeating: 128)
    }

    deinit { bytes.deallocate() }

    /// The window's newest row, and the rings'.
    public func take(_ w: SoundWindow, rings r: SIMD8<Float>? = nil) {
        let n = w.left.count, room = points * per, gone = n - Swift.min(w.since, n)
        guard n > room + 1 else { return }
        var at = n - room, top = 0.02, sum = 0.0
        at = stride(from: at, to: Swift.max(0, at - span), by: -1).first { mono(w, $0 - 1, gone) < 0 && mono(w, $0, gone) >= 0 } ?? at
        for i in at..<at + room { top = Swift.max(top, abs(mono(w, i, gone))) }
        for i in 0..<points {
            sum = 0
            for k in 0..<per { sum += mono(w, at + i * per + k, gone) }
            bytes[i] = UInt8(Swift.min(255, Swift.max(0, JSMath.round(128 + 127 * (sum / Double(per) / (top + floor))))))
        }
        guard let r else { return }
        for i in 0..<points {   // bass first, eased across
            let q = Double(i) / Double(points - 1) * 7, k = Swift.min(6, Int(q)), f = q - Double(k)
            bytes[points + i] = UInt8(Swift.min(255, Swift.max(0, JSMath.round(255 * (Double(r[k]) * (1 - f) + Double(r[k + 1]) * f)))))
        }
    }

    private func mono(_ w: SoundWindow, _ i: Int, _ gone: Int) -> Double { i < gone ? 0 : Double((w.left[i] + w.right[i]) * 0.5) }
}
