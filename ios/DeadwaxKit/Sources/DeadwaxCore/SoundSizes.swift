import Foundation

/// The Mac visualizers' reading (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): its sizes at a rate. Every
/// FFT scales with the rate by a power of two, so a bin keeps its width in Hz and a window its span in seconds in the
/// 44.1 and 48 kHz families at once: 2,048 and 8,192 at 44.1 and 48 kHz, twice that at 88.2 and 96, four times at 176.4
/// and 192 - never more than four times (the long FFT would be the whole window), nor less than a quarter. Where Hz and
/// span can't both be kept (32 kHz, 384), the nearest power of two wins. One hop is 10 ms of sound.
public struct SoundSizes: Equatable, Sendable {
    public let rate: Double
    /// the power of two, 1 at 44.1 and 48 kHz
    public let scale: Double
    /// the short FFT's size (bands, features, onsets) and the long one's (the drawings', V3's)
    public let short: Int, long: Int

    public init(rate: Double) {
        self.rate = rate
        scale = exp2(Swift.min(2, Swift.max(-2, log2(Swift.max(rate, 1) / 48_000).rounded())))
        (short, long) = (Int(2_048 * scale), Int(8_192 * scale))
    }

    /// Where hop `k` ends, in frames after the rate began: round(k x rate / 100), a half up - 22.05 kHz isn't whole.
    public func hop(_ k: Int64) -> Int64 { (k * Int64(rate.rounded()) + 50) / 100 }
}
