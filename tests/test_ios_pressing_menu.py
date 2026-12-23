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
fonts = _load("ios_fonts")

GROUP = "Search/GroupView.swift"
ROUTES = "Shared/Routes.swift"
SHEET = "Get/SourcesSheet.swift"
MAC_GET = "Mac/Search/MacGetPage.swift"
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
    menu = body(page, "private func pressingMenu(_ view: PressingsView, most: CGFloat?) -> some View {")
    assert menu == (
        # (U8b's fix round) the words cut short at `most` - the toolbar's last fit's alone (below)
        'private func pressingMenu(_ view: PressingsView, most: CGFloat?) -> some View { '
        'DWPopUp(words: view.chosen?.label ?? "", most: most) { '
        # the shown pressings, the chosen one ticked: the picker's selection is the page's chosen pressing
        'Picker(Pressings.picker, selection: Binding(get: { view.chosenId ?? "" }, '
        'set: { (id: String) -> Void in desk.choose(id) })) { ForEach(view.shown) { (row: PressingChoice) in '
        'Text(Pressings.menuItem(row)).tag(row.id) } } .pickerStyle(.inline) '
        # those with the usual tracklist, under their own submenu - only when there are any
        'if !view.more.isEmpty { Menu(Pressings.moreWords(view.more.count).titled) { ForEach(view.more) { '
        '(row: PressingChoice) in Button(Pressings.menuItem(row)) { desk.choose(row.id) } } } } '
        # a line, and the picker's sheet
        'Divider() Button(Pressings.allPressings.titled, action: desk.pick) } '
        # (U8b's fix round) the help tag the whole label over its facts, cut or not (Core's Pressings.pullDownHelp)
        '.help(Pressings.pullDownHelp(view.chosen)) .accessibilityLabel(Pressings.picker) '
        '.accessibilityValue(view.chosen?.label ?? "") .accessibilityHint(view.chosen?.facts ?? "") }')
    help = worded("Pressings.swift", CORE)
    assert body(help, "public static func pullDownHelp(_ chosen: PressingChoice?) -> String {") == (
        "public static func pullDownHelp(_ chosen: PressingChoice?) -> String { guard let chosen else { return \"\" } "
        'return chosen.facts.isEmpty ? chosen.label : "\\(chosen.label)\\n\\(chosen.facts)" }')
    # in the toolbar's place of the old button, every fit
    tools = body(page, "@ViewBuilder private func tools(_ fit: Fit) -> some View {")
    assert tools.count("pressingMenu(view") == 1
    assert "Button(action: desk.pick)" not in page and "DWCaret(" not in page
    # a menu, never a sheet of its own: the only sheet is GroupView's picker, behind All Pressings…
    assert "sheet" not in page.lower().replace("macsheet", "")
    assert "pick: { picking = true }" in call(code(GROUP), "desk(GroupDesk(")
    # never `if #available` here - the menu is in the page's tools, a View
    assert "#available" not in page


def test_dwpopup_is_as_it_was_a_menu_with_the_looks_button_but_for_a_most_width_none_by_default():
    """(Phone-shared) DWPopUp as it was, a menu with the look's button - and (U8b's fix round) `most`, none unless a
    caller passes it: with none, the words are `Text(words)` as before, so every other pop-up draws as it did."""
    popup = code(POPUP)
    struct = body(popup, "struct DWPopUp<Items: View>: View {")
    assert struct.startswith("struct DWPopUp<Items: View>: View { let words: String "
                             "var size: DWButtonStyle.Size = .standard var most: CGFloat? = nil "
                             "@ViewBuilder let items: Items var body: some View {")
    assert body(struct, "var body: some View {") == (
        "var body: some View { Menu { items } label: { HStack(spacing: 6) { "
        # held to `most` and cut at their end, the caret after it - (U8b's second fix commit) on one line of their
        # own, not only by DWButtonStyle's body (a menu's label may not get it) - else the words whole, as before
        "if let most { Text(words) .lineLimit(1) .truncationMode(.tail) .frame(width: most, alignment: .leading) } "
        "else { Text(words) } "
        "DWCaret(colour: Platform.mac ? DWPalette.buttonText : DWPalette.acc) } } .menuStyle(.button) "
        ".menuIndicator(.hidden) .buttonStyle(DWButtonStyle(kind: .normal, size: size)) .fixedSize() }")
    # no Platform branch of its own: the same on either device, and `most` never read but there
    assert struct.count("most") == 3, struct


def popups() -> dict[str, list[str]]:
    """Every DWPopUp the app draws, by file: each call's own arguments, to the parenthesis' close."""
    found: dict[str, list[str]] = {}
    for path in sorted(APP.rglob("*.swift")):
        name = path.relative_to(APP).as_posix()
        text = code(name)
        for at in [match.start() for match in re.finditer(r"\bDWPopUp\(", text)]:
            found.setdefault(name, []).append(text[at:reader.closing(text, text.index("(", at)) + 1])
    return found


def test_no_other_pop_up_passes_a_most_width():
    # (U8b's fix round) Sort, Sample Rate, Edit's Folder, the outputs pop-up and every other: their words whole, as
    # before - the album you don't have's Pressing ▾ the one pop-up given a `most`, and given it only as `most`; and
    # (V4b's fix round, ruled) the visualizer's Colour pop-ups, each held to its widest name, which fits it whole
    # (tests/test_ios_visual_options.py's test_each_colour_pop_up_is_held_to_its_widest_name)
    found = popups()
    given = {name: [call for call in calls if "most:" in call] for name, calls in found.items()}
    given = {name: calls for name, calls in given.items() if calls}
    assert given == {MAC_GET: ['DWPopUp(words: view.chosen?.label ?? "", most: most)'],
                     "You/VisualizerOptionsRow.swift": ["DWPopUp(words: chosen.wrappedValue.rawValue, most: most)"]}, given
    # the ones the ruling names, among those left alone
    for name, start in (("Get/SourcesSheet.swift", "DWPopUp(words: sort.label.titled, size: .small)"),
                        ("Get/SourcesSheet.swift", "DWPopUp(words: SourcesLook.sampleRate(minSampleRate).chip.titled, "
                                                   "size: .small)"),
                        ("Mac/Edit/MacEditHeader.swift", "DWPopUp(words: album.path, size: .small)"),
                        ("Mac/Settings/MacSettingsRoot.swift", "DWPopUp(words: over.name.titled)")):
        assert start in found[name], (name, start)
    assert sum(len(calls) for calls in found.values()) >= 20, "every pop-up read"


# The four pressings the ruling measured (u8-build.md "U8b's fix round"), the last the longest.
LABELS = ("CD · 1997 · GB · Parlophone", '2×12" Vinyl · 2017 · GB · XL Recordings',
          "Digital · 2016 · Europe · 2016 remaster, 24-bit/96 kHz",
          "CD · 2009 · JP · Japanese SHM-CD, remastered, with bonus tracks")


FITS = ("full", "folded", "cut")
# (U8b's second fix commit) what the toolbar draws in each fit, in order, at its widest (every `if` but a fit's taken as
# true: Get the Album for one who may get, the artist's button, more than one pressing) - read from `tools`, never typed
# into the widths: a control added to the row is a key the widths test has no width for
TOOLBAR = {
    "full": ["Button(SourcesWords.getTheAlbum.titled)", "MacGroove", "Text(Pressings.picker)", "pressingMenu", "DWChip",
             "Spacer", "Button(GetPageWords.openArtist.titled)", "MacPinButton"],
    "folded": ["Button(SourcesWords.getTheAlbum.titled)", "pressingMenu", "Spacer",
               "Button(GetPageWords.openArtist.titled)", "MacPinButton"],
    "cut": ["Button(SourcesWords.getTheAlbum.titled)", "pressingMenu", "Spacer", "Button(GetPageWords.openArtist.titled)",
            "MacPinButton"],
}
# each as drawn, its modifiers with it - the face, the weight and the sides the widths take
TOOLBAR_CALLS = {
    "Button(SourcesWords.getTheAlbum.titled)":
        "Button(SourcesWords.getTheAlbum.titled, action: desk.get) .buttonStyle(DWButtonStyle(kind: .pri))",
    "MacGroove": "MacGroove()",
    "Text(Pressings.picker)": "Text(Pressings.picker) .font(Typeface.Mac.text(.small)) .foregroundStyle(DWPalette.t2) "
                              ".lineLimit(1) .fixedSize() .accessibilityHidden(true)",
    "pressingMenu": "pressingMenu(view, most: fit == .cut ? Drawn.pressingMost : nil)",
    "DWChip": "DWChip(words: GetPageWords.pressings(desk.pressings)) .fixedSize()",
    "Spacer": "Spacer(minLength: 0)",
    "Button(GetPageWords.openArtist.titled)":
        "Button(GetPageWords.openArtist.titled, action: artist) .buttonStyle(DWButtonStyle()) .fixedSize()",
    "MacPinButton": "MacPinButton(target: PinTarget.release(page.chosenId, title: page.title, artist: page.artist))",
}


def drawn_controls(block: str, conditions: tuple[str, ...] = ()) -> list[tuple[tuple[str, ...], str, str]]:
    """The controls a ViewBuilder block draws, in order: the `if`s round each, its key (its name - a Button's or a Text's
    with its first argument, so another of either is a control of its own) and its call with its modifiers. Anything
    else - an else, a ForEach, a trailing closure - is refused, so whatever arrives is read here before it is drawn."""
    found: list[tuple[tuple[str, ...], str, str]] = []
    at = 0
    while True:
        while at < len(block) and block[at] == " ":
            at += 1
        if at >= len(block):
            return found
        if block.startswith("if ", at):
            opened = block.index("{", at)
            closed = reader.closing(block, opened)
            condition = block[at + 3:opened].strip()
            assert "||" not in condition and "!" not in condition.replace("!=", ""), condition
            found += drawn_controls(block[opened + 1:closed], conditions + (condition,))
            at = closed + 1
            assert not re.match(r"\s*else\b", block[at:]), "an else: read it here"
            continue
        named = re.match(r"([A-Za-z_]\w*)\(", block[at:])
        assert named, f"not a control: {block[at:at + 60]}"
        start = at
        at = reader.closing(block, at + named.end() - 1) + 1
        while modifier := re.match(r"\s*\.(\w+)", block[at:]):
            at += modifier.end()
            if block[at:at + 1] == "(":
                at = reader.closing(block, at) + 1
        assert not re.match(r"\s*\{", block[at:]), f"a trailing closure: {block[start:at + 20]}"
        call = block[start:at].strip()
        name = named.group(1)
        key = f"{name}({re.split(r'[,)]', call[len(name) + 1:])[0]})" if name in ("Button", "Text") else name
        found.append((conditions, key, call))


def toolbar_controls(tools: str) -> dict[str, list[tuple[str, str]]]:
    """`tools(_:)`'s one HStack, read: each fit's controls, in order, as (key, call) - shown where every `if` but a fit's
    holds, and a fit's `fit == .x` / `fit != .x` as it reads."""
    head = "@ViewBuilder private func tools(_ fit: Fit) -> some View { let page = desk.page HStack(spacing: 6) {"
    assert tools.startswith(head), tools[:120]
    opened = tools.index("{", len(head) - 2)
    closed = reader.closing(tools, opened)
    assert tools[closed + 1:].strip() == "}", "the HStack is all `tools` draws"
    controls = drawn_controls(tools[opened + 1:closed])

    def shown(conditions: tuple[str, ...], fit: str) -> bool:
        for condition in conditions:
            for said, case in re.findall(r"\bfit (==|!=) \.(\w+)", condition):
                assert case in FITS, case
                if (said == "==") != (case == fit):
                    return False
        return True

    return {fit: [(key, call) for conditions, key, call in controls if shown(conditions, fit)] for fit in FITS}


def number(pattern: str, text: str) -> float:
    found = re.findall(pattern, text)
    assert len(found) == 1, (pattern, found)
    return float(found[0])


def test_the_toolbars_last_fit_holds_the_longest_pressing_on_the_narrowest_page():
    """(U8b's fix round) The album you don't have's toolbar worked out as the reviewer did, from the bundled face: the
    folded row is 352.8 before the pressing's words; the last fit holds those words to `Drawn.pressingMost`, so it is
    no wider than the narrowest page whatever the pressing is called, panel shut or beside a column, and Get the
    Album starts inside the page. Every fit before it draws the words whole."""
    raw = (APP / MAC_GET).read_text(encoding="utf-8")
    page = code(MAC_GET)
    most = number(r"static let pressingMost: CGFloat = (\d+)", raw)
    assert most == 240
    # the fits, in the order ViewThatFits tries them: the words whole in the first two, cut in the last alone
    assert "private enum Fit { case full, folded, cut }" in page
    assert "ViewThatFits(in: .horizontal) { tools(.full) tools(.folded) tools(.cut) }" in page
    tools = body(page, "@ViewBuilder private func tools(_ fit: Fit) -> some View {")
    assert "pressingMenu(view, most: fit == .cut ? Drawn.pressingMost : nil)" in tools
    assert tools.count(".cut") == 1 and tools.count("most:") == 1
    # the pages: the narrowest a window draws, the smallest window less the widest sidebar, the panel shut (a drawer
    # lies over the page); and the narrowest beside a column - the column comes at 1280 with the sidebar and panel at
    # their defaults, later by as much as either is dragged wider (MacFrameSizes.panelStyle), so 1280 - 220 - 400 - 1
    look = (CORE / "MacLook.swift").read_text(encoding="utf-8")
    frame = (CORE / "MacFrame.swift").read_text(encoding="utf-8")
    sidebar = number(r"public static let sidebarWidth: Double = (\d+)", look)
    widest = number(r"public static let sidebarMost: Double = (\d+)", look)
    panel = number(r"public static let panelWidth: Double = (\d+)", look)
    smallest = number(r"public static let smallestWidth: Double = (\d+)", frame)
    column = number(r"public static let columnMin: Double = (\d+)", frame)
    narrowest, beside = smallest - widest, column - sidebar - panel - 1
    assert (narrowest, beside) == (600, 659)
    assert ("MacFrame.panelStyle(width: width - (sidebar - MacLook.sidebarWidth) - (panel - MacLook.panelWidth))"
            in flat((CORE / "MacFrameSizes.swift").read_text(encoding="utf-8")))
    # what each draws: the look's button at the Mac's 12.5 (.btn, 500; the primary 600), 11 either side; the pop-up's
    # words and its caret 6 after them (8 wide); the groove 1 + 1 and 5 either side; Pressing at 12; the count's chip at
    # 11.5 semibold, 7 either side; the row 6 apart and 12 in either side (MacToolbar). Pin at its widest, Pinned
    dwlook = (CORE / "DWLook.swift").read_text(encoding="utf-8")
    side = number(r"\bbuttonPadding: (\d+),\s+// dw: \.btn padding-left", dwlook)
    typeface = (APP / "Shared" / "Typeface.swift").read_text(encoding="utf-8")
    control = number(r"case control = ([\d.]+)", typeface)
    assert (side, control) == (11, 12.5)
    assert "case .button: return .control" in typeface
    sources = (CORE / "Sources.swift").read_text(encoding="utf-8")
    table = (CORE / "SearchTable.swift").read_text(encoding="utf-8")
    pins = (CORE / "Pins.swift").read_text(encoding="utf-8")
    # each as the toolbar titles it: Core's words, a capital where Title Case puts one
    words = {"Get the Album": re.search(r'static let getTheAlbum = "([^"]+)"', sources).group(1),
             "Open Artist": re.search(r'static let openArtist = "([^"]+)"', table).group(1),
             "Pinned": re.search(r'static let pinned = "([^"]+)"', pins).group(1)}
    assert all(drawn.lower() == core.lower() for drawn, core in words.items()), words
    assert re.search(r'static let picker = "Pressing"', (CORE / "Pressings.swift").read_text(encoding="utf-8"))
    # (U8b's second fix commit) the row is what `tools` draws, read from it - so a control added to it has no width here
    # and fails this test until it is given one, and added up
    controls = toolbar_controls(tools)
    assert {name: [key for key, _ in controls[name]] for name in FITS} == TOOLBAR, controls
    calls = {key: call for name in FITS for key, call in controls[name]}
    assert calls == TOOLBAR_CALLS, calls
    get = fonts.words("Get the Album", control, "semibold") + 2 * side
    artist = fonts.words("Open Artist", control, "medium") + 2 * side
    pinned = fonts.words("Pinned", control, "medium") + 2 * side
    caret = 6 + 8
    groove = 2 + 2 * 5
    picker = fonts.words("Pressing", 12, "regular")
    chip = fonts.words("99 pressings", 11.5, "semibold") + 2 * 7

    def row(parts: list[float]) -> float:
        return sum(parts) + 6 * (len(parts) - 1) + 2 * 12

    def fit(name: str, label: float) -> float:
        # the cut fit's words exactly `most` wide, as DWPopUp's `.frame(width: most)` draws them, however long
        popup = (most if name == "cut" else label) + caret + 2 * side
        width = {"Button(SourcesWords.getTheAlbum.titled)": get, "MacGroove": groove, "Text(Pressings.picker)": picker,
                 "pressingMenu": popup, "DWChip": chip, "Spacer": 0.0, "Button(GetPageWords.openArtist.titled)": artist,
                 "MacPinButton": pinned}
        return row([width[key] for key, _ in controls[name]])

    def starts(width: float, page: float) -> float:
        """Where Get the Album starts: 12 in - or, a row wider than its page laid out from its middle (ViewThatFits
        with nothing that fits), half the overflow further left. A row no wider than the page starts 12 in however
        an overflow would be placed."""
        return 12 + min(0.0, (page - width) / 2)

    # the reviewer's: the folded row before the words is 352.8 - the pop-up's caret and its sides among it
    assert round(fit("folded", 0), 1) == 352.8
    widths = {label: fonts.words(label, control, "medium") for label in LABELS}
    assert not any(fonts.lacks(label, fonts.WORDS["medium"]) for label in LABELS)
    longest = max(widths.values())
    assert longest == widths[LABELS[-1]] and round(longest) == 400
    for page_width in (narrowest, beside):
        # the last fit: no wider than the page with the longest, and Get the Album, Open Artist and Pin all on it
        assert fit("cut", longest) <= page_width, (page_width, fit("cut", longest))
        assert starts(fit("cut", longest), page_width) == 12
        # the folded row before this round: the longest pushed Get the Album off the page's left
        assert fit("folded", longest) > page_width
    assert starts(fit("folded", longest), narrowest) < 0
    # every fit before the last draws the words whole: a page with room shows a pressing's name in full - the first
    # two labels folded whole even on the narrowest page; the third whole on a page of 700 (a window of 920 at the
    # sidebar's 220), the middle fit's; and all four drawn full in a window as it opens (1280 less the sidebar)
    def drawn(label: float, page_width: float) -> str:
        return next((name for name in ("full", "folded") if fit(name, label) <= page_width), "cut")

    assert [drawn(widths[label], narrowest) for label in LABELS] == ["folded", "folded", "cut", "cut"]
    assert [drawn(widths[label], beside) for label in LABELS] == ["folded", "folded", "cut", "cut"]
    assert drawn(widths[LABELS[2]], 700) == "folded" and fit("cut", widths[LABELS[2]]) < fit("folded", widths[LABELS[2]])
    assert [drawn(widths[label], column - sidebar) for label in LABELS] == ["full"] * 4
    # a label short enough to be whole on the narrowest page is never cut: what the last fit cuts is wider than `most`
    assert fit("folded", most) <= narrowest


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
        # no dock Get for this page (the phone's always) - (U8d) a manual search's is for no page: nothing - the
        # pull-down changes the page only
        "guard let get = macSources, get.from == .page(.group(page)) else { return } "
        "switch MacDock.afterPressing(asked: get.request.release.releaseMbid, chosen: chosen) { "
        "case .stands: return "
        # the re-run for exactly the pressing chosen, or the Get ends
        "case .follows: guard let request = again(), request.kind == .rerun, "
        "MacDock.getStands(asked: request.release.releaseMbid, chosen: chosen) else { endSources() return } "
        # the old search closed FIRST: its cards' Get refused from then on - then the same chips handed over, and
        # (Mac Sources on the page, S1) the tab shown with them: under Tracklist the new search begins hidden
        "get.request.search.close() "
        "macSources = MacSourcesGet(from: .page(.group(page)), request: request, choices: get.choices, tab: get.tab) "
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
    #? (U8d) the Get it ends a page's or a manual search's, a download asked for (`got`) - tests/test_ios_manual_search.py
    assert body(code(ROUTES), "func sourcesQueued(_ id: Int) -> Bool {") == (
        "func sourcesQueued(_ id: Int) -> Bool { guard let get = macSources, get.request.id == id else { return false } "
        "endSources(got: true) return get.from != .requests }")


def test_the_rerun_is_the_macs_and_never_a_get():
    group = code(GROUP)
    rerun = body(group, "private func rerun(_ page: GroupPage) -> GetRequest? {")
    assert rerun == (
        # the Mac's alone: on the phone it is `return nil` (and never asked for there - no dock Get)
        "private func rerun(_ page: GroupPage) -> GetRequest? { if Platform.mac { "
        "guard let release = download(page), let pressing = chosen(page) else { return nil } "
        "let title = Pressings.header(model.answer?.releases ?? [], chosen: pressing, preview: route.preview).title "
        "return GetRequest(id: GetRequest.numbered(), "
        "subtitle: SourcesWords.subtitle(title: title, pressing: Pressings.label(pressing)), "
        "search: SourcesSearch(SourcesFind(release)), kind: .rerun) } return nil }")
    # a re-run is not a Get (U8a, U8e): no wish spent or set, nothing said, nothing asked of Requests, nothing shown
    for word in ("getStarted", "wantGet", "getWanted", "requests.", "say(", "getSources", "showPanel", "getting ="):
        assert word not in rerun, word
    # the page's pressing change hands the dock the re-run, and only the dock asks for it
    assert (".onChange(of: page.chosenId) { _, chosen in navigation.pressingChosen(chosen, on: route) { "
            "rerun(self.page) } }") in group
    assert group.count("rerun(") == 2


def test_the_rerun_is_built_as_a_get_is_so_the_two_cannot_drift():
    """(U8b's fix round, F4) The re-run's request is the Get's, but for its kind: each GetRequest(...) whole, compared
    with `, kind: .rerun` taken out of the re-run's; and the guard's condition and the title's line the same in both -
    so a field, a guard or a title changed in one build and not the other fails here, whichever build it is."""
    group = code(GROUP)
    get = body(group, "private func get(_ page: GroupPage) {")
    rerun = body(group, "private func rerun(_ page: GroupPage) -> GetRequest? {")

    def request(text: str) -> str:
        assert text.count("GetRequest(") == 1, text
        return call(text, "GetRequest(")

    def guard(text: str) -> str:
        found = re.findall(r"guard (.*?) else \{ return(?: nil)? \}", text)
        assert len(found) == 1, found
        return found[0]

    def title(text: str) -> str:
        found = re.findall(r"let title = .*?\.title (?=let request = |return )", text)
        assert len(found) == 1, found
        return found[0]

    built, again = request(get), request(rerun)
    assert again.count(", kind: .rerun)") == 1 and again.endswith(", kind: .rerun)")
    assert "kind:" not in built
    assert again.replace(", kind: .rerun", "") == built, (again, built)
    assert guard(rerun) == guard(get) == "let release = download(page), let pressing = chosen(page)"
    assert title(rerun) == title(get)
    assert title(get).startswith("let title = Pressings.header(")
    # and each in its place: the guard, the title, then the request - the Get's kept, the re-run's returned
    assert get.index("guard ") < get.index("let title = ") < get.index("let request = GetRequest(")
    assert rerun.index("guard ") < rerun.index("let title = ") < rerun.index("return GetRequest(")


def test_get_is_as_it_was_so_the_phones_get_is_untouched():
    """(Phone-shared) The phone's Get - and the Mac's by hand - byte for byte as before U8b: a Get, the wish spent."""
    get = body(code(GROUP), "private func get(_ page: GroupPage) {")
    assert get == (
        "private func get(_ page: GroupPage) { guard let release = download(page), let pressing = chosen(page) else "
        "{ return } let title = Pressings.header(model.answer?.releases ?? [], chosen: pressing, "
        "preview: route.preview).title let request = GetRequest(id: GetRequest.numbered(), "
        "subtitle: SourcesWords.subtitle(title: title, pressing: Pressings.label(pressing)), "
        "search: SourcesSearch(SourcesFind(release))) "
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
    assert sum(code(path.relative_to(APP).as_posix()).count("GetRequest(id:") for path in APP.rglob("*.swift")) == 5   #? (F4c) FindAnother's
    # the chips the floor for a Get only; a re-run keeps them
    appeared = sheet[sheet.index(".onAppear {"):]
    assert appeared.startswith(".onAppear { guard !docked || model.search == nil else { return } "
                               "if request.kind == .get { filters = GetSettings.floorFilters(floor) } "
                               "begin() }")
    # a pick for a Get only - and so never for a re-run's Try again, nor its search run again as deadwax comes back
    # (SourcesSearch.rerunOnReturn starts with the picking it was given)
    begin = body(sheet, "private func begin() {")
    # ((S1) Search again's words closed, the album page's tab row's too)
    #? (F4c) nor does what another copy's question came to outlast a new search (notAsked)
    assert begin.startswith("private func begin() { again = nil notAsked = nil choices.againOpen = false "
                            "let picking: SourcesSearch.Picking? = request.kind != .get || another ? nil : SourcesSearch.Picking(")
    assert begin.endswith("model.start(client: server.client, server: server.me?.version, settings: settings, "
                          "picking: picking) }")
    assert "case .fresh: start(client: client, server: server, settings: settings, picking: lastPicking)" in code(
        "Models/SourcesSearch.swift")
    # the floor landing late re-makes the chips only while none was tapped - and `touched` is handed over with them
    assert (".onChange(of: settings.settings?.floor) { _, landed in guard let landed, !touched else { return } "
            "filters = GetSettings.floorFilters(landed) }") in sheet


def test_the_chips_sort_and_floor_are_handed_over_and_the_edited_words_are_not():
    routes = code(ROUTES)
    #? (U8d) where it was asked from a "from": a page, or a manual search's Requests' root; (Mac Sources on the page,
    #? S1) and the tab its page shows, Sources to begin with
    assert ("struct MacSourcesGet { let from: MacDock.GetFrom<AppRoute> let request: GetRequest "
            "let choices: SourcesChoices var tab: MacGet.Tab init(from: MacDock.GetFrom<AppRoute>, request: GetRequest, "
            "choices: SourcesChoices? = nil, tab: MacGet.Tab = .sources) { self.from = from self.request = request "
            "self.choices = choices ?? SourcesChoices() self.tab = tab } }") in routes
    # a Get's are its own, as before - (S1) drawn on its page, the side panel never opened for it
    assert ("macSources?.request.search.close() macSources = MacSourcesGet(from: .page(.group(page)), request: request) "
            "if MacDock.liesOver(macPanelStyle, macPanel) { macPanel = nil } }") in body(
        routes, "func getSources(_ request: GetRequest, from page: GroupRoute) {")
    # what's kept: the chips, whether one was tapped, the sort and Sample Rate's floor - all SourcesChoices'
    choices = body(code(SHEET), "final class SourcesChoices {")
    for field in ("var filters", "var touched", "var sort", "var minSampleRate"):
        assert field in choices, field
    # Search again's words are the search's own (a new SourcesSearch for the re-run), and its field the page's state,
    # a page afresh with the Get's new id
    # (Mac Sources on the page, S1) the album page's Get's own page - (S3) and your own search's on Requests, the dock's
    # Sources tab gone: one view keyed on the Get, as MacSourcesTab was
    assert ".id(get.request.id)" in code("Mac/Search/MacGetSources.swift")
    assert "@State private var again: AgainPlace?" in code(SHEET)


def test_a_cards_get_after_a_pressing_change_is_the_docks_as_u8e_built_it():
    # (Mac Sources on the page, S1) the album page's Get hands its download over as the dock's did - ((S2) its table
    # handed in as `list`, the download the same)
    assert ("SourcesPage(request: get.request, kept: get.choices, onPage: true, onJoined: { "
            "navigation.sourcesQueued(get.request.id) }, list: { (parts: SourcesOnPage) -> AnyView in "
            #? (F4c) a copy to replace one says the line held since its press (tests/test_ios_find_another_ask.py)
            "AnyView(MacSourcesOnPage(parts: parts, aside: aside)) }) { if get.request.search.find.replaces { "
            "navigation.sourcesQueued(get.request.id) if let line = requests.sheetGone() { player.say(line) } return } "
            "guard navigation.sourcesQueued(get.request.id) "
            "else { return } player.say(RequestWords.gotten(get.request.release.album)) }"
            ) in code("Mac/Search/MacGetSources.swift")
    # (S3) the dock's tab, which did the same for a manual search, gone: MacGetSources draws that one too, and its
    # page swapped for the new Get's is no end of the Get (nothing in it ends one)
    assert not (APP / "Mac" / "Search" / "MacSourcesTab.swift").exists()
    assert "endSources" not in code("Mac/Search/MacGetSources.swift")


def test_no_timer_no_sleep_in_u8bs_lines():
    group = code(GROUP)
    pieces = [body(group, "private func rerun(_ page: GroupPage) -> GetRequest? {"),
              body(group, "private func choose(_ id: String, in view: PressingsView) {"),
              body(code(ROUTES), "func pressingChosen(_ chosen: String?, on page: GroupRoute, again: () -> GetRequest?) {"),
              body(code(MAC_GET), "private func pressingMenu(_ view: PressingsView, most: CGFloat?) -> some View {")]
    for piece in pieces:
        for word in TIMERS:
            assert word not in piece, (word, piece[:60])
