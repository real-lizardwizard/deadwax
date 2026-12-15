#if canImport(AVFAudio)
import AVFAudio
import AudioToolbox
import DeadwaxCore
import Foundation
import Testing
@testable import DeadwaxAudio

// What Phase 1's render tests share (the Phase 0 helpers are at the top of EngineRenderTests.swift).

/// A gain in dB as the engine's sources get it: one Float, computed in Double and rounded once (the
/// app's rule, Core's `gainMultiplier` - written out here so these tests don't lean on another file).
func multiplier(_ db: Double) -> Float { Float(pow(10.0, db / 20)) }

/// An offline engine as `offlineEngine` makes it, keeping only `ahead` seconds scheduled (so a song's
/// next is decoded and committed in its last seconds, as on the phone) and hearing `latency` behind the
/// render.
func liveEngine(rate: Double, channels: AVAudioChannelCount = 2, ahead: Double = 0.3, latency: Double = 0,
                changeSettle: Double = 0) throws -> PlaybackEngine {
    var settings = PlaybackEngine.Settings()
    settings.offline = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: channels, interleaved: false)
    settings.aheadSeconds = ahead
    settings.startSeconds = 0
    settings.bufferSeconds = 0.1
    settings.changeSettleSeconds = changeSettle
    settings.varispeedAtOne = testVarispeedAtOne
    let engine = try PlaybackEngine(settings: settings)
    engine.latency = { latency }
    engine.scheduleLag = testScheduleLag
    return engine
}

/// Every test engine's buffers taken late by AVAudioPlayerNode, as on ios.yml's runner: DEADWAX_TEST_SCHEDULE_LAG
/// seconds (unset: none). 0.0005 s failed 37 of EngineRenderTests' 53 before the engine's offline settle; ios.yml
/// runs the audio tests a second time at 0.010 s, which the 100 ms settle covers 90 ms over. At 30 ms the runner
/// failed 12 of 87 there, with the hook then on a Thread.sleep the system let run late; it is on a strict timer
/// now (notes/ios.md "A node's buffers, taken late").
let testScheduleLag: TimeInterval = Double(ProcessInfo.processInfo.environment["DEADWAX_TEST_SCHEDULE_LAG"] ?? "") ?? 0

/// Where every test engine's varispeed is at 1x (turntable.md 5.3, item 1): DEADWAX_VARISPEED_AT_ONE - outOfPath (unset:
/// the app's), bypassed or atRateOne. The render tests were run with each, and only out of the path passed them all
/// (notes/ios.md "The speed, measured").
let testVarispeedAtOne = PlaybackEngine.VarispeedAtOne(
    rawValue: ProcessInfo.processInfo.environment["DEADWAX_VARISPEED_AT_ONE"] ?? "") ?? .outOfPath

/// An offline engine with the phone's own buffering - a second scheduled before a start from silence, 2 s
/// kept ahead - in 0.1 s buffers.
func phoneLikeEngine(rate: Double, channels: AVAudioChannelCount = 2) throws -> PlaybackEngine {
    var settings = PlaybackEngine.Settings()
    settings.offline = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: channels, interleaved: false)
    settings.aheadSeconds = 2
    settings.startSeconds = 1
    settings.bufferSeconds = 0.1
    settings.changeSettleSeconds = 0
    settings.varispeedAtOne = testVarispeedAtOne
    let engine = try PlaybackEngine(settings: settings)
    engine.scheduleLag = testScheduleLag
    return engine
}

/// Renders `frames` frames a `piece` at a time, the engine's buffer completions handled between (as
/// they are on the phone while it plays). `before` is called with the frames rendered so far ahead of
/// each piece. Channel 0.
func render(_ engine: PlaybackEngine, frames: Int, piece: Int = 4_096, before: ((Int) -> Void)? = nil,
            sourceLocation: SourceLocation = #_sourceLocation) throws -> [Float] {
    var out: [Float] = []
    while out.count < frames {
        before?(out.count)
        out += samples(try engine.renderOffline(AVAudioFrameCount(min(piece, frames - out.count))), channel: 0)
        try completionsHandled(engine, sourceLocation: sourceLocation)
    }
    return out
}

/// The clock every bounded wait in these tests runs on, and every time they measure: SuspendingClock, which stands
/// still while the machine sleeps - CLOCK_UPTIME_RAW on a Mac (mach_absolute_time's clock, the host time the engine
/// reads) and CLOCK_MONOTONIC on Linux. On Date() a Mac asleep mid-run spent a wait's bound asleep and failed a test
/// that was waiting as it should (14 Dec; notes/ios.md "The audio tests' waits on the uptime clock (15 Dec)"). Asleep
/// now, a wait is only longer by the clock on the wall.
struct Uptime {
    private let began = SuspendingClock.now

    /// The time since this was made, on the clock.
    var elapsed: Duration { began.duration(to: .now) }

    /// The same in seconds.
    var seconds: Double {
        let parts = elapsed.components
        return Double(parts.seconds) + Double(parts.attoseconds) / 1e18
    }

    /// Whether `bound` seconds have gone by on the clock since this was made: the time gone by compared as a Duration
    /// (whole attoseconds), never through a Double, so never true before all of the bound has. A wait's
    /// `while !done, !waited.passed(bound)` ends only when it is done or the whole bound has gone by.
    func passed(_ bound: Double) -> Bool { elapsed >= .seconds(bound) }
}

/// Waits (bounded) until the engine has handled the completion of every buffer the render has passed,
/// then requires it. They come on AVAudioEngine's own thread after the render, at no set time: a sleep
/// of 10 ms was enough on this Mac, and on ios.yml's 3-core runner, with Core's 450 tests in the same
/// process, it wasn't - the next piece rendered before they came, nothing new was on the node in time,
/// and the render was silent where the next song should have joined (notes/ios.md "The engine's tests
/// under load"). On the phone they come long before the render needs them, 2 s ahead; this is that,
/// made certain.
func completionsHandled(_ engine: PlaybackEngine, seconds: Double = 5,
                        sourceLocation: SourceLocation = #_sourceLocation) throws {
    let waited = Uptime()
    while engine.completionsDue > 0, !waited.passed(seconds) { Thread.sleep(forTimeInterval: 0.001) }
    guard engine.completionsDue > 0 else { return }
    // which it was: AVAudioEngine's callbacks all handled - the node's clock has passed a buffer the render
    // hasn't taken, which is AVAudioPlayerNode taking it late (ios.yml's runner) - or callbacks arrived and
    // not handled, the engine's own queue held off
    let arrived = engine.callbacksArrived, handled = engine.callbacksDone
    let which = arrived == handled
        ? "every callback AVAudioEngine made was handled, so the node's clock has passed a buffer it hasn't called back: \(takenLate)"
        : "AVAudioEngine called back \(arrived), the engine handled \(handled): its queue is held off"
    try #require(engine.completionsDue == 0,
                 "the completions of what was rendered, handled within \(seconds) s - \(which); \(engine.lanesSaid)",
                 sourceLocation: sourceLocation)
}

/// Waits (bounded) until AVAudioEngine has called back every buffer on each node its clock says has played all on
/// it, then requires it - before a test lets bytes come to a lane run dry, its completions handled late, and looks
/// for them held ("entry 0 held"): the engine holds them only once those callbacks are in (`ranOut`). Offline they
/// come on AVAudioEngine's own thread after the render, at no set time, and since the settle is 100 ms the stream's
/// retry (every 50 ms) is always waiting when the render ends, so it reads the bytes at once: with 5 CPU hogs here,
/// once, before the callbacks came - not held, as the engine is built to do, and B laid over A's end
/// (notes/ios.md "A node's buffers, taken late").
/// `likely` is the message's likely cause - `takenLate` unless a test knows its own (the converter tail's race,
/// notes/ios.md "aConverterTail's red on aa3e5cca"), asked only once the wait has run out, and given the one reading
/// of `lanesSaid` the message ends with.
func runOutCalledBack(_ engine: PlaybackEngine, seconds: Double = 5, likely: (_ lanes: String) -> String = { _ in takenLate },
                      sourceLocation: SourceLocation = #_sourceLocation) throws {
    let waited = Uptime()
    while !engine.runOutCalledBack, !waited.passed(seconds) { Thread.sleep(forTimeInterval: 0.001) }
    // No render comes while this waits, so a buffer the node took late - its clock past it, its audio a render
    // behind - is never called back: that, unless the test holds AVAudioEngine's callbacks off itself (callbackLag)
    try #require(engine.runOutCalledBack,
                 "AVAudioEngine's callbacks of every buffer on a node run out, within \(seconds) s - not come, so most likely \({ lanes in "\(likely(lanes)); \(lanes)" }(engine.lanesSaid))",
                 sourceLocation: sourceLocation)
}

/// What a callback that can't come says: the node's clock counted a buffer it took a render late (ios.yml's runner).
let takenLate = "AVAudioPlayerNode took the buffer late, its clock counting it on time (notes/ios.md \"A node's buffers, "
    + "taken late\"; how late this machine takes one: the line \"AVAudioPlayerNode taking a buffer, measured\" in this "
    + "run's log)"

/// The engine's trace, each line with the seconds since the test began - printed when a test fails, to
/// say what the engine did and when. On the wall's clock (Date), not Uptime: only a person reads these times, and a
/// sleep shows in them as a gap.
final class TraceLines: CustomStringConvertible {
    private let lock = NSLock()
    private let began = Date()
    private var lines: [String] = []

    func add(_ line: String) {
        let at = String(format: "%.4f", Date().timeIntervalSince(began))
        lock.withLock { lines.append("\(at) s: \(line)") }
    }

    var description: String { lock.withLock { lines.joined(separator: "\n") } }
}

/// Where a render that should have been `expected` from its first frame begins instead: silent
/// throughout, or silent (or other) until frame N where `expected` begins - what tells a stopped output
/// from a node that started late.
func whereItBegins(_ got: [Float], _ expected: [Float]) -> String {
    guard let sound = got.firstIndex(where: { $0 != 0 }) else { return "the render is silent throughout" }
    let probe = 64
    guard expected.count >= probe,
          let at = (0...(got.count - probe)).first(where: { start in (0..<probe).allSatisfy { got[start + $0] == expected[$0] } }) else {
        return "the first sound at frame \(sound), and the song's first frames nowhere"
    }
    return "the first sound at frame \(sound); the song's first frames at frame \(at)"
}

/// Every channel of a render, at once.
func renderAll(_ engine: PlaybackEngine, frames: Int) throws -> [[Float]] {
    let out = try engine.renderOffline(AVAudioFrameCount(frames))
    return (0..<Int(out.format.channelCount)).map { samples(out, channel: $0) }
}

/// Bytes that arrive only when the test says (`release`) - a stream whose bytes haven't come yet.
final class GatedBytes: ByteSource {
    let all: Data
    private let lock = NSLock()
    private var released = 0
    private var failed: AudioFailure?

    init(_ data: Data) {
        all = data
    }

    func release(_ count: Int? = nil) {
        lock.withLock { released = min(count ?? all.count, all.count) }
    }

    func cut(_ failure: AudioFailure) {
        lock.withLock { failed = failure }
    }

    var isComplete: Bool { lock.withLock { !all.isEmpty && released >= all.count } }
    var failure: AudioFailure? { lock.withLock { failed } }

    func bytes(at offset: Int, count: Int) -> Data {
        lock.withLock {
            guard offset < released else { return Data() }
            return all.subdata(in: offset..<min(offset + count, released))
        }
    }
}

/// A song held in memory whose frames past `arrived` haven't come yet - a stream behind, decoded: `.waiting`
/// there until `release`. With `endHeld`, its end isn't said until `releaseEnd` either (a stream whose last
/// bytes hold no audio - a tag, padding, the fetch's end - come after its last frame).
final class GatedFrames: PCMSource {
    let samples: [[Float]]
    let format: AVAudioFormat?
    private let lock = NSLock()
    private var at = 0
    private var arrived: Int
    private var endHeld: Bool

    init(_ samples: [[Float]], rate: Double, arrived: Int, endHeld: Bool = false) {
        self.samples = samples
        format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate,
                               channels: AVAudioChannelCount(samples.count), interleaved: false)
        self.arrived = arrived
        self.endHeld = endHeld
    }

    /// The rest of the song has arrived - or its frames up to `frames`.
    func release(to frames: Int? = nil) { lock.withLock { arrived = min(frames ?? samples[0].count, samples[0].count) } }

    /// The stream's last bytes have come: its end is said.
    func releaseEnd() { lock.withLock { endHeld = false } }

    func read(maxFrames: AVAudioFrameCount) throws -> PCMRead {
        let total = samples[0].count
        if at >= total { return lock.withLock { endHeld } ? .waiting : .end }
        let count = min(Int(maxFrames), lock.withLock { arrived } - at)
        if count <= 0 { return .waiting }
        let buffer = AVAudioPCMBuffer(pcmFormat: format!, frameCapacity: AVAudioFrameCount(count))!
        for channel in 0..<samples.count {
            samples[channel].withUnsafeBufferPointer { from in
                buffer.floatChannelData![channel].update(from: from.baseAddress! + at, count: count)
            }
        }
        buffer.frameLength = AVAudioFrameCount(count)
        at += count
        return .frames(buffer)
    }

    func close() {}
}

/// A source that says nothing has arrived, until `fail` - then throws it at the next read.
final class FailingSource: PCMSource {
    let failure: AudioFailure
    let format: AVAudioFormat?

    init(_ failure: AudioFailure, rate: Double) {
        self.failure = failure
        format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 2, interleaved: false)
    }

    func read(maxFrames: AVAudioFrameCount) throws -> PCMRead { throw failure }
    func close() {}
}

/// `song` (16-bit values) as a FLAC file at `rate` - or nil, with a line printed, when this Mac can't
/// write FLAC (as `aStreamDecodesWhatTheFileDoes` allows).
func flacFile(_ song: [[Float]], rate: Double) -> URL? {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("deadwax-\(UUID().uuidString).flac")
    let settings: [String: Any] = [AVFormatIDKey: kAudioFormatFLAC, AVSampleRateKey: rate,
                                   AVNumberOfChannelsKey: song.count, AVEncoderBitDepthHintKey: 16]
    do {
        let file = try AVAudioFile(forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        let frames = song[0].count
        let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(frames))!
        for channel in 0..<song.count {
            song[channel].withUnsafeBufferPointer { buffer.floatChannelData![channel].update(from: $0.baseAddress!, count: frames) }
        }
        buffer.frameLength = AVAudioFrameCount(frames)
        try file.write(from: buffer)
    } catch {
        print("This Mac can't write a FLAC to test with (\(error)); the test is left out.")
        try? FileManager.default.removeItem(at: url)
        return nil
    }
    return url
}

/// Every sample a source gives, channel 0, waiting through `.waiting` (bounded).
func decodeAll(_ source: PCMSource, maxFrames: AVAudioFrameCount = 4_410) throws -> [Float] {
    var out: [Float] = []
    var waits = 0
    while true {
        switch try source.read(maxFrames: maxFrames) {
        case .frames(let buffer): out += samples(buffer, channel: 0)
        case .waiting:
            waits += 1
            if waits > 100_000 { return out }
        case .end: return out
        }
    }
}

/// Waits (a little at a time, at most `seconds`) until `done` - for what the engine does on its own
/// clock offline: a stream's retries.
func waitFor(_ engine: PlaybackEngine, seconds: Double = 5, _ done: () -> Bool) {
    let waited = Uptime()
    while !done(), !waited.passed(seconds) {
        Thread.sleep(forTimeInterval: 0.02)
        engine.settle()
    }
}
#endif
