import Foundation
import Testing
@testable import DeadwaxCore

/// (U8b - notes/ios.md "The Mac's pressing pull-down, and Sources run again in place (U8b)") The Mac's Pressing ▾ as a
/// pull-down: each pressing on one line - a menu item's second line may not draw on Catalyst - and its last item,
/// All Pressings…, the picker's sheet.
struct PressingMenuTests {
    private func row(label: String = "CD · 1997 · GB · Parlophone", note: String = "Same tracklist as the usual one",
                     kind: PressingChoice.Kind = .usual, held: Bool = false, inStore: Bool = false) -> PressingChoice {
        PressingChoice(id: "re-1", label: label, facts: "Official · 1997-05-21", note: note, kind: kind,
                       isDefault: false, held: held, inStore: inStore)
    }

    /// Its label, then after " - " its note - or, for one held, the held mark in the note's place.
    @Test func aPressingIsItsLabelThenItsNoteOrItsHeldMark() {
        #expect(Pressings.menuItem(row()) == "CD · 1997 · GB · Parlophone - Same tracklist as the usual one")
        #expect(Pressings.menuItem(row(note: "+1 bonus track: Polyethylene", kind: .differs))
                == "CD · 1997 · GB · Parlophone - +1 bonus track: Polyethylene")
        #expect(Pressings.menuItem(row(held: true)) == "CD · 1997 · GB · Parlophone - In your library")
        #expect(Pressings.menuItem(row(held: true, inStore: true)) == "CD · 1997 · GB · Parlophone - In the collection")
        // nothing to say after it: the label alone, no dash left hanging
        #expect(Pressings.menuItem(row(note: "", kind: .differs)) == "CD · 1997 · GB · Parlophone")
        // the label and the note as Core made them: data and a mark, never re-capitalized here
        #expect(Pressings.menuItem(row(label: "cd · 1997 · gb · indie", note: "No tracklist listed", kind: .none))
                == "cd · 1997 · gb · indie - No tracklist listed")
    }

    /// The pressings a page's view lists come out one line each, in its order.
    @Test func eachShownPressingIsOneLine() {
        let view = PressingsView(base: nil, defaultId: "re-1", chosenId: "re-1",
                                 shown: [row(), row(label: "Vinyl · 1997 · GB", held: true)], more: [], diffs: [:])
        #expect(view.shown.map(Pressings.menuItem) == ["CD · 1997 · GB · Parlophone - Same tracklist as the usual one",
                                                         "Vinyl · 1997 · GB - In your library"])
        #expect(view.shown.allSatisfy { !Pressings.menuItem($0).contains("\n") })
    }

    /// All Pressings…, the sheet behind the menu: as Core holds it, and titled as a menu item where it is drawn.
    @Test func allPressingsIsTheSheetsItem() {
        #expect(Pressings.allPressings == "All pressings\u{2026}")
        #expect(Pressings.allPressings.titled == "All Pressings\u{2026}")
        #expect(Pressings.moreWords(4).titled == "4 More Pressings with the Usual Tracklist")
    }
}
