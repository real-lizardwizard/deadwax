"""
The Mac's Sources on the album's page, slice A (notes/ios.md "Sources on the album's page (S1, S2)";
~/Desktop/Code/deadwax-plans/mac-sources-on-page.md, its start note as App Design ruled it, 15 Dec). Read from the Swift
source, as the other ios tests read theirs: the app's wiring. Core's rules are Swift Testing's (MacGetTests).

S1: the Get on the album you don't have's own page, where it was the side panel's Sources tab - Tracklist | Sources under
the hero while the page's Get is open, the one not shown kept installed and hidden, Search Again at the row's right, the
side panel left alone (a drawer over the page put away), and Speed B held: a letter typed in Search Again's field redraws
the field alone.

S2: the sources a table in the cards' place (MacSourcesTable on MacColumnList), App Design's rulings on its clicks each
pinned: a click opens a row's reasons or closes the open one through the list's own clicks, nothing but Get downloads, a
click inside what's open never closes it; nine columns or five by Core's rule; a list kept hidden holds no Escape.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
GET_PAGE = APP / "Mac" / "Search" / "MacGetPage.swift"
GET_SOURCES = APP / "Mac" / "Search" / "MacGetSources.swift"
SOURCES_TAB = APP / "Mac" / "Search" / "MacSourcesTab.swift"
SHEET = APP / "Get" / "SourcesSheet.swift"
ROUTES = APP / "Shared" / "Routes.swift"
FOLDER_TABS = APP / "Mac" / "Components" / "MacFolderTabs.swift"


def code(path: Path) -> str:
    """A Swift file with its // comments blanked (none of the lines read here holds a // in a string)."""
    return re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8"))


def flat(text: str) -> str:
    return " ".join(text.split())


def member(text: str, opening: str) -> str:
    """The one member that opens with `opening`, through its closing brace."""
    assert text.count(opening) == 1, f"{opening} is declared {text.count(opening)} times"
    start = text.index(opening)
    depth = 0
    for index in range(text.index("{", start + len(opening) - 1), len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if depth == 0:
            return text[start:index + 1]
    raise AssertionError("unbalanced braces")


# ---------------------------------------------------------------------------- S1: the tab row and its two layers

def test_the_tab_row_and_the_sources_only_while_the_pages_get_is_open():
    page = code(GET_PAGE)
    # the page's Get: AppNavigation's, while it is this page's - a manual search's (Requests') is no page's
    assert flat(member(page, "private var getHere: MacSourcesGet? {")) == (
        "private var getHere: MacSourcesGet? { guard let get = navigation.macSources, get.from == .page(desk.route) "
        "else { return nil } return get }")
    body = flat(member(page, "var body: some View {"))
    # under the hero, across the page's width, measured with it - none with no Get
    assert ("VStack(alignment: .leading, spacing: 0) { hero if let get { MacGetTabs(get: get, inset: Drawn.side) "
            ".padding(.top, Drawn.tabsAbove) .padding(.horizontal, -Drawn.side) } }") in body
    # the tracklist, or the Get's sources over it: each a layer that stays the same view as the tabs switch, the one
    # not shown hidden as the side panel hid a tab (DockLayer: no hits, no keys, nothing to VoiceOver, `dockTabShown`)
    assert ("ZStack(alignment: .topLeading) { below .modifier(DockLayer(shown: get?.tab != .sources)) if let get { "
            "MacGetSources(get: get) .modifier(DockLayer(shown: get.tab == .sources)) } } "
            ".padding(.top, get == nil ? Drawn.boxAbove : Drawn.underTabs)") in body
    assert page.count("MacGetSources(") == 1 and page.count("MacGetTabs(") == 1
    # drawn nowhere else
    users = sorted(path.relative_to(APP).as_posix() for path in APP.rglob("*.swift")
                   if re.search(r"\bMacGet(Sources|Tabs)\(", code(path)) and path != GET_SOURCES)
    assert users == ["Mac/Search/MacGetPage.swift"], users


def test_the_tab_row_is_the_gets_own_with_sources_number_and_search_again():
    tabs = code(GET_SOURCES)
    row = flat(member(tabs, "struct MacGetTabs: View {"))
    # the page's .tabs.onbg: the tab shown the Get's, chosen through AppNavigation; Sources' number; Search Again at the
    # row's right while Sources shows and folders found are shown
    assert ("MacFolderTabs(tabs: MacGet.Tab.allCases, words: MacGet.Words.tab, chosen: Binding(get: { get.tab }, "
            "set: { (tab: MacGet.Tab) -> Void in navigation.showGetTab(tab) }), spoken: MacGet.Words.spoken, "
            "ground: DWPalette.bg, count: { (tab: MacGet.Tab) -> Int? in tab == .sources ? found : nil }, inset: inset, "
            "trailing: get.tab == .sources && MacGet.searchesAgain(found) ? AnyView(searchAgain) : nil)") in row
    # the number from the search alone, the store's box as SourcesPage draws it
    number = flat(member(row, "private var number: Int? {"))
    assert ("return MacGet.found(pending: search.pending, failed: search.error != nil, "
            "folders: search.answer?.candidates.count, boxed: boxed)") in number
    assert "StoreLine.drawn(answer.store, floor: settings.floorNow, joins: server.access.can(.request)) != nil" in number
    # one Search Again, the Get's own: it opens the words above the filters, lit while they are open
    again = flat(member(row, "private var searchAgain: some View {"))
    assert ("Button(SourcesWords.searchAgain.titled) { get.choices.againOpen.toggle() } "
            ".buttonStyle(DWButtonStyle(kind: open ? .on : .normal, size: .small)) .fixedSize() "
            ".accessibilityValue(open ? SourcesWords.expanded : SourcesWords.collapsed)") in again
    routes = flat(code(ROUTES))
    assert "func showGetTab(_ tab: MacGet.Tab) { macSources?.tab = tab }" in routes
    # the folder tabs' count after a tab's word, on its baseline; the editor's and Server Settings' as they were
    folder = flat(code(FOLDER_TABS))
    assert "var count: ((Tab) -> Int?)? = nil" in folder and "var inset: CGFloat = 10" in folder
    assert "var trailing: AnyView? = nil" in folder
    assert ("HStack(alignment: .firstTextBaseline, spacing: 0) { Text(words(tab).titled)") in folder
    assert ("if let number = count?(tab) { Text(String(number)) .font(Typeface.Mac.mono(.label)) "
            ".foregroundStyle(DWPalette.t2) .padding(.leading, 7) }") in folder


def test_the_page_draws_sources_with_no_stack_title_bar_or_second_search_again():
    sources = flat(member(code(GET_SOURCES), "struct MacGetSources: View {"))
    # the dock's hand-over, on the page: a download asked for ends the Get; a Get or a pick (not a Join) says so
    # ((S2) and the Mac's table handed in as its `list` - test_the_page_hands_its_parts_to_the_macs_drawing_...)
    assert ("SourcesPage(request: get.request, pushed: false, kept: get.choices, onPage: true, onJoined: { "
            "navigation.sourcesQueued(get.request.id) }, list: { (parts: SourcesOnPage) -> AnyView in "
            "AnyView(MacSourcesOnPage(parts: parts)) }) { guard navigation.sourcesQueued(get.request.id) else "
            "{ return } player.say(RequestWords.gotten(get.request.release.album)) } .id(get.request.id)") in sources
    # no stack of its own nested in the page (the album's stack is the page's), and no hold on Escape: the panel's, then
    # the page's
    for gone in ("NavigationStack", "dockHoldsEscape", "endSources", ".onDisappear"):
        assert gone not in code(GET_SOURCES) and gone not in code(GET_PAGE), gone
    sheet = code(SHEET)
    page = flat(member(sheet, "struct SourcesPage: View {"))
    # the title and bar only off the page path; no dock header, no Search again of its own, top or bottom
    assert ".modifier(SourcesBar(drawn: !onPage, hidden: docked) {" in page
    assert "if !onPage, !request.subtitle.isEmpty || foundFolders { dockHeader }" in page
    assert page.count("if !onPage { searchAgain }") == 2
    assert "if (onPage ? choices.againOpen : again == .top) && foundFolders {" in page
    bar = flat(member(sheet, "private struct SourcesBar<Items: ToolbarContent>: ViewModifier {"))
    assert bar.count(".navigationTitle(") == 1 and "if drawn {" in bar and "} else { content }" in bar
    # a page's Get never lets its search go as its layer leaves: the Get's end does (`kept`)
    assert ".onDisappear { if !docked { model.close() } }" in page
    assert "private var docked: Bool { kept != nil }" in flat(sheet)


def test_a_get_leaves_the_side_panel_alone_and_the_dock_keeps_a_manual_search():
    routes = flat(code(ROUTES))
    # no panel opened for it; a drawer lying over the page put away, by the rule an album opened goes by
    get = flat(member(code(ROUTES), "func getSources(_ request: GetRequest, from page: GroupRoute) {"))
    assert "showPanel" not in get and "if MacDock.liesOver(macPanelStyle, macPanel) { macPanel = nil }" in get
    assert routes.count("MacDock.liesOver(macPanelStyle, macPanel)") >= 2  # and openAlbum's own
    # the dock's Sources a manual search's alone
    assert "didSet { macGetOpen = macSources?.from == .requests }" in routes
    assert "if let get = navigation.macSources, get.from == .requests {" in flat(code(SOURCES_TAB))


# ---------------------------------------------------------------------------- Speed B: a letter typed redraws the field

def test_no_body_on_the_page_reads_the_words_being_typed():
    """No body in MacGetPage, MacGetSources or (S2) the table reads the search's `.query` or `.edited`; in
    SourcesSheet.swift the query is read only by the field's own view (and SourcesSearch.requery, on a click), its
    binding handed once; `edited` only by the bar's Close, which the page path never draws."""
    for path in (GET_PAGE, GET_SOURCES, APP / "Mac" / "Search" / "MacSourcesTable.swift"):
        assert not re.search(r"\.(query|edited)\b", code(path)), path.name
    sheet = code(SHEET)
    field = member(sheet, "private struct SourcesQueryField: View {")
    rest = sheet.replace(field, "")
    assert not re.search(r"(?<![\w$])\$?(model\.)?query\b", rest.replace("SourcesWords.", "")), "the query read outside its field"
    assert flat(field).count("TextField(SourcesWords.searchFor, text: $model.query)") == 1
    assert sheet.count("SourcesQueryField(") == 1 and sheet.count("$againFocused") == 1
    # `edited`: the Close's alone, in the bar's items - drawn by SourcesBar off the page path
    assert re.findall(r"\b\w+\.edited\b", sheet) == ["model.edited"]
    items = member(sheet, ".modifier(SourcesBar(drawn: !onPage, hidden: docked) {")
    assert ".escapeCloses(!model.edited)" in flat(items)


# ---------------------------------------------------------------------------- S2: the table

TABLE = APP / "Mac" / "Search" / "MacSourcesTable.swift"
LIST = APP / "Mac" / "Components" / "MacColumnList.swift"
CARD = APP / "Get" / "SourceCardView.swift"


def test_the_page_hands_its_parts_to_the_macs_drawing_and_draws_no_card():
    sources = flat(member(code(GET_SOURCES), "struct MacGetSources: View {"))
    assert "list: { (parts: SourcesOnPage) -> AnyView in AnyView(MacSourcesOnPage(parts: parts)) }" in sources
    # the Mac's drawing handed in from the album page alone: the phone's sheet and the dock hand none, their list as it was
    users = sorted(path.relative_to(APP).as_posix() for path in APP.rglob("*.swift")
                   if "MacSourcesOnPage(" in code(path) and path != TABLE)
    assert users == ["Mac/Search/MacGetSources.swift"], users
    sheet = code(SHEET)
    page = flat(member(sheet, "struct SourcesPage: View {"))
    # with it, none of the list's own - the chips' strip, the sort line, the scroll, the foot
    assert "if let list { list(onPageParts) } else { chips sortLine ScrollView {" in page
    # and no card: the cards only where no table takes their place
    found = flat(member(sheet, "@ViewBuilder private func found("))
    assert found.count("SourceCardView(") == 1
    assert found.index("} else if list == nil {") < found.index("SourceCardView(")
    # the table's rows the cards': through the filters, in the sort's order, the best match, a Get as a card's
    table = flat(member(sheet, "private var pageTable: SourcesTable? {"))
    for said in ("let through = passing(answer) guard !through.isEmpty else { return nil }",
                 "let shown = Sources.sorted(through, sort)", "best: Sources.best(through)",
                 "gets: online && !ManualSearch.needsNewer(release, answer)",
                 "showAll: MacGet.showAll(found: answer.candidates.count, shown: through.count)",
                 "clearFilters: clearFilters) { (candidate: Candidate) -> Void in get(candidate, release: release, "
                 "shown: shown) }"):
        assert said in table, said
    # Show All N clears the filters as Clear Filters does
    assert "Button(SourcesWords.clearFilters.titled, action: clearFilters)" in page
    assert ("private func clearFilters() { touched = true filters = .none minSampleRate = 0 }") in page
    # the card's tones and its Wrap the table's too - the card itself unchanged
    card = flat(code(CARD))
    assert "static func tone(_ band: Sources.Band) -> DWChip.Tone {" in card and "private static func tone" not in card
    assert "struct Wrap: Layout {" in card and "private struct Wrap" not in card


def test_the_tables_rulings():
    table = code(TABLE)
    rows = flat(member(table, "struct MacSourcesTable: View {"))
    # (ruling 1) a click opens or closes a row through the list's own clicks - never the selection's setter - and the
    # open row is the list's selection (drawn selected, the arrows move it, Escape lets it go)
    assert ("ticks: MacListTicks(clicked: { (row: Candidate, click: MacListClick) -> Bool in clicked(row, count: "
            "click.count) return true }, ticked: { (row: Candidate) -> Bool in row.id == open })") in rows
    assert re.findall(r"\bopened = [^=]", rows) == ["opened = c"]
    assert ("opened = clicks.clicked(row.id, count: count, open: opened, now: ProcessInfo.processInfo.systemUptime)"
            in rows)
    assert "selected: $opened" in rows and "letsGo: true" in rows
    # (the review, App Design) type to select on the folder's name: it moves `selected`, the open row, as the arrows
    # do - so a name typed opens its row and brings it into view, and nothing typed downloads (`open` is empty)
    assert ("}, ticked: { (row: Candidate) -> Bool in row.id == open }), named: { (row: Candidate) -> String in "
            "row.directoryName }, letsGo: true,") in rows
    # (ruling 2) nothing but Get downloads: Return and a double-click open nothing; Get, and VoiceOver's Get, alone
    assert "open: { (_: Candidate) -> Void in }," in rows
    assert rows.count("table.get(row)") == 2
    # (the review's finding 3, App Design) no `controls`: Get's column is the row's beside its button - a single click
    # there toggles and a double-click leaves the row open (rulings 1 and 3 at that edge too: MacTable.opens is yes
    # everywhere), and what's under a row spans it whole, 72 in and 10 from the right (MacSourcesPage.dc.html). The
    # button's own clicks never went through `controls` (it only told the row's double-click and `span`): a
    # double-click on Get asks for no more downloads than before, and opens the row too
    assert "controls:" not in rows
    # (ruling 3) open, a click inside what's under the row is nobody's but its own buttons' - (the review's finding 4)
    # closed, the missing line's click is the row's, opening it: the swallowing tap only while open
    below = flat(member(table, "private struct MacSourceBelow: View {"))
    assert (".frame(maxWidth: .infinity, alignment: .leading) .contentShape(Rectangle()) "
            ".gesture(TapGesture(), including: open ? GestureMask.all : GestureMask.subviews) }") in below
    assert ".onTapGesture" not in below
    assert re.search(r"static let inset: CGFloat = 72\b", table)
    assert re.search(r"static let side: CGFloat = 10\b", table)
    # (rulings 4, 5) the columns and the rows' height Core's, by the page's width, decided once
    assert "let columns = MacGet.Table.columns(wide: wide)" in rows
    assert "rowHeight: MacGet.Table.rowHeight(wide: wide, size: rowSize)" in rows
    drawing = flat(member(table, "struct MacSourcesOnPage: View {"))
    assert drawing.count("MacGet.Table.wide(content: Double(room.size.width))") == 1
    # Core's walk takes MacGetPage's 22 each side
    assert re.search(r"static let side: CGFloat = 22\b", code(GET_PAGE))
    # one table: no card drawn on the page (the card's chip tones its alone), no list of another kind
    assert "SourceCardView(" not in table and table.count("MacColumnList(") == 1
    # (ruling 8, the note's recommendations) Match "92%" with the card's sentence in its help; From "bob · 2 parts" with
    # the card's words in its help; Starts "23 ahead", Core's sentence in its help; the reasons chips, each one's meaning
    # in its help (VoiceOver: MacGet.Words.row, MacGetTableTests); the searched line at the foot's left, Show All right
    cells = flat(member(table, "@ViewBuilder private func cell("))
    for said in ("DWChip(words: SourcesWords.percent(percent), tone:", ".help(SourcesWords.match(percent))",
                 "Text(MacGet.Words.from(row)) .foregroundStyle(DWPalette.t2) .help(SourcesWords.from(row))",
                 "starts(row) .help(Sources.startsFact(row).text)"):
        assert said in cells, said
    assert "Text(MacGet.Words.starts(row))" in flat(table)
    below = flat(member(table, "private var reasons: some View {"))
    assert ("DWChip(words: \"\\(chip.label) \\(SourcesWords.percent(chip.value))\", tone: SourceCardView.tone(chip.band)) "
            ".help(chip.meaning)") in below
    foot = flat(member(table, "private func foot("))
    assert foot.index("Text(table.searched)") < foot.index(".frame(maxWidth: .infinity, alignment: .leading)") \
        < foot.index("if let all = table.showAll { Button(MacGet.Words.showAll(all).titled, action: table.clearFilters)")


def test_a_list_kept_hidden_holds_no_escape_and_no_keys():
    """(S2) The sources under Tracklist with a row open: Escape is the panel's or the page's, never the hidden list's -
    and a list hidden lets the keyboard go, so the arrows don't move what can't be seen (DockLayer's `disabled` doesn't:
    a scratch Catalyst probe's focused view stayed focused under it, and lost it only to this). A list outside any
    DockLayer reads `dockTabShown` true and it never changes, so each of them holds and keeps keys as before."""
    assert "@Entry var dockTabShown = true" in code(APP / "Player" / "MacPanels.swift")
    lst = flat(code(LIST))
    assert "@Environment(\\.dockTabShown) private var tabShown" in lst
    assert ".macLetsGo(letsGo, holding: selected != nil && tabShown) { selected = nil }" in lst
    assert ".onChange(of: tabShown) { (_: Bool, shown: Bool) -> Void in if !shown { focused = false } }" in lst


def test_search_agains_words_let_the_cursor_go_hidden_under_tracklist():
    """(The review's finding 1) Search Again's words open with the cursor in them, then Tracklist clicked: the field let
    go, as a list there lets the keyboard go. DockLayer's `disabled` took a TextField's cursor in a scratch Catalyst
    probe (macOS 27.2), unlike a focusable list's focus; this holds it whatever a release does, as the album page has
    no side panel's let-go of a tab hidden while typing (MacPanel's `kept.moved(... typing:)`). The phone's
    `tabShown` never changes, so nothing there; in the side panel a tab hidden while typing is let go anyway."""
    page = flat(member(code(SHEET), "struct SourcesPage: View {"))
    assert "@FocusState private var againFocused: Bool" in page
    assert ".onChange(of: tabShown) { (_: Bool, shown: Bool) -> Void in if !shown { againFocused = false } }" in page


def test_what_is_said_over_the_table_leaves_it_room():
    """(S2, the review's ask) Out of reach, a Get refused, the store's notes or why nothing was picked, over the table:
    at most a quarter of the room, scrolling past it - so in the shortest window (600 tall) the table keeps the rest,
    its header and a row and more, to scroll in. Without a table, those words alone, scrolling, as before."""
    drawing = flat(member(code(TABLE), "struct MacSourcesOnPage: View {"))
    assert re.search(r"static let notesMost: Double = 0\.25\b", code(TABLE))
    # ((the review's finding 6) at the left, as without a table: a short note never sits centred)
    assert ("if let rest = parts.rest { ScrollView { rest .frame(maxWidth: .infinity, alignment: .leading) "
            ".onGeometryChange(for: Double.self) { (frame: GeometryProxy) "
            "-> Double in Double(frame.size.height) } action: { (now: Double) -> Void in restTall = now } } "
            ".frame(height: CGFloat(min(restTall, Double(room.size.height) * Drawn.notesMost))) "
            ".padding(.bottom, Drawn.notesBelow) } MacSourcesTable(table: table, wide: wide) foot(table, wide: wide) "
            "} else if let rest = parts.rest { ScrollView { rest") in drawing
