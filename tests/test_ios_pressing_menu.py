"""
The Mac's pressing pull-down, and Sources run again in place (U8b - notes/ios.md "The Mac's pressing pull-down, and
Sources run again in place (U8b)"; deadwax-plans/u8-build.md "Item 2", App Design's answers Q7 to Q11, and "U8b's
start, as ruled after U8e's green"):

- (Q7) The Mac's Pressing ▾ is a pull-down - DWPopUp, a menu, never a sheet: the pressings the page shows as a picker,
  the chosen one ticked, each on one line with its note or held mark after " - " (Core's Pressings.menuItem); those
  with the usual tracklist under their own submenu, "N More Pressings with the Usual Tracklist"; a line; and (Q8)
  **All Pressings…**, the picker's sheet as before. The phone's Pressing row still opens the sheet.
- The pick rule (the default chosen again is the default; a page opened from a song keeps its pick) is one function,
  `choose`, shared by the sheet and the menu.
- (Q9, Q10) A pressing chosen while the dock has this page's Get: the Get follows it (Core's MacDock.afterPressing) -
  its search closed FIRST, so an old card can never enqueue (SourcesSearch.download refuses once closed), then run again
  in place for the pressing chosen, the chips, whether one was tapped, the sort and Sample Rate's floor handed over
  (MacSourcesGet's `choices`). The re-run is GetRequest.kind `.rerun`: it never picks and never resets the chips to the
  floor; every other GetRequest is a Get, as before.
- (Q11) The re-run never shows Sources: hidden under another tab it stays hidden, and closed it isn't there to follow;
  no pressing chosen ends the Get, as before.
- (U8a, U8e) A re-run is not a Get: no wish spent or set (getStarted, wantGet), nothing said, no request counted; a
  card's Get afterwards is the dock's as U8e built it (sourcesQueued by its own id, then the notice).
- The phone: every U8b line is on a path it never takes (Platform.mac, the dock's Get always nil there) or has a default
  that keeps it as it was; `get` is untouched.

The app's Swift read as text, as the other look tests read it.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_pressing_menu_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")

GROUP = "Search/GroupView.swift"
ROUTES = "Shared/Routes.swift"
SHEET = "Get/SourcesSheet.swift"
MAC_GET = "Mac/Search/MacGetPage.swift"
MAC_TAB = "Mac/Search/MacSourcesTab.swift"
PICKER = "Search/PressingPickerSheet.swift"
POPUP = "Look/DWPopUp.swift"


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def code(name: str, root: Path = APP) -> str:
    """Swift as code alone, flat: its comments and its literals' contents blanked."""
    return flat(reader.views((root / name).read_text(encoding="utf-8"))[1])


def worded(name: str, root: Path = APP) -> str:
    """Swift with its comments blanked and its literals kept, flat."""
    return flat(reader.views((root / name).read_text(encoding="utf-8"))[0])


def body(text: str, start: str) -> str:
    """The text from `start` to the end of the declaration it opens, by its braces."""
    assert text.count(start) == 1, (start, text.count(start))
    at = text.index(start)
    opened = text.index("{", at)
    return text[at:reader.closing(text, opened) + 1]


def call(text: str, start: str) -> str:
    """The call that starts at `start`, to its parenthesis' close."""
    assert text.count(start) == 1, (start, text.count(start))
    at = text.index(start)
    opened = text.index("(", at)
    return text[at:reader.closing(text, opened) + 1]


TIMERS = ("Task", "sleep", "Timer", "asyncAfter", "DispatchQueue")


# ----------------------------------------------------------------------------- Q7, Q8: the pull-down

def test_the_pressing_pull_down_is_a_menu_of_the_shown_pressings_the_more_and_all_pressings():
    page = code(MAC_GET)
    menu = body(page, "private func pressingMenu(_ view: PressingsView) -> some View {")
    assert menu == (
        'private func pressingMenu(_ view: PressingsView) -> some View { DWPopUp(words: view.chosen?.label ?? "") { '
        # the shown pressings, the chosen one ticked: the picker's selection is the page's chosen pressing
        'Picker(Pressings.picker, selection: Binding(get: { view.chosenId ?? "" }, '
        'set: { (id: String) -> Void in desk.choose(id) })) { ForEach(view.shown) { (row: PressingChoice) in '
        'Text(Pressings.menuItem(row)).tag(row.id) } } .pickerStyle(.inline) '
        # those with the usual tracklist, under their own submenu - only when there are any
        'if !view.more.isEmpty { Menu(Pressings.moreWords(view.more.count).titled) { ForEach(view.more) { '
        '(row: PressingChoice) in Button(Pressings.menuItem(row)) { desk.choose(row.id) } } } } '
        # a line, and the picker's sheet
        'Divider() Button(Pressings.allPressings.titled, action: desk.pick) } '
        '.help(view.chosen?.facts ?? "") .accessibilityLabel(Pressings.picker) '
        '.accessibilityValue(view.chosen?.label ?? "") .accessibilityHint(view.chosen?.facts ?? "") }')
    # in the toolbar's place of the old button, both fits
    tools = body(page, "@ViewBuilder private func tools(_ fit: Fit) -> some View {")
    assert tools.count("pressingMenu(view)") == 1
    assert "Button(action: desk.pick)" not in page and "DWCaret(" not in page
    # a menu, never a sheet of its own: the only sheet is GroupView's picker, behind All Pressings…
    assert "sheet" not in page.lower().replace("macsheet", "")
    assert "pick: { picking = true }" in call(code(GROUP), "desk(GroupDesk(")
    # never `if #available` here - the menu is in the page's tools, a View
    assert "#available" not in page


def test_dwpopup_is_as_it_was_a_menu_with_the_looks_button():
    popup = code(POPUP)
    assert body(body(popup, "struct DWPopUp<Items: View>: View {"), "var body: some View {") == (
        "var body: some View { Menu { items } label: { HStack(spacing: 6) { Text(words) "
        "DWCaret(colour: Platform.mac ? DWPalette.buttonText : DWPalette.acc) } } .menuStyle(.button) "
        ".menuIndicator(.hidden) .buttonStyle(DWButtonStyle(kind: .normal, size: size)) .fixedSize() }")


def test_a_pressing_is_one_line_its_label_then_its_note_or_its_held_mark():
    words = worded("Pressings.swift", CORE)
    assert body(words, "public static func menuItem(_ row: PressingChoice) -> String {") == (
        "public static func menuItem(_ row: PressingChoice) -> String { let after = row.held ? row.heldLabel : row.note "
        'return after.isEmpty ? row.label : "\\(row.label) - \\(after)" }')
    # All Pressings…, as Core holds it - titled where it is drawn (tests/test_ios_title_case.py's sites)
    assert 'public static let allPressings = "All pressings…"' in words


def test_the_phones_pressing_row_still_opens_the_sheet():
    group = code(GROUP)
    row = body(group, "private func pressingRow(_ view: PressingsView, facts: String) -> some View {")
    assert row.startswith("private func pressingRow(_ view: PressingsView, facts: String) -> some View { Button { "
                          "picking = true }")
    # PressingPickerSheet untouched by U8b: its choice handed back as before, to the one rule
    assert "PressingPickerSheet(view: view) { (id: String) -> Void in choose(id, in: view) } .macSheet()" in group


# ----------------------------------------------------------------------------- the one pick rule

def test_the_pick_rule_is_one_function_for_the_sheet_and_the_menu():
    group = code(GROUP)
    assert body(group, "private func choose(_ id: String, in view: PressingsView) {") == (
        "private func choose(_ id: String, in view: PressingsView) { "
        "model.picked = route.song.isEmpty && id == view.defaultId ? nil : id }")
    # nowhere else is a pick kept
    assert group.count("model.picked =") == 1
    # the Mac's desk hands the menu the same rule, by the view it drew
    assert ("choose: { (id: String) -> Void in if let view = page.view { choose(id, in: view) } }"
            in call(group, "desk(GroupDesk("))
    assert "let choose: (String) -> Void" in body(group, "struct GroupDesk {")


# ----------------------------------------------------------------------------- Q9-Q11: Sources run again in place

def test_the_core_rule_stands_follows_or_ends():
    dock = code("MacDock.swift", CORE)
    assert body(dock, "public static func afterPressing(asked: String?, chosen: String?) -> AfterPressing {") == (
        "public static func afterPressing(asked: String?, chosen: String?) -> AfterPressing { "
        "if getStands(asked: asked, chosen: chosen) { return .stands } "
        "return asked != nil && chosen != nil ? .follows : .ends }")
    assert "public enum AfterPressing: Sendable, Equatable { case stands case follows case ends }" in dock


def test_another_pressing_closes_the_old_search_then_runs_again_in_place_never_shown():
    routes = code(ROUTES)
    chosen = body(routes, "func pressingChosen(_ chosen: String?, on page: GroupRoute, again: () -> GetRequest?) {")
    assert chosen == (
        "func pressingChosen(_ chosen: String?, on page: GroupRoute, again: () -> GetRequest?) { "
        # no dock Get for this page (the phone's always): nothing - the pull-down changes the page only
        "guard let get = macSources, get.page == page else { return } "
        "switch MacDock.afterPressing(asked: get.request.release.releaseMbid, chosen: chosen) { "
        "case .stands: return "
        # the re-run for exactly the pressing chosen, or the Get ends
        "case .follows: guard let request = again(), request.kind == .rerun, "
        "MacDock.getStands(asked: request.release.releaseMbid, chosen: chosen) else { endSources() return } "
        # the old search closed FIRST: its cards' Get refused from then on - then the same chips handed over
        "get.request.search.close() "
        "macSources = MacSourcesGet(page: page, request: request, choices: get.choices) "
        # no pressing chosen: ends, as before
        "case .ends: endSources() } }")
    follows = chosen[chosen.index("case .follows:"):chosen.index("case .ends:")]
    assert follows.index("get.request.search.close()") < follows.index("macSources = MacSourcesGet(")
    # never shown by it: hidden stays hidden, closed stays closed; nothing said
    for word in ("showPanel", "macPanel", "say(", "announce", "getStarted", "wantGet"):
        assert word not in chosen, word
    # an old card can't enqueue: the closed search refuses, and its Get's own id no longer the dock's
    search = code("Models/SourcesSearch.swift")
    assert "func close() {" in search
    assert body(code(ROUTES), "func sourcesQueued(_ id: Int) -> Bool {") == (
        "func sourcesQueued(_ id: Int) -> Bool { guard macSources?.request.id == id else { return false } "
        "endSources() return true }")


def test_the_rerun_is_the_macs_and_never_a_get():
    group = code(GROUP)
    rerun = body(group, "private func rerun(_ page: GroupPage) -> GetRequest? {")
    assert rerun == (
        # the Mac's alone: on the phone it is `return nil` (and never asked for there - no dock Get)
        "private func rerun(_ page: GroupPage) -> GetRequest? { if Platform.mac { "
        "guard let release = download(page), let pressing = chosen(page) else { return nil } "
        "let title = Pressings.header(model.answer?.releases ?? [], chosen: pressing, preview: route.preview).title "
        "return GetRequest(id: GetRequest.numbered(), release: release, "
        "subtitle: SourcesWords.subtitle(title: title, pressing: Pressings.label(pressing)), "
        "search: SourcesSearch(), kind: .rerun) } return nil }")
    # a re-run is not a Get (U8a, U8e): no wish spent or set, nothing said, nothing asked of Requests, nothing shown
    for word in ("getStarted", "wantGet", "getWanted", "requests.", "say(", "getSources", "showPanel", "getting ="):
        assert word not in rerun, word
    # built as a Get is - the same release, title and subtitle - so the two can't drift
    get = body(group, "private func get(_ page: GroupPage) {")
    built = ("let title = Pressings.header(model.answer?.releases ?? [], chosen: pressing, preview: route.preview).title "
             "{}GetRequest(id: GetRequest.numbered(), release: release, "
             "subtitle: SourcesWords.subtitle(title: title, pressing: Pressings.label(pressing)), search: SourcesSearch()")
    assert built.format("let request = ") in get
    assert built.format("return ") in rerun
    # the page's pressing change hands the dock the re-run, and only the dock asks for it
    assert (".onChange(of: page.chosenId) { _, chosen in navigation.pressingChosen(chosen, on: route) { "
            "rerun(self.page) } }") in group
    assert group.count("rerun(") == 2


def test_get_is_as_it_was_so_the_phones_get_is_untouched():
    """(Phone-shared) The phone's Get - and the Mac's by hand - byte for byte as before U8b: a Get, the wish spent."""
    get = body(code(GROUP), "private func get(_ page: GroupPage) {")
    assert get == (
        "private func get(_ page: GroupPage) { guard let release = download(page), let pressing = chosen(page) else "
        "{ return } let title = Pressings.header(model.answer?.releases ?? [], chosen: pressing, "
        "preview: route.preview).title let request = GetRequest(id: GetRequest.numbered(), release: release, "
        "subtitle: SourcesWords.subtitle(title: title, pressing: Pressings.label(pressing)), search: SourcesSearch()) "
        "navigation.getStarted(on: route) if Platform.mac { navigation.getSources(request, from: route) } "
        "else { getting = request } }")


def test_a_rerun_never_picks_and_never_resets_the_chips_and_a_get_is_as_it_was():
    sheet = code(SHEET)
    request = body(sheet, "struct GetRequest: Identifiable {")
    # a kind, a Get unless said: every caller but the re-run - the phone's all - as before
    assert "var kind: Kind = .get enum Kind { case get, rerun }" in request
    callers = [path.relative_to(APP).as_posix() for path in APP.rglob("*.swift") if "kind: .rerun" in code(
        path.relative_to(APP).as_posix())]
    assert callers == [GROUP]
    assert sum(code(path.relative_to(APP).as_posix()).count("GetRequest(id:") for path in APP.rglob("*.swift")) == 4
    # the chips the floor for a Get only; a re-run keeps them
    appeared = sheet[sheet.index(".onAppear {"):]
    assert appeared.startswith(".onAppear { guard !docked || model.search == nil else { return } "
                               "if request.kind == .get { filters = GetSettings.floorFilters(floor) } "
                               "begin(request.release) }")
    # a pick for a Get only - and so never for a re-run's Try again, nor its search run again as deadwax comes back
    # (SourcesSearch.rerunOnReturn starts with the picking it was given)
    begin = body(sheet, "private func begin(_ release: GetRelease) {")
    assert begin.startswith("private func begin(_ release: GetRelease) { again = nil "
                            "let picking: SourcesSearch.Picking? = request.kind != .get ? nil : SourcesSearch.Picking(")
    assert begin.endswith("model.start(release, client: server.client, settings: settings, picking: picking) }")
    assert "case .fresh: start(search.release, client: client, settings: settings, picking: lastPicking)" in code(
        "Models/SourcesSearch.swift")
    # the floor landing late re-makes the chips only while none was tapped - and `touched` is handed over with them
    assert (".onChange(of: settings.settings?.floor) { _, landed in guard let landed, !touched else { return } "
            "filters = GetSettings.floorFilters(landed) }") in sheet


def test_the_chips_sort_and_floor_are_handed_over_and_the_edited_words_are_not():
    routes = code(ROUTES)
    assert ("struct MacSourcesGet { let page: GroupRoute let request: GetRequest let choices: SourcesChoices "
            "init(page: GroupRoute, request: GetRequest, choices: SourcesChoices? = nil) { "
            "self.page = page self.request = request self.choices = choices ?? SourcesChoices() } }") in routes
    # a Get's are its own, as before
    assert ("macSources?.request.search.close() macSources = MacSourcesGet(page: page, request: request) "
            "showPanel(.sources)") in body(routes, "func getSources(_ request: GetRequest, from page: GroupRoute) {")
    # what's kept: the chips, whether one was tapped, the sort and Sample Rate's floor - all SourcesChoices'
    choices = body(code(SHEET), "final class SourcesChoices {")
    for field in ("var filters", "var touched", "var sort", "var minSampleRate"):
        assert field in choices, field
    # Search again's words are the search's own (a new SourcesSearch for the re-run), and its field the page's state,
    # a page afresh with the Get's new id
    tab = code(MAC_TAB)
    assert ".id(get.request.id)" in tab
    assert "@State private var again: AgainPlace?" in code(SHEET)


def test_a_cards_get_after_a_pressing_change_is_the_docks_as_u8e_built_it():
    tab = code(MAC_TAB)
    assert ("SourcesPage(request: get.request, pushed: false, kept: get.choices, onJoined: { "
            "navigation.sourcesQueued(get.request.id) }) { guard navigation.sourcesQueued(get.request.id) else "
            "{ return } player.say(RequestWords.gotten(get.request.release.album)) }") in tab
    # the tab swapped for the new Get's page as it shows is no end of the Get: the panel is still out
    assert ".onDisappear { if shown && navigation.macPanel == nil { navigation.endSources() } }" in tab


def test_no_timer_no_sleep_in_u8bs_lines():
    group = code(GROUP)
    pieces = [body(group, "private func rerun(_ page: GroupPage) -> GetRequest? {"),
              body(group, "private func choose(_ id: String, in view: PressingsView) {"),
              body(code(ROUTES), "func pressingChosen(_ chosen: String?, on page: GroupRoute, again: () -> GetRequest?) {"),
              body(code(MAC_GET), "private func pressingMenu(_ view: PressingsView) -> some View {")]
    for piece in pieces:
        for word in TIMERS:
            assert word not in piece, (word, piece[:60])
