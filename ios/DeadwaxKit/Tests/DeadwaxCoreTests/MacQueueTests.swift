import Testing
@testable import DeadwaxCore

/// The Mac's queue without Edit (U3b, notes/ios.md "The Mac's queue without Edit (U3b)"): which rows a click selects
/// and the keys move through, which Delete and Remove take out - exactly Edit's - and where the selection goes after a
/// Delete. (Every mutating call is made before its #expect, never inside one.)
struct MacQueueTests {
    static func track(_ id: String) -> QueueTrack {
        QueueTrack(id: id, title: id, artist: "Portishead", album: "Dummy", duration: 200)
    }

    static func row(_ key: Int) -> UpNextRow { UpNextRow(key: key, track: track("s\(key)")) }

    /// History 1 and 2, the song playing (3), Playing Next 10 and 11, the list 4 to 6 (Autoplay's among them).
    static let view = UpNextView(history: [row(1), row(2)], playing: track("s3"), added: [row(10), row(11)],
                                 list: UpNextList(title: "From Dummy", rows: [row(4), row(5), row(6)], more: 0),
                                 then: nil, repeatOne: false)
    static let past = ["p-old", "p-new"]

    // MARK: the rows

    @Test func theRowsAreTheOlderSongsHistorysAndTheSongsToComeNeverTheSongPlaying() {
        let rows = MacQueue.rows(past: Self.past, Self.view)
        #expect(rows == [.past("p-old"), .past("p-new"), .entry(1), .entry(2), .entry(10), .entry(11), .entry(4),
                         .entry(5), .entry(6)])
        #expect(MacQueue.card(past: Self.past, Self.view) == 4)
        #expect(!rows.contains(.entry(3)))
    }

    @Test func nothingPlayingNothingDrawnNothingSelected() {
        let none = UpNextView(playing: nil, added: [], list: nil, then: nil, repeatOne: false)
        #expect(MacQueue.rows(past: Self.past, none).isEmpty)
        #expect(MacQueue.toCome(none).isEmpty)
        #expect(MacQueue.card(past: Self.past, none) == 0)
        #expect(MacQueue.moved(nil, .down, in: [], card: 0) == nil)
    }

    @Test func onlyTheSongsToComeAreTakenOutExactlyEditsRows() {
        #expect(MacQueue.toCome(Self.view) == [10, 11, 4, 5, 6])
        for key in [10, 11, 4, 5, 6] {
            #expect(MacQueue.removing(.entry(key), in: Self.view) == key)
        }
        // History's, the songs played before, nothing selected, a row gone: Delete does nothing
        #expect(MacQueue.removing(.entry(1), in: Self.view) == nil)
        #expect(MacQueue.removing(.entry(2), in: Self.view) == nil)
        #expect(MacQueue.removing(.past("p-new"), in: Self.view) == nil)
        #expect(MacQueue.removing(nil, in: Self.view) == nil)
        #expect(MacQueue.removing(.entry(99), in: Self.view) == nil)
        // nor the song playing, were it ever selected
        #expect(MacQueue.removing(.entry(3), in: Self.view) == nil)
    }

    // MARK: the keys

    @Test func withASelectionTheKeysAreTheListsOwn() {
        let rows = MacQueue.rows(past: Self.past, Self.view)
        let card = MacQueue.card(past: Self.past, Self.view)
        #expect(MacQueue.moved(.entry(10), .down, in: rows, card: card) == .entry(11))
        #expect(MacQueue.moved(.entry(10), .up, in: rows, card: card) == .entry(2), "across the song playing")
        #expect(MacQueue.moved(.entry(6), .down, in: rows, card: card) == .entry(6), "staying put at the end")
        #expect(MacQueue.moved(.past("p-old"), .up, in: rows, card: card) == .past("p-old"))
        #expect(MacQueue.moved(.entry(5), .home, in: rows, card: card) == .past("p-old"))
        #expect(MacQueue.moved(.entry(1), .end, in: rows, card: card) == .entry(6))
        for key in MacTable.Key.allCases {
            #expect(MacQueue.moved(.entry(11), key, in: rows, card: card) == MacTable.moved(.entry(11), key, in: rows))
        }
    }

    @Test func withNothingSelectedTheRowsEitherSideOfTheSongPlaying() {
        let rows = MacQueue.rows(past: Self.past, Self.view)
        let card = MacQueue.card(past: Self.past, Self.view)
        for selected in [nil, MacQueue.Row.entry(99)] {
            #expect(MacQueue.moved(selected, .down, in: rows, card: card) == .entry(10), "the first song to come")
            #expect(MacQueue.moved(selected, .up, in: rows, card: card) == .entry(2), "the last before the song playing")
            #expect(MacQueue.moved(selected, .home, in: rows, card: card) == .past("p-old"))
            #expect(MacQueue.moved(selected, .end, in: rows, card: card) == .entry(6))
        }
        // nothing before the song playing: ↑ takes the first song to come; nothing after it: ↓ the last before it
        let fresh = MacQueue.rows(past: [], UpNextView(playing: Self.track("s3"), added: [Self.row(10)], list: nil,
                                                      then: nil, repeatOne: false))
        #expect(MacQueue.moved(nil, .up, in: fresh, card: 0) == .entry(10))
        let ending = MacQueue.rows(past: [], UpNextView(history: [Self.row(1)], playing: Self.track("s3"), added: [],
                                                       list: nil, then: nil, repeatOne: false))
        #expect(MacQueue.moved(nil, .down, in: ending, card: 1) == .entry(1))
    }

    @Test func aClickAReturnAndAChangeOfRowsAreTheListsOwnRules() {
        // the queue's names for MacTable's rules (UpNextScreen, both devices' file, names MacQueue alone): the same
        // answers - one click selects, two open (play), Return plays the selection drawn, a change keeps it while drawn
        let rows = MacQueue.rows(past: Self.past, Self.view)
        for row in rows {
            #expect(MacQueue.clicked(row, count: 1) == .select(row))
            #expect(MacQueue.clicked(row, count: 2) == .open(row))
            #expect(MacQueue.clicked(row, count: 2) == MacTable.clicked(row, count: 2))
            #expect(MacQueue.returned(row, in: rows) == row)
            #expect(MacQueue.kept(row, in: rows) == row)
        }
        #expect(MacQueue.returned(nil, in: rows) == MacTable.returned(nil, in: rows))
        #expect(MacQueue.returned(.entry(99), in: rows) == nil)
        // a row played (now the song playing, not among the rows) or removed: nothing selected - never its neighbour
        let played = rows.filter { $0 != .entry(10) }
        #expect(MacQueue.kept(.entry(10), in: played) == nil)
        #expect(MacQueue.kept(nil, in: rows) == nil)
    }

    // MARK: after a Delete

    @Test func theSelectionGoesToTheRowThatTookItsPlace() {
        let before = [10, 11, 4, 5, 6]
        // Playing Next's last: the list's first slides up into its place
        #expect(MacQueue.afterRemoving(11, before: before, now: [10, 4, 5, 6]) == 4)
        #expect(MacQueue.afterRemoving(10, before: before, now: [11, 4, 5, 6]) == 11)
        // the last: the new last
        #expect(MacQueue.afterRemoving(6, before: before, now: [10, 11, 4, 5]) == 5)
        // a song past the hundred drawn comes into view in its place: that one
        #expect(MacQueue.afterRemoving(6, before: before, now: [10, 11, 4, 5, 7]) == 7)
        // the only one: nothing - never the song playing or History's
        #expect(MacQueue.afterRemoving(10, before: [10], now: []) == nil)
        // a row not among them: nothing
        #expect(MacQueue.afterRemoving(99, before: before, now: before) == nil)
    }

    @Test func deleteAgainTakesTheNextOneOut() {
        var drawn = [10, 11, 4, 5, 6]
        var selected: Int? = 11
        var taken: [Int] = []
        while let key = selected {
            let before = drawn
            drawn.removeAll { $0 == key }
            taken.append(key)
            selected = MacQueue.afterRemoving(key, before: before, now: drawn)
        }
        #expect(taken == [11, 4, 5, 6, 10])
        #expect(drawn.isEmpty)
    }

    @Test func aRemovalHeldForTheNextSongStillMovesTheSelectionOn() {
        // in a song's last moments the queue holds the edit until the next song: the row is still drawn meanwhile
        let before = [10, 11, 4]
        #expect(MacQueue.afterRemoving(11, before: before, now: before) == 4)
        #expect(MacQueue.afterRemoving(4, before: before, now: before) == 11)
    }
}
