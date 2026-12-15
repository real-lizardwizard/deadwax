import Foundation

/// The reading's beat count (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"; index.html:262): each hop moves
/// it on by the tempo's step plus a share of the phase's error still pending - never less than half a step, so it never
/// goes back and never runs below half speed. The share is the prototype's 8% a frame at 60 fps as a time constant,
/// 0.2 s, taken per 10 ms of sound. V3's drawings count on it: a stamp each quarter, a morph every 16 beats.
public struct BeatClock: Sendable {
    static let share = 1 - exp(-0.01 / 0.2)
    /// Beats counted since the reader began.
    public private(set) var beat = 0.0
    /// The phase's error, in beats, still to take up: set by the tempo's `find`, emptied by a new song.
    public var pending = 0.0

    public init() {}

    /// One hop, at `bpm`.
    public mutating func hop(bpm: Double) {
        let step = 0.01 * bpm / 60, fix = pending * Self.share
        pending -= fix
        beat += Swift.max(step * 0.5, step + fix)
    }

    /// (V3a) `n` hops skipped at once (a reader that came back late): on at `bpm`, nothing pending.
    public mutating func skip(_ n: Int, bpm: Double) { (beat, pending) = (beat + Double(n) * 0.01 * bpm / 60, 0) }
}
