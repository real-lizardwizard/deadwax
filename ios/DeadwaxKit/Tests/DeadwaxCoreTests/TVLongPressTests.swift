import Foundation
import Testing
@testable import DeadwaxCore

/// The remote's Select held down on a row or a tile (T6): when its choices open, that the press then does nothing else, what they
/// are, and where they are drawn.
@Suite struct TVLongPressTests {
    // MARK: the hold

    /// What tvOS tells of a press, in order, and what the button and its choices make of it: `presses` counts the times it does what
    /// it did before there were choices.
    private struct Remote {
        var hold = TVHold()
        var presses = 0

        mutating func down() { hold.press(true) }
        mutating func up() { hold.press(false) }
        mutating func action() { if hold.acts() { presses += 1 } }
        /// Whether half a second of it opens them.
        mutating func waits() -> Bool { hold.held() }
        mutating func opens() { #expect(waits()) }
    }

    @Test func aShortPressIsThePressItWas() {
        //? let go, then the action: and tvOS saying the action first
        for actionFirst in [false, true] {
            var remote = Remote()
            remote.down()
            if actionFirst { remote.action() }
            remote.up()
            if !actionFirst { remote.action() }
            let late = remote.waits()
            #expect(remote.presses == 1 && !late && !remote.hold.open && !remote.hold.takes)
        }
    }

    @Test func heldItOpensAndLettingGoGivesTheChoicesTheRemote() {
        #expect(TVHold.time == 0.5)
        var remote = Remote()
        remote.down()
        #expect(!remote.hold.open)
        remote.opens()
        #expect(remote.hold.open && !remote.hold.takes, "still down: let go on them, it would press the first")
        let twice = remote.waits()
        #expect(!twice)
        remote.up()
        #expect(remote.hold.takes)
        remote.action()
        #expect(remote.presses == 0 && remote.hold.open, "the action of the press that opened them")
    }

    @Test func theActionWhileStillDownDoesNothingEither() {
        var remote = Remote()
        remote.down()
        remote.opens()
        remote.action()
        #expect(remote.presses == 0 && remote.hold.open && !remote.hold.takes)
        remote.up()
        #expect(remote.hold.takes)
    }

    /// An action as Select goes down opens a page: the choices would come up behind it.
    @Test func aPressThatHasHadItsActionOpensNothing() {
        var remote = Remote()
        remote.down()
        remote.action()
        let opened = remote.waits()
        #expect(remote.presses == 1 && !opened && !remote.hold.open)
        //? the next press is a new one
        remote.up()
        remote.down()
        remote.opens()
    }

    @Test func closedItIsAsItWas() {
        var remote = Remote()
        remote.down()
        remote.opens()
        remote.up()
        remote.hold.close()
        let again = remote.waits()
        #expect(!remote.hold.open && !remote.hold.takes && !remote.hold.down && !again)
        remote.down()
        remote.up()
        remote.action()
        #expect(remote.presses == 1)
    }

    @Test func voiceOverOpensItWithNothingDown() {
        var remote = Remote()
        let held = remote.waits()
        #expect(!held, "nothing is down")
        remote.hold.show()
        #expect(remote.hold.open && remote.hold.takes)
        remote.hold.close()
        remote.action()
        #expect(remote.presses == 1, "and Select is as it was")
    }

    // MARK: what it offers

    private func song(album: String? = "a", artistId: String? = "acdc") -> Song {
        Song(id: "s", title: "Hells Bells", album: "Back in Black", albumId: album, artist: "AC/DC", duration: 312, artistId: artistId)
    }

    private func choices(_ song: Song, lastfm: LastfmState = .on, online: Bool = true, onAlbum: Bool = false,
                         onArtist: String? = nil) -> [TVChoice] {
        TVChoice.song(song, lastfm: lastfm, online: online, onAlbum: onAlbum, onArtist: onArtist)
    }

    @Test func aSongsAreTheDrawingsAndWhereItIsLeavesOut() {
        #expect(choices(song()) == [.addToQueue, .startRadio, .goToAlbum, .goToArtist])
        #expect(choices(song(), onAlbum: true) == [.addToQueue, .startRadio, .goToArtist], "as drawn, on its album's page")
        #expect(choices(song(), onArtist: "acdc") == [.addToQueue, .startRadio, .goToAlbum], "on theirs")
        #expect(choices(song(), onArtist: "guest").last == .goToArtist, "on somebody else's")
        #expect(choices(song(album: nil, artistId: nil)) == [.addToQueue, .startRadio])
        #expect(choices(song(album: "", artistId: "")) == [.addToQueue, .startRadio])
    }

    @Test func aRadioIsLastfmsAndNothingIsAddedOutOfReach() {
        for state in [LastfmState.off, .refused, .absent] {
            #expect(choices(song(), lastfm: state, onAlbum: true) == [.addToQueue, .goToArtist])
        }
        #expect(choices(song(), online: false) == [.goToAlbum, .goToArtist], "a TV keeps no songs")
        #expect(choices(song(artistId: nil), online: false, onAlbum: true).isEmpty, "nothing to open, then")
    }

    @Test func anAlbumsAreTheDrawingsAndAPlaylistHasNoArtist() {
        #expect(TVChoice.album(artist: "joel", onArtist: nil) == [.play, .shuffle, .addToQueue, .goToArtist])
        #expect(TVChoice.album(artist: "joel", onArtist: "joel") == TVChoice.playlist)
        #expect(TVChoice.album(artist: nil, onArtist: nil) == TVChoice.playlist && TVChoice.album(artist: "", onArtist: nil).count == 3)
        #expect(TVChoice.playlist == [.play, .shuffle, .addToQueue])
        //? known only once the album answers (a pin): under what was there, moving none of it
        #expect(Array(TVChoice.album(artist: "joel", onArtist: nil).prefix(3)) == TVChoice.album(artist: nil, onArtist: nil))
    }

    @Test func aSongWaitingIsPlayedNextOrRemovedAndOneHeardIsAdded() {
        #expect(TVChoice.waiting(next: false) == [.playNext, .remove])
        #expect(TVChoice.waiting(next: true) == [.remove], "it plays next already")
        #expect(TVChoice.heard(online: true) == [.addToQueue] && TVChoice.heard(online: false).isEmpty)
    }

    /// Off a row that is about to leave the list: several can go one after another with no going back down it.
    @Test func theRemoteGoesToTheRowAfterOrTheOneBefore() {
        #expect(TVChoice.beside(4, of: [2, 4, 7]) == 7 && TVChoice.beside(2, of: [2, 4, 7]) == 4)
        #expect(TVChoice.beside(7, of: [2, 4, 7]) == 4, "the last")
        #expect(TVChoice.beside(2, of: [2]) == nil && TVChoice.beside(9, of: [2, 4]) == nil, "the song playing, then")
    }

    @Test func theyPlayOnceTheirSongsAreInHandAndDeadwaxInReach() {
        let pick = PlaylistPlay.pick(name: "Mix", songs: [song()])
        #expect(TVChoice.adds(pick, online: true)?.tracks.count == 1)
        #expect(TVChoice.adds(nil, online: true) == nil && TVChoice.adds(pick, online: false) == nil)
    }

    @Test func theirWordsAreThePhones() {
        #expect(TVChoice.allCases.map(\.words) == ["Play", "Shuffle", "Play Next", "Add to Queue", "Start Radio", "Go to Album",
                                                         "Go to Artist", "Remove"])
        #expect(TVWords.heldLine(song()) == "AC/DC \u{00B7} 5:12")
        #expect(TVWords.heldLine(Song(id: "s", title: "Untitled")) == "")
    }

    // MARK: where

    private let screen = TVMenuPlace.Box(x: 0, y: 0, width: 1920, height: 1080)

    /// tvSongMenu's third song: its panel is 20 in from the row's right end, and 76 down from its top.
    @Test func underARowAsDrawn() {
        let row = TVMenuPlace.Box(x: 720, y: 500, width: 1120, height: 68)
        let place = TVMenuPlace(row: row, width: 520, height: 302, screen: screen, foot: 60)
        #expect(place.x == 1840 - 20 - 520 && place.y == 576)
        //? near the foot, over it
        let low = TVMenuPlace(row: .init(x: 720, y: 900, width: 1120, height: 76), width: 520, height: 302, screen: screen, foot: 60)
        #expect(low.y == 900 - 8 - 302)
        //? and never off the top
        #expect(TVMenuPlace(row: row, width: 520, height: 600, screen: screen, foot: 60).y == 60)
    }

    /// tvAlbumMenu's: 284 along from a tile of 260, level with it.
    @Test func besideATileAsDrawn() {
        func at(_ x: Double, _ y: Double = 300) -> TVMenuPlace {
            TVMenuPlace(tile: .init(x: x, y: y, width: 260, height: 341), width: 520, height: 370, screen: screen, side: 80, foot: 60)
        }
        for column in 0 ..< 4 {
            let x = 80 + Double(column) * 300
            #expect(at(x).x == x + 284 && at(x).y == 300, "\(column)")
        }
        //? the last two of six have the screen's side too near: on the other side of them
        for column in 4 ..< 6 {
            let x = 80 + Double(column) * 300
            #expect(at(x).x == x - 24 - 520, "\(column)")
        }
        //? kept off the foot, and off the top
        #expect(at(80, 800).y == 1080 - 60 - 370 && at(80, 20).y == 60)
    }
}
