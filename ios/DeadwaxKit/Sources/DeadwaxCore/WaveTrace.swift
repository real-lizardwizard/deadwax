import Foundation

/// The Wave's line (notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)"), the prototype's `drawWave` up to
/// its drawing (index.html:534-565): `width` frames (1,280 at 48 kHz, 27 ms) across 641 points, starting on the steepest
/// rising crossing of the mono sound twice box-smoothed over 2 ms - so the wave stands still and changes shape - eased
/// toward (16 ms) and scaled by a peak falling over 1.2 s. One change, ruled: the crossing is searched in the NEWEST
/// `span` frames before the line's own and a 300-frame margin (1,200 at 48 kHz, 25 ms: the line drawn is 6-58 ms old),
/// not the prototype's whole 8,192 (`prototypeSpan`, up to 164 ms old). Every length scales with the rate as the FFTs
/// do. The trail is kept on time - a shape at most each 1/60 s (one a frame at most after a stall), faded by its age
/// over `decay` s - so 120 Hz draws as 60 Hz. Its buffers are made with it.
public final class WaveTrace {
    public static let points = 640
    public let width: Int, span: Int, margin: Int, box: Int, decay: Double, lines: Int
    private let room: Int, sm: UnsafeMutableBufferPointer<Float>, tmp: UnsafeMutableBufferPointer<Float>
    private let sum: UnsafeMutableBufferPointer<Double>, shown: UnsafeMutableBufferPointer<Float>
    private let kept: UnsafeMutableBufferPointer<Float>, ages: UnsafeMutableBufferPointer<Double>
    private var peakHeld = 0.2, clock = 0.0, due = 0.0, next = 0, count = 0
    /// the trigger's frame (the line's first), and the shapes kept: the tests'
    private(set) var start: Int64 = 0, pushes = 0

    /// `span` frames at 48 kHz (nil: the newest 1,200); the prototype's own is 6,312.
    public static let prototypeSpan = 6_312
    public init(rate: Double, lines: Int = 1, span: Int? = nil, decay: Double = 0.42 * 0.42 * 1.5) {
        let scale = SoundSizes(rate: rate).scale, at = { (n: Int) in Int(Double(n) * scale) }
        (width, self.span, margin, box) = (at(1_280), at(span ?? 1_200), at(300), Int(JSMath.round(rate / 500)))
        (self.decay, self.lines, room) = (decay, lines, Int((decay * 60).rounded(.up)) + 2)
        let n = self.span + width + 2 * margin, made = { (k: Int) in UnsafeMutableBufferPointer<Float>.allocate(capacity: k) }
        (sm, tmp, shown, kept) = (made(n), made(n), made(2 * (Self.points + 1)), made(room * 2 * (Self.points + 1)))
        (sum, ages) = (.allocate(capacity: n + 1), .allocate(capacity: room))
        for b in [sm, tmp, shown, kept] { b.initialize(repeating: 0) }
    }

    deinit { for b in [sm, tmp, shown, kept] { b.deallocate() }; sum.deallocate(); ages.deallocate() }

    /// One frame, `dt` s after the last: the window's newest sound - or nil, nothing new: the line held, the trail ageing
    /// (the prototype's clock is the page's).
    public func feed(_ w: SoundWindow?, dt: Double) {
        clock += dt
        guard let w, dt > 0 else { return }
        let n = Swift.min(sm.count, w.left.count), from = w.left.count - n, (l, r) = (w.left, w.right)
        guard n > width + 2 * margin else { return }
        for i in 0..<n { tmp[i] = (l[from + i] + r[from + i]) * 0.5 }
        smooth(tmp, into: sm, n)
        smooth(sm, into: tmp, n)
        // the trigger: the steepest rising crossing among the newest `span` starts, room for the line after it
        var t0 = n - width - margin - Swift.min(span, n - width - 2 * margin), slope: Float = 0
        for i in t0..<n - width - margin where tmp[i - 1] <= 0 && tmp[i] > 0 && tmp[i] - tmp[i - 1] > slope {
            (slope, t0) = (tmp[i] - tmp[i - 1], i)
        }
        start = w.end - Int64(n - t0)
        var peak: Float = 0.02
        for i in from + t0..<from + t0 + width { peak = Swift.max(peak, lines == 2 ? Swift.max(abs(l[i]), abs(r[i])) : abs(l[i] + r[i]) * 0.5) }
        peakHeld = Swift.max(Double(peak), peakHeld * exp(-dt / 1.2))
        let quiet = Self.smoothstep(Double(peak) / 0.03), ease = dt > 0 ? 1 - exp(-dt / 0.016) : 0, p = Self.points
        for line in 0..<lines {
            for k in 0...p {
                let q = Double(t0) + Double(k) / Double(p) * Double(width - 1), i = Swift.min(n - 2, Int(q)), f = q - Double(i)
                let a = Double(sample(line, w, from + i)), b = Double(sample(line, w, from + i + 1))
                let v = (a * (1 - f) + b * f) / peakHeld * quiet, at = line * (p + 1) + k
                shown[at] = Float(Double(shown[at]) + (v - Double(shown[at])) * ease)
            }
        }
        due += dt
        if due >= 1.0 / 60 {
            due = Swift.min(due - 1.0 / 60, 1.0 / 60)
            kept.baseAddress!.advanced(by: next * 2 * (p + 1)).update(from: shown.baseAddress!, count: 2 * (p + 1))
            (ages[next], next, count, pushes) = (clock, (next + 1) % room, Swift.min(room, count + 1), pushes + 1)
        }
    }

    /// Line `line`'s 641 points now, -1 to 1 of the peak.
    public func line(_ line: Int) -> UnsafeMutableBufferPointer<Float> {
        UnsafeMutableBufferPointer(rebasing: shown[line * (Self.points + 1)..<(line + 1) * (Self.points + 1)])
    }

    /// The trail, oldest first: each shape kept within `decay` but the newest, the prototype's way - 32 drawn at most, each
    /// as faint as its age and their number make it (index.html:571-577), handed with its alpha.
    public func trail(_ line: Int, _ each: (UnsafeMutableBufferPointer<Float>, Double) -> Void) {
        let p = Self.points + 1, old = (0..<count).first { clock - ages[(next - count + $0 + room) % room] <= decay } ?? count
        let drawn = count - 1 - old, stride = Swift.max(1, (drawn + 31) / 32)
        let alpha = Swift.min(0.55, 6 / Swift.max(1, Double(drawn) / Double(stride)))
        for q in Swift.stride(from: old, to: count - 1, by: stride) {
            let slot = (next - count + q + room) % room, a = alpha * (1 - (clock - ages[slot]) / decay)
            if a >= 0.004 { each(UnsafeMutableBufferPointer(rebasing: kept[(slot * 2 + line) * p..<(slot * 2 + line + 1) * p]), a) }
        }
    }

    private func sample(_ line: Int, _ w: SoundWindow, _ i: Int) -> Float {
        lines == 2 ? (line == 0 ? w.left[i] : w.right[i]) : (w.left[i] + w.right[i]) * 0.5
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
