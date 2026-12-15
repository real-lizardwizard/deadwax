#if canImport(AVFAudio)
import AVFAudio
import AudioToolbox
import CAllocHook
import DeadwaxCore
import Foundation
import Testing
@testable import DeadwaxAudio

// The Mac visualizers' tap, V1 step 1 (notes/ios.md "Mac visualizers, V1 step 1: the tap measured (15 Dec)"; the start
// note's section 7, R1 to R6): VisualTap on the EQ's node - the node feeding the output, where step 2's engine puts it -
// in the graph EQRealTimeTests' theFrameworksOwnRenderAllocatesNothing builds (a looping player, the main mixer, the EQ
// unit filtering, the output), rendered by AVAudioEngine's own manual rendering block on this test's thread. A tapped
// render is compared bit for bit with a twin rig's that has no tap, block by block. Every measurement is printed on a
// line starting "VisualTap R". The allocation bounds hold only in the release build - ios.yml's step
// `swift test -c release --filter VisualTapRealTimeTests`; a debug build prints them.

/// The graph, rendered a block at a time into its own two channels.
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
    let node: AVAudioUnit
    let render: AVAudioEngineManualRenderingBlock
    let list = AudioBufferList.allocate(maximumBuffers: 2)
    let storage = UnsafeMutablePointer<Float>.allocate(capacity: 2 * TapRig.most)
    let error = UnsafeMutablePointer<OSStatus>.allocate(capacity: 1)

    init(_ mode: AVAudioEngineManualRenderingMode = .realtime) throws {
        EQUnit.register()
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: 2))
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        let host = EQHost()
        let node = try EQUnit.node()
        try engine.enableManualRenderingMode(mode, format: format, maximumFrameCount: AVAudioFrameCount(Self.most))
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
        (self.engine, self.player, self.host, self.node) = (engine, player, host, node)
        render = engine.manualRenderingBlock
        storage.initialize(repeating: 0, count: 2 * Self.most)
        error.initialize(to: noErr)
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

    /// The block just rendered is the other rig's, bit for bit: both channels' `frames`.
    func same(as other: TapRig, _ frames: Int) -> Bool {
        memcmp(storage, other.storage, frames * 4) == 0
            && memcmp(storage + Self.most, other.storage + Self.most, frames * 4) == 0
    }
}

/// Values the tap's thread and this one share.
final class Seen<Value>: @unchecked Sendable {
    private var items: [Value] = []
    private let lock = NSLock()
    func add(_ item: Value) { lock.withLock { items.append(item) } }
    var all: [Value] { lock.withLock { items } }
    var count: Int { lock.withLock { items.count } }
}

/// One number the tap's thread reads while this one renders.
final class Tally: @unchecked Sendable {
    private var value = 0
    private let lock = NSLock()
    func get() -> Int { lock.withLock { value } }
    func set(_ new: Int) { lock.withLock { value = new } }
}

/// Up to `seconds` for `done`: the tap's chunks come on Apple's thread, after the render.
@discardableResult
func waitForTap(_ seconds: Double = 2, _ done: () -> Bool) -> Bool {
    let until = Date().addingTimeInterval(seconds)
    while !done() {
        if Date() > until { return false }
        Thread.sleep(forTimeInterval: 0.01)
    }
    return true
}

/// Another engine's player completions, as PlaybackEngine's depend on them: an engine of its own in offline manual
/// rendering, 10 buffers of 4,800 frames scheduled each with a completion (`.dataRendered`, the engine's), rendered
/// through - how many of the 10 came within `seconds` of the render's end, when the last of them came (negative: during
/// the render), and how long making and starting the engine took, and stopping it.
func completionsOfAnotherEngine(within seconds: Double = 5) throws -> (came: Int, after: Double, start: Double, stop: Double) {
    let format = try #require(AVAudioFormat(standardFormatWithSampleRate: TapRig.rate, channels: 2))
    let made = Date()
    let engine = AVAudioEngine(), player = AVAudioPlayerNode()
    try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4_096)
    engine.attach(player)
    engine.connect(player, to: engine.mainMixerNode, format: format)
    try engine.start()
    let start = Date().timeIntervalSince(made)
    let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4_800))
    buffer.frameLength = 4_800
    let came = Seen<Date>()
    for _ in 0..<10 { player.scheduleBuffer(buffer, completionCallbackType: .dataRendered) { _ in came.add(Date()) } }
    player.play()
    let out = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4_096))
    for _ in 0..<15 { _ = try engine.renderOffline(4_096, to: out) }
    let rendered = Date()
    waitForTap(seconds) { came.count >= 10 }
    let stopping = Date()
    engine.stop()
    return (came.count, came.all.last.map { $0.timeIntervalSince(rendered) } ?? -1, start, Date().timeIntervalSince(stopping))
}

/// The same asked of a PlaybackEngine of its own, offline, as the engine's render tests use it (EngineRenderTests'
/// positionFollowsTheSongHeard): two songs played, 36,000 frames rendered, and how long until every buffer it rendered
/// has been called back (`completionsDue` 0), up to `seconds` - with how many were still due then.
func completionsOfAPlaybackEngine(within seconds: Double = 5) throws -> (due: Int, after: Double) {
    let engine = try offlineEngine(rate: TapRig.rate, channels: 2)
    let songs = [signal(frames: 24_000, channels: 2, seed: 0.2), signal(frames: 24_000, channels: 2, seed: 0.3)]
    engine.play(tracksFromWhereAsked(songs, rate: TapRig.rate), from: 0)
    engine.settle()
    _ = try engine.renderOffline(36_000)
    let rendered = Date()
    waitForTap(seconds) { engine.completionsDue == 0 }
    return (engine.completionsDue, Date().timeIntervalSince(rendered))
}

func thisThread() -> UInt32 { pthread_mach_thread_np(pthread_self()) }

/// The thread's name, its quality of service and whether it is the main thread.
func threadWords() -> String {
    var name = [CChar](repeating: 0, count: 64)
    pthread_getname_np(pthread_self(), &name, 64)
    let qos = qos_class_self().rawValue
    return "\"\(String(cString: name))\", QoS 0x\(String(qos, radix: 16))\(pthread_main_np() != 0 ? ", the main thread" : "")"
}

/// "4800 x 31, 4096 x 1": each size given and how often.
func chunkSizes(_ sizes: [Int]) -> String {
    sizes.isEmpty ? "none" : Dictionary(grouping: sizes, by: { $0 }).sorted { $0.key > $1.key }
        .map { "\($0.key) x \($0.value.count)" }.joined(separator: ", ")
}

func inMs(_ frames: Int, _ rate: Double = TapRig.rate) -> String { String(format: "%.1f ms", Double(frames) / rate * 1_000) }

@Suite(.serialized) struct VisualTapRealTimeTests {
    /// R6: whether Apple's taps fire at all in manual rendering - offline (the offline renders step 2's T tests use)
    /// and real-time (every R test here) - and, the tap left on, whether they go on after the engine's stop() and
    /// start() (step 2's T3: whether a start must install again). The block's thread is printed against the render's.
    @Test func r6TapsFireInManualRendering() throws {
        var fired: [String: Int] = [:]
        for (mode, name) in [(AVAudioEngineManualRenderingMode.offline, "offline"), (.realtime, "real-time")] {
            let rig = try TapRig(mode)
            let tap = VisualTap()
            let threads = Seen<UInt32>()
            tap.hold = { _, _ in threads.add(thisThread()) }
            let outcome = tap.install(on: rig.node, in: rig.engine)
            var failed = 0
            for _ in 0..<200 where rig.block(512) != .success { failed += 1 }
            let came = waitForTap { tap.status().chunks >= 1 }
            Thread.sleep(forTimeInterval: 0.2)
            let before = tap.status()
            rig.engine.stop()
            try rig.engine.start()
            var failedAfter = 0
            for _ in 0..<200 where rig.block(512) != .success { failedAfter += 1 }
            waitForTap { tap.status().chunks > before.chunks }
            Thread.sleep(forTimeInterval: 0.2)
            let after = tap.status()
            tap.remove()
            let render = thisThread()
            print("VisualTap R6, \(name) manual rendering: installed \(outcome); 200 blocks of 512 (\(failed) failed) - "
                  + "\(before.chunks) chunks, \(before.frames) frames, the first \(came ? "came" : "never came in 2 s"); "
                  + "the block on thread(s) \(Set(threads.all).sorted()), the render on \(render) "
                  + "(\(Set(threads.all).contains(render) ? "THE RENDER'S" : "not the render's")); after the engine's stop() "
                  + "and start(), the tap left on, 200 more (\(failedAfter) failed): \(after.chunks - before.chunks) more "
                  + "chunks, \(after.breaks) breaks in all")
            #expect(outcome == .on && failed == 0)
            fired[name] = before.chunks
        }
        #expect(fired.values.contains { $0 > 0 }, "no tap fired in either manual rendering mode: \(fired)")
    }

    /// R1: the framework's real-time render with the tap on the EQ's node - 1,000 blocks of 512, every 100th of 4,096,
    /// after 50 to warm up - and not one allocation or free on the rendering thread, the canary seen first. And the tap
    /// block's own copy, fed made chunks on a watched thread: none there either.
    @Test func r1TheRenderWithTheTapOnAllocatesNothing() throws {
        let rig = try TapRig()
        let tap = VisualTap()
        #expect(tap.install(on: rig.node, in: rig.engine) == .on)
        defer { tap.remove() }
        for _ in 0..<50 { rig.block(512) }
        // Apple's capture under way before the count
        waitForTap { tap.status().chunks >= 1 }
        let chunksBefore = tap.status().chunks
        var failed = 0
        let counted = allocations { (_: (() -> Void) -> Void) -> Void in
            for i in 0..<1_000 where rig.block(i % 100 == 99 ? 4_096 : 512) != .success { failed += 1 }
        }
        waitForTap { tap.status().chunks >= chunksBefore + 10 }
        let s = tap.status()
        print("VisualTap R1, the real-time render with the tap on: 1,000 blocks (every 100th of 4,096) after 50, "
              + "\(counted.map { "\($0.made) allocations and \($0.freed) frees" } ?? "not counted") on the rendering thread; "
              + "\(failed) failed; \(s.chunks - chunksBefore) chunks came from those blocks (\(s.chunks) in all, "
              + "\(s.frames) frames)")
        #expect(failed == 0 && rig.error.pointee == noErr)
        #expect(s.chunks > chunksBefore, "the tap fired during the count")

        // the tap block's copy alone: chunks of 4,800 made up front, each at its own time, fed on this thread
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: TapRig.rate, channels: 2))
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4_800))
        buffer.frameLength = 4_800
        for c in 0..<2 { for n in 0..<4_800 { buffer.floatChannelData![c][n] = TapRig.loop[c][n] } }
        let times = (0..<41).map { AVAudioTime(hostTime: UInt64($0) * 2_400_000, sampleTime: AVAudioFramePosition($0 * 4_800), atRate: TapRig.rate) }
        let fed = VisualTap()
        fed.take(buffer, times[0])   // its first touch, outside the count
        let copied = allocations { (_: (() -> Void) -> Void) -> Void in
            for when in times.dropFirst() { fed.take(buffer, when) }
        }
        let f = fed.status()
        print("VisualTap R1, the tap block's own copy: 40 chunks of 4,800 fed on a watched thread, "
              + "\(copied.map { "\($0.made) allocations and \($0.freed) frees" } ?? "not counted"); "
              + "\(f.windows) windows, \(f.unread) unread, \(f.breaks) break")
        #expect(f.chunks == 41 && f.breaks == 1 && f.unread == 40)
        #if !DEBUG
        if let counted {
            #expect(counted.made == 0 && counted.freed == 0, "the render with the tap on: \(counted.made) allocations, \(counted.freed) frees")
        }
        if let copied {
            #expect(copied.made == 0 && copied.freed == 0, "the tap's copy: \(copied.made) allocations, \(copied.freed) frees")
        }
        #endif
    }

    /// R2: another thread installs and removes the tap 200 times while the render goes on - at least 4,000 blocks,
    /// until the last remove. Every block is compared with the twin's, which never has a tap: each failed block (its
    /// status and error, and whether an install or a remove was under way as it rendered), each changed block, and
    /// every install's outcome are recorded. A failed block renders nothing and pulls nothing, so every block after it
    /// is the twin's a block late: the changes before the first failure are counted apart. The EQ's allocations are
    /// the twin's too, and whether an install posts a configuration change (which step 2's engine would answer by
    /// stopping) is counted.
    @Test func r2InstallAndRemoveMidRender() throws {
        let plain = try TapRig(), tapped = try TapRig()
        let tap = VisualTap()
        let changes = Seen<Int>()
        let observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange,
                                                              object: tapped.engine, queue: nil) { _ in changes.add(1) }
        defer { NotificationCenter.default.removeObserver(observer) }
        // the control: the twins agree before anything is installed, or comparing them proves nothing
        var agree = true
        for _ in 0..<50 {
            plain.block(512)
            tapped.block(512)
            agree = agree && tapped.same(as: plain, 512)
        }
        #expect(agree, "two rigs with no tap rendered differently: the comparison means nothing")
        let rendered = Tally(), done = Tally()
        let outcomes = Seen<VisualTapStatus.Installed>()
        let installs = Seen<Double>(), removes = Seen<Double>()
        /// the blocks under way as each call began and as it returned: (install?, from, to)
        let calls = Seen<(install: Bool, from: Int, to: Int)>()
        let installer = Thread {
            for n in 0..<200 {
                var from = rendered.get(), began = mach_absolute_time()
                outcomes.add(tap.install(on: tapped.node, in: tapped.engine))
                installs.add(Double(mach_absolute_time() - began) * EQHost.secondsPerTick)
                calls.add((true, from, rendered.get()))
                // most held a moment, every tenth long enough for chunks to come
                Thread.sleep(forTimeInterval: n % 10 == 9 ? 0.03 : 0.002)
                (from, began) = (rendered.get(), mach_absolute_time())
                tap.remove()
                removes.add(Double(mach_absolute_time() - began) * EQHost.secondsPerTick)
                calls.add((false, from, rendered.get()))
                Thread.sleep(forTimeInterval: 0.001)
            }
            done.set(1)
        }
        installer.start()
        var blocks = 0, changed = 0, firstChanged = -1, lastChanged = -1, changedBefore = 0
        var statuses: [Int: Int] = [:], codes: [OSStatus: Int] = [:]
        var failures: [Int] = []
        // The twin's last `keep` blocks: a tapped block after n failures is set against the twin's n blocks before -
        // what it would be if each failure only lost its block - and any that differs even so is counted apart.
        let keep = 256
        let past = UnsafeMutablePointer<Float>.allocate(capacity: keep * 1_024)
        defer { past.deallocate() }
        var unexplained = 0, firstUnexplained = -1
        let began = Date()
        while done.get() == 0 || blocks < 4_000 {
            plain.block(512)
            let slot = past + (blocks % keep) * 1_024
            slot.update(from: plain.storage, count: 512)
            (slot + 512).update(from: plain.storage + TapRig.most, count: 512)
            let status = tapped.block(512)
            statuses[status.rawValue, default: 0] += 1
            if status != .success || tapped.error.pointee != noErr {
                failures.append(blocks)
                codes[tapped.error.pointee, default: 0] += 1
            } else if failures.count < keep {
                let then = past + ((blocks - failures.count) % keep) * 1_024
                if memcmp(tapped.storage, then, 2_048) != 0 || memcmp(tapped.storage + TapRig.most, then + 512, 2_048) != 0 {
                    unexplained += 1
                    if firstUnexplained < 0 { firstUnexplained = blocks }
                }
            }
            if !tapped.same(as: plain, 512) {
                changed += 1
                if firstChanged < 0 { firstChanged = blocks }
                if failures.isEmpty { changedBefore += 1 }
                lastChanged = blocks
            }
            blocks += 1
            rendered.set(blocks)
            if Date().timeIntervalSince(began) > 120 {
                Issue.record("the installer never finished")
                break
            }
        }
        let wall = Date().timeIntervalSince(began)
        let s = tap.status(), eqPlain = plain.host.status(), eqTapped = tapped.host.status()
        let made = calls.all
        func spread(_ x: [Double]) -> String {
            String(format: "median %.3f ms, worst %.3f ms", median(x) * 1_000, (x.max() ?? 0) * 1_000)
        }
        /// a failed block against the calls: an install or a remove under way as it rendered, else neither
        func during(_ block: Int) -> String {
            made.first { $0.from <= block && block <= $0.to }.map { $0.install ? "install" : "remove" } ?? "neither"
        }
        let attributed = Dictionary(grouping: failures, by: during).map { "\($0.key) \($0.value.count)" }.sorted()
        let firstFailed = failures.first ?? blocks
        let said = Dictionary(grouping: outcomes.all, by: { "\($0)" }).map { "\($0.key) \($0.value.count)" }.sorted()
        print("VisualTap R2, 200 installs and removes mid-render: \(blocks) blocks of 512 in \(String(format: "%.2f", wall)) s, "
              + "the calls landing between block \(made.first?.from ?? -1) and \(made.last?.to ?? -1); the render's statuses "
              + "\(statuses.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }) (0 success, -1 error, "
              + "2 cannotDoInCurrentContext); \(failures.count) failed - errors \(codes.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }), "
              + "the first at block \(failures.first ?? -1), the last at \(failures.last ?? -1), as they rendered: \(attributed); "
              + "\(changed) blocks not the twin's bit for bit"
              + (changed > 0 ? " (the first \(firstChanged), the last \(lastChanged)), \(changedBefore) of them before the first failure" : "")
              + "; set against the twin a block late for each failure before it, \(unexplained) differ"
              + (unexplained > 0 ? " (the first at block \(firstUnexplained))" : "")
              + (failures.count >= keep ? " (only those before the \(keep)th failure set against it)" : "")
              + "; installs \(said), each \(spread(installs.all)); removes each \(spread(removes.all)); "
              + "\(s.chunks) chunks came, \(s.breaks) breaks; \(changes.count) configuration changes posted; the EQ "
              + "allocated \(eqTapped.allocations) times (the twin \(eqPlain.allocations)), \(eqTapped.blocks) blocks "
              + "(the twin \(eqPlain.blocks))")
        #expect(outcomes.count == 200 && outcomes.all.allSatisfy { $0 == .on })
        #expect(failures.isEmpty && statuses.keys.sorted() == [AVAudioEngineManualRenderingStatus.success.rawValue],
                "\(failures.count) blocks failed mid-install or mid-remove, the first at block \(firstFailed): \(attributed)")
        #expect(changed == 0, "\(changed) blocks changed, the first \(firstChanged) (the first failure \(firstFailed))")
        #expect(unexplained == 0, "\(unexplained) blocks differ even a block late for each failure, the first \(firstUnexplained)")
        #expect(eqTapped.allocations == eqPlain.allocations && eqTapped.blocks == eqPlain.blocks)
        #expect(s.chunks > 0, "the tap fired while it was on")
        #expect(s.installed == .off)
    }

    /// R3: the tap's thread held - the block sleeps 1 s each call - and the render goes on as before: every block the
    /// twin's bit for bit, no block slow (a single wait on the tap's thread would cost a whole second), at least 1,000
    /// blocks rendered while the hold is on, the 2,000 and more in well under a second in all. And, recorded, what the
    /// hold does to another engine's player completions, and to the chunks rendered while it lasted.
    ///
    /// Only with DEADWAX_TAP_HOLD=1 (ios.yml's release step, filtered to this suite): the thread held is AVAudioEngine's
    /// own, which other engines' callbacks wait on too - in a whole `swift test` the suites beside it lost completions
    /// for 5 s and failed (notes/ios.md "Mac visualizers, V1 step 1").
    @Test(.enabled(if: ProcessInfo.processInfo.environment["DEADWAX_TAP_HOLD"] == "1"))
    func r3TheTapsThreadHeldHoldsUpNoRender() throws {
        let control = try completionsOfAnotherEngine(), engineControl = try completionsOfAPlaybackEngine()
        let plain = try TapRig(), tapped = try TapRig()
        let tap = VisualTap()
        let rendered = Tally(), holding = Tally()
        holding.set(1)
        let entries = Seen<Int>(), exits = Seen<Int>()
        tap.hold = { _, _ in
            guard holding.get() == 1 else { return }
            entries.add(rendered.get())
            Thread.sleep(forTimeInterval: 1)
            exits.add(rendered.get())
        }
        #expect(tap.install(on: tapped.node, in: tapped.engine) == .on)
        var blocks = 0, changed = 0, failed = 0
        var slowest = 0.0, total = 0.0
        // set again once the count begins: the allocation hook is the process's one, and another suite's count can
        // hold it for many seconds first
        var began = Date()
        let counted = allocations { (pause: (() -> Void) -> Void) -> Void in
            began = Date()
            while blocks < 2_000 || entries.count == 0 || blocks - entries.all[0] < 1_000 {
                pause { plain.block(512) }
                let start = mach_absolute_time()
                let status = tapped.block(512)
                let took = Double(mach_absolute_time() - start) * EQHost.secondsPerTick
                (slowest, total) = (max(slowest, took), total + took)
                if status != .success { failed += 1 }
                if !tapped.same(as: plain, 512) { changed += 1 }
                blocks += 1
                rendered.set(blocks)
                if Date().timeIntervalSince(began) > 5 { break }
            }
        }
        let wall = Date().timeIntervalSince(began)
        let first = entries.all.first
        holding.set(0)
        // the hold entered still under way (it began a moment ago): another engine's completions meanwhile
        let heldAsked = entries.count > exits.count
        let held = try completionsOfAnotherEngine()
        let engineAsked = (on: entries.count > exits.count, at: Date())
        let engineHeld = try completionsOfAPlaybackEngine()
        let engineTook = Date().timeIntervalSince(engineAsked.at), heldAfter = entries.count > exits.count
        let removing = mach_absolute_time()
        tap.remove()
        let removeTook = Double(mach_absolute_time() - removing) * EQHost.secondsPerTick
        func probe(_ p: (came: Int, after: Double, start: Double, stop: Double)) -> String {
            String(format: "%d of 10 within 5 s, the last %.3f s after the render; making and starting it %.3f s, stopping it %.3f s",
                   p.came, p.after, p.start, p.stop)
        }
        // what Apple did with the chunks rendered while its thread was held: delivered late, or dropped
        Thread.sleep(forTimeInterval: 0.3)
        let after = tap.status()
        print("VisualTap R3, the tap's thread held 1 s a chunk: \(blocks) blocks of 512 in \(String(format: "%.3f", wall)) s "
              + "(the tapped render's own \(String(format: "%.3f", total)) s, its slowest block "
              + "\(String(format: "%.3f", slowest * 1_000)) ms); the hold entered at block \(first ?? -1), "
              + "\(first.map { blocks - $0 } ?? 0) blocks rendered while it held, \(entries.count) holds entered, "
              + "\(exits.count) left; \(failed) failed, \(changed) not the twin's bit for bit; "
              + "\(counted.map { "\($0.made) allocations and \($0.freed) frees" } ?? "not counted") on the rendering thread "
              + "(the tapped render's alone); removing the tap took \(String(format: "%.3f", removeTook)) s; the tap's "
              + "block saw \(after.chunks) chunks (\(after.frames) frames) of the \(blocks * 512 / 4_800) the render made; "
              + "another engine's player completions: before the tap \(probe(control)); asked "
              + "\(heldAsked ? "while the hold was on" : "AFTER the hold had ended") \(probe(held)); a PlaybackEngine's, "
              + "offline: before the tap \(engineControl.due) still due after \(String(format: "%.3f", engineControl.after)) s, "
              + "asked with the hold \(engineAsked.on ? "on" : "over") \(engineHeld.due) still due after "
              + "\(String(format: "%.3f", engineHeld.after)) s (the whole ask \(String(format: "%.3f", engineTook)) s, the hold "
              + "\(heldAfter ? "still on" : "over") at its end)")
        #expect(first != nil, "the hold was never entered: the tap's thread wasn't held")
        #expect(blocks - (first ?? blocks) >= 1_000, "fewer than 1,000 blocks rendered while the hold was on")
        #expect(failed == 0 && changed == 0)
        #expect(slowest < 0.25, "a block took \(slowest) s: the render waited on the tap's thread")
        #if !DEBUG
        #expect(total < 0.5, "the tapped render took \(total) s for \(blocks) blocks")
        #endif
    }

    /// R4: the tap block's thread against the rendering thread (this test's, the framework's real-time render):
    /// expected different, and recorded - with its name and quality of service, Debug's Thread.
    @Test func r4TheTapsThreadIsNotTheRenders() throws {
        let rig = try TapRig()
        let tap = VisualTap()
        let threads = Seen<UInt32>(), words = Seen<String>()
        tap.hold = { _, _ in
            threads.add(thisThread())
            if words.count == 0 { words.add(threadWords()) }
        }
        tap.install(on: rig.node, in: rig.engine)
        let render = thisThread(), renderWords = threadWords()
        for _ in 0..<200 { rig.block(512) }
        waitForTap { tap.status().chunks >= 5 }
        tap.remove()
        let seen = Set(threads.all), s = tap.status()
        print("VisualTap R4: the render on thread \(render) (this test's: \(renderWords)); the tap's block on "
              + "\(seen.sorted()) (\(words.all.first ?? "never called")) over \(s.chunks) chunks - "
              + "\(seen.contains(render) ? "THE RENDER'S THREAD" : "not the render's thread"); Debug would say "
              + "\"\(VisualTapWords.rows(s)[4].value)\"")
        #expect(!seen.isEmpty, "the tap never fired")
        #expect(!seen.contains(render), "the tap's block ran on the render thread")
    }

    /// R5: the chunk asked (0.1 s, AVAudioNode.h's smallest) and the frames given - at most 0.4 s. Then, in this test
    /// only, asks under 0.1 s straight on the node (removeTap first, no format, as VisualTap's), recording what is given:
    /// what ships asks 0.1 s.
    @Test func r5TheChunkAskedAndGiven() throws {
        let rig = try TapRig()
        let tap = VisualTap()
        let sizes = Seen<Int>()
        tap.hold = { buffer, _ in sizes.add(Int(buffer.frameLength)) }
        tap.install(on: rig.node, in: rig.engine)
        for _ in 0..<300 { rig.block(512) }
        waitForTap { tap.status().frames >= 300 * 512 - 19_200 }
        Thread.sleep(forTimeInterval: 0.2)
        tap.remove()
        let s = tap.status()
        print("VisualTap R5, the shipped ask: \(s.asked) frames (\(inMs(s.asked))) asked at \(Int(TapRig.rate)) Hz; given "
              + "\(chunkSizes(sizes.all)) - largest \(s.largestChunk) (\(inMs(s.largestChunk))); 300 blocks of 512 "
              + "(153,600 frames) rendered, \(s.frames) handed in \(s.chunks) chunks")
        #expect(s.asked == 4_800)
        #expect(s.chunks > 0 && s.largestChunk > 0 && s.largestChunk <= 19_200, "a chunk over 0.4 s: \(s.largestChunk)")
        for ask in [2_400, 960, 480, 256] {
            let rig = try TapRig()
            let given = Seen<Int>()
            rig.node.removeTap(onBus: 0)
            rig.node.installTap(onBus: 0, bufferSize: AVAudioFrameCount(ask), format: nil) { (buffer, _) in
                given.add(Int(buffer.frameLength))
            }
            for _ in 0..<300 { rig.block(512) }
            waitForTap { given.all.reduce(0, +) >= 300 * 512 - 19_200 }
            Thread.sleep(forTimeInterval: 0.2)
            rig.node.removeTap(onBus: 0)
            print("VisualTap R5, asked \(ask) frames (\(inMs(ask))) in this test only: given \(chunkSizes(given.all))")
        }
    }

    /// The tap block's copy, fed made chunks (what R1 counts): the window is the newest frames oldest first, both
    /// channels; a slow reader's windows are counted unread; a break is an install, a sample time not following on or a
    /// new rate, and `since` counts from it; a chunk larger than the window keeps its newest; a mono output hands its
    /// one channel twice.
    @Test func theWindowIsTheNewestFramesOldestFirst() throws {
        let tap = VisualTap()
        let w = VisualTap.windowFrames
        /// a ramp - each frame's value its number, exact in a Float - and its negative on the right
        func chunk(_ first: Int, _ frames: Int, rate: Double = 48_000, channels: AVAudioChannelCount = 2) -> AVAudioPCMBuffer {
            let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: channels)!
            let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
            buffer.frameLength = AVAudioFrameCount(frames)
            for c in 0..<Int(channels) {
                for n in 0..<frames { buffer.floatChannelData![c][n] = Float(first + n) * (c == 0 ? 1 : -1) }
            }
            return buffer
        }
        func window() -> (fresh: Bool, left: [Float], right: [Float], end: Int64, since: Int, sample: Double?, host: UInt64?) {
            var got: ([Float], [Float], Int64, Int, Double?, UInt64?) = ([], [], 0, 0, nil, nil)
            let fresh = tap.latest { got = (Array($0.left), Array($0.right), $0.end, $0.since, $0.renderSample, $0.renderHost) }
            return (fresh, got.0, got.1, got.2, got.3, got.4, got.5)
        }
        func ramp(_ from: Int, _ count: Int) -> [Float] { (from..<(from + count)).map { Float($0) } }

        #expect(!tap.latest { _ in Issue.record("read before any chunk") })
        // 20 chunks of 4,800, nobody reading between: 96,000 frames, 19 windows coalesced
        for n in 0..<20 {
            tap.take(chunk(n * 4_800, 4_800), AVAudioTime(hostTime: 1_000_000, sampleTime: AVAudioFramePosition(n * 4_800), atRate: 48_000))
        }
        var s = tap.status()
        #expect(s.chunks == 20 && s.frames == 96_000 && s.windows == 20 && s.unread == 19 && s.breaks == 1)
        #expect(s.lastChunk == 4_800 && s.largestChunk == 4_800 && s.rate == 48_000 && s.channels == 2)
        var got = window()
        #expect(got.fresh && got.left == ramp(96_000 - w, w) && got.right == ramp(96_000 - w, w).map { -$0 })
        #expect(got.end == 96_000 && got.since == w && got.sample == 96_000)
        var base = mach_timebase_info_data_t()
        mach_timebase_info(&base)
        #expect(got.host == 1_000_000 + UInt64(0.1 * 1e9 * Double(base.denom) / Double(base.numer)))
        // read again: the same window, not newer
        got = window()
        #expect(!got.fresh && got.end == 96_000)
        // a sample time not following on (a stop and a start): a break, `since` from it
        tap.take(chunk(200_000, 4_800), AVAudioTime(sampleTime: 200_000, atRate: 48_000))
        got = window()
        #expect(got.fresh && got.since == 4_800 && got.end == 100_800 && got.host == nil && got.sample == 204_800)
        #expect(Array(got.left.suffix(4_800)) == ramp(200_000, 4_800) && Array(got.left.prefix(w - 4_800)) == ramp(96_000 - w + 4_800, w - 4_800))
        #expect(tap.status().breaks == 2 && tap.status().unread == 19)
        // a chunk larger than the window, following on: its newest kept
        tap.take(chunk(204_800, 70_000), AVAudioTime(sampleTime: 204_800, atRate: 48_000))
        got = window()
        #expect(got.left == ramp(204_800 + 70_000 - w, w) && got.since == w && tap.status().breaks == 2)
        // a new rate, mono: a break, and the one channel twice
        tap.take(chunk(500, 1_000, rate: 44_100, channels: 1), AVAudioTime(sampleTime: 274_800, atRate: 44_100))
        got = window()
        #expect(got.since == 1_000 && Array(got.left.suffix(1_000)) == ramp(500, 1_000))
        #expect(Array(got.right.suffix(1_000)) == ramp(500, 1_000) && got.right.dropLast(1_000).allSatisfy { $0 <= 0 })
        s = tap.status()
        #expect(s.breaks == 3 && s.rate == 44_100 && s.channels == 1 && s.frames == 171_800 && s.largestChunk == 70_000)
        // installed again: the next chunk is a break, though it follows on
        tap.install(on: AVAudioMixerNode(), in: AVAudioEngine())
        tap.take(chunk(1_500, 100, rate: 44_100, channels: 1), AVAudioTime(sampleTime: 275_800, atRate: 44_100))
        #expect(tap.status().breaks == 4 && window().since == 100)
    }

    /// The one install, guarded, on real nodes: a node of another engine, or of none, is refused and nothing is
    /// installed; on the EQ's node it asks 0.1 s; installed twice on one node, the first comes off first (a second
    /// installTap on a bus would raise); removed twice, nothing; the status says each.
    @Test func theInstallIsGuarded() throws {
        let rig = try TapRig()
        let tap = VisualTap()
        #expect(tap.install(on: rig.node, in: AVAudioEngine()) == .notInThisEngine)
        #expect(tap.install(on: AVAudioMixerNode(), in: rig.engine) == .notInThisEngine)
        #expect(tap.status().installed == .notInThisEngine && tap.status().asked == 0)
        #expect(tap.install(on: rig.node, in: rig.engine) == .on)
        #expect(tap.install(on: rig.node, in: rig.engine) == .on)
        #expect(tap.status().installed == .on && tap.status().asked == 4_800)
        for _ in 0..<100 { rig.block(512) }
        #expect(waitForTap { tap.status().chunks >= 1 })
        tap.remove()
        tap.remove()
        #expect(tap.status().installed == .off)
        // the main mixer, the node without the EQ
        #expect(tap.install(on: rig.engine.mainMixerNode, in: rig.engine) == .on)
        let chunks = tap.status().chunks
        for _ in 0..<100 { rig.block(512) }
        #expect(waitForTap { tap.status().chunks > chunks })
        tap.remove()
    }
}
#endif
