import Foundation

/// The Mac visualizers' listening (notes/ios.md "Mac visualizers, V1: the copy inside the EQ (15 Dec)"): the newest frames
/// played - post-EQ, before the system's volume - two channels at the output's rate, as DeadwaxAudio's VisualTap hands them
/// its one reader. Valid only inside `VisualTap.latest`'s closure: the memory is the tap's. Pure, tested on Linux too.
public struct SoundWindow {
    public let rate: Double
    /// Oldest first; `right` is the left again on a mono output.
    public let left: UnsafeBufferPointer<Float>, right: UnsafeBufferPointer<Float>
    /// Frames handed since the tap was made, through the last of these.
    public let end: Int64
    /// How many of these, the newest, come after the last break (see `breaks`).
    public let since: Int
    /// The render's sample time and host time just past the last frame, where the framework gave them; and the host
    /// time the reader took them (V3 places a frame by them).
    public let renderSample: Double?, renderHost: UInt64?, received: UInt64

    public init(rate: Double, left: UnsafeBufferPointer<Float>, right: UnsafeBufferPointer<Float>, end: Int64,
                since: Int, renderSample: Double?, renderHost: UInt64?, received: UInt64) {
        (self.rate, self.left, self.right, self.end, self.since) = (rate, left, right, end, since)
        (self.renderSample, self.renderHost, self.received) = (renderSample, renderHost, received)
    }

    /// A block breaks from the last: the first, another rate, or a sample time not following on from the last block's
    /// end (a block dropped, Listen off and on again, a stop and a start). A block with no sample time follows on.
    public static func breaks(first: Bool, rate: Double, lastRate: Double, sample: Double?, expected: Double?) -> Bool {
        first || rate != lastRate || (sample != nil && expected != nil && sample != expected)
    }

    /// The largest sample of the newest `frames` after the last break, either channel: Debug's Level.
    public func peak(frames: Int) -> Float {
        let n = max(0, min(frames, since, left.count))
        return (left.count - n..<left.count).reduce(0) { (peak: Float, i: Int) -> Float in max(peak, abs(left[i]), abs(right[i])) }
    }

    /// (V4c) Frames to `frame` are before a break: an opening's (VisualFrame).
    public func broken(at frame: Int64) -> SoundWindow {
        SoundWindow(rate: rate, left: left, right: right, end: end, since: Int(Swift.max(0, Swift.min(Int64(since), end - frame))),
                    renderSample: renderSample, renderHost: renderHost, received: received)
    }
}

/// What the listening says of itself (Debug's Visualizer rows, `VisualTapWords`).
public struct VisualTapStatus: Equatable, Sendable {
    /// Where its sound comes from: the EQ's unit - or none, and why: no queue made (the phones), no EQ in the engine
    /// (`Settings.eq` false), or the unit not in the graph (more than 8 channels, or iOS couldn't make it: its words).
    public enum Source: Equatable, Sendable { case unit, notAsked, noEQ, unitOut(String) }

    public var source: Source
    public var listening = false
    /// The render's: blocks copied, and dropped (the queue full, or a block too large); the copy's time in all and at worst (s).
    public var copied = 0, drops = 0, copySeconds = 0.0, worstSeconds = 0.0
    /// The reader's: blocks read and breaks; the rate and channels the unit last allocated at.
    public var drained = 0, breaks = 0, rate = 0.0, channels = 0

    public init(source: Source = .notAsked) { self.source = source }
}

public enum VisualTapWords {
    /// Debug's rows in words (nil: no engine yet): where the sound comes from, and whether the render copies it.
    public static func said(_ s: VisualTapStatus?) -> [InfoRow] {
        switch s?.source {
        case nil: return [InfoRow(label: "Sound", value: "Nothing has played yet")]
        case .unit: return [InfoRow(label: "Sound", value: "The EQ's unit, as it plays"),
                            InfoRow(label: "Listening", value: s?.listening == true ? "On" : "Off")]
        case .notAsked: return [InfoRow(label: "Sound", value: "None: this device doesn't listen")]
        case .noEQ: return [InfoRow(label: "Sound", value: "None: the engine has no EQ to copy from")]
        case .unitOut(let words): return [InfoRow(label: "Sound", value: "None: the EQ's unit isn't in the graph (\(words))")]
        }
    }

    /// Debug's measurements, with the unit alone: blocks copied, read and dropped, the copy's own time, the rate.
    public static func counts(_ s: VisualTapStatus?) -> [InfoRow] {
        guard let s, s.source == .unit else { return [] }
        let timed = s.copied + s.drops, mean = timed > 0 ? s.copySeconds / Double(timed) * 1_000 : 0
        return [InfoRow(label: "Copied", value: "\(s.copied) blocks", note: "read \(s.drained), breaks \(s.breaks)"),
                InfoRow(label: "Dropped", value: "\(s.drops)", note: "the queue full, or a block larger than a slot"),
                InfoRow(label: "Copy", value: timed == 0 ? "Nothing yet"
                            : String(format: "%.4f ms a block, %.4f ms at worst", mean, s.worstSeconds * 1_000)),
                InfoRow(label: "Rate", value: s.rate > 0 ? "\(Int(s.rate)) Hz, \(s.channels) channels" : "Nothing yet")]
    }

    /// (V4c) The visualizer's words over its picture: nothing heard since it opened, and nothing playing.
    public static let waits = "It draws when the music plays."

    /// (V4c) Or the sound isn't the EQ's unit's (an output over eight channels, say: why is Debug's) - nil for the unit,
    /// and before an engine is made (`waits`).
    public static func cantHear(_ s: VisualTapStatus?) -> String? {
        s == nil || s?.source == .unit ? nil : "The visualizer can't hear this output. Choose another output to see it draw."
    }

    /// Level: the newest tenth of a second's peak, while frames come.
    public static func level(_ peak: Float?, fresh: Bool) -> String {
        guard let peak, fresh else { return peak == nil ? "Nothing yet" : "Nothing new" }
        return peak > 0 ? String(format: "%.1f dBFS", 20 * log10(Double(peak))) : "Silent"
    }
}
