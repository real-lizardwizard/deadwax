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
}
#endif
