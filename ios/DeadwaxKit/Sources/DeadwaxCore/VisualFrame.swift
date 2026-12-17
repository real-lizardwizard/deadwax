import Foundation

/// One drawing's frame (notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)"), read inside
/// `VisualTap.latest`: the window placed at what the ear hears (HeardPlace), the reader, then the feed of the drawing
/// shown - only it costs (`VisualWants`). Each feed is made at its first frame and again at a new rate or another Wave:
/// the only allocations after the first.
public final class VisualFrame {
    /// What is shown: the Spectrum, the Spectrograph (V3b), the Mandala (V3c), the Burst (V3d), or the Wave with Debug's
    /// two comparisons.
    public enum Shown: Equatable, Sendable { case spectrum, spectrograph, mandala, burst, wave(prototypeSpan: Bool, twoLines: Bool) }
    /// The Spectrum's Detail and Decay: the prototype's defaults (112, and 48 of 100: 0.16 s). Frames with nothing new
    /// count their time up to `still` s after the newest sound (a gap between blocks: 4,096 frames at 44.1 kHz is 93 ms);
    /// past it the drawing holds - a pause - its trail alone ageing, as the prototype's (`live`, index.html:871-873).
    public static let detail = 112, fall = 0.03 * pow(1 / 0.03, 0.48), still = 0.1
    public let reader = VisualReader(), mandala = MandalaMotion(), burst = BurstMotion()
    public private(set) var place = HeardPlace(), bars: SpectrumBars?, trace: WaveTrace?, columns: SpectrographColumn?, rows: WaveRows?, line: WaveRows?
    /// How far the ear is behind a window's `renderHost`, in seconds; the host clock's tick, in seconds (the App's).
    public var latency = 0.0, secondsPerTick = 1e-9
    public private(set) var held = 0.0   // (V3c) the picture held back at the last cut, in seconds: the cover's readout
    private var barsRate = 0.0, columnsRate = 0.0, rowsRate = 0.0, lineRate = 0.0, traceFor: (Shown, Double)?, idle = 0.0

    public init() {}

    /// One frame, `dt` s after the last: the tap's window shown at host time `shows` - nil, none yet. A frame with nothing
    /// new counts its time in the drawing shown (its levels, ease and trail) up to `still`, keeping nothing new.
    public func read(_ w: SoundWindow?, shows: UInt64, dt: Double, shown: Shown) {
        reader.wants = shown == .spectrum || shown == .spectrograph ? .spectrum : []
        var heard: SoundWindow?, fresh = false
        if let w, w.rate >= 1, w.rate.isFinite {
            let sizes = SoundSizes(rate: w.rate)
            let cut = place.cut(w, shows: shows, latency: latency, secondsPerTick: secondsPerTick, keep: sizes.long)
            (heard, fresh, held) = (cut, reader.read(cut).fresh, Double(place.hold) / w.rate)
            if case .wave(let span, let two) = shown, traceFor?.0 != shown || traceFor?.1 != w.rate {
                (trace, traceFor) = (WaveTrace(rate: w.rate, lines: two ? 2 : 1, span: span ? WaveTrace.prototypeSpan : nil),
                                     (shown, w.rate))
            } else if shown == .spectrum, fresh, barsRate != w.rate {
                (bars, barsRate) = (SpectrumBars(count: Self.detail, rate: w.rate, long: sizes.long, short: sizes.short), w.rate)
            } else if shown == .spectrograph, fresh, columnsRate != w.rate {   // (review) its first column the new rate's own sound
                (columns, columnsRate) = (SpectrographColumn(rate: w.rate, long: sizes.long), w.rate)
            } else if shown == .mandala, fresh, rowsRate != w.rate {
                (rows, rowsRate) = (WaveRows(rate: w.rate), w.rate)
            } else if shown == .burst, fresh, lineRate != w.rate {   // (V3d) its own: index's burstAudio, 512 of 2 frames, over the peak + 0.05
                (line, lineRate) = (WaveRows(rate: w.rate, points: 512, per: 2, floor: 0.05, rings: false), w.rate)
            }
        }
        let moving = fresh ? dt : Swift.max(0, Swift.min(dt, Self.still - idle))
        idle = fresh ? 0 : idle + dt
        if case .wave = shown {
            trace?.feed(fresh ? heard : nil, dt: dt, moving: moving)
        } else if shown == .mandala {   // its sound's rows as each new sound comes, its motion every frame (a pause: none)
            if fresh, let heard { rows?.take(heard, rings: reader.last.rings) }
            mandala.step(reader.last, dt: moving)
        } else if shown == .burst {   // (V3d) the same, its line alone
            if fresh, let heard { line?.take(heard) }
            burst.step(reader.last, dt: moving)
        } else if shown == .spectrograph {
            columns?.feed(reader.spectrum?.long, dt: moving)   // the newest sound's, as index's freqDb; none past `still`
        } else if fresh, let s = reader.spectrum {
            bars?.feed(short: s.short, long: s.long, dt: dt, fall: Self.fall)
        } else if moving > 0 {
            bars?.step(dt: moving, fall: Self.fall)
        }
    }
}
