import DeadwaxCore
import SwiftUI
import UIKit.UIGestureRecognizerSubclass

/// A column of a list (MacColumnList): its header's words and its width - a fixed number of points, or a share of what
/// the fixed ones leave (Core's MacTable.Width, the drawings' `grow`) - and (Columns that drag, U5a) its key: what this
/// Mac keeps of it is kept under it, so it never changes - the page's column enum's raw value, or a word of its own for
/// an untitled column (the checkbox, the •••).
struct MacListColumn: Equatable {
    let title: String
    let width: MacTable.Width
    let key: String
}

/// A column list (dw.css's .cols and .row - the redesign, slice R2, notes/ios.md "The redesign, slice R2: Albums and
/// Artists, and the Library's top"): the Albums and Artists pages' rows, as the design's Albums.dc.html and
/// Artists.dc.html draw them.
///
/// - The header strip (.cols): 24 tall, its gradient, the label colour at 11.5 semibold, each column's cell 10 in from
///   its edges with a rule between, the frame's rule under it.
/// - Each row (.row) on the row line's rule, its cells as the header's, every other row striped (.row.alt, Core's
///   MacTable.stripes); the selected one (.row.on) in the selection's fill, its purple edge inset and its words. (The
///   Mac's Row Size) As tall as View > Row Size says - 30, 40 or 52 (MacRowSize.rowHeight, the environment's
///   `macRowSize`) - its words centred in it at their own size; the header (24) and a heading's row (26) never change.
/// - Widths from Core's MacTable.widths over the list's own width - and (Columns that drag, U5a - notes/ios.md "Columns
///   that drag (U5a)") from what this Mac keeps of the list once its `key` has anything kept (MacColumns.widths). The
///   build plan's section 4 said Catalyst can't resize a column: a list draws its own header, so its rules drag by
///   hand (`handles`); nothing reorders a column.
/// - A click selects a row; a double-click opens it (MacTable.clicked). With the list focused (a click gives it the
///   keyboard), ↑ and ↓ move the selection, Home and End go to either end (MacTable.moved), and Return opens the row
///   selected (MacTable.returned) - Platform's `listKeys`, the one place the list hears a key. Space is never the
///   list's. The selection follows the rows: kept while its row is listed, else none (MacTable.kept), never another row
///   in its place; brought into view as it moves. (Its review) ⌘↑ and ⌘↓ go to the ends; another modified key isn't
///   the list's.
/// - (Its review) What the page hangs on each row, `menu` - Albums' right-click, the album page's •••'s items
///   (AlbumRightClick, as the tiles' and the rows' before R2 had it): applied to the whole row, its whole height and
///   every column, so a right-click anywhere on it is the row's.
/// - VoiceOver reads a row as one element, its cells in order, selected when it is; its action opens it.
/// - (R5's review) `lines`, for a list with headings - an album's discs: each a heading's row (.row.grp, 26 tall, the
///   label's words 10 in, a header for VoiceOver) or a row by its id, in order; the stripes start again under each
///   heading (MacTable.stripes), and only the rows are selected, moved through or opened. nil: the rows alone.
/// - (R6's review - notes/ios.md "The redesign, slice R6: an artist") Three things a page may ask, each nothing unless
///   it does, so every other list draws and answers as before:
///   - `controls`, the columns whose cells hold buttons (an artist's Play, Open and Get; an album's •••): a double-click
///     there is the button's own, never the row's (MacTable.opens) - the row opens from its other columns.
///   - `voice`, a row read as one element of its own words, its buttons its actions (`.ignore`, the words, the
///     actions), for a row whose buttons `.combine` would read into its label (an artist's discography).
///   - `flow`, the list as a section of a page that scrolls itself (an artist's, three lists long): no box and no scroll
///     view of its own - its header and rows lines of the page's lazy stack, made only as they come into view (and only
///     then their covers asked). The page lays the columns over its own width and hears the keys (MacListFlow).
/// - (U4b - notes/ios.md "The Mac editor's keys (U4b)"; App Design's answers 5 and 16) `ticks`, one thing more a page may
///   ask, nothing unless it does: its own clicks (Edit album's Tags, whose click ticks a row). Every click on a row - a
///   double-click's two included - is handed to the page with the keys held (MacListClick: ClickKeys.held, read
///   from UIKit, as SwiftUI's tap can't say them on Catalyst), and what the page takes is the page's alone: nothing of
///   the list's follows, a double-click opening nothing. The rows the page has ticked are drawn in the selection's look
///   (.row.on); the row selected - the cursor, which ↑ ↓ move and Return opens - in its edge alone over that, or over a
///   row's own ground. VoiceOver's action is the page's click then, not the opening.
/// - (Speed B - notes/ios.md "Speed B: what's redrawn (4 Dec)") The lines, the rows the keys move through, the stripes and
///   each row's place are built once for the rows and the headings (Core's MacTable.Layouts, kept in `built`) - made
///   again only when the rows' ids, their order or the headings change, never as the selection moves. Only ids are
///   kept: each row drawn is read from `rows` as the page hands them now, so a row whose words change under its id is
///   drawn as it is now.
/// - (Columns that drag, U5a; App Design's answers of 4 Dec) Three things more a page may ask, each nothing unless it
///   does. Every list, asked or not, has two things of U5a's: VoiceOver reads each column's header as an element of its
///   own (answer 19), and the header carries the right-click (nothing in it on a list with no `key`). A list with no
///   `key` otherwise draws, clicks and reads its rows as before, at MacTable's widths, no rule dragging:
///   - `key`, the list's name in what this Mac keeps (MacColumnStore): its rules between two sizeable columns drag
///     (an 8 pt strip over each, MacLook.columnHandle - the rule lit in the selection's border colour while the pointer
///     is over its strip and while it drags, out on release, lit again as the pointer re-enters; a rule with no strip
///     never lit), the column left of the rule growing by what the one right of it gives, each between its least and
///     most (Core's MacColumns); the widths kept once the drag ends, never while it runs - the rule's own two columns
///     alone - and never rewritten by a narrow window. Its header's right-click: Reset Columns. A sizeable column's
///     header has VoiceOver's adjust, 10 points a step.
///   - `hideable`, its columns hide: every sizeable one but the name, from the header's right-click (each a tick, then
///     Reset Columns) and View > Columns while the list is the one in front (MacColumnsFront).
///   - `sort`, its order as the header shows it (MacListSort): the arrow after the sorted column's word, a sortable
///     column's header a button handing its click to the page - which orders the rows - and the selection brought into
///     view once they're reordered. Drawn only when passed.
///   Speed B holds: what's kept and the live drag change the widths, never the layout - `built` is made again only as
///   the rows' ids, their order or the headings change - so a drag redraws the rows on screen at their new widths and
///   builds nothing.
/// - (U6c-1 - notes/ios.md "Requests on the shared list (U6c-1)"; u6c-build.md, App Design's answers of 5 Dec) Five
///   things more a page may ask, each nothing unless it does - Requests' table, the one list that asks them:
///   - `rowHeight`, its rows' height its own (Requests' 34 at Small), and `coverGrowth`, its cover's growth from Small
///     that the name's least grows by (its 22 cover's).
///   - `below`, a line under a row's cells inside the row (Requests' note, U2c): on the row's ground, selected,
///     striped, lit and dimmed with it, part of its one element for VoiceOver - laid as wide as the columns before
///     the buttons, and as tall as it is: the LazyVStack measures each row as it comes, never the layout.
///   - `scrollsAtLeast`, its columns never squeezed: narrower than their least (MacColumns.leastTotal, hidden columns
///     left out), its header and rows scroll sideways together - the header still put as the rows scroll down, and a
///     sideways scroll letting the lit row go as any scroll does. (Its fix round) The name held at the width a drag or
///     VoiceOver's adjust let it go, so the rule beside it draws again where it was let go - (its second fix) only on a
///     table already scrolling as it's let go: on one that isn't, a hold is let go, so a drag on a wide page never
///     makes a narrower one scroll. A list in a box of its own only: never one that flows in its page (`flow`), which
///     has no box to scroll.
///   - `dimmed`, a row dimmed whole, its ground and stripe with it.
///   And one for every list in a box of its own (answer 10): the pointer's light lets go whenever the rows come, go or
///   move (`layout.ids`) - written only while a row is lit (MacHover.clear). Not a list that flows in its page (the
///   artist page's): `flowing` has no view of its own to hear its ids on, so a row arriving there under a still pointer
///   leaves the old one lit until the pointer moves (its fix round: accepted, not built). `MacListSort.defaultOrder`,
///   an order with no column (Requests'): Default Order under Reset Columns in the header's right-click and View >
///   Columns, dimmed while it's the order.
struct MacColumnList<Row: Identifiable, Cell: View, Menu: ViewModifier>: View where Row.ID == String {
    let columns: [MacListColumn]
    let rows: [Row]
    var lines: [MacTable.Line<String>]? = nil
    /// (R6's review) The columns whose cells hold buttons: a double-click there is the button's. None: the whole row.
    var controls: Set<Int> = []
    /// (R6's review) A row read as one element of its own words and actions. nil: its cells in order (`.combine`).
    var voice: ((Row) -> MacRowVoice)? = nil
    /// (R6's review) The list as a section of the page's own lazy stack. nil: the list's own box, scrolling itself.
    var flow: MacListFlow? = nil
    /// (U4b) The page's own clicks, and the rows it draws ticked (Tags'). nil: a click selects and a double-click opens.
    var ticks: MacListTicks<Row>? = nil
    /// (U5a) The list's name in what this Mac keeps of its widths and hidden columns - one per list kind (Albums' Yours
    /// and All share one). nil: nothing kept, no rule drags, nothing hides - the list as before U5a.
    var key: String? = nil
    /// (U5a) Its columns hide, from the header's right-click and View > Columns: the browsing lists'.
    var hideable = false
    /// (U5a) Its order as the header shows it. nil: no arrow, and a header's click does nothing.
    var sort: MacListSort? = nil
    /// (U6a) Each row's name - its first words column: an album's, an artist's, a playlist's or a song's name, a
    /// person's, a folder's - for type to select (MacTypeSelect). nil: nothing typed selects (a list with no such column).
    var named: ((Row) -> String)? = nil
    /// (U6a) Its selection is one Escape and a click on its ground let go (App Design's answer 1: picked to act on or to
    /// read about). False: never - a list whose selection is what the page beside it shows or edits.
    var letsGo = false
    /// (U6a) One more each time the page's Find hands it the keyboard (Return, ↓): focused, on its selection while it is
    /// listed, else on its first row (MacTable.entering).
    var focusAsked = 0
    /// (U6c-1, answer 2) Its rows' height, its own (Requests' - MacRowSize.requestRowHeight, 34 at Small). nil: View >
    /// Row Size's, as every list's.
    var rowHeight: Double? = nil
    /// (U6c-1, answer 2) Its cover's growth from Small, which the name's least grows by (Requests' 22 cover -
    /// MacRowSize.requestCoverGrowth). nil: every list's (MacRowSize.coverGrowth).
    var coverGrowth: Double? = nil
    /// (U6c-1, answer 7) What a row draws under its cells, inside the row (Requests' note) - handed whether the row is
    /// drawn selected - laid as wide as the columns before the buttons. nil (or nil for a row): its cells alone.
    var below: ((Row, Bool) -> AnyView?)? = nil
    /// (U6c-1, answer 8) Its columns never squeezed: a page narrower than their least scrolls its header and rows
    /// sideways together, the name held at the width a drag let it go while they scroll (its fix round, and its
    /// second). False: laid over the page's width, as every list. Not for a list that flows in its page (`flow`): it
    /// lays its lines in the page's own stack, with no box to scroll sideways.
    var scrollsAtLeast = false
    /// (U6c-1, answer 9) A row drawn dimmed, whole - its ground and stripe with it. nil: none.
    var dimmed: ((Row) -> Bool)? = nil
    @Binding var selected: String?
    /// A row opened - Return, a double-click, VoiceOver's action.
    let open: (Row) -> Void
    /// (Its review) What the page hangs on a row: its right-click (AlbumRightClick), or nothing (EmptyModifier).
    let menu: (Row) -> Menu
    /// Each row's cell in the column at that index.
    @ViewBuilder let cell: (Row, Int) -> Cell

    @FocusState private var focused: Bool
    /// (The Mac's Row Size) How tall each row is: View > Row Size's, as this Mac keeps it.
    @Environment(\.macRowSize) private var rowSize
    /// (Speed B) The list's layout, built once for its rows and headings - and, as a section of a page, its lines' keys.
    @State private var built = MacListBuilt()
    /// (U5a) The rule being dragged and how far, while it is: the widths drawn from it - kept once, as it ends.
    @GestureState private var drag: MacColumnDrag? = nil
    /// (U5a) The rule the pointer is over: its own, so only the rules redraw as the pointer moves.
    @State private var hover = MacColumnHover()
    /// (U5a) The list as View > Columns reaches it while it shows - a list that offers hiding.
    @State private var front = MacColumnsFront()
    /// (U5a) How many sheets deep the list is drawn: View > Columns' while it's the deepest.
    @Environment(\.macSheetLevel) private var level
    /// (U5a, the scroll after a sort) The rows' ids as a sortable header was clicked: the selection brought into view
    /// once they're reordered.
    @State private var sortedFrom: [String]? = nil
    /// (U6a) The word typed so far - held, never drawn from: a keystroke redraws nothing but the selection it moves.
    @State private var word = MacTypedWord()
    /// (U6b) The row the pointer is over: its own, read only by the rows' grounds (MacRowGround), so the pointer moving
    /// redraws a ground, never a line or the list - and makes no layout.
    @State private var pointer = MacHover()

    var body: some View {
        if let flow {
            flowing(flow)
        } else {
            box
        }
    }

    /// The list in a box of its own - every page's but a page that scrolls itself: the body before R6's review, as it was.
    @ViewBuilder private var box: some View {
        // (Speed B) the lines, the keys' rows (the rows alone, in the order drawn), the stripes and each row's place:
        // the list's own, made again only as its rows' ids or its headings change - each row read from `rows` now
        let layout = built.layouts.layout(rows, lines: lines)
        GeometryReader { (room: GeometryProxy) in
            // (U5a) the columns drawn and their widths: as kept, a rule's live drag on top - never the layout
            let fit = self.fit(Double(room.size.width))
            VStack(spacing: 0) {
                header(fit)
                ScrollViewReader { (proxy: ScrollViewProxy) in
                    ScrollView(.vertical) {
                        LazyVStack(spacing: 0) {
                            ForEach(layout.placed, id: \.line) { (placed: MacTable.Layout.Placed) in
                                switch placed.line {
                                case .group(let title):
                                    heading(title)
                                case .row(let id):
                                    if let row = layout.row(id, in: rows) {
                                        line(row, striped: layout.striped(placed.at), fit: fit)
                                            .modifier(menu(row))
                                            .id(row.id)
                                    }
                                }
                            }
                        }
                        // (U6a, App Design's answer 2) the ground under the last row, the box's height at least: a
                        // plain click there lets the selection go - a row's own click in front of it
                        .frame(minHeight: letsGo ? max(0, room.size.height - CGFloat(MacLook.headerHeight)) : nil,
                               alignment: .top)
                        .background {
                            if letsGo { MacListGround { groundClicked() } }
                        }
                    }
                    .onChange(of: selected) { (_: String?, now: String?) -> Void in
                        guard let now else { return }
                        // (U6b's review) rows moved with no scroll event: the pointer's light lets go
                        pointer.clear()
                        proxy.scrollTo(now)
                    }
                    // (the Mac's Row Size, after review) rows taller or shorter move the one selected: brought back
                    // into view
                    .onChange(of: rowSize) { (_: MacRowSize, _: MacRowSize) -> Void in
                        guard let selected else { return }
                        pointer.clear()
                        proxy.scrollTo(selected)
                    }
                    // (U5a, answer 12) after the list's own header was clicked, the selection brought into view once
                    // the rows are reordered - never for a new answer, which a list being scrolled isn't moved for
                    .onChange(of: layout.ids) { (_: [String], now: [String]) -> Void in
                        guard let from = sortedFrom else { return }
                        sortedFrom = nil
                        guard MacColumns.reordered(from, now), let selected else { return }
                        pointer.clear()
                        proxy.scrollTo(selected)
                    }
                    // (its review) a click whose order left the rows as they were: nothing waits for them, so a later
                    // answer reordering the same rows never scrolls
                    .onChange(of: sort?.sorted) { (_: MacColumns.Sorted?, _: MacColumns.Sorted?) -> Void in
                        if sortedFrom == layout.ids { sortedFrom = nil }
                    }
                }
            }
            // (U6c-1, answer 8) a list whose columns are never squeezed: laid over their least where the page is
            // narrower, its header and rows scrolling sideways together - nothing for any other list
            .modifier(MacListSideways(laid: scrollsAtLeast ? fit.total : nil, room: room.size))
        }
        .focusable()
        .focused($focused)
        .focusEffectDisabled()
        .listKeys { (key: ListKey) -> KeyPress.Result in pressed(key, ids: layout.ids) }
        .onChange(of: layout.ids) { (_: [String], now: [String]) -> Void in
            // (U6c-1, App Design's answer 10) rows came, went or moved with no scroll to say so - a download arriving
            // or finishing, Find narrowing, a new answer: the pointer's light lets go, the row now under it lighting as
            // the pointer moves (MacHover writes only while a row is lit)
            pointer.clear()
            let kept = MacTable.kept(selected, in: now)
            if kept != selected { selected = kept }
        }
        // (U6a, answer 3) type to select, through the selection as ↑ and ↓ move it - the layout as kept, never made
        .typeSelects { (characters: String, held: MacMenu.Modifiers) -> KeyPress.Result in
            typed(characters, held: held, in: layout)
        }
        // (U6a, answer 4) the page's Find hands it the keyboard
        .onChange(of: focusAsked) { (_: Int, _: Int) -> Void in entered(layout.ids) }
        // (U6a, answer 1) Escape lets its selection go while it is the list in front's
        .macLetsGo(letsGo, holding: selected != nil) { selected = nil }
        .modifier(MacColumnsShowing(front: front, line: "box", level: level, on: offersHiding))
    }

    // MARK: a section of a page (R6's review)

    /// The header and the lines, each a line of the page's own lazy stack - no box, no scroll view, no GeometryReader:
    /// the columns over the page's width (`flow.width`), each line found in the page's scroll view by its key - the
    /// ForEach's own identity, which a lazy stack scrolls to before the row is made. The page hears the keys, keeps the
    /// selection among the rows and brings it into view (MacListFlow); a click here tells it (`flow.clicked`).
    @ViewBuilder private func flowing(_ flow: MacListFlow) -> some View {
        // (Speed B) the list's layout and its lines' keys, each made again only as its rows' ids, its headings or its
        // name change - each row read from `rows` now
        let layout = built.layouts.layout(rows, lines: lines)
        let fit = self.fit(flow.width)
        let keyed = built.keyed(layout, flow: flow)
        header(fit)
            .modifier(MacColumnsShowing(front: front, line: "\(flow.name)^", level: level, on: offersHiding))
        ForEach(keyed) { (entry: MacListFlow.Keyed) in
            switch entry.item {
            case .group(let title):
                heading(title)
                    .modifier(MacColumnsShowing(front: front, line: entry.id, level: level, on: offersHiding))
            case .row(let id):
                if let row = layout.row(id, in: rows) {
                    line(row, striped: layout.striped(entry.at), fit: fit)
                        .modifier(menu(row))
                        .modifier(MacColumnsShowing(front: front, line: entry.id, level: level, on: offersHiding))
                }
            }
        }
    }

    // MARK: the columns (U5a)

    /// The columns as Core's MacColumns sees them: each by its key, sizeable when titled, not "#" and not `controls`.
    private var rules: [MacColumns.Column] {
        columns.indices.map { (index: Int) -> MacColumns.Column in
            MacColumns.Column(key: columns[index].key, title: columns[index].title, width: columns[index].width,
                              control: controls.contains(index))
        }
    }

    /// Whether View > Columns reaches this list while it shows.
    private var offersHiding: Bool { key != nil && hideable }

    /// Each column's words as its header draws them - the header's right-click's and View > Columns'.
    private var words: [String] {
        columns.indices.map { (index: Int) -> String in columns[index].title.titled }
    }

    /// The columns drawn over `total` points: those shown, each as wide as what's kept says - MacTable.widths with
    /// nothing kept, so a list with no `key` is drawn as before - and a rule's drag in progress on top.
    private func fit(_ total: Double) -> MacColumnFit {
        let kept = key.map { (list: String) -> MacColumns.Kept in MacColumnStore.shared.kept(list) } ?? MacColumns.Kept()
        let every = rules
        // (U5a) a list that offers hiding: View > Columns' reach of it told its columns as they're drawn now - (its
        // review) observed, so the menu follows a page's columns changing with its width (Playlists' Whose and Changed)
        if offersHiding {
            front.told(key ?? "", columns: every, words: words)
        }
        // (U6c-1, answer 5) and its Default Order, View > Columns' item under Reset Columns: none on a list whose order
        // has no such item (every list but Requests)
        if offersHiding {
            let put = putsDefault
            front.toldOrder(put == nil ? nil : sort?.sorted != nil, put: put)
        }
        let shown = MacColumns.shown(every, hidden: hideable ? kept.hidden : [])
        let drawn = shown.map { (index: Int) -> MacColumns.Column in every[index] }
        let grow = coverGrowth ?? rowSize.coverGrowth
        // (U6c-1, answer 8) a list whose columns are never squeezed: laid over their least where the page is narrower
        let laid = scrollsAtLeast ? max(total, MacColumns.leastTotal(drawn, kept: kept, grow: grow)) : total
        let base = MacColumns.widths(drawn, kept: kept, total: laid, grow: grow)
        let leasts = MacColumns.leasts(drawn, grow: grow)
        let mosts = MacColumns.mosts(drawn)
        let widths = drag.map { (now: MacColumnDrag) -> [Double] in
            MacColumns.dragged(base, rule: now.rule, by: now.by, leasts: leasts, mosts: mosts)
        } ?? base
        return MacColumnFit(shown: shown, drawn: drawn, kept: kept, base: base, widths: widths, leasts: leasts,
                            mosts: mosts, drags: key == nil ? [] : MacColumns.drags(drawn), controls: controls,
                            total: laid, scrolls: laid > total)
    }

    // MARK: the header

    private func header(_ fit: MacColumnFit) -> some View {
        HStack(spacing: 0) {
            ForEach(fit.shown, id: \.self) { (index: Int) in
                let at = fit.position(index)
                // (U5a, answer 11) the sort's arrow 6 after the sorted column's word, in the header's label colour
                HStack(spacing: CGFloat(MacLook.columnCaretGap)) {
                    Text(columns[index].title.titled)
                    if let sorted = sort?.sorted, sorted.key == columns[index].key {
                        DWCaret(colour: DWPalette.label)
                            .rotationEffect(MacColumns.pointsUp(sorted.direction) ? .degrees(180) : .zero)
                    }
                }
                .lineLimit(1)
                // .cols > div: padding 0 10px
                .padding(.horizontal, 10)
                .frame(width: CGFloat(fit.width(index)), alignment: .leading)
                .frame(maxHeight: .infinity)
                .overlay(alignment: .trailing) {
                    // .cols > div's rule, none after the last (:last-child) - (U5a, answer 16) lit while its strip
                    // has the pointer or drags
                    if at < fit.shown.count - 1 {
                        MacHeaderRule(rule: at, hover: hover, drags: fit.draggable(at), dragging: drag?.rule == at)
                    }
                }
                // (U5a, answer 19) each column's header an element of its own
                .modifier(MacHeaderVoice(title: columns[index].title.titled, said: said(index),
                                         sorts: sorts(index), adjust: adjust(at, fit: fit)))
            }
        }
        .font(Typeface.Mac.text(.label).weight(.semibold))
        .foregroundStyle(DWPalette.label)
        .frame(height: CGFloat(MacLook.headerHeight))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MacPalette.columnsFace)
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.frame) }
        .overlay(alignment: .topLeading) { handles(fit) }
        .accessibilityElement(children: .contain)
        // (U5a, answers 5 and 6) the header's right-click: the columns that hide, then Reset Columns
        .macContextMenu { columnsMenu() }
    }

    /// (U5a, answers 3 and 16) An 8 pt strip over each rule that drags, centred on it: the pointer over it lights its
    /// rule, and a drag moves it by the neighbour rule (MacColumns.dragged) - the widths drawn from the gesture's own
    /// state while it runs, in the window's space (`.global`) so the strip moving under the pointer never feeds back, and
    /// kept once as it ends - the light out then, lit again only as the pointer comes back over a strip. No click and
    /// no double-click of its own: a click on a rule does nothing.
    @ViewBuilder private func handles(_ fit: MacColumnFit) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(fit.drags.indices, id: \.self) { (rule: Int) in
                if fit.drags[rule] {
                    Color.clear
                        .frame(width: CGFloat(MacLook.columnHandle))
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .onHover { (inside: Bool) -> Void in hover.over(rule, inside) }
                        // (its review) a strip gone under the pointer - its column hidden, the page pushed over - lets
                        // go of the light, which .onHover never hears of
                        .onDisappear { hover.over(rule, false) }
                        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .updating($drag) { (now: DragGesture.Value, state: inout MacColumnDrag?, _: inout Transaction) in
                                state = MacColumnDrag(rule: rule, by: Double(now.translation.width))
                            }
                            .onEnded { (now: DragGesture.Value) -> Void in
                                dragged(rule, by: Double(now.translation.width), fit: fit)
                            })
                        .offset(x: CGFloat(fit.edge(rule) - MacLook.columnHandle / 2))
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // (App Design's answer 16, restated - as U5b's frame edges) out on release: the gesture's state reset by a
        // drag let go or cancelled puts the light out even with the pointer still on the strip, or gone from it with
        // no .onHover(false) while the button was down (a rule dragged to its least) - lit again as the pointer
        // comes back over a strip
        .onChange(of: drag == nil) { (_: Bool, released: Bool) -> Void in
            if released { hover.out() }
        }
    }

    /// (U5a, answers 5 and 6) The header's right-click: on a list that offers hiding, each column that can hide a tick,
    /// ticked while it shows (as View > Columns has them), then Reset Columns under a divider - on any other list with a
    /// key, Reset Columns alone. Nothing on a list with none. Reset Columns dimmed while nothing of the list's is kept.
    @ViewBuilder private func columnsMenu() -> some View {
        if let key {
            let menu = MacColumns.menu(rules, words: words, kept: MacColumnStore.shared.kept(key))
            if hideable {
                ForEach(menu.choices, id: \.key) { (choice: MacMenu.Columns.Choice) in
                    Toggle(choice.words, isOn: Binding(get: { choice.shown }, set: { (_: Bool) -> Void in
                        MacColumnStore.shared.toggle(choice.key, in: key)
                    }))
                }
                Divider()
            }
            Button(MacMenu.Words.resetColumns.titled) { MacColumnStore.shared.reset(key) }
                .disabled(!menu.kept)
            // (U6c-1, App Design's answer 5) under it, on a list whose default order has no column (Requests'): the
            // default put back - dimmed while it is the order
            if let put = putsDefault {
                Button(MacMenu.Words.defaultOrder.titled, action: put)
                    .disabled(sort?.sorted == nil)
            }
        }
    }

    /// (U5a, answer 19) A sorted column's VoiceOver value: "sorted, most first".
    private func said(_ index: Int) -> String? {
        guard let sort, let sorted = sort.sorted, sorted.key == columns[index].key else { return nil }
        return MacColumns.said(sort.kinds[sorted.key] ?? .text, sorted.direction)
    }

    /// (U5a, answer 9) A sortable column's click: handed to the page, which orders the rows - the selection brought into
    /// view once they're reordered, in a box of the list's own (a list that flows in its page is the page's to scroll).
    /// nil for a column that doesn't sort, and with no `sort`.
    private func sorts(_ index: Int) -> (() -> Void)? {
        guard let sort, sort.kinds[columns[index].key] != nil else { return nil }
        let column = columns[index].key
        return reordering { sort.clicked(column) }
    }

    /// (U6c-1, App Design's answer 5) Default Order, on a list whose default order has no column
    /// (MacListSort.defaultOrder - Requests'): handed to the page, the selection brought into view as after a column's
    /// click. nil on every other list.
    private var putsDefault: (() -> Void)? {
        guard let put = sort?.defaultOrder else { return nil }
        return reordering(put)
    }

    /// (U5a, answer 12) An order chosen from the header - a column's click, or (U6c-1) Default Order: the rows' ids as
    /// they are noted first, so the selection is brought into view once they're reordered (in a box of the list's own),
    /// then the page chooses.
    private func reordering(_ choose: @escaping () -> Void) -> () -> Void {
        {
            if flow == nil { sortedFrom = built.layouts.layout(rows, lines: lines).ids }
            choose()
        }
    }

    /// (U5a, answer 19) VoiceOver's adjust on a sizeable column's header: 10 points a step (MacLook.columnStep), by its
    /// right rule where that drags, else its left - kept as a drag's end keeps it. nil where neither rule drags.
    private func adjust(_ at: Int, fit: MacColumnFit) -> ((Double) -> Void)? {
        guard let key, let rule = MacColumns.rule(adjusting: at, drags: fit.drags) else { return nil }
        return { (steps: Double) -> Void in
            guard let now = MacColumns.adjusted(fit.base, column: at, by: steps * MacLook.columnStep, drags: fit.drags,
                                                leasts: fit.leasts, mosts: fit.mosts) else { return }
            // (its review) a step that moved nothing - the column at its least or most - keeps nothing, as a drag's
            guard now != fit.base else { return }
            // (U6c-1's fix round, App Design's 2) the same path as a drag's end: on a list that scrolls sideways, the name
            // held at the width it was adjusted to - (its second fix) while the table scrolls, let go while it doesn't
            MacColumnStore.shared.keep(MacColumns.keeping(now, rule: rule, of: fit.drawn, into: fit.kept,
                                                          holdsName: scrollsAtLeast, scrolling: fit.scrolls),
                                       for: key)
        }
    }

    /// (U5a) A drag's end: the widths it leaves kept, once - the rule's own two columns as they were let go
    /// (MacColumns.keeping, App Design's ruling of 4 Dec) - and nothing for a drag that moved nothing.
    private func dragged(_ rule: Int, by delta: Double, fit: MacColumnFit) {
        guard let key else { return }
        let now = MacColumns.dragged(fit.base, rule: rule, by: delta, leasts: fit.leasts, mosts: fit.mosts)
        guard now != fit.base else { return }
        // (U6c-1's fix round, App Design's 2) on a list that scrolls sideways, the name held at the width it was let go
        // too - laid over that, the table wider and scrolling, the rule draws again where it was let go. (Its second
        // fix) Only on a table already scrolling as it's let go (`fit.scrolls`): on one that isn't, the name takes what's
        // left, where it was let go already, and a hold is let go - so a narrower page never scrolls for it
        MacColumnStore.shared.keep(MacColumns.keeping(now, rule: rule, of: fit.drawn, into: fit.kept,
                                                      holdsName: scrollsAtLeast, scrolling: fit.scrolls), for: key)
    }

    // MARK: a heading (R5's review)

    /// A heading's row (.row.grp): its words 10 in, the label's colour at 11.5 semibold, on its own ground and the row
    /// line's rule - never striped, selected or opened; a header for VoiceOver.
    private func heading(_ title: String) -> some View {
        Text(title)
            .font(Typeface.Mac.text(.label).weight(.semibold))
            .foregroundStyle(DWPalette.label)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: CGFloat(MacLook.groupRowHeight))
            .background(MacPalette.groupRowFace)
            .overlay(alignment: .bottom) { DWRule(colour: DWPalette.rowline) }
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: a row

    private func line(_ row: Row, striped: Bool, fit: MacColumnFit) -> some View {
        let on = row.id == selected
        // (U4b) the selection's look: the row selected - or, with the page's own clicks, the rows it ticked
        let filled = ticks.map { (page: MacListTicks<Row>) -> Bool in page.ticked(row) } ?? on
        // (25 Nov) the cells on one first text baseline: a readout's (M PLUS 1 Code's) shorter line would sit it higher
        // in a centred row
        return HStack(alignment: .firstTextBaseline, spacing: 0) {
            // (U5a) the columns shown, each cell by its column's index in the page's own `columns`
            ForEach(fit.shown, id: \.self) { (index: Int) in
                cell(row, index)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    // .row > div: padding 0 10px
                    .padding(.horizontal, 10)
                    .frame(width: CGFloat(fit.width(index)), alignment: .leading)
            }
        }
        .font(Typeface.Mac.text(.base))
        .foregroundStyle(filled ? DWPalette.selt : DWPalette.head)
        .frame(height: CGFloat(rowHeight ?? rowSize.rowHeight))
        // (U6c-1, answer 7) what the page draws under the cells, inside the row - nothing unless it asks
        .modifier(MacRowBelow(asked: below != nil, view: below?(row, filled), width: fit.span))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if filled {
                // .row.on: the selection's fill, its edge inset (box-shadow: inset 0 0 0 1px var(--selbd)) - (U4b) a
                // ticked row's edge only while it is the cursor too
                Rectangle()
                    .fill(DWPalette.selbg)
                    .overlay {
                        if on { Rectangle().strokeBorder(DWPalette.selbd, lineWidth: 1) }
                    }
            } else if on {
                // (U4b) the cursor on a row not ticked: the selection's edge alone, over the row's own ground
                ZStack {
                    if striped { MacPalette.rowStripe }
                    Rectangle().strokeBorder(DWPalette.selbd, lineWidth: 1)
                }
            } else {
                // (U6b) the pointer's faint ground while it is over the row, in the stripe's place - never on the row
                // selected or ticked: MacRowGround, reading the list's MacHover, so the pointer redraws no line's body
                MacRowGround(key: row.id, striped: striped, hover: pointer)
            }
        }
        .overlay(alignment: .bottom) { DWRule(colour: DWPalette.rowline) }
        // (U6c-1, answer 9) the row dimmed whole, its ground and stripe with it - nothing unless the page asks
        .modifier(MacRowDims(dims: dimmed?(row)))
        .contentShape(Rectangle())
        // (U6b) the pointer over the row, told to the list's MacHover alone - (its review) at every move, so a row a
        // scroll let go lights again as the pointer moves inside it; MacHover writes only a change
        .onContinuousHover { (phase: HoverPhase) -> Void in pointer.over(row.id, phase) }
        .onTapGesture {
            click(MacTable.clicked(row.id, count: 1), row: row)
        }
        // (R6's review) a double-click on a cell's button is the button's: the row opens from its other columns -
        // (U5a) its columns as drawn, a hidden one's place taken by the next
        .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { (tap: SpatialTapGesture.Value) -> Void in
            guard MacTable.opens(at: Double(tap.location.x), widths: fit.widths, controls: fit.controls) else { return }
            click(MacTable.clicked(row.id, count: 2), row: row)
        })
        .modifier(MacRowVoicing(voice: voice?(row), selected: on) {
            // (U4b) the page's own click, with no key held - else the row opened, as before
            if let ticks {
                _ = ticks.clicked(row, MacListClick(count: 1, keys: []))
            } else {
                open(row)
            }
        })
    }

    // MARK: doing

    /// A click: the row selected and the keyboard the list's - and, a double-click, the row opened. (U4b) With the page's
    /// own clicks, handed to the page first with the keys held: what it takes is its alone.
    private func click(_ click: MacTable.Click<String>, row: Row) {
        focused = true
        // (R6's review) a section of a page: the page's keyboard, for this list
        flow?.clicked()
        if let ticks {
            let count: Int
            switch click {
            case .select: count = 1
            case .open: count = 2
            }
            if ticks.clicked(row, MacListClick(count: count, keys: ClickKeys.held)) { return }
        }
        switch click {
        case .select(let id):
            selected = id
        case .open(let id):
            selected = id
            open(row)
        }
    }

    /// A key on the focused list (Platform's ListKey, as Requests' table takes it): ↑ ↓ Home End move the selection,
    /// Return opens it.
    private func pressed(_ key: ListKey, ids: [String]) -> KeyPress.Result {
        switch MacListKeys.pressed(key, selected: selected, in: ids) {
        case .moved(let now):
            selected = now
            return .handled
        case .open(let id):
            guard let row = rows.first(where: { (row: Row) -> Bool in row.id == id }) else { return .ignored }
            open(row)
            return .handled
        case .ignored:
            return .ignored
        }
    }

    // MARK: the keys (U6a)

    /// (U6a - notes/ios.md "The Mac's keys and selection (U6a)"; App Design's answer 3) A press on the focused list: the
    /// word it makes (MacTypeSelect) selects the first row so named, in the order drawn, through the very path ↑ and ↓
    /// take - the selection set, and brought into view by its own onChange - and a word naming none leaves it where it
    /// was. A list with no name (`named` nil) types nothing, and every press goes on as before. Each row's name read from
    /// the rows as the layout places them now: no layout made.
    private func typed(_ characters: String, held: MacMenu.Modifiers, in layout: MacTable.Layout) -> KeyPress.Result {
        guard let named, let typed = word.typed(characters, held: held) else { return .ignored }
        let names = layout.ids.map { (id: String) -> String in layout.row(id, in: rows).map(named) ?? "" }
        if case .moved(let now) = MacListKeys.typed(typed, in: layout.ids, names: names) { selected = now }
        return .handled
    }

    /// (U6a, answer 4) The page's Find handed the list the keyboard: focused, on its selection while it is among the
    /// rows, else on its first (MacTable.entering) - brought into view as a key's move is.
    private func entered(_ ids: [String]) {
        focused = true
        let now = MacTable.entering(selected, in: ids)
        if now != selected { selected = now }
    }

    /// (U6a, answer 2) A plain click on the ground under the last row: the selection let go, and the keyboard the list's
    /// - nothing selected.
    private func groundClicked() {
        focused = true
        selected = nil
    }
}

/// (U6a) A list's word typed so far (Core's MacTypeSelect), timed by the system's uptime - a class held in the list's
/// @State and never drawn from, so a keystroke redraws nothing but the selection it moves.
final class MacTypedWord {
    private var select = MacTypeSelect()

    /// A press: the word it makes, or nil when it types nothing.
    func typed(_ characters: String, held: MacMenu.Modifiers) -> String? {
        select.typed(characters, held: held, at: ProcessInfo.processInfo.systemUptime)
    }
}

/// (R6's review) A list's keys, wherever they are heard - MacColumnList's own, and a page's that flows its lists into its
/// own scroll view (an artist's): ↑ ↓ Home End move the selection through the rows (MacTable.moved), Return opens the
/// one selected while it is listed (MacTable.returned).
enum MacListKeys {
    enum Answer: Equatable {
        case moved(String?)
        case open(String)
        case ignored
    }

    static func pressed(_ key: ListKey, selected: String?, in ids: [String]) -> Answer {
        let move: MacTable.Key
        switch key {
        case .up: move = .up
        case .down: move = .down
        case .home: move = .home
        case .end: move = .end
        case .open:
            guard let id = MacTable.returned(selected, in: ids) else { return .ignored }
            return .open(id)
        }
        return .moved(MacTable.moved(selected, move, in: ids))
    }

    /// (U6a) A word typed on a list: the first row of `ids` whose name in `names` (the same order) it starts, moved to as
    /// ↑ and ↓ move - ignored with none, the selection where it was (MacTypeSelect.match).
    static func typed(_ word: String, in ids: [String], names: [String]) -> Answer {
        guard let at = MacTypeSelect.match(word, in: names), ids.indices.contains(at) else { return .ignored }
        return .moved(ids[at])
    }
}

/// (R6's review) A list drawn as a section of a page that scrolls itself (MacColumnList's `flow`): the width its columns
/// are laid over - the page's own - its name among the page's lists, by which its lines are found in the page's scroll
/// view (`key`), and what a click on a row tells the page: that this list has the keyboard. The page hears ↑ ↓ Home End
/// and Return for that list (MacListKeys), keeps its selection among its rows (MacTable.kept) and brings it into view
/// with its own ScrollViewReader - the row's key the ForEach's identity, so a row not yet made is scrolled to as well.
struct MacListFlow {
    let width: Double
    let name: String
    let clicked: () -> Void

    /// A row's key in the page's scroll view.
    func key(_ id: String) -> String { Self.key(name, id) }

    static func key(_ name: String, _ id: String) -> String { "\(name):\(id)" }

    /// A line's: a row's by its id, a heading's by its place.
    func key(_ line: MacTable.Line<String>, at: Int) -> String {
        switch line {
        case .row(let id): return key(id)
        case .group: return "\(name)#\(at)"
        }
    }

    /// A line as the section draws it, by its key.
    struct Keyed: Identifiable {
        let id: String
        let at: Int
        let item: MacTable.Line<String>
    }
}

/// (Speed B - notes/ios.md "Speed B: what's redrawn (4 Dec)") What a MacColumnList builds once and keeps between its
/// redraws (its `@State`): its layout (Core's MacTable.Layouts - made again only as its rows' ids, their order or its
/// headings change) and, as a section of a page (`flow`), its lines' keys in the page's scroll view - made again with a
/// new layout or a new name. Ids and keys alone: no row is kept here.
private final class MacListBuilt {
    let layouts = MacTable.Layouts()
    /// The lines' keys, for the name and the layout they were made for (`layouts.builds`).
    private var keys: (name: String, build: Int, lines: [MacListFlow.Keyed])?

    /// Each line drawn with its key in the page's scroll view - a row's by its id, a heading's by its place.
    func keyed(_ layout: MacTable.Layout, flow: MacListFlow) -> [MacListFlow.Keyed] {
        if let keys, keys.name == flow.name, keys.build == layouts.builds { return keys.lines }
        let made = layout.placed.map { (placed: MacTable.Layout.Placed) -> MacListFlow.Keyed in
            MacListFlow.Keyed(id: flow.key(placed.line, at: placed.at), at: placed.at, item: placed.line)
        }
        keys = (flow.name, layouts.builds, made)
        return made
    }
}

/// (U4b) A page's own clicks on a MacColumnList (its `ticks` - Tags'): each click handed to `clicked`, which says
/// whether the page took it, and the rows `ticked` drawn in the selection's look.
struct MacListTicks<Row> {
    let clicked: (Row, MacListClick) -> Bool
    let ticked: (Row) -> Bool
}

/// (U4b) One click on a row, as the page is handed it: the click's count (1, or 2 for a double-click's second) and the
/// keys held with it.
struct MacListClick {
    let count: Int
    let keys: MacMenu.Modifiers
}

/// (R6's review) A row read as one element (MacColumnList's `voice`): its words, and its buttons as its actions.
struct MacRowVoice {
    let label: String
    let actions: [MacRowAction]
    /// (U6c-1, App Design's answer 15) A button to VoiceOver - true on every list's row, whose activation opens it;
    /// Requests' only on a row whose activation does something (a done row, which opens).
    var button = true
}

/// One of a row's actions to VoiceOver: the button's words, and what it does - in the tap, as the button's own.
struct MacRowAction: Identifiable {
    let words: String
    let run: () -> Void

    var id: String { words }
}

/// How VoiceOver reads a row: its cells in order (`.combine`), as every list did before - or, with `voice`, as one
/// element of its own words, its buttons its actions. A button either way (but, U6c-1, a voice's that says it isn't),
/// selected when it is; its action opens it.
private struct MacRowVoicing: ViewModifier {
    let voice: MacRowVoice?
    let selected: Bool
    let open: () -> Void

    @ViewBuilder func body(content: Content) -> some View {
        if let voice {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(voice.label)
                .accessibilityAddTraits(voice.button ? (selected ? [.isButton, .isSelected] : .isButton)
                                        : (selected ? .isSelected : []))
                .accessibilityAction { open() }
                .accessibilityActions {
                    ForEach(voice.actions) { (action: MacRowAction) in
                        Button(action.words, action: action.run)
                    }
                }
        } else {
            content
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { open() }
        }
    }
}

/// (U4b - notes/ios.md "The Mac editor's keys (U4b)") The keys held as the latest touch - a click, on the Mac - went
/// down, in any of the app's windows: what a list that takes its own clicks reads (MacColumnList's `ticks` - Tags'
/// ⇧-click and ⌘-click). SwiftUI's tap can't say them on Catalyst (its `modifiers` and `onModifierKeysChanged` are
/// unavailable there); UIKit's own gesture recognizer can (`modifierFlags`). Read by a recognizer on each of the app's
/// windows (ClickKeysReader), added as the window first becomes key - the main window, and a sheet's, each a window of
/// its own on the Mac. Started at launch from Platform's Mac half (`launching`) - never on the iPhone, where no list
/// takes its own clicks and `held` stays empty.
@MainActor
enum ClickKeys {
    /// ⇧, ⌘, ⌥ and ⌃, as they were held at the latest click.
    fileprivate(set) static var held: MacMenu.Modifiers = []
    private static var started = false

    static func start() {
        guard !started else { return }
        started = true
        _ = NotificationCenter.default.addObserver(forName: UIWindow.didBecomeKeyNotification, object: nil,
                                                   queue: .main) { (note: Notification) in
            let window = note.object as? UIWindow
            MainActor.assumeIsolated { ClickKeys.watch(window) }
        }
    }

    /// The window's clicks read, once - (U6b) and its scrolls noted, once (MacScrollWatch: a row lit by the pointer lets
    /// its light go as a list scrolls under it).
    private static func watch(_ window: UIWindow?) {
        guard let window else { return }
        let reading = (window.gestureRecognizers ?? []).contains { (each: UIGestureRecognizer) -> Bool in
            each is ClickKeysReader
        }
        if !reading { window.addGestureRecognizer(ClickKeysReader()) }
        let watching = (window.gestureRecognizers ?? []).contains { (each: UIGestureRecognizer) -> Bool in
            each is MacScrollWatch
        }
        if !watching { window.addGestureRecognizer(MacScrollWatch()) }
    }

    /// UIKit's flags as the menus' modifiers.
    static func modifiers(_ flags: UIKeyModifierFlags) -> MacMenu.Modifiers {
        var held: MacMenu.Modifiers = []
        if flags.contains(.shift) { held.insert(.shift) }
        if flags.contains(.command) { held.insert(.command) }
        if flags.contains(.alternate) { held.insert(.option) }
        if flags.contains(.control) { held.insert(.control) }
        return held
    }
}

/// (U4b) A touch going down anywhere in a window, its keys kept (ClickKeys.held), and nothing else: as the queue's
/// TouchDown (AddToQueueSwipe), it never recognizes - it fails as the touch begins - never cancels or delays a touch,
/// and recognizes beside every other gesture, so the click goes on to whatever it was for as if it weren't there.
private final class ClickKeysReader: UIGestureRecognizer, UIGestureRecognizerDelegate {
    init() {
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
        delegate = self
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        ClickKeys.held = ClickKeys.modifiers(modifierFlags)
        state = .failed
    }

    func gestureRecognizer(_ gesture: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }
}

// MARK: columns that drag (U5a)

/// (Columns that drag, U5a - notes/ios.md "Columns that drag (U5a)"; App Design's answers 9, 11 and 19 of 4 Dec) A
/// list's order as its header shows it (MacColumnList's `sort`) - drawn only when a page passes one: U5a ships it on no
/// page, and U5c joins the pages' orders to it. The order is the page's, never the list's - the page orders the rows it
/// hands the list, which every other part of the page reads too - so the list draws the arrow on the sorted column (up
/// for an ascending order, macOS's convention) and hands a sortable column's click to the page, any column and either
/// direction.
struct MacListSort {
    /// Each column that sorts, by its key, and what it orders - which says its order's words ("A to Z", "Most First").
    let kinds: [String: MacColumns.Kind]
    /// The order now: its column's key and its direction. nil - an order no column has (Recently Added) - or a column
    /// hidden: no arrow.
    let sorted: MacColumns.Sorted?
    /// A sortable column's header clicked, by its key: the page chooses the order.
    let clicked: (String) -> Void
    /// (U6c-1, App Design's answer 5) A default order no column has (Requests' board order): Default Order under Reset
    /// Columns - the header's right-click and View > Columns - putting it back, dimmed while `sorted` is nil. nil: no
    /// such item, as every other list (a default with a column is put back from its header).
    var defaultOrder: (() -> Void)? = nil
}

/// (U5a) A rule's drag while it runs (MacColumnList's gesture state): which rule, after which drawn column, and how far
/// the pointer has gone since it began.
private struct MacColumnDrag: Equatable {
    let rule: Int
    let by: Double
}

/// (U5a) The columns as one drawing of a list lays them out: those shown (by their index in the page's `columns`), as
/// Core's rules see them, what's kept, the widths before a drag in progress (`base`, what its end keeps from) and as
/// drawn now, each one's least and most, which rules drag, and the columns of buttons where they're drawn. Made each
/// time the list is drawn, from what's kept and the live drag - never kept itself, and never part of the layout.
private struct MacColumnFit {
    let shown: [Int]
    let drawn: [MacColumns.Column]
    let kept: MacColumns.Kept
    let base: [Double]
    let widths: [Double]
    let leasts: [Double]
    let mosts: [Double]
    let drags: [Bool]
    /// The page's `controls` where they're drawn: a hidden column's place taken by the next.
    let controls: Set<Int>
    /// (U6c-1) The width the columns are laid over: the page's - or, a list that scrolls sideways, their least where the
    /// page is narrower.
    let total: Double
    /// (U6c-1's second fix) Laid wider than the page - a list that scrolls sideways, scrolling now: what a drag's end
    /// beside its name asks (MacColumns.keeping's `scrolling`). False on every other list, laid over the page's width.
    let scrolls: Bool
    /// Each shown column's drawn place, by its index in the page's `columns`.
    private let places: [Int: Int]

    init(shown: [Int], drawn: [MacColumns.Column], kept: MacColumns.Kept, base: [Double], widths: [Double],
         leasts: [Double], mosts: [Double], drags: [Bool], controls: Set<Int>, total: Double, scrolls: Bool) {
        self.shown = shown
        self.drawn = drawn
        self.kept = kept
        self.base = base
        self.widths = widths
        self.leasts = leasts
        self.mosts = mosts
        self.drags = drags
        self.total = total
        self.scrolls = scrolls
        self.controls = Set(shown.indices.filter { (at: Int) -> Bool in controls.contains(shown[at]) })
        places = Dictionary(uniqueKeysWithValues: shown.enumerated().map { (at: Int, index: Int) -> (Int, Int) in
            (index, at)
        })
    }

    /// A shown column's drawn place.
    func position(_ index: Int) -> Int {
        places[index] ?? 0
    }

    /// A shown column's width as drawn.
    func width(_ index: Int) -> Double {
        guard let at = places[index], at < widths.count else { return 0 }
        return widths[at]
    }

    /// Where the rule after the drawn column `rule` is, from the list's leading edge.
    func edge(_ rule: Int) -> Double {
        widths.prefix(rule + 1).reduce(0, +)
    }

    /// Whether the rule after the drawn column `rule` drags - none on a list with no key.
    func draggable(_ rule: Int) -> Bool {
        drags.indices.contains(rule) && drags[rule]
    }

    /// (U6c-1) The columns before the first column of buttons, as wide as they're drawn now (every column, on a list
    /// with none): what a row's `below` is laid over - a hidden column's room given up with it.
    var span: Double {
        widths.prefix(controls.min() ?? widths.count).reduce(0, +)
    }
}

/// (U6c-1, App Design's answer 8) A list whose columns are never squeezed (MacColumnList's `scrollsAtLeast` -
/// Requests'): its header and rows laid over `laid` points in a horizontal scroll view the page's height - scrolling only
/// while that's wider than the page - so they move sideways together, and the header stays put as the rows scroll down
/// inside it. nil: the list as every other, no scroll view of its own.
private struct MacListSideways: ViewModifier {
    let laid: Double?
    let room: CGSize

    @ViewBuilder func body(content: Content) -> some View {
        if let laid {
            ScrollView(.horizontal) {
                content
                    .frame(width: CGFloat(laid), height: room.height)
            }
            .scrollDisabled(CGFloat(laid) <= room.width)
        } else {
            content
        }
    }
}

/// (U6c-1, App Design's answer 7) What a page draws under a row's cells, inside the row (MacColumnList's `below` -
/// Requests' note): the row's cells, then the line laid as wide as the columns before the buttons - so it is on the row's
/// ground, selected, striped, lit and dimmed with it, and inside its one element for VoiceOver. Asked, the row is always
/// this stack - with or without a line - so a note coming or going never makes its cells again; not asked, the row as
/// every list's.
private struct MacRowBelow: ViewModifier {
    let asked: Bool
    let view: AnyView?
    let width: Double

    @ViewBuilder func body(content: Content) -> some View {
        if asked {
            VStack(alignment: .leading, spacing: 0) {
                content
                if let view {
                    view
                        .frame(width: CGFloat(width), alignment: .leading)
                }
            }
        } else {
            content
        }
    }
}

/// (U6c-1, App Design's answer 9) A row dimmed whole (MacColumnList's `dimmed` - Requests' while it's being cancelled):
/// its cells, its ground and its stripe, the selection's too - DWPalette.off, as Requests drew it. nil: the row as
/// every list's.
private struct MacRowDims: ViewModifier {
    let dims: Bool?

    @ViewBuilder func body(content: Content) -> some View {
        if let dims {
            content
                .opacity(dims ? DWPalette.off : 1)
        } else {
            content
        }
    }
}

/// (U5a, answer 16) The rule the pointer is over, if any - observed only by the rules themselves (MacHeaderRule), so the
/// pointer coming and going redraws a rule, never the list.
@MainActor
@Observable
private final class MacColumnHover {
    var rule: Int?

    func over(_ rule: Int, _ inside: Bool) {
        if inside {
            self.rule = rule
        } else if self.rule == rule {
            self.rule = nil
        }
    }

    /// (App Design's answer 16, restated) A drag let go or cancelled: out, wherever the pointer is - lit again only as
    /// it comes back over a strip.
    func out() {
        rule = nil
    }
}

/// (U5a, answer 16) A rule between two of the header's columns (.cols > div's): the header's own colour - lit in the
/// selection's border colour (DWPalette.selbd), one point wide as it always is, while the pointer is over its strip and
/// while it drags; out on release; lit again as the pointer re-enters (answer 16, restated: the frame edges' rule too)
/// - (its review) only a rule that drags (MacColumns.lit), so a rule left with no strip is never lit by where the
/// pointer last was. The header's alone: the rows' columns have no rules.
private struct MacHeaderRule: View {
    let rule: Int
    let hover: MacColumnHover
    let drags: Bool
    let dragging: Bool

    var body: some View {
        let lit = MacColumns.lit(drags: drags, hovered: hover.rule == rule, dragging: dragging)
        DWRule(colour: lit ? DWPalette.selbd : MacPalette.columnsRule, vertical: true)
    }
}

/// (U5a, answer 19) A column's header as VoiceOver reads it: an element of its own (no longer the whole header combined),
/// its words its label and a header - none for a column with no words; a sortable one a button whose value is its order
/// ("sorted, most first") and whose action is its click; a sizeable one adjustable, 10 points a step.
private struct MacHeaderVoice: ViewModifier {
    let title: String
    let said: String?
    let sorts: (() -> Void)?
    let adjust: ((Double) -> Void)?

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityAddTraits(sorts == nil ? .isHeader : [.isHeader, .isButton])
            .accessibilityHidden(title.isEmpty)
            .modifier(MacHeaderSorts(sorts: sorts, said: said))
            .modifier(MacHeaderAdjusts(adjust: adjust))
    }
}

/// (U5a, answer 9) A sortable column's header: its click the page's (MacListSort.clicked), and VoiceOver's action and
/// value with it. Any other column's header takes no click, as every header before U5a.
private struct MacHeaderSorts: ViewModifier {
    let sorts: (() -> Void)?
    let said: String?

    @ViewBuilder func body(content: Content) -> some View {
        if let sorts {
            content
                .contentShape(Rectangle())
                .onTapGesture(perform: sorts)
                .accessibilityValue(said ?? "")
                .accessibilityAction(.default, sorts)
        } else {
            content
        }
    }
}

/// (U5a, answer 19) A sizeable column's header: VoiceOver's adjust widens or narrows it a step.
private struct MacHeaderAdjusts: ViewModifier {
    let adjust: ((Double) -> Void)?

    @ViewBuilder func body(content: Content) -> some View {
        if let adjust {
            content
                .accessibilityAdjustableAction { (direction: AccessibilityAdjustmentDirection) -> Void in
                    switch direction {
                    case .increment: adjust(1)
                    case .decrement: adjust(-1)
                    @unknown default: break
                    }
                }
        } else {
            content
        }
    }
}

/// (U5a, answer 7) A line of a list that offers hiding coming and going - its box, or, for a list that flows in its
/// page, its header, headings and rows - so View > Columns reaches the list while any of it is on screen
/// (MacColumnsFront). Nothing for any other list.
private struct MacColumnsShowing: ViewModifier {
    let front: MacColumnsFront
    let line: String
    let level: Int
    let on: Bool

    @ViewBuilder func body(content: Content) -> some View {
        if on {
            content
                .onAppear { front.came(line, level: level) }
                .onDisappear { front.went(line) }
        } else {
            content
        }
    }
}
