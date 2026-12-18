import Foundation

/// The Mac visualizers' reading (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): one per reader, on the main
/// thread inside `VisualTap.latest`'s closure. Its clock is the SOUND's - a hop every 10 ms of frames, round(k x rate /
/// 100) after the rate began, every hop since the last read caught up - so the onsets, the tempo and the beat at a moment
/// of sound are the same bits however often it reads (Debug's 10 a second, a drawing's 60 or 120). What is new is told
/// by the window's `end` against the frames it has reached, never by `latest`'s answer, so a second reader can't starve it.
/// - A hop's short FFT reads the mono mix, 0.5 (L + R), of its frames; then the bands, the features, a slot, the beat.
/// - A hop across a break (the window's `since`, and the one before it) is a 0 slot, and the band state starts again after
///   it, so the seam makes no onset; a hop whose frames are gone (the reader too late) is a 0 slot counted in `lost`. Two
///   breaks inside one read's new frames can't both be seen: the older is read as joined sound.
/// - A new rate (a new output): the old rate's hops are finished to its last frame, then new plans - the only allocation
///   after the first read - and a grid from the break; the curve, the tempo and the beat carry on.
/// - (V3a, notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)") A reader whose gone hops (their frames out of
///   the window) number 1,200 or more - a window plus 12 s behind - starts again past them in one step: each counted
///   lost, the curve emptied, the lock let go, the tempo kept, the beat moved on at it. Then, as `wants` asks, the
///   drawings' FFTs of the window's newest frames: the short one again and the long one, made at the first that wants it.
public final class VisualReader {
    private var sizes: SoundSizes?, fft: SoundFFT?, bands: SoundBands?, long: SoundFFT?
    /// What the drawings shown read beyond the reading: nothing else costs.
    public var wants = VisualWants()
    private(set) var features = SoundFeatures(), curve = OnsetCurve(), clock = BeatClock()
    let tempo: TempoFinder
    /// the grid's first frame, and its last hop; the last break and the one before it; the frames reached; the tap's end
    /// as Debug's Listen came on
    private var origin: Int64 = 0, k: Int64 = 0, valid: Int64 = 0, before: Int64 = 0, reached: Int64 = 0, heard: Int64?
    /// hops passed and lost; plans made (allocations after the first read); starts again past a gap
    private(set) var hops = 0, lost = 0, plans = 0, starts = 0
    private(set) var last = VisualReading()

    public init(lag: Double = TempoFinder.lag) { tempo = TempoFinder(lag: lag) }

    /// A new song (the prototype's `resetTempo`): the curve emptied, the lock and the pending phase let go; the tempo
    /// and the beat count kept.
    public func reset() {
        curve.reset()
        tempo.reset()
        clock.pending = 0
    }

    /// Every hop of the window since the last read; what the reading says at the last.
    public func read(_ w: SoundWindow) -> VisualReading {
        guard w.rate >= 1, w.rate.isFinite else { last.fresh = false; return last }
        // the newest break: inside the window - or none there (an older one, or the reader too late), its first frame
        let first = w.end - Int64(w.left.count), broke = w.end - Int64(w.since)
        if sizes == nil || w.end < reached || w.rate != sizes?.rate {
            // the first read, a tap begun again, or a new rate - its old hops first, to the old rate's last frame
            if w.end >= reached { hop(w, to: broke, first: first) }
            if w.rate != sizes?.rate { plan(w.rate) }
            (origin, k, valid, before, reached) = (broke, 0, broke, broke, broke)
        } else if broke > valid && w.since < w.left.count {
            (before, valid) = (valid, broke)
        }
        guard w.end > reached else { last.fresh = false; return last }
        hop(w, to: w.end, first: first)
        reached = w.end
        if wants.contains(.spectrum) { _ = spectrum(of: w) }
        (last.seconds, last.fresh, last.bpm, last.confidence) = (Double(hops) / 100, true, tempo.bpm, tempo.confidence)
        (last.locked, last.beat, last.lost, last.rings) = (tempo.locked, clock.beat, lost, features.ring)
        (last.level, last.bright, last.noisy) = (Float(features.level), Float(features.bright), Float(features.noisy))
        (last.low, last.mid, last.high, last.punch) = (Float(features.low), Float(features.mid), Float(features.high),
                                                       Float(features.punch))
        return last
    }

    /// Debug's rows: what Listen brings - nil while it's off, and until frames come past the tap's end as it came on (the
    /// window's history before them is another listening's).
    public func read(_ w: SoundWindow, listening: Bool) -> VisualReading? {
        guard listening else { heard = nil; return nil }
        guard let from = heard else { heard = w.end; return nil }
        return w.end > from ? read(w) : nil
    }

    /// The Spectrum's two powers, short and long, of the window's newest frames at the last read - while `wants` asks.
    public var spectrum: (short: UnsafeMutableBufferPointer<Float>, long: UnsafeMutableBufferPointer<Float>)? {
        guard wants.contains(.spectrum), let fft, let long else { return nil }
        return (fft.power, long.power)
    }

    /// The two powers of `w`'s newest frames, made now (the long FFT at the first): each read's while `wants` asks, and
    /// (V4c) a Spectrum pressed in a pause's, of the last sound. Nil before a read at `w`'s rate.
    public func spectrum(of w: SoundWindow) -> (short: UnsafeMutableBufferPointer<Float>, long: UnsafeMutableBufferPointer<Float>)? {
        guard let fft, let sizes, sizes.rate == w.rate else { return nil }
        if long?.size != sizes.long { (long, plans) = (SoundFFT(size: sizes.long), plans + 1) }
        guard let made = long else { return nil }
        newest(w, fft)
        newest(w, made)
        return (fft.power, made.power)
    }

    /// An FFT of the window's newest `size` frames, mono, zeros before its first and its newest break.
    private func newest(_ w: SoundWindow, _ f: SoundFFT) {
        let have = Swift.min(f.size, w.left.count, Swift.max(0, w.since)), skip = w.left.count - have, gap = f.size - have, input = f.input
        for i in 0..<gap { input[i] = 0 }
        for i in 0..<have { input[gap + i] = (w.left[skip + i] + w.right[skip + i]) * 0.5 }
        f.transform()
    }

    /// The grid's hops ending by `end`: each read, or a 0 slot - across a break, or its frames gone (lost) - the gone ones
    /// skipped in one step when there are 1,200 or more.
    private func hop(_ w: SoundWindow, to end: Int64, first: Int64) {
        guard let sizes, let fft, let bands else { return }
        let n = Int64(fft.size), input = fft.input, left = w.left, right = w.right, r = Int64(sizes.rate.rounded())
        // the last hop by a frame: hop(j) <= x for j <= (100 x + 49) / r
        let gone = Swift.min(end, first + n - 1) - origin, last = gone < 0 ? k : (100 * gone + 49) / r
        if last - k >= Int64(OnsetCurve.count) {
            let skipped = Int(last - k)
            (k, hops, lost, starts) = (last, hops + skipped, lost + skipped, starts + 1)
            curve.reset()
            tempo.reset()
            clock.skip(skipped, bpm: tempo.bpm)
            features.restart()
        }
        while origin + sizes.hop(k + 1) <= end {
            k += 1
            let p = origin + sizes.hop(k), s = p - n, across = (s < valid && p > valid) || (s < before && p > before)
            if across || s < first {
                if !across { lost += 1 }
                features.restart()
                curve.put(0)
            } else {
                let from = Int(s - first)
                for i in 0..<fft.size { input[i] = (left[from + i] + right[from + i]) * 0.5 }
                fft.transform()
                features.step(bands, fft.power, dt: 0.01)
                curve.push(flux: features.flux)
            }
            hops += 1
            if hops % 50 == 0, let error = tempo.find(curve, beat: clock.beat) { clock.pending = error }
            clock.hop(bpm: tempo.bpm)
        }
    }

    private func plan(_ rate: Double) {
        let s = SoundSizes(rate: rate)
        if fft?.size != s.short { fft = SoundFFT(size: s.short) }
        (sizes, bands, plans) = (s, SoundBands(rate: rate, size: s.short), plans + 1)
    }
}

/// What the drawings shown read beyond the reading (V3a): the Spectrum's FFTs. V3b's add theirs.
public struct VisualWants: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let spectrum = VisualWants(rawValue: 1)
}

/// What the reader says at a read - values, no arrays - each as at the last hop it reached.
public struct VisualReading: Equatable, Sendable {
    /// Sound read since the reader began, in hops (s); whether this read reached sound the last hadn't.
    public var seconds = 0.0, fresh = false
    public var bpm = 110.0, confidence = 0.0, locked = false
    /// The beat count, never decreasing (V3 places it by the window's `renderHost`).
    public var beat = 0.0
    public var level: Float = 0, bright: Float = 0.4, noisy: Float = 0.2, low: Float = 0, mid: Float = 0, high: Float = 0
    public var punch: Float = 0, rings = SIMD8<Float>()
    /// Hops lost: their sound gone from the window before the reader came.
    public var lost = 0

    public init() {}
}

public enum VisualReadingWords {
    /// Debug's four rows (the Mac's), the prototype's line under its drawings (index.html:874): the tempo, or that the
    /// beat is still being found, with its confidence and the hops lost; then brightness, noisiness and the bass, 0 to 1.
    public static func rows(_ r: VisualReading?) -> [InfoRow] {
        let labels = ["Tempo", "Brightness", "Noisiness", "Bass"]
        guard let r else { return labels.map { InfoRow(label: $0, value: "Nothing yet") } }
        return [InfoRow(label: labels[0], value: r.locked ? "\(Int(JSMath.round(r.bpm))) BPM" : "Finding the beat",
                        note: String(format: "confidence %.2f", r.confidence) + ", hops lost \(r.lost)")]
            + zip(labels.dropFirst(), [r.bright, r.noisy, r.low]).map { InfoRow(label: $0, value: String(format: "%.2f", Double($1))) }
    }
}
