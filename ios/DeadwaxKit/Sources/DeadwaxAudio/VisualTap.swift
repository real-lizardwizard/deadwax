#if canImport(AVFAudio)
import AVFAudio
import CAudioRing
import DeadwaxCore
import Foundation
import os

/// The Mac visualizers' listening (notes/ios.md "Mac visualizers, V1 step 1"): James's READ-ONLY tap on the engine. It
/// goes on the node feeding the output - the EQ's, or the main mixer without one - so it hears what plays, post-EQ.
/// Apple's `installTap` copies the render's frames and calls `take` on a thread of its own (R4): no code of ours runs on
/// the render thread. `take` keeps the newest `windowFrames` of two channels and publishes them through CAudioRing's
/// triple buffer to the one reader (the main thread), at its own pace: a slow reader drops windows (counted as unread),
/// never time, and `take` never waits for it. Made on open, dropped on close: closed, nothing of it exists.
public final class VisualTap: @unchecked Sendable {
    /// 1.37 s at 48 kHz: the prototype's 8,192-sample FFT at any rate to 192 kHz, with a chunk's lag to spare.
    public static let windowFrames = 65_536
    /// The chunk asked: AVAudioNode.h's "Supported range is [100, 400] ms", at its smallest.
    public static let askSeconds = 0.1

    private struct Facts { var count = 0, since = 0, end: Int64 = 0, rate = 0.0, sample: Double?, host: UInt64?, received: UInt64 = 0 }

    private let triple: OpaquePointer
    /// three slots of two channels, then the history: a ring of two channels
    private let slots: UnsafeMutablePointer<Float>
    private let history: UnsafeMutablePointer<Float>
    private let facts: UnsafeMutablePointer<Facts>
    /// The producers' lock: a chunk at a time, and `status()`. Never the render's, never across a call to the engine.
    private let lock: UnsafeMutablePointer<os_unfair_lock>
    private var state = VisualTapStatus()
    private var at = 0, filled = 0, since = 0, expected: Double?, first = true
    private let ticksPerSecond: Double
    /// What the tap is on (install and remove: one caller at a time, the engine's queue).
    private weak var node: AVAudioNode?
    private weak var engine: AVAudioEngine?
    /// The tests' hold on the tap's thread (R3, R4, R5): called first in each chunk. Nil but in a test.
    var hold: ((AVAudioPCMBuffer, AVAudioTime) -> Void)?

    public init() {
        guard let triple = audio_triple_make() else { fatalError("No memory for the visualizer's ring") }
        self.triple = triple
        let w = Self.windowFrames
        slots = .allocate(capacity: 8 * w)
        slots.initialize(repeating: 0, count: 8 * w)
        history = slots + 6 * w
        facts = .allocate(capacity: 3)
        facts.initialize(repeating: Facts(), count: 3)
        lock = .allocate(capacity: 1)
        lock.initialize(to: os_unfair_lock())
        var base = mach_timebase_info_data_t()
        mach_timebase_info(&base)
        ticksPerSecond = 1e9 * Double(base.denom) / Double(base.numer)
    }

    deinit {
        audio_triple_free(triple)
        slots.deallocate()
        facts.deallocate()
        lock.deallocate()
    }

    /// The one install. Any tap of ours comes off first. Then only when the node is attached to `engine` and its bus 0
    /// has a rate and a channel: `removeTap`, then `installTap` with no format, so nothing in the graph is re-formatted.
    /// Anything else risks an Objective-C exception, which Swift can't catch (AVAudioNode.h: one tap a bus, and a format
    /// on a connected bus is an error), so it installs nothing and the status says why.
    @discardableResult
    public func install(on node: AVAudioNode, in engine: AVAudioEngine) -> VisualTapStatus.Installed {
        remove()
        let format = node.engine === engine ? node.outputFormat(forBus: 0) : nil
        let rate = format?.sampleRate ?? 0
        let outcome = VisualTapStatus.install(attached: format != nil, rate: rate, channels: Int(format?.channelCount ?? 0))
        let asked = outcome == .on ? AVAudioFrameCount(rate * Self.askSeconds) : 0
        locked { (s: inout VisualTapStatus) -> Void in
            (s.installed, s.asked) = (outcome, Int(asked))
            first = true
        }
        guard outcome == .on else { return outcome }
        node.removeTap(onBus: 0)
        node.installTap(onBus: 0, bufferSize: asked, format: nil) { [weak self] (buffer, when) in self?.take(buffer, when) }
        (self.node, self.engine) = (node, engine)
        return outcome
    }

    /// The tap off its node - only while that node is still attached to the engine it went on in (a rebuilt engine's
    /// old node is never touched).
    public func remove() {
        if let node, let engine, node.engine === engine { node.removeTap(onBus: 0) }
        (node, engine) = (nil, nil)
        locked { $0.installed = .off }
    }

    /// The tap's block, a chunk at a time: the newest frames into the history, the history into the back slot oldest
    /// first, published. Waits for nothing but the lock (another chunk's, or `status()`); allocates nothing (R1).
    func take(_ buffer: AVAudioPCMBuffer, _ when: AVAudioTime) {
        hold?(buffer, when)
        let received = mach_absolute_time()
        let frames = Int(buffer.frameLength), channels = Int(buffer.format.channelCount)
        let rate = buffer.format.sampleRate
        guard frames > 0, channels > 0, rate > 0, let data = buffer.floatChannelData else { return }
        let left = data[0], right = data[channels > 1 ? 1 : 0]
        let sample: Double? = when.isSampleTimeValid ? Double(when.sampleTime) : nil
        let w = Self.windowFrames
        os_unfair_lock_lock(lock)
        defer { os_unfair_lock_unlock(lock) }
        if SoundWindow.breaks(first: first, rate: rate, lastRate: state.rate, sample: sample, expected: expected) {
            (since, first) = (0, false)
            state.breaks += 1
        }
        var from = max(0, frames - w)
        while from < frames {
            let n = min(frames - from, w - at)
            (history + at).update(from: left + from, count: n)
            (history + w + at).update(from: right + from, count: n)
            (at, from) = ((at + n) % w, from + n)
        }
        (filled, since) = (min(w, filled + frames), since + frames)
        state.frames += Int64(frames)
        let back = Int(audio_triple_back(triple))
        let start = (at - filled + w) % w, head = min(filled, w - start)
        for c in 0..<2 {
            let to = slots + (back * 2 + c) * w, ring = history + c * w
            to.update(from: ring + start, count: head)
            (to + head).update(from: ring, count: filled - head)
        }
        expected = sample.map { $0 + Double(frames) }
        let host = when.isHostTimeValid ? when.hostTime + UInt64(Double(frames) / rate * ticksPerSecond) : nil
        facts[back] = Facts(count: filled, since: min(since, filled), end: state.frames, rate: rate, sample: expected,
                            host: host, received: received)
        if audio_triple_publish(triple) { state.unread += 1 }
        state.windows += 1
        state.chunks += 1
        (state.lastChunk, state.largestChunk) = (frames, max(state.largestChunk, frames))
        (state.rate, state.channels) = (rate, channels)
        (state.onMain, state.qos) = (pthread_main_np() != 0, qos_class_self().rawValue)
    }

    /// The newest window, to `read` - valid only inside it - and true when it is newer than the last read. One reader:
    /// the main thread. False, and `read` not called, before the first chunk.
    public func latest(_ read: (SoundWindow) -> Void) -> Bool {
        let fresh = audio_triple_take(triple)
        let front = Int(audio_triple_front(triple)), f = facts[front], w = Self.windowFrames
        guard f.count > 0 else { return false }
        read(SoundWindow(rate: f.rate, left: UnsafeBufferPointer(start: slots + front * 2 * w, count: f.count),
                         right: UnsafeBufferPointer(start: slots + (front * 2 + 1) * w, count: f.count),
                         end: f.end, since: f.since, renderSample: f.sample, renderHost: f.host, received: f.received))
        return fresh
    }

    public func status() -> VisualTapStatus { locked { $0 } }

    private func locked<R>(_ body: (inout VisualTapStatus) -> R) -> R {
        os_unfair_lock_lock(lock)
        defer { os_unfair_lock_unlock(lock) }
        return body(&state)
    }
}
#endif
