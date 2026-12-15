#if canImport(AVFAudio)
import AVFAudio
import AudioToolbox
import DeadwaxCore
import Foundation
import Testing
@testable import DeadwaxAudio

// The Mac visualizers' listening, V1 (notes/ios.md "Mac visualizers, V1: the copy inside the EQ (15 Dec)"), through the
// real PlaybackEngine rendered offline: what plays is bit for bit the same as with no queue at all (`Settings.visual`
// false, the phones') whatever the listening does - the queue made and never listened to, listening throughout,
// Listen switched every 2 s, listening with nobody reading (the queue fills: drops), and a slow reader on a thread of
// its own - on two signals: 30 s of noise and a sweep as a 44.1 kHz FLAC played to a 48 kHz output (the lane's
// converter) through the EQ filtering a bass boost, and a 44.1 kHz song joined to a 96 kHz one (two lanes) at 1.37x
// (the speed's chain), filtered too. And every window read is the render's own output, frame for frame and bit for
// bit, placed by its sample time. Offline, a piece of 4,096 frames is one block of the EQ's.

/// The two signals, each played on a fresh engine.
enum VisualSignal: String {
    case flac = "a 44.1 kHz FLAC to 48 kHz through the EQ filtering"
    case join = "44.1 kHz joined to 96 kHz at 1.37x, through the EQ filtering"

    static let rate = 48_000.0

    var frames: Int { self == .flac ? Int(30 * Self.rate) : Int(10.45 / 1.37 * Self.rate) + 4_096 }

    /// An offline engine as the render tests make one - `phoneLikeEngine`'s buffering for the join, as
    /// VarispeedMeasuredTests' joinsAtSpeedAreUnbroken, whose 441 Hz tone this plays, its first part 10 s here so the
    /// render is more blocks than the queue holds - with the visualizers' queue or none, the EQ filtering a bass boost
    /// from the start, playing this signal.
    func engine(visual: Bool, flac url: URL) throws -> PlaybackEngine {
        var settings = PlaybackEngine.Settings()
        settings.offline = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Self.rate, channels: 2, interleaved: false)
        settings.aheadSeconds = self == .join ? 2 : 60
        settings.startSeconds = self == .join ? 1 : 0
        settings.bufferSeconds = 0.1
        settings.changeSettleSeconds = 0
        settings.varispeedAtOne = testVarispeedAtOne
        settings.visual = visual
        let engine = try PlaybackEngine(settings: settings)
        engine.scheduleLag = testScheduleLag
        let gains = EQGraphic.preset("bassBoost")!.gains
        engine.eqStart = { host, unitRate, _ in
            host.setOutput(EQTestCurve.key)
            host.publish(toneBank(gains, rate: unitRate, version: 0, preamp: nil))
        }
        switch self {
        case .flac:
            engine.play([EngineTrack(key: 0, audio: "noise|off", song: Song(id: "noise")) { start in
                try FileSource(url: url, start: start)
            }], from: 0)
        case .join:
            let first = sine(441, rate: 44_100, seconds: 10, level: 0.25)
            let second = sine(441, rate: 96_000, seconds: 0.5, level: 0.25, from: 10)
            engine.setSpeed(1.37)
            engine.play([memoryTrack([first, first.map { -$0 }], rate: 44_100, key: 0),
                         memoryTrack([second, second.map { -$0 }], rate: 96_000, key: 1)], from: 0)
        }
        engine.settle()
        return engine
    }
}

/// Windows set against the render's own output: each window's frames after its break, placed by its sample time (the
/// output frame of sample time 0 is `base`, found from the first window of a run read every piece).
struct WindowCheck {
    var base: Double?
    var windows = 0, frames = 0, newest = 0
    var problems: [String] = []

    mutating func add(sample: Double?, end: Int64, left: UnsafeBufferPointer<Float>, right: UnsafeBufferPointer<Float>,
                      since: Int, out: [[Float]]) {
        guard let sample else { return problems.append("a window with no sample time") }
        if base == nil { base = sample - Double(end) }
        let n = min(since, left.count), last = Int(sample - (base ?? 0)), first = last - n
        guard first >= 0, last <= out[0].count else {
            return problems.append("a window placed at \(first)..<\(last), outside the \(out[0].count) frames rendered")
        }
        let same = out[0].withUnsafeBufferPointer { memcmp($0.baseAddress! + first, left.baseAddress! + left.count - n, n * 4) == 0 }
            && out[1].withUnsafeBufferPointer { memcmp($0.baseAddress! + first, right.baseAddress! + right.count - n, n * 4) == 0 }
        if !same, problems.count < 5 { problems.append("the window over \(first)..<\(last) isn't the render's") }
        (windows, frames, newest) = (windows + 1, frames + n, max(newest, last))
    }

    mutating func add(_ window: SoundWindow, out: [[Float]]) {
        add(sample: window.renderSample, end: window.end, left: window.left, right: window.right, since: window.since,
            out: out)
    }
}

@Suite(.serialized) struct VisualTapRenderTests {
    enum Listen: Equatable { case never, always, every(Int) }
    enum Reader { case none, everyPiece, slow }

    struct Rendered {
        var out: [[Float]]
        var status: VisualTapStatus
        var eq: EQUnitStatus?
        var check: WindowCheck
        var hasQueue: Bool
    }

    /// One render of `signal`, the listening as asked, a piece of 4,096 at a time with the engine's completions handled
    /// between. Listen is switched between pieces (offline, the engine's queue keeps a render and a switch apart). A
    /// reader every piece reads on this thread after each; a slow one on a thread of its own, every 50 ms and holding
    /// each window half a second (the queue fills meanwhile: drops with a reader), its windows set against the output
    /// once the render is done; with none, the queue is read once at the end.
    func rendered(_ signal: VisualSignal, url: URL, visual: Bool, listen: Listen = .never, reader: Reader = .none,
                  base: Double? = nil) throws -> Rendered {
        let engine = try signal.engine(visual: visual, flac: url)
        let tap = engine.eq?.visual
        var check = WindowCheck(base: base)
        if listen != .never { tap?.listening = true }
        let slow = reader == .slow ? tap.map { ReaderThread($0, every: 0.05, holding: 0.5, keep: 16_384) } : nil
        var out: [[Float]] = [[], []]
        var every = 0
        if case .every(let frames) = listen { every = frames }
        var nextSwitch = every > 0 ? every : Int.max
        while out[0].count < signal.frames {
            if out[0].count >= nextSwitch, let tap {
                tap.listening.toggle()
                nextSwitch += every
            }
            let piece = try engine.renderOffline(AVAudioFrameCount(min(4_096, signal.frames - out[0].count)))
            for c in 0..<2 { out[c] += samples(piece, channel: c) }
            try completionsHandled(engine)
            if reader == .everyPiece, let tap { _ = tap.latest { check.add($0, out: out) } }
        }
        if let slow {
            slow.stop()
            for piece in slow.pieces {
                piece.left.withUnsafeBufferPointer { (left: UnsafeBufferPointer<Float>) -> Void in
                    piece.right.withUnsafeBufferPointer { (right: UnsafeBufferPointer<Float>) -> Void in
                        check.add(sample: piece.sample, end: 0, left: left, right: right, since: left.count, out: out)
                    }
                }
            }
        }
        // the reader done (or never there): what is left, read here
        if reader != .everyPiece, let tap { _ = tap.latest { check.add($0, out: out) } }
        return Rendered(out: out, status: engine.visualStatus(), eq: engine.debug().eq, check: check,
                        hasQueue: tap != nil)
    }

    @Test(arguments: [VisualSignal.flac, .join])
    func whatPlaysIsTheSameAndTheWindowsAreWhatPlayed(_ signal: VisualSignal) throws {
        let song = noiseAndSweep(seconds: 30, rate: 44_100)
        let url = try #require(flacFile(song, rate: 44_100), "this Mac couldn't write the FLAC: neither signal tested")
        defer { try? FileManager.default.removeItem(at: url) }
        let phones = try rendered(signal, url: url, visual: false)
        let throughout = try rendered(signal, url: url, visual: true, listen: .always, reader: .everyPiece)
        let base = try #require(throughout.check.base)
        let cases: [(name: String, run: Rendered)] = [
            ("the queue made, never listening", try rendered(signal, url: url, visual: true)),
            ("listening throughout, read every piece", throughout),
            ("Listen switched every 2 s, read every piece",
             try rendered(signal, url: url, visual: true, listen: .every(96_000), reader: .everyPiece, base: base)),
            ("listening, nobody reading", try rendered(signal, url: url, visual: true, listen: .always, base: base)),
            ("listening, a slow reader", try rendered(signal, url: url, visual: true, listen: .always, reader: .slow, base: base)),
        ]
        var lines = ["VisualTap, \(signal.rawValue): \(signal.frames) frames x 2; the phones' path (no queue): "
                     + "\(phones.status.source), the EQ \(phones.eq.map { "\($0.mode), \($0.blocks) blocks" } ?? "none"); "
                     + "the output frame of sample time 0: \(base)"]
        #expect(!phones.hasQueue && phones.status.source == .notAsked)
        #expect(phones.out[0].contains { $0 != 0 }, "it plays")
        #expect(phones.eq?.mode == .filtering)
        for (name, run) in cases {
            let difference = firstBitDifference(run.out, phones.out)
            let s = run.status
            lines.append("  \(name): \(difference ?? "the same, bit for bit"); copied \(s.copied), dropped \(s.drops), "
                         + "read \(s.drained), breaks \(s.breaks); \(run.check.windows) windows set against the render, "
                         + "\(run.check.frames) frames, the newest to \(run.check.newest)"
                         + (run.check.problems.isEmpty ? ", every one the render's" : ": \(run.check.problems)")
                         + "; the copy \(inMs(s.copySeconds / Double(max(s.copied + s.drops, 1)))) a block, "
                         + "\(inMs(s.worstSeconds)) at worst; the EQ \(run.eq.map { "\($0.mode), \($0.blocks) blocks" } ?? "none")")
            #expect(difference == nil, "\(signal.rawValue), \(name): \(difference ?? "")")
            #expect(run.hasQueue && s.source == .unit && run.eq?.blocks == phones.eq?.blocks, "\(name)")
            #expect(run.check.problems.isEmpty, "\(signal.rawValue), \(name): \(run.check.problems)")
        }
        print(lines.joined(separator: "\n"))
        let pieces = (signal.frames + 4_095) / 4_096
        let never = cases[0].run.status, all = cases[1].run.status, switched = cases[2].run.status
        let unread = cases[3].run.status, slow = cases[4].run.status
        // never listening: nothing copied, counted or timed
        #expect(never.copied == 0 && never.drops == 0 && never.copySeconds == 0 && cases[0].run.check.windows == 0)
        // throughout, read every piece: every block copied and read, one break (the first), every frame set against it
        #expect(all.copied == pieces && all.drops == 0 && all.drained == pieces && all.breaks == 1)
        #expect(cases[1].run.check.newest == signal.frames && cases[1].run.check.windows == pieces)
        // switched every 2 s: the blocks rendered while on copied, a break each time it came back on
        var on = true, next = 96_000, whileOn = 0, onTimes = 1
        for p in 0..<pieces {
            if p * 4_096 >= next {
                (on, next) = (!on, next + 96_000)
                if on { onTimes += 1 }
            }
            if on { whileOn += 1 }
        }
        #expect(switched.drops == 0 && switched.copied == whileOn && switched.drained == whileOn && switched.breaks == onTimes,
                "\(whileOn) blocks rendered while on, in \(onTimes) runs")
        // nobody reading: the queue's 64 blocks, the rest dropped; the 64 read at the end are the render's
        #expect(unread.copied == 64 && unread.drops == pieces - 64 && unread.drained == 64)
        #expect(cases[3].run.check.windows == 1 && cases[3].run.check.newest == 64 * 4_096)
        // a slow reader: every block copied or dropped, every one copied read, windows set against the render
        #expect(slow.copied + slow.drops == pieces && slow.drained == slow.copied && cases[4].run.check.windows > 0)
    }

    /// The queue is the engine's for its life: a rebuilt engine (a media services reset) has a new unit, handed the same
    /// queue - its blocks go on coming, a break where the new engine's sample times start again.
    @Test func aRebuiltEnginesUnitCopiesIntoTheSameQueue() throws {
        let rate = VisualSignal.rate
        var settings = PlaybackEngine.Settings()
        settings.offline = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: rate, channels: 2, interleaved: false)
        (settings.aheadSeconds, settings.startSeconds, settings.bufferSeconds, settings.changeSettleSeconds) = (60, 0, 0.1, 0)
        settings.visual = true
        let engine = try PlaybackEngine(settings: settings)
        engine.scheduleLag = testScheduleLag
        let tap = try #require(engine.eq?.visual)
        tap.listening = true
        let song = tone(440, rate: rate, seconds: 3, level: 0.25)
        engine.play([memoryTrack(song, rate: rate, key: 0)], from: 0)
        engine.settle()
        var last: [[Float]] = []
        var newest = false
        func piece() throws {
            last = try renderChannels(engine, frames: 4_096)
            _ = tap.latest { (window: SoundWindow) -> Void in
                newest = memcmp(window.left.baseAddress! + window.left.count - 4_096, last[0], 4 * 4_096) == 0
                    && memcmp(window.right.baseAddress! + window.right.count - 4_096, last[1], 4 * 4_096) == 0
            }
        }
        for _ in 0..<6 { try piece() }
        let before = tap.status()
        engine.rebuild()
        engine.settle()
        for _ in 0..<6 { try piece() }
        let after = tap.status()
        print("VisualTap, a rebuilt engine: before it \(before.copied) copied, \(before.breaks) break; after it "
              + "\(after.copied) copied, \(after.breaks) breaks, the newest block read the render's: \(newest)")
        #expect(engine.eq?.visual === tap)
        #expect(before.copied == 6 && after.copied == 12 && after.drops == 0 && after.breaks == 2)
        #expect(newest && last[0].contains { $0 != 0 }, "it plays on, and is copied, after the rebuild")
    }
}
#endif
