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

    // MARK: the keyboard from a page's Find

    @Test func aListTakesTheKeyboardOnItsSelectionElseItsFirstRow() {
        #expect(MacTable.entering("b", in: ["a", "b", "c"]) == "b", "the selection while it is still listed")
        #expect(MacTable.entering("x", in: ["a", "b", "c"]) == "a", "else the first row found")
        #expect(MacTable.entering(nil, in: ["a", "b", "c"]) == "a")
        #expect(MacTable.entering("a", in: [String]()) == nil, "nothing found: nothing taken")
        #expect(MacTable.entering(nil, in: [String]()) == nil)
    }
}
