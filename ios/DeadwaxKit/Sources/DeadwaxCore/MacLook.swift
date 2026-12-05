import Foundation

// The Mac redesign's sizes (notes/ios.md "The Mac redesign, slice R1: the frame and the shared pieces"; the build plan's
// section 2): the window as James approved it on the design canvas, "the web app's look, a touch more vintage" -
// dw.css, kept beside the app at ios/design/dw.css and held to these number by number by tests/test_ios_mac_look.py.
// In points, dw.css's CSS px.
//
// These are the Mac's alone: the iPhone draws none of them. MacFrame's web-held sizes (the sidebar 232, the panel 470,
// the bar 72) and their vectors stay as they are, the web's own; the Mac draws these instead, slice by slice - the
// sidebar from R1, the panel from R3's dock, the bar from R4's. MacFrame's breakpoint (1280) and smallest window
// (880 x 600) stay in use.

public enum MacLook {
    // MARK: the frame

    /// .side: the sidebar's width.
    public static let sidebarWidth: Double = 220
    /// The side panel's width, as the drawings draw it (the panel's inline 400px - not one of dw.css's rules).
    public static let panelWidth: Double = 400
    /// .player: the player bar's height.
    public static let barHeight: Double = 66
    /// .titlebar: the title strip's height, under the window's traffic lights.
    public static let titleHeight: Double = 28
    /// .bar: a page's toolbar.
    public static let toolbarHeight: Double = 40
    /// .status: the status bar under the page.
    public static let statusHeight: Double = 24
    /// Edit an album's folder list (the drawing's inline 398px, beside the editor).
    public static let folderListWidth: Double = 398
    /// (The sidebar and the panel drag, U5b - App Design's answers 13 and 14 of 4 Dec; notes/ios.md "The sidebar and the
    /// panel drag (U5b)") How far each drags (MacFrameSizes): the sidebar from 200 - measured, every page's name in it
    /// whole there - to 280, sidebarWidth its default; the panel from panelWidth, its least and its default, to 520; and
    /// a drawer over the page never so wide that less than this of the page shows beside it.
    public static let sidebarLeast: Double = 200
    public static let sidebarMost: Double = 280
    public static let panelMost: Double = 520
    public static let pageBesideDrawer: Double = 200
    /// (U5b, answers 16 and 19) The strip over the sidebar's edge and the panel's that drags it, inside the part it sizes
    /// - and VoiceOver's adjust there, a step.
    public static let edgeHandle: Double = 8
    public static let edgeStep: Double = 10

    // MARK: lists

    /// .cols: a list's column headers.
    public static let headerHeight: Double = 24
    /// .row: a list's row.
    public static let rowHeight: Double = 30
    /// .row.grp: a group's heading row inside a list.
    public static let groupRowHeight: Double = 26

    // MARK: lists' columns that drag (U5a)

    /// (Columns that drag, U5a - App Design's answers 2, 3, 11 and 16 of 4 Dec; notes/ios.md "Columns that drag (U5a)")
    /// A list's column rules that drag (MacColumnList, Core's MacColumns). No dw.css rule or drawing has any of them:
    /// these are the answers' own numbers.
    ///
    /// The strip over a header's rule that takes its drag: this wide, centred on the rule.
    public static let columnHandle: Double = 8
    /// A fixed column's least: this share of its own width, never under `columnLeast` - and never wider than its own.
    public static let columnLeastShare: Double = 0.6
    public static let columnLeast: Double = 40
    /// A fixed column's most: this many times its own width.
    public static let columnMostTimes: Double = 2.5
    /// A flexible column's least - and the list's name's (its first flexible column), before Row Size's cover growth.
    public static let flexibleColumnLeast: Double = 120
    public static let nameColumnLeast: Double = 160
    /// VoiceOver's adjust on a column's header: this many points a step.
    public static let columnStep: Double = 10
    /// (Answer 11) The sort's caret this far after its column's word (dw.css's .btn gap, as DWPopUp's).
    public static let columnCaretGap: Double = 6

    // MARK: the sidebar

    /// .nav: a sidebar row.
    public static let navRowHeight: Double = 26
    /// .find: a search field in its well - the sidebar's, a toolbar's Find.
    public static let findHeight: Double = 28

    // MARK: controls

    /// .btn and .btn.sm: a button, and a small one.
    public static let buttonHeight: Double = 26
    public static let smallButtonHeight: Double = 22
    /// .in: a text field.
    public static let fieldHeight: Double = 24
    /// .field > label: a field's label, right-aligned to its field.
    public static let labelWidth: Double = 84
    /// .seg button and .seg.lg button: a segment, and a large one (a toolbar's Grid | List).
    public static let segmentHeight: Double = 20
    public static let largeSegmentHeight: Double = 24
    /// .chip: a chip.
    public static let chipHeight: Double = 19
    /// .count: a count's badge (a sidebar row's).
    public static let countHeight: Double = 17
    /// .groove: the groove between a toolbar's groups.
    public static let grooveHeight: Double = 20

    // MARK: folder tabs

    /// .tabs: the strip folder tabs sit on.
    public static let tabStripHeight: Double = 35
    /// .tab and .tab.on: a tab, and the one chosen (taller, its foot over the strip's edge).
    public static let tabHeight: Double = 26
    public static let chosenTabHeight: Double = 29

    // MARK: the player's keys

    /// .key and .key.big: a transport key, and Play's.
    public static let keySize: Double = 34
    public static let bigKeySize: Double = 46
    /// .tog: Shuffle's and Repeat's toggles.
    public static let toggleSize: Double = 30

    // MARK: a Grid tile's play button (U3a)

    /// (Play in one action, U3a - App Design's answer 3 of 3 Dec; notes/ios.md "Play in one action (U3a)") The play
    /// button on a Grid tile's cover while the pointer is over it (MacCoverPlay): a square this wide, this far in from the
    /// cover's left and bottom edges, the player bar's Play glyph this size, on the page's ground at this opacity. No
    /// dw.css rule or drawing has it: these are the answer's own numbers.
    public static let coverPlaySize: Double = 28
    public static let coverPlayInset: Double = 6
    public static let coverPlayGlyph: Double = 12
    public static let coverPlayGround: Double = 0.85

    // MARK: type to select (U6a)

    /// (U6a - App Design's answer 3 of 4 Dec; notes/ios.md "The Mac's keys and selection (U6a)") How long a list waits,
    /// in seconds, for the next character typed to go on the same word (MacTypeSelect): typed within it, the word grows;
    /// typed after it, a new word begins. No dw.css rule or drawing has it: the answer's own number.
    public static let typeSelectPause: Double = 1

    // MARK: a Find's words selected (U6a)

    /// (U6a, App Design's answers 5 and 6) Edit > Find (⌘F) and ⌘2 put the cursor in a Find with its words selected: the
    /// field takes the cursor a moment after it is asked (UIKit's), so the select-all waits for it - looked for every
    /// `selectAllWait` seconds, `selectAllAsks` times at most (a quarter of a second in all), and never sent to anything
    /// but a field with the cursor. Own numbers: nothing drawn has them.
    public static let selectAllWait: Double = 0.04
    public static let selectAllAsks = 6

    // MARK: a Grid tile's words (U6b)

    /// (U6b - dw.css's `.mtile > .w` and `.mtile > .w::before`; notes/ios.md "The Mac's pointer (U6b)") A Mac Grid
    /// tile's words begin this far under its cover (`margin-top: 7px`); the ground behind them - the selection's while
    /// the tile is selected, the pointer's while it is over them - reaches this far past them each side and this far above
    /// and below (`inset: -3px -6px`), so the words don't move.
    public static let tileWordsGap: Double = 7
    public static let tileWordsReach: Double = 6
    public static let tileWordsRise: Double = 3
}
