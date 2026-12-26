import Foundation
import Testing
@testable import DeadwaxCore

/// The Apple TV's Now Playing (notes/ios.md "The Apple TV, T2"): the presses that move through the song, and going quiet.
@Suite struct TVNowTests {
    private func pressed(_ move: inout TVMove, _ forward: Bool, times: Int = 1, entry: Int? = 7, at position: Double = 60,
                         length: Double = 240) {
        for _ in 0..<times { move.pressed(forward: forward, entry: entry, position: position, length: length) }
    }

    /// The song plays on while the presses come: each adds to where the last one got to, never to where the song now is.
    @Test func aRunOfPressesIsOneSeek() {
        var move = TVMove()
        #expect(move.shown(entry: 7) == nil && move.landed(entry: 7) == nil)
        pressed(&move, true)
        #expect(move.shown(entry: 7) == 70)
        pressed(&move, true, times: 2, at: 61)
        #expect(move.shown(entry: 7) == 90 && move.presses == 3)
        pressed(&move, false, at: 62)
        #expect(move.shown(entry: 7) == 80)
        #expect(move.landed(entry: 7) == 80)
        #expect(move.landed(entry: 7) == nil && move.shown(entry: 7) == nil, "once")
        //? and the next run is from where the song is then
        pressed(&move, false, at: 85)
        #expect(move.landed(entry: 7) == 75)
    }

    @Test func itStaysInsideTheSong() {
        var move = TVMove()
        pressed(&move, false, times: 3, at: 12)
        #expect(move.shown(entry: 7) == 0)
        pressed(&move, true, times: 40, at: 12)
        #expect(move.landed(entry: 7) == 239)
        //? in the last second right stays where it is, and a song shorter than the room goes nowhere under nought
        pressed(&move, true, at: 239.6)
        #expect(move.landed(entry: 7) == 239.6)
        pressed(&move, true, at: 0, length: 0.5)
        #expect(move.landed(entry: 7) == 0)
        pressed(&move, true, at: 400)
        #expect(move.landed(entry: 7) == 240, "a reading past the length is the end")
    }

    @Test func nothingToMoveThroughMovesNothing() {
        var move = TVMove()
        pressed(&move, true, length: 0)
        pressed(&move, true, entry: nil)
        #expect(move == TVMove())
    }

    /// The song changed before the sound followed: the presses were that song's.
    @Test func anotherSongDropsThem() {
        var move = TVMove()
        pressed(&move, true)
        #expect(move.shown(entry: 8) == nil && move.shown(entry: nil) == nil)
        #expect(move.landed(entry: 8) == nil && move.landed(entry: 7) == nil)
        pressed(&move, true)
        pressed(&move, true, entry: 8, at: 3)
        #expect(move.shown(entry: 8) == 13, "a press in the next song starts from there")
    }

    /// Held down it goes on by itself, whether or not tvOS sends presses of its own meanwhile.
    @Test func heldDownItGoesOnAtItsOwnPace() {
        var move = TVMove()
        move.heldOn(entry: 7, position: 60, length: 240)
        #expect(move == TVMove(), "not held")
        pressed(&move, true)
        move.holding(true)
        pressed(&move, true, times: 5)
        #expect(move.shown(entry: 7) == 70)
        move.heldOn(entry: 7, position: 60, length: 240)
        move.heldOn(entry: 7, position: 60, length: 240)
        #expect(move.shown(entry: 7) == 90 && move.presses == 3)
        move.holding(nil)
        move.heldOn(entry: 7, position: 60, length: 240)
        #expect(move.shown(entry: 7) == 90)
        pressed(&move, false)
        #expect(move.landed(entry: 7) == 80)
        //? a hold's first step and those after it come before the sound would follow
        #expect(TVMove.hold < TVMove.settle && TVMove.again < TVMove.settle)
    }

    /// Held on past the song's end: the next song isn't moved through until the arrow is let go and pressed again.
    @Test func aPressHeldStaysInItsSong() {
        var move = TVMove()
        pressed(&move, true, at: 225)
        move.holding(true)
        move.heldOn(entry: 7, position: 225, length: 240)
        #expect(move.shown(entry: 7) == 239)
        for _ in 0..<5 { move.heldOn(entry: 8, position: 0, length: 200) }
        #expect(move.shown(entry: 8) == nil && move.landed(entry: 8) == nil && move.held == true)
        pressed(&move, true, entry: 8, at: 2)
        #expect(move.landed(entry: 8) == nil, "nor by tvOS's repeats of it")
        move.holding(nil)
        pressed(&move, true, entry: 8, at: 2)
        #expect(move.landed(entry: 8) == 12)
        //? a hold heard with no press before it takes the song it finds
        move.holding(false)
        move.heldOn(entry: 8, position: 50, length: 200)
        move.heldOn(entry: 9, position: 0, length: 200)
        #expect(move.shown(entry: 8) == 40)
    }

    @Test func leftAloneItGoesQuietWhileASongPlays() {
        #expect(TVQuiet.after == 10)
        var quiet = TVQuiet()
        #expect(!quiet.on)
        quiet.waited(playing: false)
        #expect(!quiet.on, "never paused")
        quiet.waited(playing: true)
        #expect(quiet.on)
        let before = quiet.presses
        quiet.pressed()
        #expect(!quiet.on && quiet.presses == before + 1, "and the wait begins again")
        quiet.waited(playing: true)
        quiet.stopped()
        #expect(!quiet.on && quiet.presses == before + 1)
    }

    // MARK: lyrics (T3)

    /// Two verses, a break of 8 s between them, one of 2 s after a line, and a break at the end.
    private static let song = [LyricLine(time: 0, text: ""), LyricLine(time: 6, text: "one"), LyricLine(time: 9, text: "two"),
                               LyricLine(time: 12, text: ""), LyricLine(time: 20, text: "three"), LyricLine(time: 20, text: "three too"),
                               LyricLine(time: 24, text: ""), LyricLine(time: 26, text: "four"), LyricLine(time: 30, text: "")]

    private func lit(_ at: Double) -> Lit { Lyrics.litAt(Self.song, at: at) }

    @Test func theRemoteEntersTheLinesOnTheOneBeingSung() {
        #expect(Lyrics.entered(Self.song, .unlit) == 1, "before any is lit, the first")
        #expect(Lyrics.entered(Self.song, lit(1)) == 1, "in the intro, the first")
        #expect(Lyrics.entered(Self.song, lit(10)) == 2)
        #expect(Lyrics.entered(Self.song, lit(13)) == 4, "in a break, the next one sung")
        #expect(Lyrics.entered(Self.song, lit(21)) == 4, "of two sung at once, the first")
        #expect(Lyrics.entered(Self.song, lit(99)) == 7, "after the last, the last")
        #expect(Lyrics.entered([], .unlit) == nil && Lyrics.entered([LyricLine(time: 0, text: "")], .unlit) == nil)
    }

    @Test func quietShowsTheLineBeingSungWithTheOneBeforeAndTwoAfter() {
        let quiet = { (at: Double) in Lyrics.quiet(Self.song, self.lit(at)) }
        #expect(quiet(1) == QuietLyrics(before: nil, now: [], dots: 1, after: ["one", "two"]), "an intro is a gap")
        #expect(quiet(7) == QuietLyrics(before: nil, now: ["one"], dots: 0, after: ["two", "three"]))
        #expect(quiet(10) == QuietLyrics(before: "one", now: ["two"], dots: 0, after: ["three", "three too"]), "breaks passed over")
        #expect(quiet(19) == QuietLyrics(before: "two", now: [], dots: 3, after: ["three", "three too"]))
        #expect(quiet(21) == QuietLyrics(before: "two", now: ["three", "three too"], dots: 0, after: ["four"]))
        #expect(quiet(25) == QuietLyrics(before: "three too", now: [], dots: 0, after: ["four"]), "too short a break for the dots")
        #expect(quiet(31) == QuietLyrics(before: "four", now: [], dots: 0, after: []))
        #expect(Lyrics.quiet(Self.song, .unlit) == nil && Lyrics.quiet([], Lit(range: LitRange(first: 0, last: 0), dots: 0)) == nil)
        #expect(Lyrics.quiet([LyricLine(time: 0, text: "one")], lit(21)) == nil, "lit in the song before, for a moment")
    }
}
