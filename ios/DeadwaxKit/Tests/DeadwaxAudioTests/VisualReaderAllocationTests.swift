#if canImport(AVFAudio)
import CAllocHook
import DeadwaxCore
import Foundation
import Testing

/// The Mac visualizers' reading, V2a (notes/ios.md "Mac visualizers, V2a: the reading (15 Dec)"): Core's VisualReader
/// allocates nothing per read after its first at a rate - counted by CAllocHook on this thread, here because Core's own
/// tests can't reach the hook (it is this target's). Bounded in the release build; a debug build prints its count.
@Suite struct VisualReaderAllocationTests {
    @Test(arguments: [48_000.0, 192_000])
    func aReadAllocatesNothingAfterTheFirstAtARate(rate: Double) {
        // 12 s of a click each half second (5 ms of the LCG's noise), on both channels
        let frames = Int(rate * 12), half = Int(rate / 2), click = Int(rate / 200)
        var s: UInt32 = 1
        let sound = (0..<frames).map { (i: Int) -> Float in
            s = s &* 1_664_525 &+ 1_013_904_223
            return i % half < click ? Float(Double(s) / 2_147_483_648 - 1) * 0.8 : 0
        }
        let reader = VisualReader()
        func read(to end: Int) -> VisualReading {
            sound.withUnsafeBufferPointer { (all: UnsafeBufferPointer<Float>) -> VisualReading in
                let n = min(end, 65_536), w = UnsafeBufferPointer(rebasing: all[end - n..<end])
                return reader.read(SoundWindow(rate: rate, left: w, right: w, end: Int64(end), since: n, renderSample: nil,
                                               renderHost: nil, received: 0))
            }
        }
        _ = read(to: Int(rate))   // the first read makes the plans
        var last = VisualReading(), reads = 0
        let counted = allocations { (_: (() -> Void) -> Void) -> Void in
            for end in stride(from: Int(rate) + Int(rate / 60), through: frames, by: Int(rate / 60)) {
                last = read(to: end)
                reads += 1
            }
        }
        print("Visual reader allocations at \(Int(rate)) Hz: \(reads) reads of a 60th of a second, "
              + "\(counted.map { "\($0.made) allocations and \($0.freed) frees" } ?? "not counted"); "
              + "\(last.bpm) BPM, locked \(last.locked)")
        #expect(last.locked && abs(last.bpm / 120 - 1) < 0.01, "the reads found the tempo, so the finder ran too")
        #if !DEBUG
        if let counted {
            #expect(counted.made == 0 && counted.freed == 0, "the reads allocated \(counted.made), freed \(counted.freed)")
        }
        #endif
    }

    /// (V3a, notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)") A drawing's frame - the heard placement,
    /// the reader, the Spectrum's FFTs and levels, the Wave's line and trail, (V3b) the Spectrograph's column, (V3c) the
    /// Mandala's rows and motion or (V3d) the Burst's line and motion - allocates nothing after its first. (V4b's fix
    /// round) Each drawing at its defaults and again with its options away from them, every Colour but Cover's among
    /// them - Bars at 256 and Smooth at 8, By Sound, Linear and Fast, the Mandala's and the Burst's three palettes - over
    /// a click each half second beside the tone, so the beat moves the Mandala's stamps (palRGB's colours) and the Burst.
    @Test(arguments: [48_000.0, 192_000])
    func aFrameAllocatesNothingAfterTheFirst(rate: Double) {
        let frames = Int(rate * 6), step = Int(rate / 60), half = Int(rate / 2), click = Int(rate / 200)
        let sound = (0..<frames).map { (i: Int) -> Float in
            let tone: Double = 0.4 * sin(2 * Double.pi * 110 * Double(i) / rate)
            let tick: Double = i % half < click ? 0.5 * sin(Double(i) * 1.7) : 0
            return Float(tone + tick)
        }
        var o: [VisualOptions] = Array(repeating: VisualOptions(), count: 9)
        (o[1].bars, o[1].detail, o[1].spectrumDecay, o[1].spectrumColour, o[1].peaks) = (true, 256, 0, .rainbow, false)
        (o[2].detail, o[2].spectrumDecay, o[2].spectrumColour) = (8, 100, .ember)
        (o[3].waveColour, o[3].waveDecay, o[4].waveColour, o[4].waveDecay) = (.bySound, 100, .purple, 0)
        (o[5].linear, o[5].speed, o[5].ramp, o[6].mandalaColour, o[6].burstColour) = (true, 180, .ice, .rainbow, .ember)
        (o[7].mandalaColour, o[7].burstColour, o[8].mandalaColour, o[8].burstColour) = (.purple, .rainbow, .ember, .purple)
        let wave = VisualFrame.Shown.wave(prototypeSpan: false, twoLines: true)
        let cases: [(VisualFrame.Shown, VisualOptions)] = [(.spectrum, o[0]), (wave, o[0]), (.spectrograph, o[0]), (.mandala, o[0]),
            (.burst, o[0]), (.spectrum, o[1]), (.spectrum, o[2]), (wave, o[3]), (.wave(prototypeSpan: false, twoLines: false), o[4]),
            (.spectrograph, o[5]), (.mandala, o[6]), (.mandala, o[7]), (.mandala, o[8]), (.burst, o[6]), (.burst, o[7]), (.burst, o[8])]
        for each in cases {
            let shown = each.0, frame = VisualFrame()
            frame.options = each.1
            func read(to end: Int) {
                sound.withUnsafeBufferPointer { (all: UnsafeBufferPointer<Float>) -> Void in
                    let n = min(end, 65_536), w = UnsafeBufferPointer(rebasing: all[end - n..<end])
                    frame.read(SoundWindow(rate: rate, left: w, right: w, end: Int64(end), since: n, renderSample: nil,
                                           renderHost: UInt64(end) * 20_000, received: 0),
                               shows: UInt64(end) * 20_000, dt: 1.0 / 60, shown: shown)
                }
            }
            read(to: Int(rate) - step)   // (V4c) the frame's first window marks where sound past it begins
            read(to: Int(rate))   // the first frame with sound makes the feeds
            let counted = allocations { (_: (() -> Void) -> Void) -> Void in
                for end in stride(from: Int(rate) + step, through: frames, by: step) { read(to: end) }
            }
            let asked = each.1 == VisualOptions() ? "the defaults" : "options \(String(decoding: each.1.data, as: UTF8.self))"
            print("Visual frame allocations at \(Int(rate)) Hz, \(shown), \(asked): "
                  + "\(counted.map { "\($0.made) allocations and \($0.freed) frees" } ?? "not counted")")
            #if !DEBUG
            if let counted {
                #expect(counted.made == 0 && counted.freed == 0, "\(shown), \(asked): the frames allocated \(counted.made), freed \(counted.freed)")
            }
            #endif
        }
    }
}
#endif
