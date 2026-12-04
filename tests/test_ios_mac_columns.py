"""
Columns that drag (U5a) - notes/ios.md "Columns that drag (U5a)"; ~/Desktop/Code/deadwax-plans/u5-build.md and App
Design's answers of 4 Dec. Read from the Swift source, as the other ios tests read theirs: the app's wiring of a list's
rules that drag, the widths and hidden columns this Mac keeps, the header's right-click and View > Columns, and the
list's sort hook. Core's rules - the fit, the drag, the leasts and mosts, what's kept and how it reads back, the menu and
the order's words - are Swift Testing's (MacColumnsTests, MacMenuTests), the tokens test_ios_mac_look.py's, and the parts
of MacColumnList every list draws through test_ios_artist_look.py's COLUMN_LIST_PARTS and test_ios_speed_b.py's.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
COLUMN_LIST = APP / "Mac" / "Components" / "MacColumnList.swift"
STORE = APP / "Mac" / "Components" / "MacColumnStore.swift"
COMMANDS = APP / "Shared" / "MacCommands.swift"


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
    """Whitespace folded to single spaces."""
    return " ".join(text.split())


def mac_files() -> dict:
    return {str(path.relative_to(APP)): flat(code(path)) for path in sorted((APP / "Mac").rglob("*.swift"))}


def asks(call: str) -> tuple:
    """A MacColumnList call's list key (as written) and whether it hides its columns."""
    key = re.search(r"\bkey: ([^,]+),", call)
    return (key.group(1) if key else None, "hideable: true" in call)


# ---------------------------------------------------------------------------------------- the lists that are kept

#? (U5a, App Design's answer 5 of 4 Dec, and the coordinator's change of 4 Dec) every list keyed - each list kind one
#? key: Albums' Yours and All one list, Downloaded's two tabs apart, the artist page's three apart - and the browsing
#? lists' columns hide (answer 6: Albums, Artists, Downloaded, Playlists, a playlist, an album, the discography); the
#? editors', Needs a look's, Get's and People's rules drag, nothing of theirs hides
LISTS = {
    "Mac/Library/MacAlbumsPage.swift": [('"albums"', True)],
    "Mac/Library/MacArtistsPage.swift": [('"artists"', True)],
    "Mac/Library/MacPlaylistsPage.swift": [("Self.list", True)],
    "Mac/Settings/MacDownloadedPage.swift": [("Self.list(tab)", True), ("Self.list(tab)", True)],
    "Mac/Album/MacPlaylistPage.swift": [('"playlist"', True)],
    "Mac/Album/MacAlbumPage.swift": [('"album"', True)],
    "Mac/Artist/MacArtistPage.swift": [('"artist.top"', False), ('"artist.most"', False),
                                       ('"artist.discography"', True)],
    "Mac/Edit/MacFolderList.swift": [('"edit.folders"', False)],
    "Mac/Edit/MacTagsTab.swift": [('"edit.tags"', False)],
    "Mac/Edit/MacReleaseTab.swift": [('"edit.release"', False)],
    "Mac/Manage/MacNeedsALook.swift": [('"needs-a-look"', False)],
    "Mac/Manage/MacPeoplePage.swift": [("Self.list", False)],
    "Mac/Search/MacGetPage.swift": [('"get"', False)],
}


def test_every_list_is_keyed_and_the_browsing_lists_hide_their_columns():
    found = {}
    for name, text in mac_files().items():
        if name == "Mac/Components/MacColumnList.swift":
            continue
        calls = re.findall(r"MacColumnList\(columns:.*?selected:", text)
        if calls:
            found[name] = [asks(call) for call in calls]
    assert found == LISTS
    # the keys written out where the call names them: each list its own, never two kinds under one
    files = mac_files()
    assert 'static let list = "playlists"' in files["Mac/Library/MacPlaylistsPage.swift"]
    assert 'static let list = "people"' in files["Mac/Manage/MacPeoplePage.swift"]
    assert ('private static func list(_ tab: MacDownloaded.Tab) -> String { "downloaded.\\(tab.rawValue)" }'
            in files["Mac/Settings/MacDownloadedPage.swift"])
    named = [key for calls in LISTS.values() for key, _ in calls if key.startswith('"')]
    assert len(named) == len(set(named))


def test_no_page_sorts_through_the_list_yet():
    # (answer 9) the hook ships unused: U5c joins the pages' orders to it, the arrow and the header's click with them -
    # until then no list draws an arrow, and a header's click does nothing, as before
    for name, text in mac_files().items():
        if name == "Mac/Components/MacColumnList.swift":
            continue
        for call in re.findall(r"MacColumnList\(columns:.*?selected:", text):
            assert "sort:" not in call, name
        assert "MacListSort(" not in text, name


#? (U5a) each column's key, what this Mac keeps its width and its hiding under - never to change, or what's kept is
#? lost: the page's enum's raw value where its columns are an enum, else a word for each; an untitled column (Tags'
#? checkbox, an album's •••, the discography's buttons, Release's note, the folder lists' issues) a word of its own
COLUMN_KEYS = {
    "Mac/Library/MacAlbumsPage.swift": ["album", "artist", "year", "songs"],
    "Mac/Library/MacArtistsPage.swift": ["artist", "albums", "songs", "plays", "lastPlayed"],
    "Mac/Album/MacPlaylistPage.swift": ["number", "title", "album", "length"],
    "Mac/Album/MacAlbumPage.swift": ["number", "title", "plays", "length", "more"],
    "Mac/Artist/MacArtistPage.swift": ["album", "year", "songs", "inYourLibrary", "actions", "number", "title", "album",
                                       "plays"],
    "Mac/Edit/MacTagsTab.swift": ["check", "number", "title", "length"],
    "Mac/Edit/MacReleaseTab.swift": ["number", "title", "length", "yourFile", "itsLength", "note"],
}
ENUM_KEYS = {
    "Mac/Library/MacPlaylistsPage.swift": (CORE / "MacAlbumFacts.swift", "public enum PlaylistColumn: String",
                                           "playlist, songs, length, whose, changed, onDevice"),
    "Mac/Settings/MacDownloadedPage.swift": (CORE / "SettingsCards.swift", "public enum Column: String",
                                             "name, artist, songs, size, here"),
    "Mac/Edit/MacFolderList.swift": (APP / "Mac" / "Edit" / "MacFolderList.swift", "private enum Column: String",
                                     "album, artist, year, issues"),
    "Mac/Manage/MacNeedsALook.swift": (APP / "Mac" / "Manage" / "MacNeedsALook.swift", "private enum Column: String",
                                       "album, artist, issues"),
    "Mac/Manage/MacPeoplePage.swift": (APP / "Mac" / "Manage" / "MacPeoplePage.swift", "enum Column: String",
                                       "person, role, lastSignedIn"),
}


def test_each_column_is_kept_under_a_key_that_never_changes():
    files = mac_files()
    assert "let key: String" in member(code(COLUMN_LIST), "struct MacListColumn: Equatable {")
    for name, keys in COLUMN_KEYS.items():
        assert re.findall(r'MacListColumn\(title: [^()]*(?:\([^()]*\))?[^()]*?, key: "(\w+)"\)', files[name]) == keys, name
    for name, (where, enum, cases) in ENUM_KEYS.items():
        text = files[name]
        assert text.count("key: column.rawValue)") == text.count("MacListColumn(title:"), name
        assert f"{enum}" in flat(code(where)) and f"case {cases} }}" in flat(code(where)), name
    get = files["Mac/Search/MacGetPage.swift"]
    assert '["number", "title", "against", "length"]' in get and "MacListColumn(title: title, width: width, key: key)" in get
    # nothing else makes a column: every MacListColumn in the app is one of these
    made = {name: text.count("MacListColumn(title:") for name, text in files.items() if "MacListColumn(title:" in text}
    assert set(made) == set(COLUMN_KEYS) | set(ENUM_KEYS) | {"Mac/Search/MacGetPage.swift"}


# ---------------------------------------------------------------------------------------- the widths, as drawn


def test_a_list_with_no_key_keeps_nothing_drags_nothing_and_hides_nothing():
    columns = code(COLUMN_LIST)
    fit = flat(member(columns, "private func fit(_ total: Double) -> MacColumnFit {"))
    assert ("let kept = key.map { (list: String) -> MacColumns.Kept in MacColumnStore.shared.kept(list) } ?? "
            "MacColumns.Kept()") in fit
    assert "let shown = MacColumns.shown(every, hidden: hideable ? kept.hidden : [])" in fit
    assert "let base = MacColumns.widths(drawn, kept: kept, total: total, grow: grow)" in fit
    assert "drags: key == nil ? [] : MacColumns.drags(drawn)" in fit
    # with nothing kept the widths are MacTable's, as every list had them (MacColumnsTests holds the numbers)
    widths = flat(member(code(CORE / "MacColumns.swift"),
                         "public static func widths(_ columns: [Column], kept: Kept, total: Double, grow: Double) -> "
                         "[Double] {"))
    assert widths.startswith("guard kept.sized else { return MacTable.widths(columns.map(\\.width), total: total) }")
    # (answer 2) the leasts grow with the name's cover (Row Size's), never the header's own height
    assert "let grow = rowSize.coverGrowth" in fit
    assert "let leasts = MacColumns.leasts(drawn, grow: grow)" in fit


def test_a_drag_redraws_the_widths_and_never_builds_the_layout():
    # (Speed B) what's kept and the live drag reach the widths alone: the layout is asked with the rows and the headings,
    # nothing else, so a drag finds the very layout it found before - built only as ids, their order or headings change
    columns = code(COLUMN_LIST)
    assert re.findall(r"\blayouts\.layout\([^)]*\)", columns) == ["layouts.layout(rows, lines: lines)"] * 3
    built = member(columns, "private final class MacListBuilt {")
    for word in ("kept", "fit", "drag", "MacColumnStore", "width", "hover"):
        assert word not in built, word
    # the drag lives in the gesture's own state - reset if it's cancelled - and its end writes the store, once
    assert "@GestureState private var drag: MacColumnDrag? = nil" in columns
    handles = flat(member(columns, "@ViewBuilder private func handles(_ fit: MacColumnFit) -> some View {"))
    assert (".updating($drag) { (now: DragGesture.Value, state: inout MacColumnDrag?, _: inout Transaction) in "
            "state = MacColumnDrag(rule: rule, by: Double(now.translation.width)) }") in handles
    assert ".onEnded { (now: DragGesture.Value) -> Void in dragged(rule, by: Double(now.translation.width), fit: fit) }" in handles
    assert columns.count("MacColumnStore.shared.keep(") == 2
    # (its review) the rule's own two columns kept - never one a narrow window squeezed beside no rule dragged
    # (MacColumnsTests' aDragKeepsItsOwnTwoColumnsNeverOneANarrowWindowSqueezed) - and (App Design's ruling, 4 Dec)
    # as they were let go: the widths the drag left, not the kept ones moved by its distance
    # (MacColumnsTests' aDraggedColumnKeepsTheWidthItWasLetGoAt)
    assert flat(columns).count("MacColumnStore.shared.keep(MacColumns.keeping(now, rule: rule, of: fit.drawn, "
                               "into: fit.kept), for: key)") == 2
    assert "guard now != fit.base else { return }" in member(columns, "private func dragged(")
    # (its review) VoiceOver's adjust keeps nothing for a step that moved nothing, as a drag's end
    assert "guard now != fit.base else { return }" in member(columns, "private func adjust(")
    fit = flat(member(columns, "private func fit(_ total: Double) -> MacColumnFit {"))
    assert ("let widths = drag.map { (now: MacColumnDrag) -> [Double] in MacColumns.dragged(base, rule: now.rule, by: "
            "now.by, leasts: leasts, mosts: mosts) } ?? base") in fit
    # the store is read through the list's own `fit` and the two pages that drop columns for room - nowhere else, and
    # never on the iPhone
    for name, text in ((str(path.relative_to(APP)), path.read_text(encoding="utf-8"))
                       for path in sorted(APP.rglob("*.swift"))):
        if "MacColumnStore" in text:
            assert name in ("Mac/Components/MacColumnList.swift", "Mac/Components/MacColumnStore.swift",
                            "Mac/Library/MacPlaylistsPage.swift", "Mac/Manage/MacPeoplePage.swift"), name


def test_a_rule_drags_by_its_own_strip_and_lights_while_it_does():
    columns = code(COLUMN_LIST)
    handles = flat(member(columns, "@ViewBuilder private func handles(_ fit: MacColumnFit) -> some View {"))
    # (answers 2 and 16) only a rule between two sizeable columns, an 8 pt strip centred on it (MacLook.columnHandle);
    # the drag in the window's space, so the strip moving under the pointer never feeds back; no click of its own
    assert "ForEach(fit.drags.indices, id: \\.self) { (rule: Int) in if fit.drags[rule] {" in handles
    assert "Color.clear .frame(width: CGFloat(MacLook.columnHandle)) .frame(maxHeight: .infinity)" in handles
    assert (".onHover { (inside: Bool) -> Void in hover.over(rule, inside) } .onDisappear { hover.over(rule, false) }"
            in handles), "(its review) a strip gone under the pointer - its column hidden, a page pushed - unlit"
    # (App Design's answer 16, restated - one behaviour with U5b's frame edges) lit while the pointer is over its strip
    # and while it drags; out on release; lit again as the pointer re-enters: the gesture's state reset - a drag let go
    # or cancelled - puts the light out wherever the pointer is, and only .onHover lights it again
    assert handles.endswith(".onChange(of: drag == nil) { (_: Bool, released: Bool) -> Void in if released { "
                            "hover.out() } }")
    hovers = flat(member(columns, "private final class MacColumnHover {"))
    assert "func out() { rule = nil }" in hovers
    assert columns.count("hover.out()") == 1 and flat(columns).count("hover.over(rule, true)") == 0
    assert ".gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)" in handles
    assert ".offset(x: CGFloat(fit.edge(rule) - MacLook.columnHandle / 2))" in handles
    assert ".accessibilityHidden(true)" in handles
    for gone in ("TapGesture", "onTapGesture", "count: 2", "rowSize"):
        assert gone not in handles, gone
    # (answer 16) the rule lit in the selection's border colour while the pointer is over its strip or it drags - the
    # header's alone, one point wide as it always is
    # (its review) and only a rule that drags (MacColumnsTests' onlyARuleThatDragsLights)
    rule = flat(member(columns, "private struct MacHeaderRule: View {"))
    assert ("let lit = MacColumns.lit(drags: drags, hovered: hover.rule == rule, dragging: dragging) DWRule(colour: lit "
            "? DWPalette.selbd : MacPalette.columnsRule, vertical: true)") in rule
    header = flat(member(columns, "private func header(_ fit: MacColumnFit) -> some View {"))
    assert "MacHeaderRule(rule: at, hover: hover, drags: fit.draggable(at), dragging: drag?.rule == at)" in header
    assert ("func draggable(_ rule: Int) -> Bool { drags.indices.contains(rule) && drags[rule] }"
            in flat(member(columns, "private struct MacColumnFit {")))
    assert columns.count("MacHeaderRule(") == 1, "drawn in the header alone"
    # the pointer's coming and going is the rules' own: only MacHeaderRule reads where it is
    assert columns.count("hover.rule") == 1 and "@State private var hover = MacColumnHover()" in columns
    # the header 24 tall, whatever Row Size says - neither it nor its strips read the row size
    assert ".frame(height: CGFloat(MacLook.headerHeight))" in header
    assert "rowSize" not in header and ".overlay(alignment: .topLeading) { handles(fit) }" in header


def test_voiceover_reads_each_columns_header_on_its_own():
    columns = code(COLUMN_LIST)
    header = flat(member(columns, "private func header(_ fit: MacColumnFit) -> some View {"))
    # (answer 19) one element per column - no longer the whole header combined
    assert ".accessibilityElement(children: .contain)" in header and ".combine" not in header
    assert (".modifier(MacHeaderVoice(title: columns[index].title.titled, said: said(index), sorts: sorts(index), "
            "adjust: adjust(at, fit: fit)))") in header
    voice = flat(member(columns, "private struct MacHeaderVoice: ViewModifier {"))
    for part in (".accessibilityElement(children: .ignore)", ".accessibilityLabel(title)",
                 ".accessibilityAddTraits(sorts == nil ? .isHeader : [.isHeader, .isButton])",
                 ".accessibilityHidden(title.isEmpty)"):
        assert part in voice, part
    sorts = flat(member(columns, "private struct MacHeaderSorts: ViewModifier {"))
    assert ".accessibilityValue(said ?? \"\")" in sorts and ".accessibilityAction(.default, sorts)" in sorts
    adjusts = flat(member(columns, "private struct MacHeaderAdjusts: ViewModifier {"))
    assert "case .increment: adjust(1) case .decrement: adjust(-1)" in adjusts
    # 10 points a step (MacLook.columnStep), by the column's right rule, else its left - kept as a drag's end keeps it
    adjust = flat(member(columns, "private func adjust(_ at: Int, fit: MacColumnFit) -> ((Double) -> Void)? {"))
    assert ("MacColumns.adjusted(fit.base, column: at, by: steps * MacLook.columnStep, drags: fit.drags, leasts: "
            "fit.leasts, mosts: fit.mosts)") in adjust
    assert adjust.startswith("guard let key, let rule = MacColumns.rule(adjusting: at, drags: fit.drags) else { "
                             "return nil }")


def test_the_sorted_column_draws_macoss_arrow():
    columns = code(COLUMN_LIST)
    header = flat(member(columns, "private func header(_ fit: MacColumnFit) -> some View {"))
    # (answer 11) DWCaret 6 after the sorted column's word (MacLook.columnCaretGap), in the header's label colour,
    # turned to point up for an ascending order - on the sorted column alone
    assert ("HStack(spacing: CGFloat(MacLook.columnCaretGap)) { Text(columns[index].title.titled) if let sorted = "
            "sort?.sorted, sorted.key == columns[index].key { DWCaret(colour: DWPalette.label) .rotationEffect("
            "MacColumns.pointsUp(sorted.direction) ? .degrees(180) : .zero) } }") in header
    caret = flat(member(code(APP / "Look" / "DWPopUp.swift"), "private struct CaretShape: Shape {"))
    assert ("path.move(to: CGPoint(x: rect.minX, y: rect.minY)) path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY)) "
            "path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))") in caret, "DWCaret drawn pointing down"
    # (answer 9) a sortable column's click handed to the page, which orders the rows; the selection brought into view
    # once they're reordered - never for a new answer
    sorts = flat(member(columns, "private func sorts(_ index: Int) -> (() -> Void)? {"))
    assert "guard let sort, sort.kinds[columns[index].key] != nil else { return nil }" in sorts
    # (its review) set only for a list in a box of its own - a list that flows in its page is the page's to scroll,
    # and nothing there would ever let go of it
    assert "if flow == nil { sortedFrom = built.layouts.layout(rows, lines: lines).ids } sort.clicked(column)" in sorts
    box = flat(member(columns, "@ViewBuilder private var box: some View {"))
    assert (".onChange(of: layout.ids) { (_: [String], now: [String]) -> Void in guard let from = sortedFrom else { "
            "return } sortedFrom = nil guard MacColumns.reordered(from, now), let selected else { return } "
            "proxy.scrollTo(selected) }") in box
    # (its review) a click whose order left the rows as they were lets go of it, so a later answer reordering the same
    # rows never scrolls
    assert (".onChange(of: sort?.sorted) { (_: MacColumns.Sorted?, _: MacColumns.Sorted?) -> Void in if sortedFrom == "
            "layout.ids { sortedFrom = nil } }") in box
    assert re.findall(r"\bsortedFrom = (?!=)[^\n]*", columns) == [
        "sortedFrom = nil", "sortedFrom = nil }", "sortedFrom = built.layouts.layout(rows, lines: lines).ids }"]


# ---------------------------------------------------------------------------------------- hiding, the menus


def test_the_headers_right_click_hides_and_resets():
    columns = code(COLUMN_LIST)
    header = flat(member(columns, "private func header(_ fit: MacColumnFit) -> some View {"))
    assert header.endswith(".macContextMenu { columnsMenu() }")
    menu = flat(member(columns, "@ViewBuilder private func columnsMenu() -> some View {"))
    # (answers 5 and 6) each column that can hide a tick while it shows, then Reset Columns under a divider - Reset
    # Columns alone on a list that hides nothing; nothing on a list with no key
    assert menu == flat("""
        if let key {
            let menu = MacColumns.menu(rules, words: words, kept: MacColumnStore.shared.kept(key))
            if hideable {
                ForEach(menu.choices, id: \\.key) { (choice: MacMenu.Columns.Choice) in
                    Toggle(choice.words, isOn: Binding(get: { choice.shown }, set: { (_: Bool) -> Void in
                        MacColumnStore.shared.toggle(choice.key, in: key)
                    }))
                }
                Divider()
            }
            Button(MacMenu.Words.resetColumns.titled) { MacColumnStore.shared.reset(key) }
                .disabled(!menu.kept)
        }""")
    # Reset Columns puts back the list's widths and shows every column it hid - never its order (answer 5)
    store = flat(member(code(STORE), "final class MacColumnStore {"))
    assert "func reset(_ list: String) { keep(MacColumns.Kept(), for: list) }" in store
    assert "sort" not in store


def test_view_columns_is_the_list_in_fronts():
    columns = code(COLUMN_LIST)
    # (answer 7) a list that offers hiding registers while any line of it is on screen - its box, or each line of a list
    # that flows in its page - and only that list
    assert "private var offersHiding: Bool { key != nil && hideable }" in flat(columns)
    box = flat(member(columns, "@ViewBuilder private var box: some View {"))
    assert box.endswith('.modifier(MacColumnsShowing(front: front, line: "box", level: level, on: offersHiding))')
    flowing = flat(member(columns, "@ViewBuilder private func flowing(_ flow: MacListFlow) -> some View {"))
    assert flowing.count("MacColumnsShowing(") == 3
    showing = flat(member(columns, "private struct MacColumnsShowing: ViewModifier {"))
    assert ".onAppear { front.came(line, level: level) } .onDisappear { front.went(line) }" in showing
    front = flat(member(code(STORE), "final class MacColumnsFront: MacColumnsMenu {"))
    assert ("func came(_ line: String, level: Int) { page.level = level page.list = true page.columns = self let first = "
            "lines.isEmpty lines.insert(line) if first { MacRefresh.shared.appeared(page) } }") in front
    assert "func went(_ line: String) { lines.remove(line) if lines.isEmpty { MacRefresh.shared.went(page) } }" in front
    # (its review) observed, so View > Columns follows a page whose columns change with its width - Playlists' Whose and
    # Changed dropped for room as the panel opens - told each drawing, changed only when the columns did
    store = flat(code(STORE))
    assert "@MainActor @Observable final class MacColumnsFront: MacColumnsMenu {" in store
    assert ('private(set) var list = "" private(set) var columns: [MacColumns.Column] = [] private(set) var words: '
            '[String] = [] let page = MacRefresh.Page() @ObservationIgnored private var lines: Set<String> = []') in front
    assert ("func told(_ list: String, columns: [MacColumns.Column], words: [String]) { if self.list != list { "
            "self.list = list } if self.columns != columns { self.columns = columns } if self.words != words { "
            "self.words = words } }") in front
    fit = flat(member(columns, "private func fit(_ total: Double) -> MacColumnFit {"))
    assert 'if offersHiding { front.told(key ?? "", columns: every, words: words) }' in fit
    assert ("private var words: [String] { columns.indices.map { (index: Int) -> String in columns[index].title.titled } }"
            in flat(columns))
    # the list itself never reads what it tells: nothing of its own redraws for it
    for read in ("front.list", "front.columns", "front.words"):
        assert read not in columns, read
    # the menus reach it as the latest list as deep as the deepest thing showing; a list is never ⌘R's or ⌘S's page
    commands = flat(code(COMMANDS))
    assert ("var columnsInFront: (any MacColumnsMenu)? { let deepest = self.deepest return pages.last { (page: Page) -> "
            "Bool in !page.sheet && page.list && page.level == deepest }?.columns }") in commands
    assert "var list = false weak var columns: (any MacColumnsMenu)?" in commands
    # View > Columns under Row Size, dimmed with no such list in front: its columns' ticks, then Reset Columns last
    view = flat(code(COMMANDS))
    assert view.index("Menu(MacMenu.Words.rowSize.titled)") < view.index("Menu(MacMenu.Words.columns.titled)") \
        < view.index("let editor = MacMenu.editor(state)")
    assert ("Menu(MacMenu.Words.columns.titled) { columnItems(state) } .disabled(!MacMenu.columnsOpen(state))") in view
    items = flat(member(code(COMMANDS), "@ViewBuilder private func columnItems(_ state: MacMenu.State) -> some View {"))
    assert items == flat("""
        let sections = MacMenu.columns(state)
        ForEach(sections.columns, id: \\.key) { (column: MacMenu.ColumnItem) in
            Toggle(column.words, isOn: Binding(get: { column.ticked }, set: { (_: Bool) -> Void in toggle(column.key) }))
                .disabled(!column.enabled)
        }
        if !sections.columns.isEmpty { Divider() }
        button(sections.reset)""")
    toggle = flat(member(code(COMMANDS), "private func toggle(_ column: String) {"))
    assert toggle == "guard MacMenu.columnsOpen(state) else { return } MacRefresh.shared.columnsInFront?.toggle(column)"


# ---------------------------------------------------------------------------------------- what this Mac keeps


def test_this_mac_keeps_the_widths_once_for_each_change():
    store = code(STORE)
    # (answer 5) per Mac in UserDefaults, read as the app opens; written once for each change, never as a drag runs
    assert ("lists = MacColumns.Prefs.lists(saved: defaults.string(forKey: MacColumns.Prefs.storageKey))"
            in flat(store))
    assert store.count("defaults.set(") == 1
    assert "defaults.set(MacColumns.Prefs.saved(lists), forKey: MacColumns.Prefs.storageKey)" in store
    keep = flat(member(store, "func keep(_ kept: MacColumns.Kept, for list: String) {"))
    assert keep.startswith("guard kept != self.kept(list) else { return }")
    assert 'public static let storageKey = "deadwax-mac-columns"' in code(CORE / "MacColumns.swift")
    # a sign-out clears none of it, as it clears none of Row Size: nothing but the store itself writes or clears it
    for path in sorted(APP.rglob("*.swift")):
        text = path.read_text(encoding="utf-8")
        if path != STORE:
            assert "Prefs.storageKey" not in text and "deadwax-mac-columns" not in text, path.name


def test_playlists_and_people_fit_at_their_kept_widths():
    # (check 907) Playlists drops Whose and Changed by their widths as kept, the hidden columns gone first - and hands
    # the list the hidden ones, which it hides itself and offers back (MacColumnsTests holds the rule)
    playlists = flat(code(APP / "Mac" / "Library" / "MacPlaylistsPage.swift"))
    assert ("let shown = Self.handed(width: Double(room.size.width), size: rowSize, kept: "
            "MacColumnStore.shared.kept(Self.list))") in playlists
    handed = flat(member(code(APP / "Mac" / "Library" / "MacPlaylistsPage.swift"),
                         "static func handed(width: Double, size: MacRowSize, kept: MacColumns.Kept) -> "
                         "[MacAlbumFacts.PlaylistColumn] {"))
    assert "let fits = MacAlbumFacts.playlistColumns(width: width, size: size, kept: kept)" in handed
    assert "fits.contains(column) || kept.hidden.contains(column.rawValue)" in handed
    facts = flat(code(CORE / "MacAlbumFacts.swift"))
    assert "MacColumns.shown(all.map(playlistRule), hidden: kept.hidden)" in facts
    # People's Role and Last Signed In left out by their kept widths too
    people = flat(code(APP / "Mac" / "Manage" / "MacPeoplePage.swift"))
    assert ("let shown = Self.shown(width: Double(width), size: rowSize, kept: MacColumnStore.shared.kept(Self.list))"
            in people)
    assert "MacColumns.fixed(rule(.role), kept: kept) ?? roleWidth" in people


def test_a_rows_cells_and_its_double_click_follow_the_columns_shown():
    columns = code(COLUMN_LIST)
    line = flat(member(columns, "private func line(_ row: Row, striped: Bool, fit: MacColumnFit) -> some View {"))
    assert ("ForEach(fit.shown, id: \\.self) { (index: Int) in cell(row, index) .lineLimit(1) .truncationMode(.tail) "
            ".padding(.horizontal, 10) .frame(width: CGFloat(fit.width(index)), alignment: .leading) }") in line
    assert "MacTable.opens(at: Double(tap.location.x), widths: fit.widths, controls: fit.controls)" in line
    # a page's `controls` where they're drawn: a hidden column's place taken by the next
    fit = flat(member(columns, "private struct MacColumnFit {"))
    assert "self.controls = Set(shown.indices.filter { (at: Int) -> Bool in controls.contains(shown[at]) })" in fit
