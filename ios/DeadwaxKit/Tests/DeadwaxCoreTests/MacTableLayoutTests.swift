import Foundation
import Testing
@testable import DeadwaxCore

/// (Speed B - notes/ios.md "Speed B: what's redrawn (4 Dec)") A column list's layout, built once for its rows: the lines,
/// the keys' rows, the stripes and each row's place made again only when the rows' ids, their order or the headings
/// change - never at a selection's move - and a row always read from the rows as they are now, so one whose words change
/// under the same id is never drawn as it was.
@Suite struct MacTableLayoutTests {
    typealias Line = MacTable.Line<String>

    /// A row as a page hands it: its id, and words that may change under it.
    struct Row: Identifiable, Equatable {
        let id: String
        var title: String
    }

    private static func rows(_ ids: [String], _ title: String = "") -> [Row] {
        ids.map { (id: String) -> Row in Row(id: id, title: "\(id)\(title)") }
    }

    @Test func theLayoutIsTheListAsItWasDrawnInBody() {
        // the rows alone: a row's line each, the keys through them in order, every other row striped
        let plain = MacTable.Layout(rowIDs: ["a", "b", "c", "d"], lines: nil)
        #expect(plain.drawn == [.row("a"), .row("b"), .row("c"), .row("d")])
        #expect(plain.ids == ["a", "b", "c", "d"])
        #expect(plain.stripes == MacTable.stripes(plain.drawn) && plain.stripes == [false, true, false, true])
        #expect(plain.placed.map(\.at) == [0, 1, 2, 3] && plain.placed.map(\.line) == plain.drawn)
        // headings (an album's discs): the page's lines drawn, the keys through the rows alone in the order drawn, the
        // stripes starting again under each heading - as MacColumnList's body made them before
        let lines: [Line] = [.group("Disc 1"), .row("b"), .row("a"), .group("Disc 2"), .row("c")]
        let discs = MacTable.Layout(rowIDs: ["a", "b", "c"], lines: lines)
        #expect(discs.drawn == lines)
        #expect(discs.ids == MacTable.rows(lines) && discs.ids == ["b", "a", "c"])
        #expect(discs.stripes == MacTable.stripes(lines))
        #expect(discs.placed.map(\.at) == [0, 1, 2, 3, 4])
        #expect(discs.striped(2) && !discs.striped(1) && !discs.striped(0) && !discs.striped(99) && !discs.striped(-1))
        // nothing to draw
        let none = MacTable.Layout(rowIDs: [], lines: nil)
        #expect(none.drawn.isEmpty && none.ids.isEmpty && none.stripes.isEmpty && none.placed.isEmpty)
    }

    @Test func aSelectionMovingRedrawsWithTheLayoutItHad() {
        let layouts = MacTable.Layouts()
        let rows = Self.rows(["a", "b", "c"])
        let first = layouts.layout(rows, lines: nil)
        #expect(layouts.builds == 1)
        // ↑ ↓: the list drawn again with the same rows - the page's body run again, its rows made again (a new array
        // of the same rows) - the very same layout
        for _ in 0..<5 {
            let again = layouts.layout(Self.rows(["a", "b", "c"]), lines: nil)
            #expect(again.ids == first.ids && again.placed == first.placed)
        }
        #expect(layouts.builds == 1)
        // the same with headings, while they stand
        let lines: [Line] = [.group("Disc 1"), .row("a"), .row("b"), .group("Disc 2"), .row("c")]
        _ = layouts.layout(rows, lines: lines)
        _ = layouts.layout(rows, lines: lines)
        #expect(layouts.builds == 2)
    }

    @Test func aRowWhoseWordsChangeUnderItsIdIsDrawnAsItIsNow() {
        // a rename, a pin, a download finished, Fine: the row's words change, its id stays - the layout stands, and the
        // row is the page's row now, never the one the layout was made beside
        let layouts = MacTable.Layouts()
        let before = Self.rows(["a", "b", "c"])
        let layout = layouts.layout(before, lines: nil)
        var now = before
        now[1].title = "renamed"
        let kept = layouts.layout(now, lines: nil)
        #expect(layouts.builds == 1)
        #expect(kept.row("b", in: now) == Row(id: "b", title: "renamed"))
        #expect(layout.row("b", in: now)?.title == "renamed")
        #expect(kept.row("a", in: now) == now[0] && kept.row("c", in: now) == now[2])
    }

    @Test func theLayoutIsMadeAgainWhenTheRowsOrTheHeadingsChange() {
        let layouts = MacTable.Layouts()
        let rows = Self.rows(["a", "b", "c"])
        _ = layouts.layout(rows, lines: nil)
        // a sort: the same ids in another order - the stripes and the keys follow the new order
        let sorted = layouts.layout(Self.rows(["c", "a", "b"]), lines: nil)
        #expect(layouts.builds == 2 && sorted.ids == ["c", "a", "b"] && sorted.drawn == [.row("c"), .row("a"), .row("b")])
        // a row gone (Fine in Needs a look, a filter), a row come (a download landing), one id for another (an album
        // re-filed under a new id) - each made again
        _ = layouts.layout(Self.rows(["c", "a"]), lines: nil)
        #expect(layouts.builds == 3)
        _ = layouts.layout(Self.rows(["c", "a", "d"]), lines: nil)
        #expect(layouts.builds == 4)
        let moved = layouts.layout(Self.rows(["c", "a", "e"]), lines: nil)
        #expect(layouts.builds == 5 && moved.row("e", in: Self.rows(["c", "a", "e"]))?.id == "e")
        #expect(moved.row("d", in: Self.rows(["c", "a", "e"])) == nil)
        // headings given, changed, taken away: each made again, the rows the same
        let ids = Self.rows(["c", "a", "e"])
        _ = layouts.layout(ids, lines: [.group("Disc 1"), .row("c"), .row("a"), .row("e")])
        #expect(layouts.builds == 6)
        _ = layouts.layout(ids, lines: [.group("Disc 1"), .row("c"), .group("Disc 2"), .row("a"), .row("e")])
        #expect(layouts.builds == 7)
        let bare = layouts.layout(ids, lines: nil)
        #expect(layouts.builds == 8 && bare.given == nil && bare.drawn == [.row("c"), .row("a"), .row("e")])
        // fits: only the very same ids in the very same order, and the very same headings
        #expect(bare.fits(ids, lines: nil))
        #expect(!bare.fits(Self.rows(["a", "c", "e"]), lines: nil))
        #expect(!bare.fits(Self.rows(["c", "a"]), lines: nil))
        #expect(!bare.fits(ids, lines: [.row("c"), .row("a"), .row("e")]))
    }

    @Test func aRowIsNeverAnotherRowInItsPlace() {
        let layout = MacTable.Layout(rowIDs: ["a", "b", "c"], lines: nil)
        // rows that aren't the ones it was made for: a row whose place holds another id, or no place at all, is nil
        #expect(layout.row("b", in: Self.rows(["a", "x", "c"])) == nil)
        #expect(layout.row("c", in: Self.rows(["a", "b"])) == nil)
        #expect(layout.row("z", in: Self.rows(["a", "b", "c"])) == nil)
        // an id listed twice: its first place, as the lookup it replaces kept the first
        let twice = MacTable.Layout(rowIDs: ["a", "b", "a"], lines: nil)
        let rows = [Row(id: "a", title: "first"), Row(id: "b", title: "b"), Row(id: "a", title: "second")]
        #expect(twice.row("a", in: rows)?.title == "first")
    }
}
