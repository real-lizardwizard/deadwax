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
            #expect(MacQueue.removing(.entry(key), in: Self.view, pointerOver: true) == key)
        }
        // History's, the songs played before, nothing selected, a row gone: Delete does nothing
        #expect(MacQueue.removing(.entry(1), in: Self.view, pointerOver: true) == nil)
        #expect(MacQueue.removing(.entry(2), in: Self.view, pointerOver: true) == nil)
        #expect(MacQueue.removing(.past("p-new"), in: Self.view, pointerOver: true) == nil)
        #expect(MacQueue.removing(nil, in: Self.view, pointerOver: true) == nil)
        #expect(MacQueue.removing(.entry(99), in: Self.view, pointerOver: true) == nil)
        // nor the song playing, were it ever selected
        #expect(MacQueue.removing(.entry(3), in: Self.view, pointerOver: true) == nil)
    }

    @Test func deleteTakesNothingOutWithThePointerAwayFromTheQueue() {
        // (after review, App Design's ruling of 3 Dec) a song to come selected, the pointer on an album's tile or the
        // player bar: Delete takes nothing out - every row, every selection
        for key in MacQueue.toCome(Self.view) {
            #expect(MacQueue.removing(.entry(key), in: Self.view, pointerOver: false) == nil)
            #expect(MacQueue.removing(.entry(key), in: Self.view, pointerOver: true) == key)
        }
        for selected in [nil, MacQueue.Row.entry(1), .past("p-new"), .entry(99)] {
            #expect(MacQueue.removing(selected, in: Self.view, pointerOver: false) == nil)
        }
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
        #expect(MacQueue.afterRemoving(11, before: before, now: [10, 4, 5, 6], takenOut: []) == 4)
        #expect(MacQueue.afterRemoving(10, before: before, now: [11, 4, 5, 6], takenOut: []) == 11)
        // the last: the new last
        #expect(MacQueue.afterRemoving(6, before: before, now: [10, 11, 4, 5], takenOut: []) == 5)
        // a song past the hundred drawn comes into view in its place: that one
        #expect(MacQueue.afterRemoving(6, before: before, now: [10, 11, 4, 5, 7], takenOut: []) == 7)
        // the only one: nothing - never the song playing or History's
        #expect(MacQueue.afterRemoving(10, before: [10], now: [], takenOut: []) == nil)
        // a row not among them: nothing
        #expect(MacQueue.afterRemoving(99, before: before, now: before, takenOut: []) == nil)
    }

    @Test func deleteAgainTakesTheNextOneOut() {
        var drawn = [10, 11, 4, 5, 6]
        var selected: Int? = 11
        var taken: [Int] = []
        // (after review) a Delete for each row and one more, never `while`: a rule that bounces fails, never hangs
        for _ in 0...drawn.count {
            guard let key = selected else { break }
            let before = drawn
            drawn.removeAll { $0 == key }
            taken.append(key)
            selected = MacQueue.afterRemoving(key, before: before, now: drawn, takenOut: [])
        }
        #expect(taken == [11, 4, 5, 6, 10])
        #expect(selected == nil)
        #expect(drawn.isEmpty)
    }

    @Test func aRemovalHeldForTheNextSongStillMovesTheSelectionOn() {
        // in a song's last moments the queue holds the edit until the next song: the row is still drawn meanwhile
        let before = [10, 11, 4]
        #expect(MacQueue.afterRemoving(11, before: before, now: before, takenOut: []) == 4)
        #expect(MacQueue.afterRemoving(4, before: before, now: before, takenOut: []) == 11)
    }

    @Test func deleteAgainAndAgainWhileTheRemovalsAreHeldPassesThoseTakenOut() {
        // (after review) Playing Next 10, 11, 4 in a song's last moments, 11 selected: every removal held, every row
        // still drawn - Delete takes 11 and selects 4, then 4 and selects 10, then 10 and selects nothing. Never one
        // already taken out (which bounced the selection between 11 and 4, and 10 was never reached)
        let drawn = [10, 11, 4]
        var takenOut: Set<Int> = []
        var selected: Int? = 11
        var taken: [Int] = []
        var chosen: [Int?] = []
        // a Delete for each row and one more, never `while`: the bouncing rule fails here, never hangs
        for _ in 0...drawn.count {
            guard let key = selected else { break }
            takenOut.insert(key)
            taken.append(key)
            selected = MacQueue.afterRemoving(key, before: drawn, now: drawn, takenOut: takenOut)
            chosen.append(selected)
        }
        #expect(taken == [11, 4, 10])
        #expect(chosen == [4, 10, nil])
        // the same from the list's head: 10, then 11, then 4
        var fromHead: [Int?] = []
        var gone: Set<Int> = []
        var at: Int? = 10
        for _ in 0...drawn.count {
            guard let key = at else { break }
            gone.insert(key)
            at = MacQueue.afterRemoving(key, before: drawn, now: drawn, takenOut: gone)
            fromHead.append(at)
        }
        #expect(fromHead == [11, 4, nil])
    }

    @Test func theQueueCatchingUpFirstMovesNothing() {
        // (after review) Delete on 11 as the song playing ends: the queue catches up with the player first - 10 begins,
        // leaving the songs to come - and then takes 11 out. The rows shifted up one: the song after 11 (4) is
        // selected by its key, never the one now in 11's place (5)
        let before = [10, 11, 4, 5]
        #expect(MacQueue.afterRemoving(11, before: before, now: [4, 5], takenOut: []) == 4)
        // the last song, the rows shifted: the new last, by key
        #expect(MacQueue.afterRemoving(5, before: before, now: [11, 4], takenOut: []) == 4)
        // a removal still held across the catch-up (11 taken out before, still drawn): passed by
        #expect(MacQueue.afterRemoving(4, before: [11, 4, 5], now: [11, 4, 5], takenOut: [11]) == 5)
        #expect(MacQueue.afterRemoving(5, before: [11, 4, 5], now: [11, 4, 5], takenOut: [11, 4]) == nil)
    }
}
