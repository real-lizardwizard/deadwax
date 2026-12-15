import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizers' listening, Core's half (notes/ios.md "Mac visualizers, V1 step 1"): the window's break rule and
/// the tap's Debug rows. The tap itself is DeadwaxAudio's (VisualTapRealTimeTests).
@Suite struct SoundWindowTests {
    @Test func aBreakIsAnInstallANewRateOrASampleTimeNotFollowingOn() {
        // the first chunk since an install
        #expect(SoundWindow.breaks(first: true, rate: 48_000, lastRate: 48_000, sample: 4_800, expected: 4_800))
        // following on
        #expect(!SoundWindow.breaks(first: false, rate: 48_000, lastRate: 48_000, sample: 4_800, expected: 4_800))
        // another rate (a new route), even following on
        #expect(SoundWindow.breaks(first: false, rate: 44_100, lastRate: 48_000, sample: 4_800, expected: 4_800))
        // a sample time that doesn't follow on: a stop and a start, or a chunk lost
        #expect(SoundWindow.breaks(first: false, rate: 48_000, lastRate: 48_000, sample: 0, expected: 4_800))
        #expect(SoundWindow.breaks(first: false, rate: 48_000, lastRate: 48_000, sample: 9_600, expected: 4_800))
        // no sample time from the framework: taken as following on
        #expect(!SoundWindow.breaks(first: false, rate: 48_000, lastRate: 48_000, sample: nil, expected: 4_800))
        #expect(!SoundWindow.breaks(first: false, rate: 48_000, lastRate: 48_000, sample: 0, expected: nil))
    }

    @Test func theWindowHoldsWhatItIsGiven() {
        let frames: [Float] = [0.25, -0.5, 1]
        frames.withUnsafeBufferPointer { (left: UnsafeBufferPointer<Float>) -> Void in
            let window = SoundWindow(rate: 48_000, left: left, right: left, end: 9_600, since: 2, renderSample: 9_600,
                                     renderHost: 123, received: 456)
            #expect(Array(window.left) == frames && Array(window.right) == frames)
            #expect(window.rate == 48_000 && window.end == 9_600 && window.since == 2)
            #expect(window.renderSample == 9_600 && window.renderHost == 123 && window.received == 456)
        }
    }

    @Test func debugsRows() {
        var s = VisualTapStatus()
        #expect(s.installed == .off && s.chunks == 0)
        #expect(VisualTapWords.rows(s) == [
            InfoRow(label: "Tap", value: "Off", note: "asked 0 frames a chunk"),
            InfoRow(label: "Rate", value: "Nothing yet"),
            InfoRow(label: "Chunk", value: "Nothing yet", note: "largest 0, chunks 0, frames 0"),
            InfoRow(label: "Windows", value: "0", note: "unread 0, breaks 0"),
            InfoRow(label: "Thread", value: "Nothing yet"),
        ])
        s.installed = .on
        (s.asked, s.lastChunk, s.largestChunk, s.chunks, s.frames) = (4_800, 4_800, 9_600, 12, 62_400)
        (s.windows, s.unread, s.breaks, s.rate, s.channels, s.qos) = (12, 9, 1, 48_000, 2, 0x21)
        #expect(VisualTapWords.rows(s) == [
            InfoRow(label: "Tap", value: "On", note: "asked 4800 frames a chunk"),
            InfoRow(label: "Rate", value: "48000 Hz, 2 channels"),
            InfoRow(label: "Chunk", value: "4800 frames (100.0 ms)", note: "largest 9600, chunks 12, frames 62400"),
            InfoRow(label: "Windows", value: "12", note: "unread 9, breaks 1"),
            InfoRow(label: "Thread", value: "Its own, user-interactive"),
        ])
        s.qos = 0x19
        #expect(VisualTapWords.rows(s)[4].value == "Its own, user-initiated")
        s.qos = 7
        #expect(VisualTapWords.rows(s)[4].value == "Its own, QoS 7")
        s.onMain = true
        #expect(VisualTapWords.rows(s)[4].value == "The main thread")
        for (installed, said) in [(VisualTapStatus.Installed.notInThisEngine, "Not this engine's node"), (.noOutput, "No output")] {
            s.installed = installed
            #expect(VisualTapWords.rows(s)[0].value == said)
        }
    }
}

extension SoundWindowTests {
    /// The install's guard: a tap goes on only a node of the engine given whose output has a rate and a channel (a Mac
    /// with no output device answers 0 Hz) - anything else risks an exception Swift can't catch, so nothing is installed.
    @Test func theInstallsGuard() {
        #expect(VisualTapStatus.install(attached: true, rate: 48_000, channels: 2) == .on)
        #expect(VisualTapStatus.install(attached: true, rate: 192_000, channels: 1) == .on)
        #expect(VisualTapStatus.install(attached: true, rate: 0, channels: 2) == .noOutput)
        #expect(VisualTapStatus.install(attached: true, rate: .nan, channels: 2) == .noOutput)
        #expect(VisualTapStatus.install(attached: true, rate: -48_000, channels: 2) == .noOutput)
        #expect(VisualTapStatus.install(attached: true, rate: 48_000, channels: 0) == .noOutput)
        #expect(VisualTapStatus.install(attached: false, rate: 48_000, channels: 2) == .notInThisEngine)
        #expect(VisualTapStatus.install(attached: false, rate: 0, channels: 0) == .notInThisEngine)
    }
}
