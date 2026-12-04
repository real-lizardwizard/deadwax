"""
The app's second speed slice, Speed B - what's redrawn (notes/ios.md "Speed B: what's redrawn (4 Dec)";
~/Desktop/Code/deadwax-plans/speed-app.md, its "Speed B: App Design's word (4 Dec)"). Read from the Swift source, as
the other ios tests read theirs: the app's wiring of each fix. Core's rules for them are Swift Testing's
(MacTableLayoutTests).
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
COLUMN_LIST = APP / "Mac" / "Components" / "MacColumnList.swift"


def code(path: Path) -> str:
    """A Swift file with its // comments blanked (none of the lines read here holds a // in a string)."""
    return re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8"))


def block(text: str, opening: int) -> str:
    """What the brace at `opening` holds, up to its partner."""
    depth = 0
    for index in range(opening, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[opening + 1:index]
    raise AssertionError("unbalanced braces")


def member(text: str, opening: str) -> str:
    """The body of the one member that opens with `opening` (which ends at, or just before, its `{`)."""
    assert text.count(opening) == 1, f"{opening} is declared {text.count(opening)} times"
    start = text.index(opening)
    return block(text, text.index("{", start + len(opening) - 1))


def flat(text: str) -> str:
    """Whitespace folded to single spaces - a body compared whole, never by a substring of it."""
    return " ".join(text.split())


# ---------------------------------------------------------------------------- fix 7: a list's rows built once


def test_a_list_builds_its_lines_once_for_its_rows_not_at_each_selection():
    columns = code(COLUMN_LIST)
    # the list keeps what it built between its redraws - a selection's move (↑ ↓) redraws it with the very same
    assert "@State private var built = MacListBuilt()" in columns
    box = flat(member(columns, "@ViewBuilder private var box: some View {"))
    assert box.startswith("let layout = built.layouts.layout(rows, lines: lines) GeometryReader {"), box[:120]
    assert ("ForEach(layout.placed, id: \\.line) { (placed: MacTable.Layout.Placed) in switch placed.line { "
            "case .group(let title): heading(title) case .row(let id): if let row = layout.row(id, in: rows) { "
            "line(row, striped: layout.striped(placed.at), widths: widths) .modifier(menu(row)) .id(row.id) } } }") in box
    # the keys through the layout's rows, the selection kept among them as they change (MacTable.kept), as before
    assert flat(".listKeys { (key: ListKey) -> KeyPress.Result in pressed(key, ids: layout.ids) } "
                ".onChange(of: layout.ids) { (_: [String], now: [String]) -> Void in "
                "let kept = MacTable.kept(selected, in: now) if kept != selected { selected = kept } }") in box
    flowing = flat(member(columns, "@ViewBuilder private func flowing(_ flow: MacListFlow) -> some View {"))
    assert flowing == flat("""
        let layout = built.layouts.layout(rows, lines: lines)
        let widths = MacTable.widths(columns.map { (column: MacListColumn) -> MacTable.Width in column.width },
                                     total: flow.width)
        let keyed = built.keyed(layout, flow: flow)
        header(widths)
        ForEach(keyed) { (entry: MacListFlow.Keyed) in
            switch entry.item {
            case .group(let title):
                heading(title)
            case .row(let id):
                if let row = layout.row(id, in: rows) {
                    line(row, striped: layout.striped(entry.at), widths: widths)
                        .modifier(menu(row))
                }
            }
        }""")
    # nothing in body made afresh at every redraw: no lines mapped, no stripes, no rows' ids, no lookup of every row
    for part in (box, flowing):
        for gone in ("Dictionary(", "MacTable.stripes(", "MacTable.rows(", "rows.map", ".enumerated()", "byID", "drawn"):
            assert gone not in part, gone
    # what the list keeps: Core's layouts, and a section's keys for the layout and the name they were made for - ids
    # and keys alone, never a row
    built = member(columns, "private final class MacListBuilt {")
    assert flat(built) == flat("""
        let layouts = MacTable.Layouts()
        private var keys: (name: String, build: Int, lines: [MacListFlow.Keyed])?
        func keyed(_ layout: MacTable.Layout, flow: MacListFlow) -> [MacListFlow.Keyed] {
            if let keys, keys.name == flow.name, keys.build == layouts.builds { return keys.lines }
            let made = layout.placed.map { (placed: MacTable.Layout.Placed) -> MacListFlow.Keyed in
                MacListFlow.Keyed(id: flow.key(placed.line, at: placed.at), at: placed.at, item: placed.line)
            }
            keys = (flow.name, layouts.builds, made)
            return made
        }""")


def test_a_layout_holds_ids_alone_and_a_row_is_read_from_the_rows_now():
    # every way a list's rows change - a rename, a pin, Fine, a download finished, a sort, Row Size, Tags' ticks - is
    # drawn: the layout is made again whenever an id comes, goes or moves, or a heading changes; a row's words are
    # read from the page's rows at each redraw, at the place its id has; Row Size, the ticks, the menu, the voice and
    # the cells are read in the row's drawing, never kept
    layout = code(CORE / "MacTableLayout.swift")
    stored = r"^ {%d}(?:public )?(?:let|var) (\w+): ([^\n=]+?)\s*$"
    whole = member(layout, "public struct Layout: Sendable {")
    assert re.findall(stored % 8, whole, re.M) == [
        ("rowIDs", "[String]"), ("given", "[Line<String>]?"), ("drawn", "[Line<String>]"), ("ids", "[String]"),
        ("stripes", "[Bool]"), ("placed", "[Placed]"), ("places", "[String: Int]")], re.findall(stored % 8, whole, re.M)
    assert re.findall(stored % 12, member(whole, "public struct Placed: Hashable, Sendable {"), re.M) == [
        ("at", "Int"), ("line", "Line<String>")]
    assert re.findall(stored % 8, member(layout, "public final class Layouts {"), re.M) == []
    assert "private var kept: Layout?" in layout and "public private(set) var builds = 0" in layout
    assert flat(member(layout, "public func fits<Row: Identifiable>(_ rows: [Row], lines: [Line<String>]?) -> Bool "
                               "where Row.ID == String {")) == flat("""
        guard rows.count == rowIDs.count, given == lines else { return false }
        for (row, id) in zip(rows, rowIDs) where row.id != id {
            return false
        }
        return true""")
    assert flat(member(layout, "public func row<Row: Identifiable>(_ id: String, in rows: [Row]) -> Row? where "
                               "Row.ID == String {")) == flat("""
        guard let at = places[id], rows.indices.contains(at), rows[at].id == id else { return nil }
        return rows[at]""")
    assert flat(member(layout, "public func layout<Row: Identifiable>(_ rows: [Row], lines: [Line<String>]?) -> Layout "
                               "where Row.ID == String {")) == flat("""
        if let kept, kept.fits(rows, lines: lines) { return kept }
        let made = Layout(rowIDs: rows.map { (row: Row) -> String in row.id }, lines: lines)
        kept = made
        builds += 1
        return made""")
    columns = code(COLUMN_LIST)
    line = flat(member(columns, "private func line(_ row: Row, striped: Bool, widths: [Double]) -> some View {"))
    for live in ("let filled = ticks.map { (page: MacListTicks<Row>) -> Bool in page.ticked(row) } ?? on",
                 ".frame(height: CGFloat(rowSize.rowHeight))", "cell(row, index)",
                 ".modifier(MacRowVoicing(voice: voice?(row), selected: on) {"):
        assert live in line, live
    assert "Row" not in member(columns, "private final class MacListBuilt {").replace("MacTable.Layout", "")


def test_a_click_a_double_click_and_the_keys_are_as_they_were():
    # U4b's ticks, a double-click's opening and the keys: the very code they had at 249d70f3 - only the ids the keys
    # move through come from the layout now
    columns = code(COLUMN_LIST)
    assert flat(member(columns, "private func click(_ click: MacTable.Click<String>, row: Row) {")) == flat("""
        focused = true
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
        }""")
    assert flat(member(columns, "private func pressed(_ key: ListKey, ids: [String]) -> KeyPress.Result {")) == flat("""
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
        }""")
    line = flat(member(columns, "private func line(_ row: Row, striped: Bool, widths: [Double]) -> some View {"))
    assert (".onTapGesture { click(MacTable.clicked(row.id, count: 1), row: row) } .simultaneousGesture(SpatialTapGesture"
            "(count: 2).onEnded { (tap: SpatialTapGesture.Value) -> Void in guard MacTable.opens(at: Double(tap.location.x)"
            ", widths: widths, controls: controls) else { return } click(MacTable.clicked(row.id, count: 2), row: row) })"
            ) in line
