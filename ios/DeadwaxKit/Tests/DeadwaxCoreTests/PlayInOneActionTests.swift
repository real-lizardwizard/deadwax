import Testing
@testable import DeadwaxCore

/// Play in one action (U3a, notes/ios.md "Play in one action (U3a)"): what an album's Play and Shuffle take from a menu
/// shown away from its page and from the Mac's hovered cover - the album page's own rule - and the Mac's right-click
/// submenu's add, which sends `.ask` and opens the sheet on a duplicates question rather than skipping or adding twice
/// without a word. (Every mutating call is made before its #expect, never inside one.)
struct PlayInOneActionTests {
    static let songs = ["a", "b", "c", "d"].map { Song(id: $0) }

    // MARK: what Play and Shuffle take

    @Test func onlineEverySongOfTheAlbum() {
        let taken = PlayInOneAction.songs(Self.songs, online: true, gone: false, here: { _ in false })
        #expect(taken.map(\.id) == ["a", "b", "c", "d"])
    }

    @Test func offlineOrGoneOnlyThoseHereInTheAlbumsOrder() {
        let here: Set<String> = ["d", "b"]
        for (online, gone) in [(false, false), (true, true), (false, true)] {
            let taken = PlayInOneAction.songs(Self.songs, online: online, gone: gone, here: { here.contains($0) })
            #expect(taken.map(\.id) == ["b", "d"], "online \(online), gone \(gone)")
        }
        // none here: nothing to play - both dimmed
        let none = PlayInOneAction.songs(Self.songs, online: false, gone: false, here: { _ in false })
        #expect(none.isEmpty)
        // no songs in hand at all: nothing, whatever deadwax says
        #expect(PlayInOneAction.songs([], online: true, gone: false, here: { _ in true }).isEmpty)
    }

    @Test func theAlbumPagesOwnRule() {
        // the same songs as the album page's Play takes offline (OfflineAlbum.playable)
        let here: Set<String> = ["a", "c"]
        let page = OfflineAlbum.playable(Self.songs, here: { here.contains($0) })
        let menu = PlayInOneAction.songs(Self.songs, online: false, gone: false, here: { here.contains($0) })
        #expect(menu == page)
    }

    @Test func theSymbolsAreThePlayersOwn() {
        #expect(PlayInOneAction.playSymbol == SharpGlyph.play.template)
        #expect(PlayInOneAction.playSymbol == "play.fill")
        #expect(PlayInOneAction.shuffleSymbol == "shuffle")
    }

    // MARK: the submenu's add

    static let pick = PlaylistPick(label: "Dummy", songs: [.init(id: "a", title: "Roads"), .init(id: "b", title: "Sour Times")])
    static let lateNight = Playlist(id: "pl1", name: "Late night", mine: true, editable: true)

    @Test func writtenTheNoticeSaysSoAndNoSheetOpens() {
        let answered = PlaylistMenuAdd.answered(PlaylistAddAnswer(done: true, already: 0, added: 2), pick: Self.pick,
                                                to: Self.lateNight)
        #expect(answered.sheet == nil)
        #expect(answered.said == PlaylistPickerFlow.Said(notice: "Added 2 songs to Late night"))
    }

    @Test func someThereAlreadyOpensTheSheetOnItsQuestion() {
        // nothing written: never skipped, never added twice, without the question
        let answered = PlaylistMenuAdd.answered(PlaylistAddAnswer(done: false, already: 1, asked: 2), pick: Self.pick,
                                                to: Self.lateNight)
        let sheet = answered.sheet
        #expect(sheet != nil)
        #expect(sheet?.question == PlaylistPickerFlow.Asked(playlist: Self.lateNight, already: 1, asked: 2))
        #expect(sheet?.shown == true && sheet?.finished == false && sheet?.making == false)
        #expect(sheet?.pick == Self.pick)
        // nothing said meanwhile: the sheet asks
        #expect(answered.said == PlaylistPickerFlow.Said())
        // every one there already: the question, still
        let all = PlaylistMenuAdd.answered(PlaylistAddAnswer(done: false, already: 2, asked: 2), pick: Self.pick,
                                           to: Self.lateNight)
        #expect(all.sheet?.question?.already == 2)
    }

    @Test func refusedTheNoticeSaysWhy() {
        let error = APIFailure.answered(.init(status: 500, method: "POST", path: "/navidrome/playlists/pl1/add",
                                              detail: "Navidrome said no"))
        for admin in [false, true] {
            let said = PlaylistMenuAdd.failed(error, pick: Self.pick, to: Self.lateNight, admin: admin)
            #expect(said == PlaylistPickerFlow.Said(notice: ErrorWords.notice("Couldn't add to Late night.", error,
                                                                              admin: admin)))
        }
        // gone: let go
        let gone = PlaylistMenuAdd.failed(APIFailure.answered(.init(status: 404, method: "POST", path: "/x", detail: "")),
                                          pick: Self.pick, to: Self.lateNight, admin: false)
        #expect(gone.gone == "pl1")
    }

    @Test func newPlaylistOpensTheSheetWithItsNameOpen() {
        let flow = PlaylistMenuAdd.making(Self.pick)
        #expect(flow.making && flow.question == nil && flow.shown && !flow.finished)
        #expect(flow.pick == Self.pick)
    }
}
