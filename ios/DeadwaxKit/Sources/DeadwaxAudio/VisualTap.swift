#if canImport(AVFAudio)
import AudioToolbox
import CAudioRing
import DeadwaxCore
import Foundation
import os

/// The Mac visualizers' listening (notes/ios.md "Mac visualizers, V1: the copy inside the EQ (15 Dec)"): the EQ's render
/// copies each block it plays into this queue while Listen is on (EQUnit.swift). Made with the EQ's host when the engine's
/// settings ask (the Mac's), kept for the engine's life; the phones have none. One reader drains it into its own history.
public final class VisualTap: @unchecked Sendable {
    /// 64 slots of the EQ's largest block (4,096 frames x 2 channels: 2 MiB): 64 blocks' slack between reads, however
    /// long - 0.68 s at 512 frames, 0.17 s at 128.
    static let slotCount: UInt32 = 64
    public static let windowFrames = 65_536

    /// What the EQ's render reaches (`EQUnitHeader.visual`): made here, never moved.
    let queue: UnsafeMutablePointer<VisualQueue>
    /// Each channel's newest 65,536 frames (1.37 s at 48 kHz), each written twice, that far apart, so they are one run.
    private let history: UnsafeMutablePointer<Float>
    /// The unit's allocations - from which block copied, at what rate and channels - kept while a block may need one.
    private let marks = OSAllocatedUnfairLock(initialState: [Mark]())
    private struct Mark { let from: UInt64, rate: Double, channels: Int }
    /// The reader's own (one reader: the main thread).
    private var at = 0, filled = 0, since = 0, end: Int64 = 0, drained: UInt64 = 0, breaks = 0, dropsSeen: UInt64 = 0
    private var rate = 0.0, expected: Double?, host: UInt64?, received: UInt64 = 0, fresh = false, dropBreak = false

    init() {
        let frames = Int(EQUnit.maximumFrames), slots = Int(Self.slotCount), w = Self.windowFrames
        guard let fifo = audio_fifo_make(Self.slotCount), let counters = audio_counters_make(VisualCounter.count) else {
            fatalError("No memory for the visualizer's queue")
        }
        let samples = UnsafeMutablePointer<Float>.allocate(capacity: slots * 2 * frames)
        samples.initialize(repeating: 0, count: slots * 2 * frames)
        let times = UnsafeMutablePointer<VisualQueue.Slot>.allocate(capacity: slots)
        times.initialize(repeating: VisualQueue.Slot(), count: slots)
        queue = .allocate(capacity: 1)
        queue.initialize(to: VisualQueue(fifo: fifo, counters: counters, samples: samples, slots: times, frames: frames))
        history = .allocate(capacity: 4 * w)
        history.initialize(repeating: 0, count: 4 * w)
    }

    deinit {
        audio_fifo_free(queue.pointee.fifo)
        audio_counters_free(queue.pointee.counters)
        queue.pointee.samples.deallocate()
        queue.pointee.slots.deallocate()
        queue.deallocate()
        history.deallocate()
    }

    /// Listen: while on, the EQ's render copies every block it plays. Any thread; the render loads it once a block.
    public var listening: Bool {
        get { load(.listening) != 0 }
        set { audio_counters_store(queue.pointee.counters, VisualCounter.listening.rawValue, newValue ? 1 : 0) }
    }

    /// The unit allocated (`EQHost.allocated`; the render isn't running): the blocks copied from now on are at `rate`.
    func allocated(rate: Double, channels: Int) {
        let from = load(.copied)
        marks.withLock { (m: inout [Mark]) -> Void in
            if m.last?.from == from { m.removeLast() }
            m.append(Mark(from: from, rate: rate, channels: channels))
            while m.count > 1, m[1].from + UInt64(Self.slotCount) <= from { m.removeFirst() }
        }
    }

    /// The newest window, to `read` - valid only inside it - and true when frames came since the last read. One reader:
    /// the main thread. False, and `read` not called, before the first block.
    public func latest(_ read: (SoundWindow) -> Void) -> Bool {
        drain()
        guard filled > 0 else { return false }
        let w = Self.windowFrames, from = at + w - filled
        read(SoundWindow(rate: rate, left: UnsafeBufferPointer(start: history + from, count: filled),
                         right: UnsafeBufferPointer(start: history + 2 * w + from, count: filled), end: end,
                         since: min(since, filled), renderSample: expected, renderHost: host, received: received))
        defer { fresh = false }
        return fresh
    }

    /// Everything queued, oldest first, into the history. A break: the first block, a new rate, a sample time not
    /// following on (a drop's exact place) - or, for a block with no sample time, a drop counted since the last read.
    private func drain() {
        let q = queue.pointee, w = Self.windowFrames, drops = load(.drops), marks = self.marks.withLock { $0 }
        if drops != dropsSeen { (dropBreak, dropsSeen) = (true, drops) }
        var slot: UInt32 = 0
        while audio_fifo_peek(q.fifo, &slot) {
            let s = q.slots[Int(slot)], n = s.frames, mark = marks.last { $0.from <= drained }
            let blockRate = mark?.rate ?? 0
            let time = s.flags & AudioTimeStampFlags.sampleTimeValid.rawValue != 0 ? s.sample : nil
            if (dropBreak && time == nil) || SoundWindow.breaks(first: drained == 0, rate: blockRate, lastRate: rate, sample: time,
                                               expected: expected) {
                (since, breaks, dropBreak) = (0, breaks + 1, false)
            }
            for c in 0..<2 {
                let from = q.samples + (Int(slot) * 2 + c) * q.frames, into = history + c * 2 * w, part = min(n, w - at)
                for to in [into + at, into + at + w] { to.update(from: from, count: part) }
                for to in [into, into + w] { to.update(from: from + part, count: n - part) }
            }
            audio_fifo_release(q.fifo)
            (at, filled, since, end, drained) = ((at + n) % w, min(w, filled + n), since + n, end + Int64(n), drained + 1)
            (rate, expected, fresh, received) = (blockRate, time.map { $0 + Double(n) }, true, mach_absolute_time())
            host = s.flags & AudioTimeStampFlags.hostTimeValid.rawValue != 0 && blockRate > 0
                ? s.host &+ UInt64(Double(n) / blockRate / EQHost.secondsPerTick) : nil
        }
        self.marks.withLock { (m: inout [Mark]) -> Void in while m.count > 1, m[1].from <= drained { m.removeFirst() } }
    }

    /// The counts, the render's and the reader's (on the reader's thread).
    func status() -> VisualTapStatus {
        var s = VisualTapStatus(source: .unit)
        let tick = EQHost.secondsPerTick, mark = marks.withLock { $0.last }
        (s.listening, s.copied, s.drops, s.drained, s.breaks) = (listening, Int(load(.copied)), Int(load(.drops)), Int(drained), breaks)
        (s.copySeconds, s.worstSeconds, s.rate, s.channels) = (Double(load(.ticks)) * tick, Double(load(.worst)) * tick,
                                                               mark?.rate ?? 0, mark?.channels ?? 0)
        return s
    }

    private func load(_ counter: VisualCounter) -> UInt64 { audio_counters_load(queue.pointee.counters, counter.rawValue) }
}

/// What the EQ's render reaches of the listening (`EQUnitHeader.visual`): made off the audio thread, never moved.
struct VisualQueue {
    /// A block copied: its frames, and the render's time stamp - sample time, host time, and which are valid.
    struct Slot { var frames = 0, sample = 0.0, host: UInt64 = 0, flags: UInt32 = 0 }

    let fifo: OpaquePointer, counters: OpaquePointer
    /// each slot's two channels, `frames` (the EQ's largest block) apart
    let samples: UnsafeMutablePointer<Float>, slots: UnsafeMutablePointer<Slot>, frames: Int

    /// The render's own counts: one writer, so a load and a store.
    func add(_ counter: VisualCounter, _ value: UInt64) {
        audio_counters_store(counters, counter.rawValue, audio_counters_load(counters, counter.rawValue) &+ value)
    }

    func most(_ c: VisualCounter, _ v: UInt64) { if v > audio_counters_load(counters, c.rawValue) { audio_counters_store(counters, c.rawValue, v) } }
}

/// The listening's words in CAudioRing's counters: `listening` written by the main thread, the rest by the render.
enum VisualCounter: UInt32 {
    case listening, drops, copied, ticks, worst
    static let count: UInt32 = 5
}

extension PlaybackEngine {
    /// Debug's Visualizer (the reader's thread): where the sound comes from - the EQ's unit, or none and why - and the counts.
    public func visualStatus() -> VisualTapStatus {
        guard let eq, let visual = eq.visual else { return VisualTapStatus(source: eq == nil ? .noEQ : .notAsked) }
        var status = visual.status()
        if case .notMade(let words) = eq.status().mode { status.source = .unitOut(words) }
        return status
    }
}
#endif
