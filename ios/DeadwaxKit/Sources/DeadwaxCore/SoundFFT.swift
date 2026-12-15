import Foundation

/// The reading's FFT (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): what Web Audio's AnalyserNode does,
/// written out, since the prototype's numbers assume its scaling - Blackman's window (alpha 0.16), the transform scaled
/// by 1/N, and each bin's power |X[k]/N|^2 for k = 0..N/2-1 (no Nyquist bin), floored at 1e-14 (-140 dB, never -inf).
/// One pure-Swift radix-2 real FFT, the same code on Linux and the Mac: a complex FFT of N/2 over the even and odd
/// samples, then a split pass. Float samples; twiddles worked out in Double. Its buffers are made with it, once a size.
public final class SoundFFT {
    public let size: Int
    /// The samples to transform, `size` of them, oldest first: written by the caller before `transform()`.
    public let input: UnsafeMutableBufferPointer<Float>
    /// Each bin's power after `transform()`, `size / 2` of them.
    public let power: UnsafeMutableBufferPointer<Float>
    private let window, re, im, turn, split: UnsafeMutableBufferPointer<Float>
    private let flip: UnsafeMutableBufferPointer<Int>

    public init(size n: Int) {
        precondition(n >= 4 && n & (n - 1) == 0, "the FFT's size is a power of two")
        let m = n / 2, tau = 2 * Double.pi
        func made(_ count: Int, _ value: (Int) -> Double) -> UnsafeMutableBufferPointer<Float> {
            let b = UnsafeMutableBufferPointer<Float>.allocate(capacity: count)
            for i in 0..<count { b[i] = Float(value(i)) }
            return b
        }
        size = n
        window = made(n) { 0.42 - 0.5 * cos(tau * Double($0) / Double(n)) + 0.08 * cos(2 * tau * Double($0) / Double(n)) }
        (input, power, re, im) = (made(n) { _ in 0 }, made(m) { _ in 1e-14 }, made(m) { _ in 0 }, made(m) { _ in 0 })
        // the half-size FFT's twiddles (cos, then sin, of 2 pi j / m) and the split's (of 2 pi k / n)
        turn = made(m) { $0 < m / 2 ? cos(tau * Double($0) / Double(m)) : sin(tau * Double($0 - m / 2) / Double(m)) }
        split = made(n) { $0 < m ? cos(tau * Double($0) / Double(n)) : sin(tau * Double($0 - m) / Double(n)) }
        flip = .allocate(capacity: m)
        var bits = 0
        while 1 << bits < m { bits += 1 }
        for i in 0..<m { flip[i] = (0..<bits).reduce(0) { (r: Int, b: Int) -> Int in r | ((i >> b) & 1) << (bits - 1 - b) } }
    }

    deinit {
        for b in [input, power, window, re, im, turn, split] { b.deallocate() }
        flip.deallocate()
    }

    /// The window, the transform and each bin's power, from `input` into `power`.
    public func transform() {
        let m = size / 2, q = m / 2, scale = 1 / (Double(size) * Double(size))
        let (x, w, re, im, turn, split, flip) = (input, window, self.re, self.im, self.turn, self.split, self.flip)
        // the even samples as the real part, the odd as the imaginary, windowed, in bit-reversed order
        for j in 0..<m {
            re[flip[j]] = x[2 * j] * w[2 * j]
            im[flip[j]] = x[2 * j + 1] * w[2 * j + 1]
        }
        var half = 1
        while half < m {
            let stride = m / (2 * half)
            for start in Swift.stride(from: 0, to: m, by: 2 * half) {
                for j in 0..<half {
                    let c = turn[j * stride], s = turn[q + j * stride], a = start + j, b = a + half
                    let tr = c * re[b] + s * im[b], ti = c * im[b] - s * re[b]
                    (re[b], im[b]) = (re[a] - tr, im[a] - ti)
                    (re[a], im[a]) = (re[a] + tr, im[a] + ti)
                }
            }
            half *= 2
        }
        // X[k] = (Z[k] + conj Z[m-k]) / 2 + e^(-2 pi i k / n) (Z[k] - conj Z[m-k]) / 2i, with Z[m] = Z[0]
        for k in 0..<m {
            let j = k == 0 ? 0 : m - k
            let (er, ei) = ((re[k] + re[j]) / 2, (im[k] - im[j]) / 2), (or, oi) = ((im[k] + im[j]) / 2, (re[j] - re[k]) / 2)
            let c = split[k], s = split[m + k]
            let xr = Double(er + c * or + s * oi), xi = Double(ei + c * oi - s * or)
            power[k] = Float(Swift.max(1e-14, (xr * xr + xi * xi) * scale))
        }
    }
}
