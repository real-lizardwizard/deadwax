import Foundation

/// One drawing's frame (notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)"), read inside
/// `VisualTap.latest`: the window placed at what the ear hears (HeardPlace), the reader, then the feed of the drawing
/// shown - only it costs (`VisualWants`). Each feed is made at its first frame and again at a new rate or another Wave:
/// the only allocations after the first - and (V4b, notes/ios.md "Mac visualizers, V4b: the options (17 Dec)") at a
/// new Detail or Scale, paused too: the Spectrum's levels carried over by place, the Spectrograph's picture begun again.
/// Every option is read here or by the App's drawing, from `options`. (V4c, notes/ios.md "Mac visualizers, V4c") Only sound
/// past the tap's end as the frame first saw it is drawn; the Spectrum and the Wave pressed in a pause take the last sound.
public final class VisualFrame {
    /// What is shown: the Spectrum, the Spectrograph (V3b), the Mandala (V3c), the Burst (V3d), or the Wave - its span
    /// Debug's comparison, its two lines (V4b) the Lines option.
    public enum Shown: Equatable, Sendable { case spectrum, spectrograph, mandala, burst, wave(prototypeSpan: Bool, twoLines: Bool) }
    /// The Spectrum's Detail and Decay: the prototype's defaults (112, and 48 of 100: 0.16 s). Frames with nothing new
    /// count their time up to `still` s after the newest sound (a gap between blocks: 4,096 frames at 44.1 kHz is 93 ms);
    /// past it the drawing holds - a pause - its trail alone ageing, as the prototype's (`live`, index.html:871-873).
    public static let detail = 112, fall = 0.03 * pow(1 / 0.03, 0.48), still = 0.1
    public let reader = VisualReader(), mandala = MandalaMotion(), burst = BurstMotion()
    public private(set) var place = HeardPlace(), bars: SpectrumBars?, trace: WaveTrace?, columns: SpectrographColumn?, rows: WaveRows?, line: WaveRows?
    /// How far the ear is behind a window's `renderHost`, in seconds; the host clock's tick, in seconds (the App's).
    public var latency = 0.0, secondsPerTick = 1e-9
    public var options = VisualOptions()   // (V4b) the App's, set each frame
    /// (V4b) The Wave's one colour, Purple's or By Sound's (index.html:551-555) - nil, Cover's three across it. By Sound
    /// eases from the colour last shown (index's `wRgb`).
    public private(set) var sound: CoverColours.RGB?
    private var eased: CoverColours.RGB = [192, 132, 252]
    public private(set) var held = 0.0   // (V3c) the picture held back at the last cut, in seconds: the cover's readout
    /// (V4c) Sound has come past the tap's end as the frame first saw it (VisualReader's `heard` rule): what the window
    /// held then is an earlier listening's, perhaps another song's, and is never drawn - a break there, its frames zeros,
    /// as a tap's own break whose sample times follow on doesn't make. A new tap's end starting again: all of it new.
    public private(set) var begun = false
    private var barsRate = 0.0, columnsRate = 0.0, rowsRate = 0.0, lineRate = 0.0, traceFor: (Shown, Double)?, idle = VisualFrame.still
    private var opened: Int64?, showing: Shown?   // (V4c) idle from `still`: nothing moves before the first sound

    public init() { _ = CoverColours.palettes.count }   // (the fix round) made now, never in a frame (palRGB's)

    /// One frame, `dt` s after the last: the tap's window shown at host time `shows` - nil, none yet. A frame with nothing
    /// new counts its time in the drawing shown (its levels, ease and trail) up to `still`, keeping nothing new.
    public func read(_ w: SoundWindow?, shows: UInt64, dt: Double, shown: Shown) {
        reader.wants = shown == .spectrum || shown == .spectrograph ? .spectrum : []
        let (detail, log, o) = (options.detail, !options.linear, options)
        (mandala.paint, burst.paint) = (o.mandalaColour, o.burstColour)
        if let w {   // a new tap's end starting again (under the end it opened at): all of it new
            let at = opened ?? w.end
            (opened, begun) = (w.end < at ? 0 : at, begun || w.end != at)
        }
        var heard: SoundWindow?, fresh = false, old = trace
        if let w = w.map({ $0.broken(at: opened ?? 0) }), begun, w.rate >= 1, w.rate.isFinite {
            let sizes = SoundSizes(rate: w.rate)
            let cut = place.cut(w, shows: shows, latency: latency, secondsPerTick: secondsPerTick, keep: sizes.long)
            (heard, fresh, held) = (cut, reader.read(cut).fresh, Double(place.hold) / w.rate)
            if case .wave(let span, let two) = shown, traceFor?.0 != shown || traceFor?.1 != w.rate {
                if traceFor?.1 != w.rate { old = nil }   // (V4b) made again by Lines: the old one's held peak below
                (trace, traceFor) = (WaveTrace(rate: w.rate, lines: two ? 2 : 1, span: span ? WaveTrace.prototypeSpan : nil),
                                     (shown, w.rate))
            } else if shown == .spectrum, fresh || shown != showing, barsRate != w.rate {
                (bars, barsRate) = (SpectrumBars(count: detail, rate: w.rate, long: sizes.long, short: sizes.short), w.rate)
            } else if shown == .spectrograph, fresh, columnsRate != w.rate {   // (review) its first column the new rate's own sound
                (columns, columnsRate) = (SpectrographColumn(rate: w.rate, long: sizes.long, log: log), w.rate)
            } else if shown == .mandala, fresh, rowsRate != w.rate {
                (rows, rowsRate) = (WaveRows(rate: w.rate), w.rate)
            } else if shown == .burst, fresh, lineRate != w.rate {   // (V3d) its own: index's burstAudio, 512 of 2 frames, over the peak + 0.05
                (line, lineRate) = (WaveRows(rate: w.rate, points: 512, per: 2, floor: 0.05, rings: false), w.rate)
            }
        }
        if shown == .spectrum, let was = bars, was.now.count != detail {   // (V4b) Detail, carried over (index.html:381-383)
            let sizes = SoundSizes(rate: barsRate)
            bars = SpectrumBars(count: detail, rate: barsRate, long: sizes.long, short: sizes.short, carrying: was)
        } else if shown == .spectrograph, let c = columns, c.log != log {   // (V4b) Scale: the picture again, at once
            columns = SpectrographColumn(rate: c.rate, long: SoundSizes(rate: c.rate).long, log: log)
        }
        // (V4c) the Spectrum or the Wave pressed in a pause, or (V4b) the Wave made again: the last sound heard, once, at full
        // ease - the Wave with the old trace's held peak (or its own), the Spectrum under its reference as it was
        if !fresh, let heard, shown != showing || trace !== old {
            if case .wave = shown, let t = trace { t.settle(heard, after: old ?? t) }
            else if shown == .spectrum, let s = reader.spectrum(of: heard) { bars?.settle(short: s.short, long: s.long, fall: o.fall) }
        }
        showing = shown
        let moving = fresh ? dt : Swift.max(0, Swift.min(dt, Self.still - idle))
        idle = fresh ? 0 : idle + dt
        if case .wave = shown {
            trace?.decay = o.trail
            // By Sound eased by each frame's time; else held where it would start: Cover's first (the cover's, as the
            // Mandala holds them) or Purple's
            eased = o.waveColour == .bySound ? VisualOptions.bySound(eased, reader.last.rings, dt: dt)
                : o.waveColour == .cover ? mandala.colours[0] : [192, 132, 252]
            sound = o.waveColour == .cover ? nil : eased
            trace?.feed(fresh ? heard : nil, dt: dt, moving: moving)
        } else if shown == .mandala {   // its sound's rows as each new sound comes, its motion every frame (a pause: none)
            if fresh, let heard { rows?.take(heard, rings: reader.last.rings) }
            mandala.step(reader.last, dt: moving)
        } else if shown == .burst {   // (V3d) the same, its line alone
            if fresh, let heard { line?.take(heard) }
            burst.step(reader.last, dt: moving)
        } else if shown == .spectrograph {
            columns?.feed(reader.spectrum?.long, dt: moving, speed: Double(o.speed))   // the newest sound's (index's freqDb); none past `still`
        } else if fresh, let s = reader.spectrum {
            bars?.feed(short: s.short, long: s.long, dt: dt, fall: o.fall)
        } else if moving > 0 {
            bars?.step(dt: moving, fall: o.fall)
        }
    }

    /// (V4c) `shown` has nothing to draw: no sound since the frame began - or, the Spectrograph, the Mandala or the Burst
    /// (none can be made from one moment of sound), none taken while it showed. The cover's words say so.
    public func blank(_ shown: Shown) -> Bool {
        !begun || shown == .spectrograph && columns == nil || shown == .mandala && rows == nil || shown == .burst && line == nil
    }
}
