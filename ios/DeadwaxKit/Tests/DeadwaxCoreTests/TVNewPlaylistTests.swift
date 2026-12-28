import Testing
@testable import DeadwaxCore

/// New Playlist's page on the Apple TV (TVNewPlaylist).
@Suite struct TVNewPlaylistTests {
    private func typed(_ name: String) -> TVNewPlaylist {
        var form = TVNewPlaylist()
        form.type(name)
        return form
    }

    @Test func createWaitsForANameForReachAndForAnotherWrite() {
        for name in ["", "  ", "\n\u{00A0}"] {
            #expect(!typed(name).ready(online: true, busy: false), "a blank name")
        }
        let form = typed("Late Night")
        #expect(form.ready(online: true, busy: false))
        #expect(!form.ready(online: false, busy: false) && !form.ready(online: true, busy: true))
        var dim = form
        #expect(dim.send(online: false, busy: false, at: 10) == nil && dim.send(online: true, busy: true, at: 10) == nil && dim == form)
    }

    /// Done pressed twice: the second is Create's.
    @Test func thePressThatEndedTheTypingMakesNothing() {
        #expect(TVPlaylistRows.settles == 0.4)
        var form = typed("Late Night")
        form.reached(at: 100)
        #expect(form.send(online: true, busy: false, at: 100.3) == nil && !form.creating)
        #expect(form.send(online: true, busy: false, at: 100.5) == "Late Night")
        //? and again each time the remote comes to it
        form.answered()
        form.reached(at: 200)
        #expect(form.send(online: true, busy: false, at: 200.3) == nil)
    }

    @Test func aSecondPressWhileItIsMadeDoesNothingAndARefusedNameStays() {
        var form = typed("  Late Night ")
        #expect(form.send(online: true, busy: false, at: 5) == "Late Night", "trimmed, as the phone's")
        #expect(form.creating && !form.ready(online: true, busy: false))
        #expect(form.send(online: true, busy: false, at: 9) == nil)
        form.answered()
        #expect(form.name == "  Late Night " && form.ready(online: true, busy: false))
        #expect(form.send(online: true, busy: false, at: 9) == "Late Night", "the remote is on it still")
    }

    @Test func theNameIsKeptWithinThePhonesBound() {
        var form = typed(String(repeating: "a", count: PlaylistRules.nameMax))
        form.type(form.name + "b")
        #expect(form.name == String(repeating: "a", count: 200))
    }

    @Test func itsWordsAreThePhones() {
        #expect(PlaylistWords.newPlaylistRow.titled == "New Playlist\u{2026}" && PlaylistWords.newPlaylistTitle.titled == "New Playlist")
        #expect(PlaylistWords.create.titled == "Create" && PlaylistWords.creating.titled == "Creating\u{2026}")
        let pick = PlaylistPick(label: "Dummy", songs: [.init(id: "1", title: "One"), .init(id: "2", title: "Two")])
        #expect(PlaylistRules.pickLine(pick) == "Dummy \u{00B7} 2 songs")
        #expect(PlaylistWords.couldntMake("Late Night") == "Couldn't make Late Night.")
        #expect(PlaylistRules.madeWords("Late Night", pick: pick) == "Made Late Night with 2 songs")
    }
}
