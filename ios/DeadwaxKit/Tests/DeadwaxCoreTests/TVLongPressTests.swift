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
        #expect(choices(song()) == [.addToQueue, .addToPlaylist, .startRadio, .goToAlbum, .goToArtist])
        #expect(choices(song(), onAlbum: true) == [.addToQueue, .addToPlaylist, .startRadio, .goToArtist], "as drawn, on its album's page")
        #expect(choices(song(), onArtist: "acdc") == [.addToQueue, .addToPlaylist, .startRadio, .goToAlbum], "on theirs")
        #expect(choices(song(), onArtist: "guest").last == .goToArtist, "on somebody else's")
        #expect(choices(song(album: nil, artistId: nil)) == [.addToQueue, .addToPlaylist, .startRadio])
        #expect(choices(song(album: "", artistId: "")) == [.addToQueue, .addToPlaylist, .startRadio])
    }

    @Test func aRadioIsLastfmsAndNothingIsAddedOutOfReach() {
        for state in [LastfmState.off, .refused, .absent] {
            #expect(choices(song(), lastfm: state, onAlbum: true) == [.addToQueue, .addToPlaylist, .goToArtist])
        }
        #expect(choices(song(), online: false) == [.goToAlbum, .goToArtist], "a TV keeps no songs")
        #expect(choices(song(artistId: nil), online: false, onAlbum: true).isEmpty, "nothing to open, then")
    }

    @Test func anAlbumsAreTheDrawingsAndAPlaylistHasNoArtist() {
        #expect(TVChoice.album(artist: "joel", onArtist: nil) == [.play, .shuffle, .addToQueue, .addToPlaylist, .goToArtist])
        #expect(TVChoice.album(artist: "joel", onArtist: "joel") == TVChoice.playlist)
        #expect(TVChoice.album(artist: nil, onArtist: nil) == TVChoice.playlist && TVChoice.album(artist: "", onArtist: nil).count == 4)
        #expect(TVChoice.playlist == [.play, .shuffle, .addToQueue, .addToPlaylist])
        //? known only once the album answers (a pin): under what was there, moving none of it
        #expect(Array(TVChoice.album(artist: "joel", onArtist: nil).prefix(4)) == TVChoice.album(artist: nil, onArtist: nil))
    }

    @Test func aSongWaitingIsPlayedNextOrRemovedAndOneHeardIsAdded() {
        #expect(TVChoice.waiting(next: false) == [.playNext, .remove])
        #expect(TVChoice.waiting(next: true) == [.remove], "it plays next already")
        #expect(TVChoice.heard(online: true) == [.addToQueue, .addToPlaylist] && TVChoice.heard(online: false).isEmpty)
    }

    /// Off a row that is about to leave the list: several can go one after another with no going back down it.
    @Test func theRemoteGoesToTheRowAfterOrTheOneBefore() {
        #expect(TVChoice.beside(4, of: [2, 4, 7]) == 7 && TVChoice.beside(2, of: [2, 4, 7]) == 4)
        #expect(TVChoice.beside(7, of: [2, 4, 7]) == 4, "the last")
        #expect(TVChoice.beside(2, of: [2]) == nil && TVChoice.beside(9, of: [2, 4]) == nil, "the song playing, then")
    }

    // MARK: Add to a Playlist's rows

    private func playlist(_ id: String, changed: Int = 1, songs: Int = 3, editable: Bool = true) -> Playlist {
        Playlist(id: id, name: id.uppercased(), songCount: songs, changed: "2026-12-0\(changed)T10:00:00Z", mine: true, editable: editable)
    }

    @Test func thePlaylistsAreThePhonesInItsOrder() {
        let rows = TVPlaylistRows([playlist("a", changed: 1), playlist("b", changed: 3), playlist("smart", editable: false),
                                   playlist("c", changed: 2)], at: 0)
        #expect(rows.all?.map(\.id) == ["b", "c", "a"], "the one changed last first, and those that take songs")
        #expect(TVPlaylistRows(nil, at: 0).all == nil && TVPlaylistRows([], at: 0).all == [])
    }

    /// The list comes again as it opens: one changed on a phone since would be first, and the row under the remote another's.
    @Test func noRowDrawnMovesAsTheListComesAgain() {
        var rows = TVPlaylistRows([playlist("a", changed: 3), playlist("b", changed: 2), playlist("c", changed: 1)], at: 0)
        let next = rows.answered([playlist("a", changed: 3), playlist("b", changed: 2), playlist("c", changed: 9, songs: 4),
                                  playlist("new", changed: 8)], on: "a", at: 9)
        #expect(rows.all?.map(\.id) == ["a", "b", "c", "new"] && next == nil)
        #expect(rows.all?.map(\.songCount) == [3, 3, 4, 3], "each as it is said to be now")
        //? and as it opens again the order is the phone's
        #expect(TVPlaylistRows(rows.all, at: 9).all?.map(\.id) == ["c", "new", "a", "b"])
    }

    @Test func theRemoteGoesToTheRowBesideAPlaylistThatHasGone() {
        let list = ["a", "b", "c", "d"].map { playlist($0) }
        func without(_ gone: Set<String>, on: String?, new: [Playlist] = []) -> (ids: [String]?, next: String?) {
            var rows = TVPlaylistRows(list, at: 0)
            let next = rows.answered(list.filter { !gone.contains($0.id) } + new, on: on, at: 1)
            return (rows.all?.map(\.id), next)
        }
        #expect(without(["b"], on: "b") == (["a", "c", "d"], "c"))
        #expect(without(["b", "c"], on: "b").next == "d", "the row after having gone with it")
        #expect(without(["c", "d"], on: "d").next == "b", "none after")
        #expect(without(["b"], on: "a").next == nil && without(["b"], on: nil).next == nil, "not on it")
        #expect(without(["a", "b", "c", "d"], on: "a") == ([], nil))
        #expect(without(["a", "b", "c", "d"], on: "a", new: [playlist("new")]) == (["new"], "new"))
    }

    /// Ruling 12: from when there are rows to press, so where they come after "Loading" too.
    @Test func theRowsTakeNoPressForTheirFirstMoment() {
        #expect(TVPlaylistRows.settles == 0.4)
        var rows = TVPlaylistRows([playlist("a")], at: 100)
        #expect(!rows.takes(at: 100) && !rows.takes(at: 100.3) && rows.takes(at: 100.5))
        _ = rows.answered([playlist("a"), playlist("b")], on: "a", at: 101)
        #expect(rows.takes(at: 101), "the list come again, its rows where they were")
        var late = TVPlaylistRows(nil, at: 100)
        _ = late.answered([playlist("a")], on: nil, at: 105)
        #expect(!late.takes(at: 105.3) && late.takes(at: 105.5))
        rows.shown(at: 200)
        #expect(!rows.takes(at: 200.3) && rows.takes(at: 200.5), "back from the question")
        //? the row pressed gone as it is pressed: the press is the next one's, which nobody chose
        let next = rows.answered([playlist("b")], on: "a", at: 300)
        #expect(next == "b" && !rows.takes(at: 300.3) && rows.takes(at: 300.5))
        _ = rows.answered([playlist("b"), playlist("c")], on: "b", at: 400)
        _ = rows.answered([playlist("b")], on: "b", at: 401)
        #expect(rows.takes(at: 401), "another's going")
    }

    /// Ruling 13: tvOS may put the remote on the first answer before the app has it on the other, and pressed there the songs are
    /// in twice.
    @Test func theAnswerThatAddsThemAgainWaitsToo() {
        let pick = PlaylistPick(label: "Mix", songs: [.init(id: "1", title: "One"), .init(id: "2", title: "Two")])
        for already in [1, 2] {
            let question = PlaylistRules.duplicateQuestion(already: already, asked: 2, pick: pick, name: "Late Night")
            var rows = TVPlaylistRows([playlist("a")], at: 0)
            rows.shown(at: 50)
            #expect(!rows.takes(question.yes, at: 50.3) && rows.takes(question.yes, at: 50.5))
            #expect(rows.takes(question.no, at: 50), "Cancel, or Skip")
        }
    }

    @Test func theyPlayOnceTheirSongsAreInHandAndDeadwaxInReach() {
        let pick = PlaylistPlay.pick(name: "Mix", songs: [song()])
        #expect(TVChoice.adds(pick, online: true)?.tracks.count == 1)
        #expect(TVChoice.adds(nil, online: true) == nil && TVChoice.adds(pick, online: false) == nil)
    }

    @Test func theirWordsAreThePhones() {
        #expect(TVChoice.allCases.map(\.words) == ["Play", "Shuffle", "Play Next", "Add to Queue", "Add to a Playlist…", "Start Radio", "Go to Album",
                                                         "Go to Artist", "Remove"])
        #expect(TVWords.heldLine(song()) == "AC/DC \u{00B7} 5:12")
        #expect(TVWords.heldLine(Song(id: "s", title: "Untitled")) == "")
        #expect(TVWords.noPlaylists == "No playlists yet. Make one on your phone or your Mac.")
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
