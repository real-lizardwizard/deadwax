import Foundation

/// The Mac visualizers' listening (notes/ios.md "Mac visualizers, V1 step 1"): what DeadwaxAudio's read-only tap
/// (VisualTap) hands its one reader, and what it says of itself. Pure, so tested on Linux too.
///
/// The newest frames heard - post-EQ, before the system's volume - two channels at the output's rate. Valid only inside
/// `VisualTap.latest`'s closure: the memory is the tap's.
public struct SoundWindow {
    public let rate: Double
    /// Oldest first; `right` is the left again on a mono output.
    public let left: UnsafeBufferPointer<Float>
    public let right: UnsafeBufferPointer<Float>
    /// Frames handed since open, through the last of these.
    public let end: Int64
    /// How many of these, the newest, come after the last break (see `breaks`).
    public let since: Int
    /// The render's sample time and host time just past the last frame, where the framework gave them; and the host
    /// time the chunk came (V3 places a frame by them).
    public let renderSample: Double?
    public let renderHost: UInt64?
    public let received: UInt64

    public init(rate: Double, left: UnsafeBufferPointer<Float>, right: UnsafeBufferPointer<Float>, end: Int64,
                since: Int, renderSample: Double?, renderHost: UInt64?, received: UInt64) {
        (self.rate, self.left, self.right, self.end, self.since) = (rate, left, right, end, since)
        (self.renderSample, self.renderHost, self.received) = (renderSample, renderHost, received)
    }

    /// A chunk breaks from the last: the first since an install, another rate, or a sample time not following on from
    /// the last chunk's end (a stop and a start). A chunk with no sample time follows on.
    public static func breaks(first: Bool, rate: Double, lastRate: Double, sample: Double?, expected: Double?) -> Bool {
        first || rate != lastRate || (sample != nil && expected != nil && sample != expected)
    }
}

/// What the tap says of itself (Debug's rows, `VisualTapWords`).
public struct VisualTapStatus: Equatable, Sendable {
    /// Off: never installed, or removed. Refused, installing nothing: the node isn't attached to the engine given, or
    /// its output has no rate or no channel (a Mac with no output device).
    public enum Installed: Hashable, Sendable { case off, on, notInThisEngine, noOutput }

    /// The install's guard, from the node: whether it is attached to the engine given, and its bus 0's rate and channels.
    public static func install(attached: Bool, rate: Double, channels: Int) -> Installed {
        !attached ? .notInThisEngine : rate > 0 && channels >= 1 ? .on : .noOutput
    }

    public var installed = Installed.off
    /// frames a chunk, asked and given
    public var asked = 0, lastChunk = 0, largestChunk = 0
    public var chunks = 0, frames: Int64 = 0, windows = 0, unread = 0, breaks = 0
    public var rate = 0.0, channels = 0
    /// The tap block's thread, as last seen: the main thread, and its quality of service (qos_class_t's raw value).
    public var onMain = false, qos: UInt32 = 0

    public init() {}
}

public enum VisualTapWords {
    static let installed: [VisualTapStatus.Installed: String] = [.on: "On", .off: "Off",
                                                                 .notInThisEngine: "Not this engine's node", .noOutput: "No output"]
    static let qos: [UInt32: String] = [0x21: "user-interactive", 0x19: "user-initiated", 0x15: "default",
                                        0x11: "utility", 0x09: "background"]

    /// Debug's rows (check 1207 reads Rate, Chunk and Thread).
    public static func rows(_ s: VisualTapStatus) -> [InfoRow] {
        let ms = s.rate > 0 ? String(format: " (%.1f ms)", Double(s.lastChunk) / s.rate * 1_000) : ""
        let none = s.chunks == 0
        return [InfoRow(label: "Tap", value: installed[s.installed]!, note: "asked \(s.asked) frames a chunk"),
                InfoRow(label: "Rate", value: none ? "Nothing yet" : "\(Int(s.rate)) Hz, \(s.channels) channels"),
                InfoRow(label: "Chunk", value: none ? "Nothing yet" : "\(s.lastChunk) frames\(ms)",
                        note: "largest \(s.largestChunk), chunks \(s.chunks), frames \(s.frames)"),
                InfoRow(label: "Windows", value: "\(s.windows)", note: "unread \(s.unread), breaks \(s.breaks)"),
                InfoRow(label: "Thread", value: none ? "Nothing yet" : s.onMain ? "The main thread"
                            : "Its own, \(qos[s.qos] ?? "QoS \(s.qos)")")]
    }
}
