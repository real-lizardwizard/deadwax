"""
The Mac's Sources on the album's page, slice A (notes/ios.md "Sources on the album's page (S1, S2)";
~/Desktop/Code/deadwax-plans/mac-sources-on-page.md, its start note as App Design ruled it, 15 Dec). Read from the Swift
source, as the other ios tests read theirs: the app's wiring. Core's rules are Swift Testing's (MacGetTests).

S1: the Get on the album you don't have's own page, where it was the side panel's Sources tab - Tracklist | Sources under
the hero while the page's Get is open, the one not shown kept installed and hidden, Search Again at the row's right, the
side panel left alone (a drawer over the page put away), and Speed B held: a letter typed in Search Again's field redraws
the field alone.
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
    assert ("SourcesPage(request: get.request, pushed: false, kept: get.choices, onPage: true, onJoined: { "
            "navigation.sourcesQueued(get.request.id) }) { guard navigation.sourcesQueued(get.request.id) else "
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
    """No body in MacGetPage or MacGetSources reads the search's `.query` or `.edited`; in SourcesSheet.swift the query
    is read only by the field's own view (and SourcesSearch.requery, on a click), its binding handed once; `edited` only
    by the bar's Close, which the page path never draws."""
    for path in (GET_PAGE, GET_SOURCES):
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
