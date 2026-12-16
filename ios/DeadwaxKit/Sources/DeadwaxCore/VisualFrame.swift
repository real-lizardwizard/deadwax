import Foundation

/// One drawing's frame (notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)"), read inside
/// `VisualTap.latest`: the window placed at what the ear hears (HeardPlace), the reader, then the feed of the drawing
/// shown - only it costs (`VisualWants`). Each feed is made at its first frame and again at a new rate or another Wave:
/// the only allocations after the first.
public final class VisualFrame {
    /// What is shown: the Spectrum, or the Wave with Debug's two comparisons (check 1222).
    public enum Shown: Equatable, Sendable { case spectrum, wave(prototypeSpan: Bool, twoLines: Bool) }
    /// The Spectrum's Detail and Decay: the prototype's defaults (112, and 48 of 100: 0.16 s).
    public static let detail = 112, fall = 0.03 * pow(1 / 0.03, 0.48)
    public let reader = VisualReader()
    public private(set) var place = HeardPlace(), bars: SpectrumBars?, trace: WaveTrace?
    /// How far the ear is behind a window's `renderHost`, in seconds; the host clock's tick, in seconds (the App's).
    public var latency = 0.0, secondsPerTick = 1e-9
    private var barsRate = 0.0, traceFor: (Shown, Double)?

    public init() {}

    /// One frame, `dt` s after the last: the tap's window shown at host time `shows` - nil, none yet. A frame with nothing
    /// new counts its time in the drawing shown (its levels, ease and trail), keeping nothing new.
    public func read(_ w: SoundWindow?, shows: UInt64, dt: Double, shown: Shown) {
        reader.wants = shown == .spectrum ? .spectrum : []
        guard let w, w.rate >= 1, w.rate.isFinite else {
            if shown == .spectrum { bars?.step(dt: dt, fall: Self.fall) } else { trace?.feed(nil, dt: dt) }
            return
        }
        let sizes = SoundSizes(rate: w.rate)
        let heard = place.cut(w, shows: shows, latency: latency, secondsPerTick: secondsPerTick, keep: sizes.long)
        let fresh = reader.read(heard).fresh
        if case .wave(let span, let two) = shown {
            if traceFor?.0 != shown || traceFor?.1 != w.rate {
                (trace, traceFor) = (WaveTrace(rate: w.rate, lines: two ? 2 : 1, span: span ? WaveTrace.prototypeSpan : nil),
                                     (shown, w.rate))
            }
            trace?.feed(fresh ? heard : nil, dt: dt)
        } else if fresh, let s = reader.spectrum {
            if barsRate != w.rate {
                (bars, barsRate) = (SpectrumBars(count: Self.detail, rate: w.rate, long: sizes.long, short: sizes.short), w.rate)
            }
            bars?.feed(short: s.short, long: s.long, dt: dt, fall: Self.fall)
        } else {
            bars?.step(dt: dt, fall: Self.fall)
        }
    }
}
