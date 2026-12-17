import Foundation

/// The Wave's line (notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)"), the prototype's `drawWave` up to
/// its drawing (index.html:534-565): `width` frames (1,280 at 48 kHz, 27 ms) across 641 points, starting on the steepest
/// rising crossing of the mono sound twice box-smoothed over 2 ms - so the wave stands still and changes shape - eased
/// toward (16 ms) and scaled by a peak falling over 1.2 s. One change, ruled: the crossing is searched in the NEWEST
/// `span` frames before the line's own and a 300-frame margin (1,200 at 48 kHz, 25 ms: the line drawn is 6-58 ms old),
/// not the prototype's whole 8,192 (`prototypeSpan`, up to 164 ms old). Every length scales with the rate as the FFTs
/// do. The trail is kept on time - a shape at most each 1/60 s (one a frame at most after a stall), faded by its age
/// over `decay` s - so 120 Hz draws as 60 Hz. A frame with nothing new counts its time (the ease, the peak's fall, the
/// trail's due) as the same sound again would, keeping no shape - VisualFrame says how much (`moving`). Nothing before the window's newest break is drawn (it
/// is another listening's): zeros. Its buffers are made with it - (V4b) room for the longest trail, 1.5 s, so Decay
/// changes `decay` and keeps the trace; at 0.004 s or under there is no trail.
public final class WaveTrace {
    public static let points = 640
    public let width: Int, span: Int, margin: Int, box: Int, lines: Int
    public var decay: Double
    private let room: Int, sm: UnsafeMutableBufferPointer<Float>, tmp: UnsafeMutableBufferPointer<Float>
    private let sum: UnsafeMutableBufferPointer<Double>, shown: UnsafeMutableBufferPointer<Float>
    private let kept: UnsafeMutableBufferPointer<Float>, ages: UnsafeMutableBufferPointer<Double>, raw: UnsafeMutableBufferPointer<Float>
    private var peakHeld = 0.2, peak = 0.02, quiet = 0.0, clock = 0.0, due = 0.0, next = 0, count = 0
    /// the trigger's frame (the line's first), and the shapes kept: the tests'
    private(set) var start: Int64 = 0, pushes = 0

    /// `span` frames at 48 kHz (nil: the newest 1,200); the prototype's own is 6,312.
    public static let prototypeSpan = 6_312
    public init(rate: Double, lines: Int = 1, span: Int? = nil, decay: Double = 0.42 * 0.42 * 1.5) {
        let scale = SoundSizes(rate: rate).scale, at = { (n: Int) in Int(Double(n) * scale) }
        (width, self.span, margin, box) = (at(1_280), at(span ?? 1_200), at(300), Int(JSMath.round(rate / 500)))
        (self.decay, self.lines, room) = (decay, lines, Int((1.5 * 60).rounded(.up)) + 2)
        let n = self.span + width + 2 * margin, made = { (k: Int) in UnsafeMutableBufferPointer<Float>.allocate(capacity: k) }
        (sm, tmp, shown, kept) = (made(n), made(n), made(2 * (Self.points + 1)), made(room * 2 * (Self.points + 1)))
        (sum, ages, raw) = (.allocate(capacity: n + 1), .allocate(capacity: room), made(2 * (Self.points + 1)))
        for b in [sm, tmp, shown, kept, raw] { b.initialize(repeating: 0) }
    }

    deinit { for b in [sm, tmp, shown, kept, raw] { b.deallocate() }; sum.deallocate(); ages.deallocate() }

    /// One frame, `dt` s after the last: the window's newest sound - or nil, nothing new: `moving` of its time (all of
    /// it unless said) counted as the same sound again would count it, no shape kept; the trail ages by all of it (the
    /// prototype's clock is the page's).
    public func feed(_ w: SoundWindow?, dt: Double, moving: Double? = nil) {
        clock += dt
        let dt = moving ?? dt
        guard dt > 0 else { return }
        let took = w.map(take) ?? false, p = Self.points, ease = 1 - exp(-dt / 0.016)
        peakHeld = Swift.max(peak, peakHeld * exp(-dt / 1.2))
        for at in 0..<lines * (p + 1) { shown[at] = Float(Double(shown[at]) + (Double(raw[at]) / peakHeld * quiet - Double(shown[at])) * ease) }
        due += dt
        if took && due >= 1.0 / 60 {
            due = Swift.min(due - 1.0 / 60, 1.0 / 60)
            kept.baseAddress!.advanced(by: next * 2 * (p + 1)).update(from: shown.baseAddress!, count: 2 * (p + 1))
            (ages[next], next, count, pushes) = (clock, (next + 1) % room, Swift.min(room, count + 1), pushes + 1)
        }
    }

    /// (V4b) Made again in a pause (Lines): the window's last sound at once, at full ease, keeping no shape - and (the
    /// fix round) `old`'s held peak, as the prototype's one wPeak is never reset: a quiet song isn't drawn smaller.
    public func settle(_ w: SoundWindow, after old: WaveTrace) {
        guard take(w) else { return }
        peakHeld = Swift.max(peak, old.peakHeld)
        for at in 0..<lines * (Self.points + 1) { shown[at] = Float(Double(raw[at]) / peakHeld * quiet) }
    }

    /// A window's newest sound: the trigger, the line's samples as they are, their peak - zeros before its newest break.
    private func take(_ w: SoundWindow) -> Bool {
        let n = Swift.min(sm.count, w.left.count), from = w.left.count - n, (l, r) = (w.left, w.right)
        let gone = w.left.count - Swift.min(w.since, w.left.count)
        guard n > width + 2 * margin else { return false }
        for i in 0..<n { tmp[i] = from + i < gone ? 0 : (l[from + i] + r[from + i]) * 0.5 }
        smooth(tmp, into: sm, n)
        smooth(sm, into: tmp, n)
        // the trigger: the steepest rising crossing among the newest `span` starts, room for the line after it
        var t0 = n - width - margin - Swift.min(span, n - width - 2 * margin), slope: Float = 0
        for i in t0..<n - width - margin where tmp[i - 1] <= 0 && tmp[i] > 0 && tmp[i] - tmp[i - 1] > slope {
            (slope, t0) = (tmp[i] - tmp[i - 1], i)
        }
        start = w.end - Int64(n - t0)
        var loud: Float = 0.02
        for i in from + t0..<from + t0 + width where i >= gone {
            loud = Swift.max(loud, lines == 2 ? Swift.max(abs(l[i]), abs(r[i])) : abs(l[i] + r[i]) * 0.5)
        }
        (peak, quiet) = (Double(loud), Self.smoothstep(Double(loud) / 0.03))
        for line in 0..<lines {
            for k in 0...Self.points {
                let q = Double(t0) + Double(k) / Double(Self.points) * Double(width - 1), i = Swift.min(n - 2, Int(q)), f = q - Double(i)
                let a = Double(sample(line, w, from + i, gone)), b = Double(sample(line, w, from + i + 1, gone))
                raw[line * (Self.points + 1) + k] = Float(a * (1 - f) + b * f)
            }
        }
        return true
    }

    /// Line `line`'s 641 points now, -1 to 1 of the peak.
    public func line(_ line: Int) -> UnsafeMutableBufferPointer<Float> {
        UnsafeMutableBufferPointer(rebasing: shown[line * (Self.points + 1)..<(line + 1) * (Self.points + 1)])
    }

    /// The trail, oldest first: each shape kept within `decay` but the newest, the prototype's way - 32 drawn at most, each
    /// as faint as its age and their number make it (index.html:571-577), handed with its alpha.
    public func trail(_ line: Int, _ each: (UnsafeMutableBufferPointer<Float>, Double) -> Void) {
        guard decay > 0.004 else { return }
        let p = Self.points + 1, old = (0..<count).first { clock - ages[(next - count + $0 + room) % room] <= decay } ?? count
        let drawn = count - 1 - old, stride = Swift.max(1, (drawn + 31) / 32)
        let alpha = Swift.min(0.55, 6 / Swift.max(1, Double(drawn) / Double(stride)))
        for q in Swift.stride(from: old, to: count - 1, by: stride) {
            let slot = (next - count + q + room) % room, a = alpha * (1 - (clock - ages[slot]) / decay)
            if a >= 0.004 { each(UnsafeMutableBufferPointer(rebasing: kept[(slot * 2 + line) * p..<(slot * 2 + line + 1) * p]), a) }
        }
    }

    private func sample(_ line: Int, _ w: SoundWindow, _ i: Int, _ gone: Int) -> Float {
        i < gone ? 0 : lines == 2 ? (line == 0 ? w.left[i] : w.right[i]) : (w.left[i] + w.right[i]) * 0.5
    }

    /// The prototype's `boxed`: each the mean of `box` around it, fewer at the ends.
    private func smooth(_ src: UnsafeMutableBufferPointer<Float>, into out: UnsafeMutableBufferPointer<Float>, _ n: Int) {
        sum[0] = 0
        for i in 0..<n { sum[i + 1] = sum[i] + Double(src[i]) }
        let half = box >> 1
        for i in 0..<n {
            let a = Swift.max(0, i - half), b = Swift.min(n, i + half + 1)
            out[i] = Float((sum[b] - sum[a]) / Double(b - a))
        }
    }

    static func smoothstep(_ t: Double) -> Double { let t = Swift.min(1, Swift.max(0, t)); return t * t * (3 - 2 * t) }
}
