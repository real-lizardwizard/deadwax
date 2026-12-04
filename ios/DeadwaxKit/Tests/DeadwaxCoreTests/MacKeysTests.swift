import Foundation
import Testing
@testable import DeadwaxCore

/// The Mac's keys and selection (U6a - notes/ios.md "The Mac's keys and selection (U6a)"; App Design's answers of 4
/// Dec): type to select (MacTypeSelect), Forward's pages (MacHistory), the row a list takes the keyboard on from its
/// page's Find (MacTable.entering) and Search's table's names (SearchTable.names). Escape's order is MacSidebarTests' and
/// MacDockTests', the menus' MacMenuTests'.
@Suite struct MacKeysTests {
    // MARK: type to select

    @Test func theKeysOwnNumbers() {
        // type to select's pause (App Design's answer 3), and how long a Find waits to select its words: a quarter of
        // a second at most, in steps short enough not to be seen
        #expect(MacLook.typeSelectPause == 1)
        #expect(MacLook.selectAllWait == 0.04 && MacLook.selectAllAsks == 6)
        #expect(MacLook.selectAllWait * Double(MacLook.selectAllAsks) <= 0.25)
    }

    @Test func aWordIsTypedWithinThePauseAndANewOneAfterIt() {
        var select = MacTypeSelect()
        #expect(select.word.isEmpty && select.last == nil)
        #expect(select.typed("w", held: [], at: 10) == "w")
        #expect(select.typed("a", held: [], at: 10.5) == "wa")
        // the pause itself still one word
        #expect(select.typed("l", held: [], at: 10.5 + MacLook.typeSelectPause) == "wal")
        // a pause longer than it starts a new word
        #expect(select.typed("a", held: [], at: 11.5 + MacLook.typeSelectPause + 0.01) == "a")
        #expect(select.word == "a")
        // a clock that went back starts one too
        #expect(select.typed("b", held: [], at: 5) == "b")
    }

    @Test func spaceAndAModifiedPressAreNeverTyped() {
        var select = MacTypeSelect()
        #expect(select.typed("t", held: [], at: 0) == "t")
        // Space stays Play/Pause, even mid-word: nothing typed, the word as it was
        #expect(select.typed(" ", held: [], at: 0.1) == nil)
        #expect(select.word == "t")
        // a press with ⌘, ⌃ or ⌥ is a menu's or the list's, never a letter
        for held in [MacMenu.Modifiers.command, .control, .option, [.command, .shift], [.option, .shift]] {
            #expect(select.typed("a", held: held, at: 0.2) == nil, "\(held.said)")
        }
        #expect(select.word == "t")
        // ⇧ makes a capital
        #expect(select.typed("H", held: .shift, at: 0.3) == "tH")
        // what a person reads is typed: letters, marks, digits, punctuation and symbols, in any script
        for typed in ["a", "Z", "7", "-", "(", "'", "&", "\u{E9}", "\u{DF}", "e\u{301}", "\u{416}", "\u{3042}", "+"] {
            #expect(MacTypeSelect.types(typed, held: []), "\(typed)")
        }
        // and nothing else: blanks, Return, Tab, Escape, Delete, the arrows and function keys (the private use area)
        for blank in ["", " ", "\t", "\r", "\n", "\u{1B}", "\u{7F}", "\u{8}", "\u{A0}", "\u{F700}", "\u{F701}", "\u{F704}",
                      "a b"] {
            #expect(!MacTypeSelect.types(blank, held: []), "\(blank.unicodeScalars.map(\.value))")
        }
    }

    @Test func aWordSelectsTheFirstRowSoNamedInTheOrderDrawn() {
        let names = ["Animals", "The Wall", "Wish You Were Here", "Wall of Voodoo", "The Division Bell", "(Untitled)",
                     "Meddle [Remastered]"]
        // "w" finds The Wall: the sorts' fold leaves "The" out - first in the order drawn, before Wish You Were Here
        #expect(MacTypeSelect.match("w", in: names) == 1)
        #expect(MacTypeSelect.match("wal", in: names) == 1)
        // and "the w", typed without its space ("thew"), finds it by Find's fold
        #expect(MacTypeSelect.match("thew", in: names) == 1)
        #expect(MacTypeSelect.match("the w", in: names) == 1)
        #expect(MacTypeSelect.match("THE", in: names) == 1, "folded: case is no matter")
        #expect(MacTypeSelect.match("wi", in: names) == 2)
        #expect(MacTypeSelect.match("walloF", in: names) == 3)
        #expect(MacTypeSelect.match("d", in: names) == 4)
        // a bracketed aside: left out by the sorts' fold, kept by Find's
        #expect(MacTypeSelect.match("unt", in: names) == 5)
        #expect(MacTypeSelect.match("meddle", in: names) == 6)
        // no row so named: none - the selection stays where it was
        #expect(MacTypeSelect.match("x", in: names) == nil)
        #expect(MacTypeSelect.match("", in: names) == nil)
        #expect(MacTypeSelect.match("-", in: names) == nil, "folds to nothing: no move")
        #expect(MacTypeSelect.match("a", in: []) == nil)
        // the folds are Fold's own, scalar for scalar: accents, ligatures and "&"
        #expect(MacTypeSelect.match("bjork", in: ["Bj\u{F6}rk"]) == 0)
        #expect(MacTypeSelect.match("simonand", in: ["Simon & Garfunkel"]) == 0)
        #expect(MacTypeSelect.match("fi", in: ["\u{FB01}ve"]) == 0)
        // the word is matched at the start of a name, never inside one
        #expect(MacTypeSelect.match("all", in: ["The Wall"]) == nil)
    }

    @Test func theSortsFoldIsAskedOfEveryRowBeforeFinds() {
        // (U6a's review, L1) a list sorted without "The" draws The Beatles under B: "t" lands on Talking Heads, the first
        // row the sort put under T - never on The Beatles, whose Find text starts with a t
        let sorted = ["Abba", "The Beatles", "Blondie", "Talking Heads", "Television", "The Wall"]
        #expect(MacTypeSelect.match("t", in: sorted) == 3)
        #expect(MacTypeSelect.match("te", in: sorted) == 4)
        // with no row's sort key so starting, Find's fold: "th", "the" and "the b" find The Beatles; "the w" The Wall
        #expect(MacTypeSelect.match("th", in: sorted) == 1)
        #expect(MacTypeSelect.match("the", in: sorted) == 1)
        #expect(MacTypeSelect.match("the b", in: sorted) == 1)
        #expect(MacTypeSelect.match("the w", in: sorted) == 5)
        // and "w" still The Wall, by its sort key
        #expect(MacTypeSelect.match("w", in: sorted) == 5)
        #expect(MacTypeSelect.match("w", in: ["Animals", "The Wall", "Wish You Were Here"]) == 1)
        #expect(MacTypeSelect.match("the w", in: ["Animals", "The Wall", "Wish You Were Here"]) == 1)
    }

    @Test func eachFoldIsOneOfFoldsOwn() {
        // a name matched by its sorts' key or by Find's text - and the two differ only where Fold says they do
        for name in ["The Wall", "Meddle [Remastered]", "(Untitled)", "Theatre", "the the"] {
            let key = MacTypeSelect.squeezed(Fold.key(name))
            let find = MacTypeSelect.squeezed(Fold.findText(name))
            if !key.isEmpty { #expect(MacTypeSelect.match(key, in: [name]) == 0, "\(name) by its key") }
            #expect(MacTypeSelect.match(find, in: [name]) == 0, "\(name) by Find's text")
        }
        // "Theatre" is no "The": its key keeps every letter
        #expect(MacTypeSelect.match("atre", in: ["Theatre"]) == nil)
        #expect(MacTypeSelect.squeezed("the wall") == "thewall")
    }

    // MARK: Forward's pages

    @Test func aPopLeavesItsPagesAsForwardsTheNextOneLast() {
        var history = MacHistory<String>()
        #expect(history.next == nil)
        history.moved(from: [], to: ["album"])
        history.moved(from: ["album"], to: ["album", "artist"])
        #expect(history.next == nil, "pushes leave nothing to go forward to")
        // Back: the artist is Forward's
        history.moved(from: ["album", "artist"], to: ["album"])
        #expect(history.forward == ["artist"] && history.next == "artist")
        // Back again: the album is next, the artist after it
        history.moved(from: ["album"], to: [])
        #expect(history.forward == ["artist", "album"] && history.next == "album")
        // Forward pushes the album: the artist is next
        history.moved(from: [], to: ["album"])
        #expect(history.forward == ["artist"] && history.next == "artist")
        history.moved(from: ["album"], to: ["album", "artist"])
        #expect(history.next == nil)
    }

    @Test func severalPagesPoppedAtOnceComeBackInOrder() {
        var history = MacHistory<String>()
        // the bar's back held down to the root, or the section chosen again
        history.moved(from: ["a", "b", "c"], to: [])
        #expect(history.forward == ["c", "b", "a"] && history.next == "a")
        history.moved(from: [], to: ["a"])
        history.moved(from: ["a"], to: ["a", "b"])
        #expect(history.next == "c")
    }

    @Test func aNewPushClearsForwardsPages() {
        var history = MacHistory<String>()
        history.moved(from: ["album", "artist"], to: ["album"])
        #expect(history.next == "artist")
        // another page pushed: Forward's pages go
        history.moved(from: ["album"], to: ["album", "another"])
        #expect(history.next == nil && history.forward.isEmpty)
        // the same page opened again by hand takes Forward's place, as Forward's own push does
        history.moved(from: ["album", "another"], to: ["album"])
        history.moved(from: ["album"], to: ["album", "another"])
        #expect(history.forward.isEmpty)
        // a page replaced, or the stack rebuilt: cleared
        history.moved(from: ["album", "another"], to: ["album"])
        history.moved(from: ["album"], to: ["other"])
        #expect(history.forward.isEmpty)
        history.moved(from: ["x", "y"], to: ["x"])
        history.moved(from: ["x"], to: ["x", "y", "z"])
        #expect(history.forward.isEmpty, "two pushed at once is no Forward")
        // nothing moved: nothing changes
        history.moved(from: ["x", "y"], to: ["x"])
        history.moved(from: ["x"], to: ["x"])
        #expect(history.next == "y")
        // signed out: nothing kept for the next person
        history.clear()
        #expect(history.forward.isEmpty && history == MacHistory<String>())
    }

    // MARK: Forward's pages, each person's and only back's (U6a's review)

    /// A section's Forward with "artist" on it, kept under the first person's session.
    private static func backOnce(_ stamp: MacHistoryStamp) -> MacHistory<String> {
        var history = MacHistory<String>()
        history.moved(from: [], to: ["album"], under: stamp)
        history.moved(from: ["album"], to: ["album", "artist"], under: stamp)
        history.moved(from: ["album", "artist"], to: ["album"], under: stamp)
        return history
    }

    @Test func aSignInOverTheAppLeavesNoForwardWhicheverHandlerRunsFirst() {
        // (H2) someone else signs in over the app: AppNavigation.reset() empties the stacks and moves the session in one
        // change, and the desktop frame stays - its session handler and each stack's run in an order nothing fixes
        let first = MacHistoryStamp(session: 1), next = MacHistoryStamp(session: 2)
        #expect(Self.backOnce(first).next(under: first) == "artist")
        // the stack's handler first: its emptying is no pop - the stamp changed, so nothing is recorded
        var stackFirst = Self.backOnce(first)
        stackFirst.moved(from: ["album"], to: [], under: next)
        stackFirst.personChanged(to: 2)
        #expect(stackFirst.forward.isEmpty && stackFirst.next(under: next) == nil)
        // the session's handler first: the pages go, the stamp stays - and the stack's emptying after it records nothing
        var sessionFirst = Self.backOnce(first)
        sessionFirst.personChanged(to: 2)
        sessionFirst.moved(from: ["album"], to: [], under: next)
        #expect(sessionFirst.forward.isEmpty && sessionFirst.next(under: next) == nil)
        // a section whose stack was already empty: no move to see, and under the new session it reads nothing
        var untouched = Self.backOnce(first)
        #expect(untouched.next(under: next) == nil, "nothing of the last person's, even before it is dropped")
        untouched.personChanged(to: 2)
        #expect(untouched.forward.isEmpty)
        // the new person's own pages work as ever, in each
        for var history in [stackFirst, sessionFirst, untouched] {
            history.moved(from: [], to: ["mine"], under: next)
            history.moved(from: ["mine"], to: [], under: next)
            #expect(history.next(under: next) == "mine")
            #expect(history.next(under: first) == nil, "never under another stamp")
        }
        // the person changing to the session the pages are kept under already drops nothing
        var kept = Self.backOnce(next)
        kept.personChanged(to: 2)
        #expect(kept.next(under: next) == "artist")
    }

    @Test func forwardIsOnlyLitByGoingBackANewLibraryPageClearsIt() {
        // (App Design's ruling) a new Library root page - a sidebar row - pops the Library's pages and shows another
        // page: no step back, so nothing for Forward, in either order the root's and the stack's handlers run
        let albums = MacHistoryStamp(session: 1, root: .albums), artists = MacHistoryStamp(session: 1, root: .artists)
        var rootFirst = Self.backOnce(albums)
        rootFirst.clear()
        rootFirst.moved(from: ["album"], to: [], under: artists)
        #expect(rootFirst.next(under: artists) == nil && rootFirst.forward.isEmpty)
        var stackFirst = Self.backOnce(albums)
        stackFirst.moved(from: ["album"], to: [], under: artists)
        stackFirst.clear()
        #expect(stackFirst.next(under: artists) == nil && stackFirst.forward.isEmpty)
        // the root page changed with nothing pushed: the pages go too
        var atRoot = Self.backOnce(albums)
        atRoot.moved(from: ["album"], to: [], under: albums)
        #expect(atRoot.next(under: albums) == "album")
        atRoot.clear()
        #expect(atRoot.next(under: albums) == nil && atRoot.next(under: artists) == nil)
        // ⌘[, the bar's back and the tab's own button back to its root are pops under the same root: Forward kept
        var back = Self.backOnce(albums)
        back.moved(from: ["album"], to: [], under: albums)
        #expect(back.next(under: albums) == "album" && back.forward == ["artist", "album"])
        // every other section's stamp has no root
        #expect(MacHistoryStamp(session: 1) == MacHistoryStamp(session: 1, root: nil))
        #expect(MacHistoryStamp(session: 1, root: .albums) != MacHistoryStamp(session: 1))
    }

    // MARK: the keyboard from a page's Find

    @Test func aListTakesTheKeyboardOnItsSelectionElseItsFirstRow() {
        #expect(MacTable.entering("b", in: ["a", "b", "c"]) == "b", "the selection while it is still listed")
        #expect(MacTable.entering("x", in: ["a", "b", "c"]) == "a", "else the first row found")
        #expect(MacTable.entering(nil, in: ["a", "b", "c"]) == "a")
        #expect(MacTable.entering("a", in: [String]()) == nil, "nothing found: nothing taken")
        #expect(MacTable.entering(nil, in: [String]()) == nil)
    }
}
