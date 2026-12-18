import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac visualizer when it can't draw, and in full screen, V4c (notes/ios.md "Mac visualizers, V4c: when it can't
/// draw, and full screen"): only sound past the tap's end as the frame first saw it is drawn; the Spectrum and the Wave
/// pressed in a pause take the last sound heard, at full ease, the Wave's held peak and the Spectrum's reference kept;
/// the other three as they were left, or blank; the words when the sound isn't the EQ's unit's; the drawing opened on
/// with Reduce Motion; and when the bars go in full screen.
@Suite struct VisualCoverTests {
    static let wave = VisualFrame.Shown.wave(prototypeSpan: false, twoLines: false)
    static let all: [VisualFrame.Shown] = [.spectrum, wave, .spectrograph, .mandala, .burst]

    /// `tap` read to each of `ends`, `shown` shown, at 60 frames a second.
    static func read(_ frame: VisualFrame, _ tap: MadeTap, _ ends: [Int], _ shown: VisualFrame.Shown) {
        for end in ends { tap.window(to: end) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: shown) } }
    }

    /// Opened in a pause on a window an earlier listening filled (loud noise): nothing is read or drawn, nothing moves,
    /// each drawing blank, for as long as nothing new comes. Then the music plays - here silence, after a break (Listen
    /// off and on): drawn from its next block, and never the old song: the zeros before the break.
    @Test func onlySoundPastTheOpenIsDrawn() throws {
        var tap = MadeTap(MadeSignals.noise(48_000, seed: 21, amplitude: 0.5) + [Float](repeating: 0, count: 24_000), rate: 48_000)
        tap.breaks = [48_000]
        for shown in Self.all {
            let frame = VisualFrame()
            var remade = 0
            for _ in 0..<60 {
                tap.window(to: 48_000) { frame.read($0, shows: 0, dt: 1.0 / 60, shown: shown) }
                remade += frame.mandala.remakes + frame.burst.remakes
            }
            frame.read(nil, shows: 0, dt: 1.0 / 60, shown: shown)
            #expect(!frame.begun && frame.blank(shown) && frame.reader.hops == 0, "\(shown)")
            #expect(frame.bars == nil && frame.trace == nil && frame.columns == nil && frame.rows == nil && frame.line == nil, "\(shown)")
            #expect(remade == 0, "\(shown): moved with no sound")
            Self.read(frame, tap, Array(stride(from: 48_800, through: 52_000, by: 800)), shown)
            #expect(frame.begun && !frame.blank(shown), "\(shown)")
            if shown == .spectrum { #expect(try #require(frame.bars).now.max()! < 0.01) }
            if shown == Self.wave { #expect(try #require(frame.trace).line(0).map(abs).max()! < 0.01) }
        }
        // a new tap (a new engine's: its end starts again) is new sound too
        let frame = VisualFrame(), other = MadeTap(MadeSignals.noise(4_800, seed: 22, amplitude: 0.5), rate: 48_000)
        Self.read(frame, tap, [48_000], .spectrum)
        Self.read(frame, other, [4_800], .spectrum)
        #expect(frame.begun && frame.bars != nil)
    }

    /// (App Design's ruling) Opened on a window full of loud sound, then one block of silence with no break - a listening
    /// whose sample times follow on: at the first frame drawn, the Wave's line is flat and the Spectrum's levels empty.
    @Test func theFirstFrameDrawnHasNothingFromBeforeTheOpen() throws {
        let tap = MadeTap(MadeSignals.noise(48_000, seed: 25, amplitude: 0.5) + [Float](repeating: 0, count: 800), rate: 48_000)
        for shown in [VisualFrame.Shown.spectrum, Self.wave] {
            let frame = VisualFrame()
            Self.read(frame, tap, [48_000, 48_800], shown)
            let bars = frame.bars?.now.max() ?? 1, line = frame.trace?.line(0).map(abs).max() ?? 1
            #expect(frame.begun && (shown == .spectrum ? bars : line) < 0.01, "\(shown): \(bars), \(line)")
        }
    }

    /// The Spectrum, never shown, pressed in a pause after the Wave: the last sound at once - before V4c, nothing drawn
    /// until the music played. Then it holds.
    @Test func theSpectrumPressedInAPauseTakesTheLastSound() throws {
        let frame = VisualFrame(), tap = VisualOptionsTests.play(frame, Self.wave, hold: 30)
        #expect(frame.bars == nil)
        Self.read(frame, tap, [48_000], .spectrum)
        let bars = try #require(frame.bars)
        #expect(bars.now.count == 112 && bars.now.max()! > 0.3 && bars.cap == bars.now, "\(bars.now.max()!)")
        Self.read(frame, tap, [Int](repeating: 48_000, count: 30), .spectrum)
        #expect(frame.bars?.now == bars.now && frame.bars?.cap == bars.cap && frame.bars?.ref == bars.ref)
    }

    /// The Spectrum shown before, pressed again in a pause: the last sound heard (here a quarter second of silence, its
    /// Decay at 1 s still showing the noise), not what it showed when left - under its reference as it was.
    @Test func theSpectrumShowsTheLastSoundNotAsLeft() throws {
        let frame = VisualFrame(), tap = MadeTap(MadeSignals.noise(48_000, seed: 23, amplitude: 0.5) + [Float](repeating: 0, count: 12_000), rate: 48_000)
        frame.options.spectrumDecay = 100
        Self.read(frame, tap, Array(stride(from: 800, through: 60_000, by: 800)) + [Int](repeating: 60_000, count: 30), .spectrum)
        let left = try #require(frame.bars)
        #expect(left.now.max()! > 0.2, "as left: \(left.now.max()!)")
        Self.read(frame, tap, [60_000], Self.wave)
        Self.read(frame, tap, [60_000], .spectrum)
        let now = try #require(frame.bars)
        #expect(now.now.max()! < 0.01 && now.cap == now.now && now.ref == left.ref, "\(now.now.max()!), ref \(now.ref) was \(left.ref)")
    }

    /// The Wave pressed in a pause: never shown, the last sound at once (its own peak); shown before, the last sound
    /// (silence here) - not the line as left - with its held peak, so a quiet song comes back as high (V4b's peak rule).
    @Test func theWavePressedInAPauseTakesTheLastSound() throws {
        let first = VisualFrame(), tap = VisualOptionsTests.play(first, .spectrum, hold: 30)
        Self.read(first, tap, [48_000], Self.wave)
        #expect(try #require(first.trace).line(0).map(abs).max()! > 0.2)

        let again = VisualFrame(), ended = MadeTap(MadeSignals.noise(48_000, seed: 24, amplitude: 0.5) + [Float](repeating: 0, count: 24_000), rate: 48_000)
        Self.read(again, ended, Array(stride(from: 800, through: 48_000, by: 800)), Self.wave)
        let trace = try #require(again.trace)
        #expect(trace.line(0).map(abs).max()! > 0.2)
        Self.read(again, ended, Array(stride(from: 48_800, through: 72_000, by: 800)) + [Int](repeating: 72_000, count: 30), .spectrum)
        #expect(trace.line(0).map(abs).max()! > 0.2, "as left")
        Self.read(again, ended, [72_000], Self.wave)
        #expect(again.trace === trace && trace.line(0).map(abs).max()! < 0.01)

        let quiet = VisualFrame()
        let soft = VisualOptionsTests.play(quiet, Self.wave, hold: 30, seconds: 3, amplitude: 0.05)
        let high = try #require(quiet.trace).line(0).map(abs).max()!
        Self.read(quiet, soft, [3 * 48_000], .spectrum)
        Self.read(quiet, soft, [3 * 48_000], Self.wave)
        let now = try #require(quiet.trace).line(0).map(abs).max()!
        #expect(high > 0.5 && abs(now / high - 1) < 0.05, "\(now) against \(high)")
    }

    /// The Spectrograph, the Mandala and the Burst pressed in a pause: blank if they never drew - nothing made, nothing
    /// moving - and as they were left if they did.
    @Test func theOtherThreeAsLeftOrBlank() throws {
        let frame = VisualFrame(), tap = VisualOptionsTests.play(frame, .spectrum, hold: 30)
        for shown in [VisualFrame.Shown.spectrograph, .mandala, .burst] {
            Self.read(frame, tap, [48_000, 48_000], shown)
            #expect(frame.begun && frame.blank(shown) && frame.mandala.remakes == 0 && frame.burst.remakes == 0, "\(shown)")
        }
        #expect(frame.columns == nil && frame.rows == nil && frame.line == nil && !frame.blank(.spectrum) && !frame.blank(Self.wave))
        let drew = VisualFrame(), played = VisualOptionsTests.play(drew, .spectrograph, hold: 30)
        let head = try #require(drew.columns).head
        Self.read(drew, played, [48_000], .spectrum)
        Self.read(drew, played, [48_000, 48_000], .spectrograph)
        #expect(!drew.blank(.spectrograph) && drew.columns?.head == head && drew.columns?.added == 0)
    }

    /// No sound to read: the words when the sound isn't the EQ's unit's, whatever the reason (Debug's) - none for the
    /// unit or before an engine is made.
    @Test func theWordsWhenItCantHear() {
        let words = "The visualizer can't hear this output. Choose another output to see it draw."
        #expect(VisualTapWords.cantHear(nil) == nil && VisualTapWords.cantHear(VisualTapStatus(source: .unit)) == nil)
        for source in [VisualTapStatus.Source.noEQ, .unitOut("more than 8 channels"), .notAsked] {
            #expect(VisualTapWords.cantHear(VisualTapStatus(source: source)) == words)
        }
        #expect(VisualTapWords.waits == "It draws when the music plays.")
    }

    /// Reduce Motion: the button's never opens on the Mandala or the Burst by itself - the Spectrum - and the others as kept.
    @Test func reduceMotionOpensOnTheSpectrum() {
        #expect((-1...6).map { VisualCover.opening($0, reduceMotion: false) } == [0, 0, 1, 2, 3, 4, 4, 4])
        #expect((-1...6).map { VisualCover.opening($0, reduceMotion: true) } == [0, 0, 1, 2, 0, 0, 0, 0])
    }

    /// The bars go only in full screen, deadwax in front, playing, the pointer at rest over the picture 3 s - and stay for
    /// the row, a held slider, a sheet, VoiceOver, or the pointer off the picture.
    @Test func whenTheBarsGo() {
        func bare(full: Bool = true, front: Bool = true, playing: Bool = true, rested: Double? = 3, options: Bool = false,
                  holding: Bool = false, sheet: Bool = false, voiceOver: Bool = false) -> Bool {
            VisualCover.bare(fullScreen: full, inFront: front, playing: playing, rested: rested, options: options, holding: holding,
                             sheet: sheet, voiceOver: voiceOver)
        }
        #expect(bare() && bare(rested: 60) && VisualCover.rest == 3)
        #expect(!bare(full: false) && !bare(front: false) && !bare(playing: false) && !bare(rested: 2.99) && !bare(rested: nil))
        #expect(!bare(options: true) && !bare(holding: true) && !bare(sheet: true) && !bare(voiceOver: true))
    }
}
