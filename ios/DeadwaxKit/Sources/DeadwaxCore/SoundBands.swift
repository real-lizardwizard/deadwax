import Foundation

/// The reading's 40 bands (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"), the prototype's `buildBands` and
/// the head of its `analyse` (index.html:224, :235-237): log-spaced from 30 Hz to 16 kHz on the short FFT's bins. Band b
/// reads bins max(1, floor(edge b)) up to, not including, max(first + 1, ceil(edge b + 1)), capped at the last bin; its
/// level is the MEAN power of those bins. With the FFT scaled by the rate, 48 and 96 kHz have the same bins.
public struct SoundBands: Equatable, Sendable {
    public static let count = 40
    /// The 41 edges, in bins; each band's first bin, and the bin past its last.
    public let edges: [Double], first: [Int], past: [Int]

    /// The bands of a short FFT of `size` at `rate` - none (each reads 0) at a rate that isn't one.
    public init(rate: Double, size: Int) {
        let real = rate > 0 && rate.isFinite, bin = real ? rate / Double(size) : 0, last = real ? size / 2 - 1 : 0
        let edges = (0...Self.count).map { 30 * pow(16_000 / 30, Double($0) / Double(Self.count)) / bin }
        let at = { (b: Int) -> Double in Swift.min(edges[b], Double(size)) }
        let first = (0..<Self.count).map { Swift.max(1, Int(at($0).rounded(.down))) }
        (self.edges, self.first) = (edges, first)
        past = (0..<Self.count).map { Swift.min(last, Swift.max(first[$0] + 1, Int(at($0 + 1).rounded(.up)))) }
    }

    /// Band b's mean power per bin, from each bin's power (0 for a band capped to nothing, past the Nyquist).
    public func mean(_ b: Int, _ power: UnsafeMutableBufferPointer<Float>) -> Double {
        var p = 0.0
        for i in Swift.stride(from: first[b], to: past[b], by: 1) { p += Double(power[i]) }
        return past[b] > first[b] ? p / Double(past[b] - first[b]) : 0
    }
}
