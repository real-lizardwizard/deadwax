import Foundation

/// The Mac visualizers' reading (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): one per reader, on the main
/// thread inside `VisualTap.latest`'s closure. Its clock is the SOUND's - a hop every 10 ms of frames, round(k x rate /
/// 100) after the rate began, every hop since the last read caught up - so the onsets, the tempo and the beat at a moment
/// of sound are the same bits however often it reads (Debug's 10 a second, a drawing's 60 or 120). What is new is told
/// by the window's `end` against the frames it has reached, never by `latest`'s answer, so a second reader can't starve it.
/// - A hop's short FFT reads the mono mix, 0.5 (L + R), of its frames; then the bands, the features, a slot, the beat.
/// - A hop whose frames are gone (the reader too late) is a 0 slot, counted in `lost`; one across a break is a 0 slot, and
///   the band state starts again after it, so the seam makes no onset.
/// - A new rate (a new output) makes new plans - the only allocation after the first read - and its frames before the
///   break count as silence; the curve, the tempo and the beat carry on.
public final class VisualReader {
    private var sizes: SoundSizes?, fft: SoundFFT?, bands: SoundBands?
    private(set) var features = SoundFeatures(), curve = OnsetCurve(), clock = BeatClock()
    let tempo: TempoFinder
    /// the grid's first frame, and its last hop; where the sound after the last break starts; the frames reached
    private var origin: Int64 = 0, k: Int64 = 0, valid: Int64 = 0, reached: Int64 = 0
    /// hops passed and lost; plans made (allocations after the first read)
    private(set) var hops = 0, lost = 0, plans = 0
    private var last = VisualReading()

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
        let first = w.end - Int64(w.left.count), restart = w.rate != sizes?.rate || w.end < reached
        // a break among the new frames - inside the window: one before it, the reader too late, can't be told from none
        if restart || (w.since < w.left.count && Int64(w.since) <= w.end - reached) { valid = w.end - Int64(w.since) }
        if restart {
            if w.rate != sizes?.rate { plan(w.rate) }
            (origin, k, reached) = (valid, 0, valid)
        }
        guard let sizes, let fft, let bands, w.end > reached else { last.fresh = false; return last }
        let n = Int64(fft.size), input = fft.input, left = w.left, right = w.right
        while origin + sizes.hop(k + 1) <= w.end {
            k += 1
            let p = origin + sizes.hop(k)
            if p - n < valid || p - n < first {
                if p - n >= valid { lost += 1 }
                features.restart()
                curve.put(0)
            } else {
                let from = Int(p - n - first)
                for i in 0..<fft.size { input[i] = (left[from + i] + right[from + i]) * 0.5 }
                fft.transform()
                features.step(bands, fft.power, dt: 0.01)
                curve.push(flux: features.flux)
            }
            hops += 1
            if hops % 50 == 0, let error = tempo.find(curve, beat: clock.beat) { clock.pending = error }
            clock.hop(bpm: tempo.bpm)
        }
        reached = w.end
        (last.seconds, last.fresh, last.bpm, last.confidence) = (Double(hops) / 100, true, tempo.bpm, tempo.confidence)
        (last.locked, last.beat, last.lost, last.rings) = (tempo.locked, clock.beat, lost, features.ring)
        (last.level, last.bright, last.noisy) = (Float(features.level), Float(features.bright), Float(features.noisy))
        (last.low, last.mid, last.high, last.punch) = (Float(features.low), Float(features.mid), Float(features.high),
                                                       Float(features.punch))
        return last
    }

    private func plan(_ rate: Double) {
        let s = SoundSizes(rate: rate)
        if fft?.size != s.short { fft = SoundFFT(size: s.short) }
        (sizes, bands, plans) = (s, SoundBands(rate: rate, size: s.short), plans + 1)
    }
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
