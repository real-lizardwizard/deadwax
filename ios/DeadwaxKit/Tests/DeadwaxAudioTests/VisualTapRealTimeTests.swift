#if canImport(AVFAudio)
import AVFAudio
import AudioToolbox
import CAllocHook
import CAudioRing
import DeadwaxCore
import Foundation
import Testing
@testable import DeadwaxAudio

// The Mac visualizers' listening, V1 (notes/ios.md "Mac visualizers, V1: the copy inside the EQ (15 Dec)"): the EQ's
// render copying each block it plays into VisualTap's queue. Here through AVAudioEngine's own real-time manual
// rendering block - the graph EQRealTimeTests' theFrameworksOwnRenderAllocatesNothing builds (a looping player, the
// main mixer, the EQ unit filtering, the output) - beside a twin rig made as the phones make it (`Settings.visual`
// false: no queue), block for block, bit for bit; and the unit's render block called directly (UnitRig) for its early
// returns and a block's size. Every measurement is printed on a line starting "VisualTap". The allocation bounds hold
// only in the release build - ios.yml's step `swift test -c release --filter VisualTapRealTimeTests`; a debug build
// prints them.

/// The graph, rendered a block at a time into its own two channels - with the visualizers' queue (`visual`) or, as on
/// the phones, none.
final class TapRig {
    static let rate = 48_000.0
    static let most = 4_096
    /// 1 s of seeded noise over a 440 Hz tone, each channel its own: any change to a block shows in its bits.
    static let loop: [[Float]] = {
        var random = SeededRandom(seed: 0x7A9)
        return (0..<2).map { (c: Int) -> [Float] in
            (0..<48_000).map { (n: Int) -> Float in
                Float(0.2 * sin(2 * Double.pi * 440 * Double(n) / 48_000 + Double(c)) + 0.15 * random.next())
            }
        }
    }()

    let engine: AVAudioEngine
    let player: AVAudioPlayerNode
    let host: EQHost
    let unit: EQUnit
    let render: AVAudioEngineManualRenderingBlock
    let list = AudioBufferList.allocate(maximumBuffers: 2)
    let storage = UnsafeMutablePointer<Float>.allocate(capacity: 2 * TapRig.most)
    let error = UnsafeMutablePointer<OSStatus>.allocate(capacity: 1)
    var tap: VisualTap? { host.visual }

    init(visual: Bool) throws {
        EQUnit.register()
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: 2))
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        let host = EQHost()
        // as the engine's init: the queue made before the first unit is attached
        if visual { host.makeVisual() }
        let node = try EQUnit.node()
        try engine.enableManualRenderingMode(.realtime, format: format, maximumFrameCount: AVAudioFrameCount(Self.most))
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        let unit = try #require(node.auAudioUnit as? EQUnit)
        unit.maximumFramesToRender = EQUnit.maximumFrames
        unit.attach(host)
        host.made()
        engine.attach(node)
        engine.connect(engine.mainMixerNode, to: node, format: format)
        engine.connect(node, to: engine.outputNode, format: format)
        // the EQ filtering: a bass boost, so its state would show any block played twice or skipped
        host.setOutput(EQTestCurve.key)
        host.publish(toneBank(EQGraphic.preset("bassBoost")!.gains, rate: Self.rate, version: 1, preamp: nil))
        try engine.start()
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(Self.loop[0].count)))
        buffer.frameLength = buffer.frameCapacity
        for c in 0..<2 {
            Self.loop[c].withUnsafeBufferPointer { (from: UnsafeBufferPointer<Float>) -> Void in
                buffer.floatChannelData![c].update(from: from.baseAddress!, count: from.count)
            }
        }
        player.scheduleBuffer(buffer, at: nil, options: .loops)
        player.play()
        (self.engine, self.player, self.host, self.unit) = (engine, player, host, unit)
        render = engine.manualRenderingBlock
        storage.initialize(repeating: 0, count: 2 * Self.most)
        error.initialize(to: noErr)
        // AVAudioPlayerNode takes a scheduled buffer on a queue of its own (notes/ios.md "A node's buffers, taken
        // late"): a block rendered before it is taken plays the loop that much late for the whole run, and the twins
        // differ in every block - GitHub's runner, 16 Dec. Waited as the engine's offline renders wait.
        PlaybackEngine.waitStrictly(until: PlaybackEngine.hostSeconds() + PlaybackEngine.offlineScheduleSettle)
    }

    deinit {
        engine.stop()
        free(list.unsafeMutablePointer)
        storage.deallocate()
        error.deallocate()
    }

    /// One block of `frames`, as the output pulls it.
    @discardableResult
    func block(_ frames: Int) -> AVAudioEngineManualRenderingStatus {
        error.pointee = noErr
        for c in 0..<2 {
            list[c] = AudioBuffer(mNumberChannels: 1, mDataByteSize: UInt32(frames * 4),
                                  mData: UnsafeMutableRawPointer(storage + c * Self.most))
        }
        return render(AVAudioFrameCount(frames), list.unsafeMutablePointer, error)
    }

    /// The first of the block's `frames` with any sound in either channel, if any.
    func firstSound(_ frames: Int) -> Int? {
        (0..<frames).first { (k: Int) -> Bool in storage[k] != 0 || storage[Self.most + k] != 0 }
    }

    /// The block just rendered is the other rig's, bit for bit: both channels' `frames`.
    func same(as other: TapRig, _ frames: Int) -> Bool {
        memcmp(storage, other.storage, frames * 4) == 0
            && memcmp(storage + Self.most, other.storage + Self.most, frames * 4) == 0
    }
}

/// One number two threads share.
final class Tally: @unchecked Sendable {
    private var value = 0
    private let lock = NSLock()
    func get() -> Int { lock.withLock { value } }
    func set(_ new: Int) { lock.withLock { value = new } }
}

/// A reader on a thread of its own, as the main thread is in the app: `latest` every `every` seconds, holding each
/// window `holding` seconds (a slow reader), until `stop()` - which waits for it, so the caller reads after it.
final class ReaderThread: @unchecked Sendable {
    private let stopped = Tally()
    private let finished = DispatchSemaphore(value: 0)
    /// each window's newest frames after its break (at most `keep`), with its sample time just past them
    private(set) var pieces: [(sample: Double?, left: [Float], right: [Float])] = []
    private(set) var reads = 0

    init(_ tap: VisualTap, every: Double, holding: Double = 0, keep: Int = 0) {
        Thread { [self] in
            while stopped.get() == 0 {
                _ = tap.latest { (window: SoundWindow) -> Void in
                    if keep > 0 {
                        let n = min(window.since, keep)
                        pieces.append((window.renderSample, Array(window.left.suffix(n)), Array(window.right.suffix(n))))
                    }
                    if holding > 0 { Thread.sleep(forTimeInterval: holding) }
                }
                reads += 1
                Thread.sleep(forTimeInterval: every)
            }
            finished.signal()
        }.start()
    }

    func stop() {
        stopped.set(1)
        finished.wait()
    }
}

/// "0.0012 ms": seconds as milliseconds, to a tenth of a microsecond.
func inMs(_ seconds: Double) -> String { String(format: "%.4f ms", seconds * 1_000) }

@Suite(.serialized) struct VisualTapRealTimeTests {
    /// The framework's real-time render with the queue listening, in three runs - a reader on a thread of its own, no
    /// reader at all (the queue fills and every block after it is a drop), and Listen switched 200 times from another
    /// thread with a reader - each 50 blocks to warm up then at least 1,000 counted (every 100th of 4,096): not one
    /// allocation or free on the rendering thread (the hook's canary seen first), every block bit for bit the twin's,
    /// which has no queue, and every block listened to either copied or counted dropped.
    @Test func theRenderListeningAllocatesNothingAndChangesNothing() throws {
        for run in ["with a reader", "with no reader", "Listen switched 200 times, with a reader"] {
            let plain = try TapRig(visual: false), tapped = try TapRig(visual: true)
            let tap = try #require(tapped.tap)
            #expect(plain.unit.visualQueue == nil && tapped.unit.visualQueue == tap.queue)
            var agree = true
            // the frame each rig's sound starts at: apart, a red says the twins began apart, not that the copy changed one
            var starts: [Int?] = [nil, nil]
            // warmed, not listening: the framework's and the player's first touches outside the count
            for b in 0..<50 {
                plain.block(512)
                tapped.block(512)
                agree = agree && tapped.same(as: plain, 512)
                for (k, rig) in [plain, tapped].enumerated() where starts[k] == nil {
                    starts[k] = rig.firstSound(512).map { (at: Int) -> Int in b * 512 + at }
                }
            }
            let reading = run != "with no reader"
            let switching = run.hasPrefix("Listen switched")
            tap.listening = true
            let reader = reading ? ReaderThread(tap, every: 0.001) : nil
            // shared with the switching thread without a lock: the blocks rendered, the switches made, and done
            let shared = try #require(audio_counters_make(3))
            defer { audio_counters_free(shared) }
            if switching {
                // a switch each time two more blocks have rendered, so all 200 land among the counted blocks
                Thread {
                    var made: UInt64 = 0, seen: UInt64 = 0
                    while made < 200 {
                        let now = audio_counters_load(shared, 0)
                        guard now >= seen + 2 else { Thread.sleep(forTimeInterval: 0.000_2); continue }
                        tap.listening = made % 2 == 1
                        (made, seen) = (made + 1, now)
                        audio_counters_store(shared, 1, made)
                    }
                    tap.listening = true
                    audio_counters_store(shared, 2, 1)
                }.start()
            } else {
                audio_counters_store(shared, 2, 1)
            }
            var blocks = 0, changed = 0, failed = 0
            let counted = allocations { (_: (() -> Void) -> Void) -> Void in
                while blocks < 1_000 || audio_counters_load(shared, 2) == 0 {
                    let frames = blocks % 100 == 99 ? 4_096 : 512
                    if plain.block(frames) != .success { failed += 1 }
                    if tapped.block(frames) != .success { failed += 1 }
                    if !tapped.same(as: plain, frames) { changed += 1 }
                    blocks += 1
                    audio_counters_store(shared, 0, UInt64(blocks))
                    if blocks > 200_000 { break }
                }
            }
            let switched = Int(audio_counters_load(shared, 1))
            reader?.stop()
            // the reader stopped, this thread reads what came after its last read
            if reading { _ = tap.latest { (_: SoundWindow) -> Void in } }
            let s = tap.status()
            let eq = tapped.host.status()
            let began: [String] = starts.map { (at: Int?) -> String in at.map { (f: Int) -> String in "frame \(f)" } ?? "no frame" }
            print("VisualTap, the real-time render listening \(run): \(blocks) blocks (every 100th of 4,096) after 50, "
                  + "\(counted.map { "\($0.made) allocations and \($0.freed) frees" } ?? "not counted") on the rendering "
                  + "thread; \(failed) failed, \(changed) not the twin's bit for bit; copied \(s.copied), dropped \(s.drops), "
                  + "read \(s.drained) in \(reader?.reads ?? 0) reads, \(s.breaks) breaks"
                  + (switching ? "; Listen switched \(switched) times" : "")
                  + "; the copy \(inMs(s.copySeconds / Double(max(s.copied + s.drops, 1)))) a block, \(inMs(s.worstSeconds)) "
                  + "at worst; the EQ \(inMs(eq.meanSeconds)) a block, \(inMs(eq.worstSeconds)) at worst, \(eq.blocks) blocks"
                  + "; in the warm-up the twin's sound began at \(began[0]), this rig's at \(began[1])")
            #expect(agree, "two rigs not listening rendered differently: the comparison means nothing")
            #expect(failed == 0 && changed == 0 && tapped.error.pointee == noErr && plain.error.pointee == noErr)
            #expect(eq.blocks == 50 + blocks && eq.mode == .filtering)
            if switching {
                #expect(switched == 200)
                #expect(s.copied + s.drops > 0 && s.copied + s.drops < blocks, "Listen was off for some blocks")
            } else {
                // every block listened to: copied or counted dropped
                #expect(s.copied + s.drops == blocks)
            }
            if reading {
                #expect(s.drained == s.copied, "the reader read every block copied")
            } else {
                // nobody read: the queue's 64 slots, then every block a drop
                #expect(s.copied == 64 && s.drops == blocks - 64 && s.drained == 0)
            }
            #if !DEBUG
            if let counted {
                #expect(counted.made == 0 && counted.freed == 0,
                        "\(run): \(counted.made) allocations, \(counted.freed) frees on the rendering thread")
            }
            #endif
        }
    }

    /// The copy's own time, and the EQ's beside it: three rigs rendered in turn, 4,000 blocks of 512 (every 100th of
    /// 4,096) - as the phones (no queue), the queue made and Listen off, and listening with a reader. The EQ's own
    /// timing is `EQRender.process` alone in each (the copy is timed apart, after it); the copy's is counted only while
    /// listening. Printed; bounded loosely in release (the copy under 2% of a 512-frame block on average).
    @Test func theCopysOwnTime() throws {
        let phones = try TapRig(visual: false), off = try TapRig(visual: true), on = try TapRig(visual: true)
        let tapOff = try #require(off.tap), tapOn = try #require(on.tap)
        for rig in [phones, off, on] { for _ in 0..<50 { rig.block(512) } }
        tapOn.listening = true
        let reader = ReaderThread(tapOn, every: 0.0005)
        for i in 0..<4_000 {
            let frames = i % 100 == 99 ? 4_096 : 512
            for rig in [phones, off, on] { rig.block(frames) }
        }
        reader.stop()
        _ = tapOn.latest { (_: SoundWindow) -> Void in }
        let quiet = tapOff.status(), listening = tapOn.status()
        let eq = [phones, off, on].map { $0.host.status() }
        let copyMean = listening.copySeconds / Double(max(listening.copied + listening.drops, 1))
        func eqSaid(_ name: String, _ s: EQUnitStatus) -> String {
            "\(name): the EQ \(inMs(s.meanSeconds)) a block on average, \(inMs(s.worstSeconds)) at worst"
        }
        print("VisualTap, the copy's own time over 4,000 blocks (every 100th of 4,096): \(inMs(copyMean)) a block on average, "
              + "\(inMs(listening.worstSeconds)) at worst (\(listening.copied) copied, \(listening.drops) dropped, "
              + "\(listening.drained) read); Listen off, the copy's counts \(quiet.copied) copied, \(quiet.drops) dropped, "
              + "\(quiet.copySeconds) s; " + [eqSaid("the phones' path", eq[0]), eqSaid("Listen off", eq[1]),
                                               eqSaid("Listen on", eq[2])].joined(separator: "; "))
        #expect(quiet.copied == 0 && quiet.drops == 0 && quiet.copySeconds == 0 && quiet.worstSeconds == 0)
        #expect(listening.copied + listening.drops == 4_000 && listening.copied > 0)
        #expect(eq.allSatisfy { $0.blocks == 4_050 })
        #if !DEBUG
        #expect(copyMean < 0.02 * 512 / TapRig.rate, "the copy took \(inMs(copyMean)) a block on average")
        #endif
    }

    /// The phones' path (`Settings.visual` false): the header's queue pointer is nil - in a unit attached to a host with
    /// none, through the framework and called directly - and the render copies nothing and counts nothing.
    @Test func thePhonesHeaderHasNoQueue() throws {
        let rig = try UnitRig(rate: 48_000)
        #expect(rig.host.visual == nil && rig.unit.visualQueue == nil)
        for _ in 0..<10 { #expect(rig.call(512) == noErr) }
        let framework = try TapRig(visual: false)
        #expect(framework.host.visual == nil && framework.unit.visualQueue == nil)
        for _ in 0..<10 { #expect(framework.block(512) == .success) }
        // and a host with the queue hands it to every unit attached to it
        let host = EQHost()
        host.makeVisual()
        let unit = try EQUnit(componentDescription: EQUnit.component, options: [])
        unit.attach(host)
        #expect(unit.visualQueue != nil && unit.visualQueue == host.visual?.queue)
    }

    /// UnitRig's direct calls, listening: each early return of the render - not allocated, a block larger than the
    /// unit takes, no pull, a buffer list of the wrong size, a failed pull, a buffer missing after the pull - copies
    /// nothing and counts nothing, not even a drop. Then a block renders and is copied.
    @Test func eachEarlyReturnCopiesNothing() throws {
        let rig = try UnitRig(rate: 48_000)
        rig.host.makeVisual()
        rig.unit.attach(rig.host)
        let tap = try #require(rig.host.visual)
        tap.listening = true
        func nothing(_ name: String, _ status: AUAudioUnitStatus, _ expected: AUAudioUnitStatus) {
            let s = tap.status()
            print("VisualTap, an early return (\(name)): answered \(status), copied \(s.copied), dropped \(s.drops)")
            #expect(status == expected, "\(name)")
            #expect(s.copied == 0 && s.drops == 0 && s.copySeconds == 0 && audio_fifo_count(tap.queue.pointee.fifo) == 0,
                    "\(name)")
        }
        rig.unit.deallocateRenderResources()
        nothing("not allocated", rig.call(512), kAudioUnitErr_Uninitialized)
        try rig.unit.allocateRenderResources()
        nothing("a block larger than the unit takes", rig.call(4_097), kAudioUnitErr_TooManyFramesToProcess)
        nothing("no pull", rig.render(rig.flags, rig.time, 512, 0, rig.list.unsafeMutablePointer, nil, nil),
                kAudioUnitErr_NoConnection)
        let one = AudioBufferList.allocate(maximumBuffers: 1)
        defer { free(one.unsafeMutablePointer) }
        one[0] = AudioBuffer(mNumberChannels: 1, mDataByteSize: 2_048, mData: UnsafeMutableRawPointer(rig.output))
        nothing("one buffer for two channels", rig.render(rig.flags, rig.time, 512, 0, one.unsafeMutablePointer, nil, rig.pull),
                kAudioUnitErr_FormatNotSupported)
        let failing: RawPull = { (_, _, _, _, _) -> AUAudioUnitStatus in kAudioUnitErr_CannotDoInCurrentContext }
        nothing("a failed pull", rig.render(rig.flags, rig.time, 512, 0, rig.list.unsafeMutablePointer, nil, failing),
                kAudioUnitErr_CannotDoInCurrentContext)
        let emptying: RawPull = { (_, _, _, _, into) -> AUAudioUnitStatus in
            UnsafeMutableAudioBufferListPointer(into)[1].mData = nil
            return noErr
        }
        nothing("a buffer missing after the pull", rig.render(rig.flags, rig.time, 512, 0, rig.list.unsafeMutablePointer,
                                                              nil, emptying), kAudioUnitErr_NoConnection)
        rig.handBuffers()
        #expect(rig.call(512) == noErr)
        #expect(tap.status().copied == 1)
    }

    /// (Review, 15 Dec) A drop breaks the window where it falls, not at the oldest block queued: one block read, then 65
    /// rendered unread - 64 copied, the 65th dropped - and read. The 65 copied follow on, so one break (the first) and
    /// all 33,280 frames since it; the next block, past the one dropped, is the second break.
    @Test func aDropBreaksWhereItFallsNotAtTheOldestBlockQueued() throws {
        let rig = try UnitRig(rate: 48_000)
        rig.host.makeVisual()
        rig.unit.attach(rig.host)
        let tap = try #require(rig.host.visual)
        tap.allocated(rate: 48_000, channels: 2)
        tap.listening = true
        var since = 0
        func read() { _ = tap.latest { (window: SoundWindow) -> Void in since = window.since } }
        rig.call(512)
        read()
        for _ in 0..<65 { rig.call(512) }
        read()
        let full = (tap.status(), since)
        rig.call(512)
        read()
        let past = (tap.status(), since)
        print("VisualTap, a drop: after the full queue read, \(full.0.copied) copied, \(full.0.drops) dropped, "
              + "\(full.0.breaks) breaks, \(full.1) frames since; the next block read, \(past.0.breaks) breaks, \(past.1) since")
        #expect(full.0.copied == 65 && full.0.drops == 1)
        #expect(full.0.breaks == 1 && full.1 == 65 * 512, "the 65 copied follow on")
        #expect(past.0.breaks == 2 && past.1 == 512, "the block past the drop breaks")
    }

    /// A block of the unit's largest, 4,096 frames, fills a slot and is copied whole, each channel as the render left it;
    /// a mono output's one channel is handed twice. With the unit's largest raised past a slot (only if the framework
    /// raises `maximumFramesToRender`), a larger block renders and is a counted drop, never split.
    @Test func aBlockOfTheLargestFitsASlotAndALargerOneIsADrop() throws {
        for channels in [2, 1] {
            let rig = try UnitRig(rate: 48_000, channels: channels)
            rig.host.makeVisual()
            rig.unit.attach(rig.host)
            let tap = try #require(rig.host.visual)
            tap.allocated(rate: 48_000, channels: channels)
            tap.listening = true
            #expect(rig.call(4_096) == noErr)
            var same = false, size = 0
            let fresh = tap.latest { (window: SoundWindow) -> Void in
                size = window.left.count
                let right = channels > 1 ? rig.output + rig.capacity : rig.output
                same = memcmp(window.left.baseAddress!, rig.output, 4_096 * 4) == 0
                    && memcmp(window.right.baseAddress!, right, 4_096 * 4) == 0
                    && window.since == 4_096 && window.end == 4_096 && window.renderSample == 4_096 && window.rate == 48_000
            }
            #expect(fresh && size == 4_096 && same, "\(channels) channels: the block whole, as rendered")
            rig.unit.deallocateRenderResources()
            rig.unit.maximumFramesToRender = 8_192
            try rig.unit.allocateRenderResources()
            #expect(rig.call(8_192) == noErr, "the unit renders it")
            #expect(rig.call(4_096) == noErr)
            let s = tap.status()
            print("VisualTap, \(channels) channel(s): a block of 4,096 copied whole (\(same)); with the unit's largest at "
                  + "8,192, a block of 8,192 rendered and dropped - copied \(s.copied), dropped \(s.drops)")
            #expect(s.copied == 2 && s.drops == 1)
        }
    }
}
#endif
