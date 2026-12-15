import Foundation

/// The Mac visualizers' drawings (notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)"): the whole picture
/// placed at what the ear hears. A window's last frame is heard `latency` after its `renderHost` (the render stamp's host
/// time just past it); a frame shown at host time `shows` draws the window cut back to the frame heard then. Every feed
/// and the reader read that one cut window, one a reader.
/// - The cut end never goes back, whatever the latency does (the reader takes an end going back as a tap begun again):
///   a latency jumping up holds the picture still until the ear catches up; jumping down, it steps forward.
/// - Never back past the window's newest break (it knows one break and one rate): at a break the picture steps to it
///   and waits there.
/// - Never more than the history leaves after the longest FFT (`keep`): past that (AirPlay's 2 s) the picture leads the
///   ear by the rest. No `renderHost`: no hold. Nothing is made up past the window's last frame.
public struct HeardPlace: Sendable {
    /// the tap's end and the cut end, at the last cut
    private var tapEnd: Int64 = -1, held: Int64 = 0
    /// Frames held back at the last cut.
    public private(set) var hold = 0

    public init() {}

    /// The window as heard at `shows` (host ticks of `secondsPerTick`), the ear `latency` s behind its render host time.
    public mutating func cut(_ w: SoundWindow, shows: UInt64, latency: Double, secondsPerTick: Double, keep: Int) -> SoundWindow {
        guard w.rate >= 1, w.rate.isFinite, secondsPerTick > 0 else { return w }
        if w.end < tapEnd { held = 0 }
        tapEnd = w.end
        var want = 0.0
        if let host = w.renderHost, latency.isFinite {
            want = Double(Int64(bitPattern: host &- shows)) * secondsPerTick + latency
        }
        let most = Swift.min(w.since, Swift.max(0, w.left.count - keep))
        let wanted = Swift.min(Double(most), Swift.max(0, want * w.rate).rounded())
        held = Swift.min(w.end, Swift.max(held, w.end - Int64(wanted)))
        hold = Int(w.end - held)
        let count = w.left.count - hold, back = Double(hold) / w.rate
        return SoundWindow(rate: w.rate, left: UnsafeBufferPointer(rebasing: w.left[..<count]),
                           right: UnsafeBufferPointer(rebasing: w.right[..<count]), end: held, since: w.since - hold,
                           renderSample: w.renderSample.map { $0 - Double(hold) },
                           renderHost: w.renderHost.map { $0 &- UInt64((back / secondsPerTick).rounded()) }, received: w.received)
    }
}
