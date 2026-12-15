import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizers' listening, Core's half (notes/ios.md "Mac visualizers, V1: the copy inside the EQ (15 Dec)"): the
/// window's break rule and peak, and Debug's Visualizer rows. The copy and the reader are DeadwaxAudio's
/// (VisualTapRenderTests, VisualTapRealTimeTests).
@Suite struct SoundWindowTests {
    @Test func aBreakIsTheFirstANewRateOrASampleTimeNotFollowingOn() {
        // the first block
        #expect(SoundWindow.breaks(first: true, rate: 48_000, lastRate: 48_000, sample: 4_800, expected: 4_800))
        // following on
        #expect(!SoundWindow.breaks(first: false, rate: 48_000, lastRate: 48_000, sample: 4_800, expected: 4_800))
        // another rate (a new route), even following on
        #expect(SoundWindow.breaks(first: false, rate: 44_100, lastRate: 48_000, sample: 4_800, expected: 4_800))
        // a sample time that doesn't follow on: a block dropped, Listen off and on, a stop and a start
        #expect(SoundWindow.breaks(first: false, rate: 48_000, lastRate: 48_000, sample: 0, expected: 4_800))
        #expect(SoundWindow.breaks(first: false, rate: 48_000, lastRate: 48_000, sample: 9_600, expected: 4_800))
        // no sample time from the framework: taken as following on
        #expect(!SoundWindow.breaks(first: false, rate: 48_000, lastRate: 48_000, sample: nil, expected: 4_800))
        #expect(!SoundWindow.breaks(first: false, rate: 48_000, lastRate: 48_000, sample: 0, expected: nil))
    }

    @Test func theWindowHoldsWhatItIsGivenAndItsPeakIsAfterTheBreak() {
        let left: [Float] = [0.9, -0.5, 0.25, -0.125], right: [Float] = [0, 0.75, -0.0625, 0.03125]
        left.withUnsafeBufferPointer { (l: UnsafeBufferPointer<Float>) -> Void in
            right.withUnsafeBufferPointer { (r: UnsafeBufferPointer<Float>) -> Void in
                let window = SoundWindow(rate: 48_000, left: l, right: r, end: 9_600, since: 3, renderSample: 9_600,
                                         renderHost: 123, received: 456)
                #expect(Array(window.left) == left && Array(window.right) == right)
                #expect(window.rate == 48_000 && window.end == 9_600 && window.since == 3)
                #expect(window.renderSample == 9_600 && window.renderHost == 123 && window.received == 456)
                // the newest frames, either channel, never before the break (the 0.9 is before it)
                #expect(window.peak(frames: 2) == 0.25 && window.peak(frames: 3) == 0.75 && window.peak(frames: 10) == 0.75)
                #expect(window.peak(frames: 0) == 0)
                let none = SoundWindow(rate: 48_000, left: l, right: r, end: 4, since: 0, renderSample: nil, renderHost: nil,
                                       received: 0)
                #expect(none.peak(frames: 4) == 0)
            }
        }
    }

    @Test func debugsRows() {
        #expect(VisualTapWords.said(nil) == [InfoRow(label: "Sound", value: "Nothing has played yet")])
        #expect(VisualTapWords.counts(nil).isEmpty)
        for (source, said) in [(VisualTapStatus.Source.notAsked, "None: this device doesn't listen"),
                               (.noEQ, "None: the engine has no EQ to copy from"),
                               (.unitOut("this output has 10 channels, and the EQ takes at most 8"),
                                "None: the EQ's unit isn't in the graph (this output has 10 channels, and the EQ takes at most 8)")] {
            let s = VisualTapStatus(source: source)
            #expect(VisualTapWords.said(s) == [InfoRow(label: "Sound", value: said)])
            #expect(VisualTapWords.counts(s).isEmpty)
        }
        var s = VisualTapStatus(source: .unit)
        #expect(VisualTapWords.said(s) == [InfoRow(label: "Sound", value: "The EQ's unit, as it plays"),
                                           InfoRow(label: "Listening", value: "Off")])
        #expect(VisualTapWords.counts(s) == [
            InfoRow(label: "Copied", value: "0 blocks", note: "read 0, breaks 0"),
            InfoRow(label: "Dropped", value: "0", note: "the queue full, or a block larger than a slot"),
            InfoRow(label: "Copy", value: "Nothing yet"),
            InfoRow(label: "Rate", value: "Nothing yet"),
        ])
        s.listening = true
        (s.copied, s.drops, s.copySeconds, s.worstSeconds) = (1_000, 24, 0.000_512, 0.000_004_3)
        (s.drained, s.breaks, s.rate, s.channels) = (990, 3, 48_000, 2)
        #expect(VisualTapWords.said(s)[1] == InfoRow(label: "Listening", value: "On"))
        #expect(VisualTapWords.counts(s) == [
            InfoRow(label: "Copied", value: "1000 blocks", note: "read 990, breaks 3"),
            InfoRow(label: "Dropped", value: "24", note: "the queue full, or a block larger than a slot"),
            InfoRow(label: "Copy", value: "0.0005 ms a block, 0.0043 ms at worst"),
            InfoRow(label: "Rate", value: "48000 Hz, 2 channels"),
        ])
    }

    @Test func level() {
        #expect(VisualTapWords.level(nil, fresh: false) == "Nothing yet")
        #expect(VisualTapWords.level(0.5, fresh: false) == "Nothing new")
        #expect(VisualTapWords.level(0.5, fresh: true) == "-6.0 dBFS")
        #expect(VisualTapWords.level(1, fresh: true) == "0.0 dBFS")
        #expect(VisualTapWords.level(0, fresh: true) == "Silent")
    }
}
