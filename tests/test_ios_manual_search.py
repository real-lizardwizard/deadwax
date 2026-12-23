"""
The iPhone and Mac app's Search Soulseek (manual search, slice A1 - notes/ios.md "Manual search, slice A1"): two
fields, Artist and Album; Search opens Choose a source - the very page an album's Get opens - over a manual question;
a card's Get enqueues it, filed by its own tags (server 2.1.37, 2.1.38). (U8c - notes/ios.md "Search Soulseek's boxes,
on a phone (U8c)") On a phone the two fields and Search are Requests' first row, where A1's row opened a form that
pushed the page, and Search opens Choose a Source as a sheet over Requests, as an album's Get does.

Two halves, as the app's other source tests have them. The app's Swift read as text: the Sources sheet a page
(SourcesPage) in a stack of its own, exactly as before, which the album's Get and the phone's manual search both
present; the boxes, their sheet and Return in them. And the app's question and Get through the real routes, with the
very keys GetRelease's CodingKeys send (DeadwaxKit's ManualSearchTests holds the encoding itself): a `manual` the server
didn't declare would be dropped without a word, and the question scored as a trackless Get.
"""

import asyncio
import re

import pytest
from fastapi.testclient import TestClient

from src.api.app import start
from src.config import Config
from src.store import JobStore
from tests.test_ios_contract import sent_fields
from tests.test_ios_mac import CORE, _body, app_sources, reader
from tests.test_manual_search import SHARES

FIND = "/deadwax/download/find_candidates"
ENQUEUE = "/deadwax/download/enqueue"
JOBS = "/deadwax/download/jobs"

#? GetRelease.manual(artist:album:) as encoded: the words, every pressing's field null or empty, no pressing's four
#? (disambiguation, media_format, country, catalog_number - sent only for a pressing) and `manual` - ManualSearchTests'
#? aManualQuestionIsTheWordsTrimmedWithTheFlagAndNothingElse holds the same keys
RELEASE = {"artist": "Radiohead", "album_artist": "Radiohead", "artist_mbids": [], "album": "OK Computer", "year": None,
           "original_year": None, "release_mbid": None, "edition_tags": [], "tracks": [], "release_group_mbid": None,
           "manual": True}
PRESSING_ONLY = {"disambiguation", "media_format", "country", "catalog_number"}
#? FindCandidatesBody: the release flat, with the Format and an edited query (none)
QUESTION = {**RELEASE, "format_preference": "prefer_lossless", "query_override": ""}


def test_the_bodies_here_are_the_apps():
    assert set(RELEASE) == sent_fields("GetRelease") - PRESSING_ONLY
    #? (F4c) `replaces` is another copy's alone, no such field in any other search (FindAnotherCopyTests)
    assert set(QUESTION) - set(RELEASE) == sent_fields("FindCandidatesBody") - {"replaces"}


# ---------------------------------------------------------------------------- the app's Swift

def _app():
    """The app's sources with their comments blanked (the literals kept: some of what's held is words)."""
    return {name: reader.views(text)[0] for name, text in app_sources().items()}


def _app_text(name: str) -> str:
    """One of the app's sources as it is."""
    return app_sources()[name]


def test_the_sources_sheet_is_the_page_in_a_stack_of_its_own():
    """The album page's Get is as it was: SourcesSheet is SourcesPage in a NavigationStack with its Cancel - and (U8c)
    the phone's manual search presents that very sheet, where A1's form pushed the page without a stack of its own.
    (U8d) The Mac's manual search is the dock's Sources tab, as its album Gets are."""
    app = _app()
    sheet = app["Get/SourcesSheet.swift"]
    wrapper = _body(sheet, "struct SourcesSheet: View {")
    #? (U8e's fix round) a Join handed over through `onJoined` where the opener gives one (nil: `onQueued`, as before)
    assert re.search(r"NavigationStack \{\s*SourcesPage\(request: request, onJoined: onJoined, "
                     r"onQueued: onQueued\)\s*\}", wrapper), wrapper
    page = _body(sheet, "struct SourcesPage: View {")
    assert "NavigationStack" not in page, "the page has no stack of its own: SourcesSheet's, or the Mac's dock"
    #? (F4c) `pushed`, which had no caller pushing since the form went (U8c, App Design's Q17), taken out: the Cancel is
    #? the bar's own, and the bar is drawn on a sheet alone (SourcesBar's `drawn`)
    assert "pushed" not in page
    cancel = page.index("placement: .cancellationAction")
    assert re.search(r"\.modifier\(SourcesBar\(drawn: !onPage, [^{]*\) \{\s*ToolbarItem\($", page[:cancel]), \
        page[cancel - 200:cancel]
    # who builds which: the album's Get the sheet, and (U8c) the phone's manual search the sheet too - nobody else
    builds = {name: (code.count("SourcesSheet("), code.count("SourcesPage(")) for name, code in app.items()
              if "SourcesSheet(" in code or "SourcesPage(" in code}
    #? (the redesign, R8) the Mac's Requests searched from its toolbar: Choose a source as a sheet of its own, as the
    #? album's Get opened it; (R7) the Mac's album Get draws the page in the side panel's Sources tab, not over the page;
    #? (U8c) the phone's Requests presents the sheet from its boxes, where ManualSearchSheet pushed the page; (U8d) the
    #? Mac's Requests hands its search to the side panel's Sources tab too (AppNavigation.getManual), its sheet gone;
    #? (Mac Sources on the page, S1) the Mac's album Get draws it on the album's page, under its Tracklist | Sources -
    #? (S3) and the Mac's Requests under its own Downloads | Sources, through the same MacGetSources: the dock's
    #? MacSourcesTab gone with the dock's Sources
    #? (F4c) and Find Another Copy's, over whichever page its button is on (FindAnotherHost)
    assert builds == {"Get/SourcesSheet.swift": (0, 1), "Get/FindAnother.swift": (1, 0), "Search/GroupView.swift": (1, 0),
                      "Requests/RequestsScreen.swift": (1, 0), "Mac/Search/MacGetSources.swift": (0, 1)}, builds
    assert "Get/ManualSearchSheet.swift" not in app_sources(), "the form is retired (U8c)"
    #? (U8e's fix round) the album's Gets hand a Join over on its own (onJoined) - (S3) the Mac's one page for both its
    #? Gets, the album's and your own search's, as MacSourcesTab did for the manual search's
    assert ("SourcesPage(request: get.request, kept: get.choices, onPage: true,"
            in app["Mac/Search/MacGetSources.swift"])
    assert "SourcesSheet(request: request, onJoined: {" in app["Search/GroupView.swift"]
    assert "SourcesSheet(request: request) {" in app["Requests/RequestsScreen.swift"]


def test_a_manual_search_gets_nothing_from_a_server_that_would_file_it_as_a_pressing():
    page = _body(_app()["Get/SourcesSheet.swift"], "struct SourcesPage: View {")
    get = _flat(_body(page, "private func get(_ candidate: Candidate, shown: [Candidate]) -> Bool {"))
    #? (F4c) the release the answer's own (SourcesFound)
    assert ("guard online, let found = model.search?.found, !ManualSearch.needsNewer(found.release, found.answer), "
            "let body = found.get(candidate, shown: shown), send(body) else { return false }") in get
    assert "let gets = online && !ManualSearch.needsNewer(release, answer)" in page
    # and says why, where the page says why nothing was picked
    assert "model.notPicked ?? tooOld(search)" in page
    assert "ManualSearch.tooOldLine(search.release, search.answer, runs: server.access.seesDetail)" in page
    # no Complete albums only for a manual search
    assert "GetSettings.chips(floor, filters, manual: request.release.manual)" in page


def _flat(code: str) -> str:
    return re.sub(r"\s+", " ", code)


def test_requests_has_search_soulseeks_boxes_at_its_top():
    """(U8c - App Design's Q12, Q13, Q15, Q16) Requests' first row on a phone is the Artist and Album boxes and Search,
    where A1's Search Soulseek… row opened a form: the same Section and id, so the list's top is unchanged - only with Get
    albums, above every heading and an empty state. Search opens Choose a Source as one sheet over Requests."""
    requests = _app()["Requests/RequestsScreen.swift"]
    # the first thing drawn - above every heading, above an empty state too - and only with Get albums
    content = _body(requests, "@ViewBuilder private func content(_ board: RequestsView) -> some View {")
    assert re.match(r"[^{]*\{\s*if server\.access\.can\(\.request\) \{\s*Section \{\s*"
                    r"SearchSoulseekBoxes\(words: \$words, online: reachability\.online, search: search\)\s*"
                    r"\.id\(Self\.searchRow\)\s*\}\s*\}\s*if !reachability\.online \{", content), content[:400]
    # the scroll-to-top goes to them while they're drawn
    top = _body(requests, "private func topRow(_ board: RequestsView) -> String {")
    assert top.split("\n", 1)[1].lstrip().startswith("if server.access.can(.request) { return Self.searchRow }")
    # the row and its form are gone: no Search Soulseek… row, no sheet of a form
    for gone in ("ManualSearch.row", "plus.magnifyingglass", "manualSearch", "ManualSearchSheet", "searching"):
        assert gone not in requests, gone
    # one sheet over Requests, as the album page's Get presents it, marked as a sheet for the Mac's menus: let go (Close,
    # a swipe) its search goes; a card's Get closes it, only while it still shows the search that asked
    assert _flat(
        ".appSheet(item: Binding(get: { results }, set: { (next: GetRequest?) in if next == nil { "
        "results?.search.close() words.ended(got: false) } results = next })) { (request: GetRequest) in "
        "SourcesSheet(request: request) { guard results?.id == request.id else { return } words.ended(got: true) "
        "results = nil } .macSheet() }") in _flat(requests)
    # a Done manual download says it was filed by its own tags
    assert "filed: ManualSearch.doneLine(row, edits: server.access.can(.edit))" in requests
    boxes = _flat(_body(requests, "private struct SearchSoulseekBoxes: View {"))
    # Artist, Album, then Search - side by side, stacked at the accessibility sizes in one Layout (the box with the
    # cursor kept as the size changes)
    assert boxes.index("TextField(ManualSearch.artistField, text: $words.artist,") < boxes.index(
        "TextField(ManualSearch.albumField, text: $words.album,") < boxes.index("Button(ManualSearch.search.titled")
    assert ("let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: Sizes.gap)) "
            ": AnyLayout(HStackLayout(spacing: Sizes.gap)) layout {") in boxes
    # each box's words capitalised and nothing autocorrected; each named for VoiceOver
    assert boxes.count(".textInputAutocapitalization(.words) .autocorrectionDisabled()") == 2
    assert ".accessibilityLabel(ManualSearch.artistField)" in boxes and ".accessibilityLabel(ManualSearch.albumField)" in boxes
    # Search: off until both boxes have words and while deadwax is out of reach - VoiceOver hears why then - and read as
    # the Mac's toolbar's is
    search = boxes[boxes.index("Button(ManualSearch.search.titled"):]
    assert (".disabled(!online || !words.searchable) .accessibilityLabel(ManualSearch.title) "
            '.accessibilityHint(online ? "" : ManualSearch.offline)') in search
    # no cursor put in a box on its own (App Design's Q15): only a tap, Return in Artist, or Search taking it away -
    # (U8c's fix round) nor by a default focus, on the boxes or anywhere on Requests
    assert ".task" not in boxes and "onAppear" not in boxes
    assert "defaultFocus" not in requests and "prefersDefaultFocus" not in requests
    assert re.findall(r"focused = [^\s]+", boxes) == ["focused = .album", "focused = nil"]
    # the words are Requests' (a binding): kept there, so a typed letter never draws the board again
    assert "@Binding var words: ManualSearch.Words" in boxes and "@State private var words = ManualSearch.Words()" in requests


def test_return_in_the_boxes_moves_on_or_searches_and_nothing_else():
    requests = _app()["Requests/RequestsScreen.swift"]
    boxes = _body(requests, "private struct SearchSoulseekBoxes: View {")
    assert re.findall(r"\.onSubmit\b[^\n]*", requests) == [".onSubmit { focused = .album }", ".onSubmit { searched() }"]
    artist = boxes[boxes.index("TextField(ManualSearch.artistField"):boxes.index("TextField(ManualSearch.albumField")]
    assert ".onSubmit { focused = .album }" in artist and ".submitLabel(.next)" in artist
    album = boxes[boxes.index("TextField(ManualSearch.albumField"):boxes.index("Button(ManualSearch.search.titled")]
    assert ".onSubmit { searched() }" in album and ".submitLabel(.search)" in album
    # Search and Return in Album alike: nothing while a box is blank or deadwax is out of reach, else the keyboard away
    # and Requests' search
    assert _flat(_body(boxes, "private func searched() {")) == (
        "private func searched() { guard online, words.searchable else { return } focused = nil search() }")
    # Search is the words as typed, a new search each time, numbered as every Get's - the Get is a card's, never the
    # boxes'; and none while one is up
    search = _body(requests, "private func search() {")
    assert search.split("\n", 1)[1].lstrip().startswith("guard words.searchable, reachability.online, results == nil else "
                                                        "{ return }")
    assert "GetRelease.manual(artist: words.artist, album: words.album)" in search and "search: SourcesSearch(find)" in search
    assert "GetRequest(id: GetRequest.numbered()," in search and "subtitle: ManualSearch.subtitle" in search
    assert "download" not in search and "onQueued" not in search and "enqueue" not in search
    # the search on the results goes with them: the sheet let go (the binding), and however it went the page's own
    # onDisappear (SourcesPage's backstop) - one close of Requests' own
    assert requests.count("results?.search.close()") == 1
    assert ".onDisappear { if !docked { model.close() } }" in _body(_app()["Get/SourcesSheet.swift"],
                                                                      "struct SourcesPage: View {")


def test_a_keystroke_never_runs_requests_body():
    """(U8c's fix round, App Design) A letter typed in a box redraws the boxes alone: Requests holds the words but its
    body and content(_:) hand them on only as `$words`, never reading them - read there, every letter would draw the
    whole board again. They're read (`words.`) only in search() and the sheet's two closures, which run on a tap or the
    sheet going, never in a body. As test_ios_edit_look.py's test_a_keystroke_never_runs_the_pages_body holds Edit's.
    (U8d's fix round) Over the whole screen, not its body and content alone: a helper that reads them (a `blank` for a
    `.disabled`) runs in whichever body calls it - only the three named closures and the declaration are let off."""
    whole = reader.views(_app_text("Requests/RequestsScreen.swift"))[1]
    screen = whole[:whole.index("private struct SearchSoulseekBoxes: View {")]
    read = re.compile(r"(?<![$\w.])words\b(?!\s*:)")
    body = _body(screen, "    var body: some View {")
    setter = _body(body, "set: { (next: GetRequest?) in")
    got = _body(body, "SourcesSheet(request: request) {")
    drawn = body.replace(setter, "").replace(got, "")
    content = _body(screen, "@ViewBuilder private func content(_ board: RequestsView) -> some View {")
    for name, part in (("body", drawn), ("content", content)):
        assert not read.findall(part), f"Requests' {name} reads the boxes' words"
    assert "$words" not in drawn and content.count("$words") == 1, "the boxes' binding, handed on in content alone"
    search = _body(screen, "private func search() {")
    rest = screen.replace(setter, "").replace(got, "").replace(search, "")
    rest = rest.replace("@State private var words = ManualSearch.Words()", "")
    assert not read.findall(rest), "Requests reads the boxes' words outside search() and the sheet's two closures"
    # every read of them: search()'s three, and each closure's ended(got:)
    reads = re.compile(r"(?<![$\w.])words\.")
    assert [len(reads.findall(part)) for part in (screen, search, setter, got)] == [5, 3, 1, 1]


def test_a_drag_on_requests_puts_the_keyboard_away():
    """(U8c's fix round) The boxes' keyboard goes as the list is dragged, as Search's, Sources', Sign in's, People's and
    Edit's does: once, on the board's ScrollView, beside its scroll-to-top."""
    requests = _flat(reader.views(_app_text("Requests/RequestsScreen.swift"))[1])
    assert requests.count(".scrollDismissesKeyboard(") == 1
    board = requests[requests.index("ScrollViewReader { proxy in ScrollView {"):]
    assert board.index(".scrollDismissesKeyboard(.interactively) .onChange(of: navigation.requestsScrollToTop)") < \
        board.index("withAnimation { proxy.scrollTo(topRow(board), anchor: .top) }")


def test_the_boxes_keep_their_words_until_a_get_empties_them():
    """(U8c - App Design's Q14) Close, Cancel or a swipe leaves the words, to fix a typo and search again; a card's Get
    empties them, that search done - Core's ManualSearch.Words, ended once on each path and written nowhere else.
    (U8c's fix round) A Join empties them too, that search done either way: Requests gives the sheet no `onJoined`, so a
    Join hands over through the very `onQueued` a Get does."""
    requests = _flat(_app()["Requests/RequestsScreen.swift"])
    assert requests.count("words.ended(") == 2
    # the Get's: inside the sheet's own hand-over, after its guard, before it closes
    assert ("SourcesSheet(request: request) { guard results?.id == request.id else { return } words.ended(got: true) "
            "results = nil }") in requests
    # a Join through that same hand-over: no onJoined of Requests' own, and the page's Join falls back to onQueued
    assert "onJoined" not in requests
    assert "(onJoined ?? onQueued)()" in _flat(_app()["Get/SourcesSheet.swift"])
    # the sheet let go: its words as they were
    assert "if next == nil { results?.search.close() words.ended(got: false) }" in requests
    # nothing else writes them: the boxes' two fields through the binding alone
    assert re.findall(r"\bwords(?:\.artist|\.album)? = ", requests) == ["words = "], "only its start, the boxes and ended"
    assert "@State private var words = ManualSearch.Words()" in requests
    assert requests.count("$words") == 3, "the boxes' binding, and each field's"
    core = _flat((CORE / "ManualSearch.swift").read_text(encoding="utf-8"))
    assert "public mutating func ended(got: Bool) { if got { self = Words() } }" in core
    assert "public var searchable: Bool { ManualSearch.canSearch(artist: artist, album: album) }" in core


# ---------------------------------------------------------------------------- the Mac's, in the side panel (U8d)

MAC_REQUESTS = "Mac/Requests/MacRequestsPage.swift"
ROUTES = "Shared/Routes.swift"


def test_the_macs_search_opens_sources_in_the_side_panel_never_a_sheet():
    """(U8d - notes/ios.md "Search Soulseek in the side panel, on the Mac (U8d)") Requests' toolbar Search hands its
    question to the side panel's Sources tab, as every other Get on the Mac does: AppNavigation.getManual, a Get asked
    from Requests' root (MacDock.GetFrom.requests). The search before it closed FIRST - no card of it can enqueue, its
    SourcesSearch refusing once closed - then the new Get, with choices of its own: its page keyed on its id, the chips
    back at the floor as a new Get's page starts them."""
    app = _app()
    page = _flat(app[MAC_REQUESTS])
    #? (U8d's fix round) the words it asks with remembered, as typed (`searchedWith`), before the Get is handed over
    assert _body(page, "private func search() {") == (
        "private func search() { guard boxes.searchable, reachability.online else { return } searchedWith = boxes "
        "let find = SourcesFind(GetRelease.manual(artist: boxes.artist, album: boxes.album)) "
        "navigation.getManual(GetRequest(id: GetRequest.numbered(), "
        "subtitle: ManualSearch.subtitle, search: SourcesSearch(find))) }")
    for gone in ("SourcesSheet(", "SourcesPage(", ".appSheet(", ".macSheet()", "getting"):
        assert gone not in page, gone
    routes = _flat(app[ROUTES])
    manual = _body(routes, "func getManual(_ request: GetRequest) {")
    #? (Mac Sources on the page, S3) no Sources tab shown in the dock: Requests draws it under its toolbar, and a
    #? drawer lying over Requests is put away, as Get the Album's (App Design)
    assert manual == (
        "func getManual(_ request: GetRequest) { if let replaced = macSources { replaced.request.search.close() "
        "manualOver(replaced, got: false) } macSources = MacSourcesGet(from: .requests, request: request) "
        "if MacDock.liesOver(macPanelStyle, macPanel) { macPanel = nil } getMoved() }")
    assert manual.index("search.close()") < manual.index("macSources = MacSourcesGet(")
    # (U8d's fix round) and its lifetime asked at once, as every front's move asks it: a Get installed with Requests'
    # root not in front ends there and then (the rule, test_a_manual_get_lasts_while_requests_root_is_in_front)
    assert manual.endswith("getMoved() }")
    # the closed search refuses a card's Get; the new Get's page its own, its chips the floor as it appears
    search = _flat(app["Models/SourcesSearch.swift"])
    #? (F4c) another copy's question goes with it (asking)
    assert "func close() { closed = true asking.away() stop() }" in search
    assert "guard !closed, search?.found != nil, !asked else { return false }" in search
    #? (S3) MacGetSources' key now, the album's and Requests' Gets both
    assert ".id(get.request.id)" in _flat(app["Mac/Search/MacGetSources.swift"])
    assert "if request.kind == .get { filters = GetSettings.floorFilters(floor) }" in _flat(app["Get/SourcesSheet.swift"])
    #? (Mac Sources on the page, S1) and whether the album page's tab row has Search again's words open
    assert ("final class SourcesChoices { var filters = SourceFilters.none var touched = false "
            "var sort = CandidateSort.score var minSampleRate: Double = 0 var againOpen = false }"
            ) in _flat(app["Get/SourcesSheet.swift"])
    # asked from the Mac's Requests alone: the phone has no dock Get (`macSources` nil there, as R7 made it)
    assert sorted(name for name, code in app.items() if "getManual(" in code) == [MAC_REQUESTS, ROUTES]


def test_a_manual_get_lasts_while_requests_root_is_in_front():
    """(U8d) Core's rule (MacDock.getLasts(from:…) - MacDockTests' aManualSearchsGetLastsOnlyWhileRequestsRootIsInFront):
    Requests the tab shown, nothing pushed on it, Now Playing not over it. A Done row's album opened, another tab, or Now
    Playing ends it - its words kept; a page's Get by R7's rule as before, Now Playing no part of it."""
    dock = _flat(reader.views((CORE / "MacDock.swift").read_text(encoding="utf-8"))[0])
    assert _body(dock, "public static func getLasts<Page: Equatable>(from: GetFrom<Page>,") == (
        "public static func getLasts<Page: Equatable>(from: GetFrom<Page>, front: Page?, requestsShown: Bool, "
        "covered: Bool) -> Bool { switch from { case .page(let page): return getLasts(page, front: front) "
        "case .requests: return requestsShown && front == nil && !covered } }")
    routes = _flat(_app()[ROUTES])
    assert _body(routes, "private func getMoved() {") == (
        "private func getMoved() { guard let get = macSources, !MacDock.getLasts(from: get.from, "
        "front: shownStack.last, requestsShown: tab == .requests, covered: nowPlayingShown) else { return } "
        "endSources() }")
    # asked as every front moves - the tab, each stack - and as Now Playing opens or closes
    assert "private func frontMoved() { editPageGone() wishMoved() getMoved() }" in routes
    for front in ("private(set) var tab: AppTab = .library", "var library: [AppRoute] = []",
                  "var search: [AppRoute] = []", "var requests: [AppRoute] = []", "var you: [AppRoute] = []"):
        assert f"{front} {{ didSet {{ frontMoved() }} }}" in routes, front
    assert "var nowPlayingShown = false { didSet { wishMoved(); getMoved() } }" in routes
    #? (U8d's fix round) and getManual's last line
    assert routes.count("getMoved()") == 4


def test_the_macs_boxes_keep_their_words_until_a_get_or_a_join_empties_them():
    """(U8d - App Design's additions 1 and 2) One rule on both devices, Core's ManualSearch.Words.ended(got:): a card's
    Get or a Join - MacGetSources hands both to sourcesQueued (MacSourcesTab did, until S3) - empties the toolbar's
    boxes, a Get deadwax then refuses included; the front moved, or a new Search keeps them ((S3) Escape puts away no
    Sources now: none is the panel's). AppNavigation says how each
    manual Get ended (`manualEnded`, counted, so every end is a change), Requests ends its words by it, and nothing else
    writes them. A page's Get says nothing. (U8d's fix round) And only while the boxes still read what that search was
    asked with, exactly as typed (Core's ended(got:askedWith:)): the Mac's boxes stay in reach beside Sources, and words
    edited since are a search not yet asked - kept."""
    app = _app()
    page = _flat(app[MAC_REQUESTS])
    assert page.count(".ended(") == 1
    assert (".onChange(of: navigation.manualEnded) { (_: ManualGetEnded, ended: ManualGetEnded) -> Void in "
            "boxes.ended(got: ended.got, askedWith: searchedWith) }") in page
    assert "@State private var boxes = ManualSearch.Words()" in page
    assert re.findall(r"\bboxes(?:\.artist|\.album)? = ", page) == ["boxes = "], "only its start and ended"
    # what the search asked with: its start, and search()'s - read only as the Get ends (the keystroke pin)
    assert "@State private var searchedWith = ManualSearch.Words()" in page
    assert len(re.findall(r"\bsearchedWith = ", page)) == 2
    assert "searchedWith = boxes" in _body(page, "private func search() {")
    routes = _flat(app[ROUTES])
    assert "struct ManualGetEnded: Equatable { var count = 0 var got = false }" in routes
    assert "private(set) var manualEnded = ManualGetEnded()" in routes
    assert len(re.findall(r"\bmanualEnded = ", routes)) == 2, "its start, and manualOver's"
    # `got` only where a download was asked for: sourcesQueued, a card's Get's or a Join's
    assert routes.count("got: true") == 1
    assert "endSources(got: true)" in _body(routes, "func sourcesQueued(_ id: Int) -> Bool {")
    assert routes.count("manualOver(") == 3, "its declaration, a Get's end and a Get replaced"
    # every end lets the dock's Get go through endSources(got:) - or getManual, replacing it
    assert routes.count("macSources = nil") == 1
    #? (S3) MacGetSources' hand-over, your own search's on Requests as the album page's
    tab = _flat(app["Mac/Search/MacGetSources.swift"])
    assert "onJoined: { navigation.sourcesQueued(get.request.id) }" in tab
    assert "guard navigation.sourcesQueued(get.request.id) else { return } player.say(" in tab
    # read by the Mac's Requests alone
    assert sorted(name for name, code in app.items() if "manualEnded" in code) == [MAC_REQUESTS, ROUTES]
    core = _flat(reader.views((CORE / "ManualSearch.swift").read_text(encoding="utf-8"))[0])
    assert "public mutating func ended(got: Bool) { if got { self = Words() } }" in core
    assert ("public mutating func ended(got: Bool, askedWith asked: Words) { if self == asked { ended(got: got) } }"
            in core)
    # the phone's sheet covers its boxes, which can't change under it: the rule as U8c made it
    assert _flat(app["Requests/RequestsScreen.swift"]).count("askedWith") == 0


def test_escape_in_a_box_lets_the_cursor_go_and_nothing_else():
    """(U8d's fix round) After Return in Album the cursor stays in Album beside Sources: Escape there lets it go and does
    nothing else - the words kept - as a page's Find does (FindKeys, U6a): a key the toolbar's fields hold but never
    show, pressed by Escape only while a box has the cursor. MacFrame.escape answers `.field` then, so the window's own
    Escapes - DeselectKey's selection, DockEscapeKey's panel - stand aside; the cursor gone, the next Escape is theirs.
    In RequestSearchFields, never the page: nothing the page's body reads."""
    app = _app()
    page = app[MAC_REQUESTS]
    fields = _flat(_body(page, "private struct RequestSearchFields: View {"))
    key = (".background { Button(action: { focused = nil }) { Color.clear } .escapeCloses(focused != nil) "
           ".focusable(false) .frame(width: 0, height: 0) .opacity(0) .accessibilityHidden(true) }")
    assert key in _body(fields, "var body: some View {")
    assert fields.count(".escapeCloses(") == 1 and fields.count("focused = nil") == 1
    # the page holds no Escape of its own
    assert ".escapeCloses(" not in page[:page.index("private struct RequestSearchFields: View {")]
    # FindKeys' very way - (A4b) its `escape` hook nil, as every page's Find's (tests/test_ios_artist_find_mac.py)
    keys = _flat(app["Shared/MacKeyStores.swift"])
    assert ("Button(action: { if find.escape?() != true { focused.wrappedValue = false } }) { Color.clear } "
            ".escapeCloses(focused.wrappedValue) .focusable(false) .frame(width: 0, height: 0) .opacity(0) "
            ".accessibilityHidden(true)") in keys
    # a field with the cursor first: the selection's and the panel's keys stand aside until it has gone
    frame = _flat(reader.views((CORE / "MacFrame.swift").read_text(encoding="utf-8"))[0])
    assert ("public static func escape(typing: Bool, selected: Bool, panel: Panel) -> Escape { if typing { return .field } "
            "if selected { return .selection } return panel == .none ? .page : .panel }") in frame
    rule = ("MacFrame.escape(typing: TextEditing.shared.typing, visualizer: navigation.macVisualizer, "
            "selected: MacDeselect.shared.holding, panel: navigation.macPanel)")
    assert rule + " == .selection)" in _flat(app["Root/DesktopFrame.swift"])
    assert rule + " == .panel)" in _flat(app["Player/MacPanels.swift"])
    # no timer, no AppKit, no availability check
    for word in ("Timer", "asyncAfter", "sleep", "#available", "AppKit", "NSEvent"):
        assert word not in fields, word


def test_a_keystroke_never_runs_the_macs_requests_body():
    """(U8d, Speed B) A letter typed in the toolbar's boxes, or the cursor moved between them, redraws the boxes alone
    (RequestSearchFields): Requests holds the words (`boxes`) and the cursor but hands them on only as `$boxes` and
    `$focused`, never reading them - read in a body, or in a helper a body calls, every letter would draw the whole
    table again. They are read only in search() and the end's closure, which run on a click or a Get's end, never in a
    body - and so is what Search asked with (`searchedWith`). As test_a_keystroke_never_runs_requests_body holds the
    phone's. (U8d's fix round) Over the whole page less those two closures: the review's `blank` helper reading
    `words ==` for Clear done's `.disabled` passed the body-by-body pin. The state is named `boxes` because the page has
    other names `words` - a note's parameter, the order's, a next source's, Progress's - none of them the boxes'."""
    whole = reader.views(_app_text(MAC_REQUESTS))[1]
    page = whole[:whole.index("private struct RequestSearchFields: View {")]
    body = _body(page, "    var body: some View {")
    ended = _body(body, ".onChange(of: navigation.manualEnded) {")
    search = _body(page, "private func search() {")
    rest = page.replace(ended, "").replace(search, "")
    for state in ("boxes", "searchedWith"):
        rest = rest.replace(f"@State private var {state} = ManualSearch.Words()", "")
        read = re.compile(r"(?<![$\w.])" + state + r"\b(?!\s*:)")
        assert not read.findall(rest), f"Requests reads `{state}` outside search() and the end's closure"
    # the cursor read nowhere on the page: the fields' own
    cursor = re.compile(r"(?<![$\w.])focused\b(?!\s*:)")
    assert not cursor.findall(page), "Requests reads the toolbar's cursor"
    #? (Mac Sources on the page, S3) the toolbar told only whether the downloads show (the Get's tab, which typing
    #? never moves)
    toolbar = _body(page, "private func toolbar(_ board: RequestsView, _ fit: RequestTools.Fit, downloads: Bool) -> "
                          "some View {")
    for handed in ("$boxes", "$focused"):
        assert page.count(handed) == 1 and toolbar.count(handed) == 1, handed
    # every read of the words: search()'s three (and its one remembering them), and the end's one
    reads = re.compile(r"(?<![$\w.])boxes\b(?!\s*:)")
    assert [len(reads.findall(part)) for part in (search, ended)] == [4, 1]
    assert re.findall(r"(?<![$\w.])searchedWith\b", ended) == ["searchedWith"]
    # (Mac Sources on the page, S3) and Sources under the toolbar the same: Search Again's words, on the Get's own
    # search, read nowhere on the page - its tab row and its layers read the Get and its tab alone, which typing never
    # moves (tests/test_ios_mac_get_sources.py's keystroke pin holds MacGetSources and MacGetTabs)
    assert not re.search(r"\.(query|edited)\b", page)
    assert "MacGetTabs(get: mine, inset: Drawn.tabsInset)" in body and "MacGetSources(get: mine)" in body


# ---------------------------------------------------------------------------- the routes, as the app asks them

class Slskd:
    """slskd answering every search with the same folders, taking every enqueue, with nothing yet downloading."""

    def __init__(self, responses=()):
        self.responses = list(responses)

    async def search_all(self, queries, **kwargs):
        return list(self.responses)

    async def enqueue(self, username, files):
        return True, None

    async def get_downloads(self, usernames=()):
        return []


@pytest.fixture
def store(tmp_path):
    job_store = JobStore(str(tmp_path / "state" / "deadwax.db"))
    job_store.init()
    return job_store


def _client(store):
    app = start()
    app.state.store = store
    app.state.slskd_client = Slskd(SHARES)
    return TestClient(app)  # no `with`: no lifespan, so nothing connects


def test_the_apps_manual_question_is_answered_as_a_manual_search(store):
    answer = _client(store).post(FIND, json=QUESTION)
    assert answer.status_code == 200
    body = answer.json()
    # the echo the app gets by (ManualSearch.needsNewer): without it, every Get is off
    assert body["manual"] is True
    ranked = body["candidates"]
    assert ranked and all(list(card["signals"])[0] == "name_match" for card in ranked)
    first = ranked[0]
    assert first["signals"]["name_match"] == 1.0
    # nothing to judge the files against: no tracks, no lengths, so Tracks reads "N files" (Sources.tracksText)
    assert all(first["signals"][name] is None for name in ("title_match", "track_count", "duration_match"))
    assert (first["expected_tracks"], first["missing_count"], first["audio_expected"]) == (0, 0, 0)
    # nothing asked of the store: no release to be held or downloading
    assert (body["held"], body["downloading"], body["downloading_part"], body["other_pressings"]) == (None, None, None, [])


def test_a_blank_field_is_refused_in_the_apps_words(store):
    for blank in ({"artist": "  "}, {"album": ""}):
        answer = _client(store).post(FIND, json={**QUESTION, **blank})
        assert answer.status_code == 400 and answer.json()["detail"] == "Type an artist and an album."


def test_the_apps_manual_get_is_marked_in_requests(store, monkeypatch):
    monkeypatch.setattr(Config, "AUTH_MODE", None)
    client = _client(store)
    card = client.post(FIND, json=QUESTION).json()["candidates"][0]
    files = [{"filename": f["filename"], "size": f["size"]} for f in card["files"]]
    # EnqueueBody: the folder, the release (the flag inside it, where EnqueueRelease declares it), no runners-up
    asked = client.post(ENQUEUE, json={"username": card["username"], "directory": card["directory"], "files": files,
                                       "release": RELEASE, "alternatives": [], "quality": None})
    assert asked.status_code == 200, asked.text
    job = asyncio.run(store.get_job(asked.json()["job_id"]))
    assert job["release"]["manual"] is True
    rows = client.get(JOBS).json()["jobs"]
    assert len(rows) == 1
    # the row the app marks "· manual search" (Requests.jobRow), under the typed words
    assert rows[0]["manual"] is True
    assert (rows[0]["artist"], rows[0]["album"]) == ("Radiohead", "OK Computer")
