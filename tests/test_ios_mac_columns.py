"""
Columns that drag (U5a) - notes/ios.md "Columns that drag (U5a)"; ~/Desktop/Code/deadwax-plans/u5-build.md and App
Design's answers of 4 Dec. Read from the Swift source, as the other ios tests read theirs: the app's wiring of a list's
rules that drag, the widths and hidden columns this Mac keeps, the header's right-click and View > Columns, and the
list's sort hook - and (U5c, notes/ios.md "Sorting from the header (U5c)") the five pages' orders joined to it. Core's rules - the fit, the drag, the leasts and mosts, what's kept and how it reads back, the menu and
the order's words - are Swift Testing's (MacColumnsTests, MacMenuTests), the tokens test_ios_mac_look.py's, and the parts
of MacColumnList every list draws through test_ios_artist_look.py's COLUMN_LIST_PARTS and test_ios_speed_b.py's.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
COLUMN_LIST = APP / "Mac" / "Components" / "MacColumnList.swift"
#? (U6c-2 - notes/ios.md "Search's columns (U6c-2)") the header and its fit, moved out of MacColumnList line for line so
#? Search's table takes the very same header: what they hold is read here now, each pin as it was
HEADER = APP / "Mac" / "Components" / "MacColumnHeader.swift"
SEARCH_PAGE = APP / "Mac" / "Search" / "MacSearchPage.swift"
STORE = APP / "Mac" / "Components" / "MacColumnStore.swift"
COMMANDS = APP / "Shared" / "MacCommands.swift"
REQUESTS_PAGE = APP / "Mac" / "Requests" / "MacRequestsPage.swift"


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
    #? (A4b) and the albums its own search found, under the discography's own key (App Design's Q5): its widths and
    #? hidden columns the discography's, never both in the page at once
    "Mac/Artist/MacArtistPage.swift": [('"artist.top"', False), ('"artist.most"', False),
                                       ('"artist.discography"', True), ('"artist.discography"', True)],
    "Mac/Edit/MacFolderList.swift": [('"edit.folders"', False)],
    "Mac/Edit/MacTagsTab.swift": [('"edit.tags"', False)],
    "Mac/Edit/MacReleaseTab.swift": [('"edit.release"', False)],
    "Mac/Manage/MacNeedsALook.swift": [('"needs-a-look"', False)],
    "Mac/Manage/MacPeoplePage.swift": [("Self.list", False)],
    "Mac/Search/MacGetPage.swift": [('"get"', False)],
    #? (U6c-1 - notes/ios.md "Requests on the shared list (U6c-1)") Requests' table moved onto the shared list, a browsing
    #? list: keyed, every column but Album and the buttons hides
    "Mac/Requests/MacRequestsPage.swift": [("Self.list", True)],
}


def column_list_calls(text: str) -> list:
    """Each MacColumnList(...) call in `text`, whole: from its name to its partner parenthesis."""
    calls = []
    for found in re.finditer(r"\bMacColumnList\(", text):
        depth = 0
        for index in range(found.end() - 1, len(text)):
            if text[index] == "(":
                depth += 1
            elif text[index] == ")":
                depth -= 1
                if depth == 0:
                    calls.append(text[found.start():index + 1])
                    break
    return calls


#? (U6c-1's fix round, App Design's 6 of 5 Dec) `scrollsAtLeast` lays a list's own box in a horizontal scroll view: a list
#? that flows in its page's stack (`flow:`, the artist page's three) has no box of its own, and none passes it - its doc
#? says so. Requests', the one list that scrolls sideways, flows in nothing
def test_no_list_that_flows_in_its_page_scrolls_sideways():
    flows, scrolls = [], []
    for name, text in mac_files().items():
        if name == "Mac/Components/MacColumnList.swift":
            continue
        for call in column_list_calls(text):
            assert not ("flow:" in call and "scrollsAtLeast" in call), name
            flows += [name] if "flow:" in call else []
            scrolls += [name] if "scrollsAtLeast" in call else []
    #? (A4b) and a fourth, the albums its own search found
    assert flows == ["Mac/Artist/MacArtistPage.swift"] * 4
    assert scrolls == ["Mac/Requests/MacRequestsPage.swift"]
    said = flat(COLUMN_LIST.read_text(encoding="utf-8"))
    #? (U6c-1's second fix) its doc names the second fix too; the sentence about flowing lists as it was
    assert ("/// second). False: laid over the page's width, as every list. Not for a list that flows in its page "
            "(`flow`): it /// lays its lines in the page's own stack, with no box to scroll sideways. "
            "var scrollsAtLeast = false") in said
    #? (its second fix: the comment corrected) the scan above is the guard: `flowing` names it nowhere, but lays its
    #? lines with fit(), which reads it - so a flow list that passed it would have its columns laid wider than its page,
    #? with no box to scroll them. Only Requests' passes it, and no call passes both. What this adds: `flowing` puts no
    #? sideways box of its own (MacListSideways) around its lines
    columns = code(COLUMN_LIST)
    flowing = member(columns, "@ViewBuilder private func flowing(_ flow: MacListFlow) -> some View {")
    assert "scrollsAtLeast" not in flowing
    #? (its third commit) the comment's own words: no MacListSideways in `flowing`
    assert "MacListSideways" not in flowing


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
    assert 'static let list = "requests"' in files["Mac/Requests/MacRequestsPage.swift"]
    assert ('private static func list(_ tab: MacDownloaded.Tab) -> String { "downloaded.\\(tab.rawValue)" }'
            in files["Mac/Settings/MacDownloadedPage.swift"])
    named = [key for calls in LISTS.values() for key, _ in calls if key.startswith('"')]
    #? (A4b, by intent) one key named twice: the albums found are the discography's own list (App Design's Q5)
    named.remove('"artist.discography"')
    assert len(named) == len(set(named))


#? (U5c, check 928) the five lists that sort from their header - Albums, Artists, an artist's Albums, Downloaded's two
#? tabs and Playlists - each passing the list its order; every other list none: no arrow, and a header's click does
#? nothing (U5a shipped the hook unused; this replaces its test that no page passed one)
SORTED = {
    "Mac/Library/MacAlbumsPage.swift": [('"albums"', "listSort")],
    "Mac/Library/MacArtistsPage.swift": [('"artists"', "listSort")],
    "Mac/Library/MacPlaylistsPage.swift": [("Self.list", "listSort")],
    "Mac/Settings/MacDownloadedPage.swift": [("Self.list(tab)", "listSort(tab)"), ("Self.list(tab)", "listSort(tab)")],
    #? (A4b) the albums its own search found: no order of their own (App Design's Q5) - a sort would move rows drawn
    "Mac/Artist/MacArtistPage.swift": [('"artist.top"', None), ('"artist.most"', None),
                                       ('"artist.discography"', "listSort"), ('"artist.discography"', None)],
    #? (U6c-1, App Design's answer 4 of 5 Dec) and a sixth: Requests, its Album, Artist and From within each heading
    "Mac/Requests/MacRequestsPage.swift": [("Self.list", "listSort")],
}


def test_five_lists_sort_from_their_header_and_no_other():
    for name, text in mac_files().items():
        if name == "Mac/Components/MacColumnList.swift":
            continue
        calls = re.findall(r"MacColumnList\(columns:.*?selected:", text)
        passed = [(asks(call)[0], (re.search(r"\bsort: ([^,]+),", call) or [None, None])[1]) for call in calls]
        if name in SORTED:
            assert passed == SORTED[name], name
            assert text.count("MacListSort(") == len([1 for _, sort in SORTED[name] if sort]) - (
                1 if name.endswith("MacDownloadedPage.swift") else 0), name
        else:
            assert all(sort is None for _, sort in passed), name
            assert "MacListSort(" not in text and "MacListOrders" not in text, name


#? (U5a) each column's key, what this Mac keeps its width and its hiding under - never to change, or what's kept is
#? lost: the page's enum's raw value where its columns are an enum, else a word for each; an untitled column (Tags'
#? checkbox, an album's •••, the discography's buttons, Release's note, the folder lists' issues) a word of its own
#? (C1 - notes/ios.md "More columns to tick (C1)") a new key is put in at its place, never one a list kept anything
#? under: Albums' genre, length, plays, lastPlayed and added; the songs' artist, year, format, quality and size
#? (Albums' Format, Quality and Size) and Albums' format, quality and size after length - the songs' own keys
COLUMN_KEYS = {
    "Mac/Library/MacAlbumsPage.swift": ["album", "artist", "year", "genre", "songs", "length", "format", "quality",
                                        "size", "plays", "lastPlayed", "added"],
    "Mac/Library/MacArtistsPage.swift": ["artist", "albums", "songs", "plays", "lastPlayed"],
    "Mac/Album/MacPlaylistPage.swift": ["number", "title", "artist", "album", "year", "length", "format", "quality",
                                        "size"],
    #? (The Mac's playlist Edit) its table's header, with no key: nothing is ever kept under them
    "Mac/Album/MacPlaylistEdit.swift": ["remove", "number", "title", "album", "length", "move"],
    "Mac/Album/MacAlbumPage.swift": ["number", "title", "artist", "year", "plays", "length", "format", "quality", "size",
                                     "more"],
    #? (A2) Type after Year - a key a Mac kept nothing under before A2, shown at its drawn place and width
    #? (SinglesAndEPsTests.columnsSavedBeforeA2ComeBackWithTypeAfterYear)
    "Mac/Artist/MacArtistPage.swift": ["album", "year", "type", "songs", "inYourLibrary", "actions", "number", "title",
                                       "album", "plays"],
    #? (A4b) the artist's own search's songs table: a header of its own, fixed (no list key - nothing kept), over
    #? Search's columns, the Kind slot titled Album
    "Mac/Artist/MacArtistFind.swift": ["song", "album", "year", "inYourLibrary", "actions"],
    #? (Quality in the album editor) Quality before Length - 80, 100 in a folder of mixed formats (columns(mixed:))
    "Mac/Edit/MacTagsTab.swift": ["check", "number", "title", "quality", "length"],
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
    #? (U6c-1) Requests' columns are Core's RequestColumns.Column, by raw value - the very keys its order is kept under
    "Mac/Requests/MacRequestsPage.swift": (CORE / "RequestFilter.swift", "public enum Column: String",
                                           "album, artist, from, progress, speed, actions"),
    #? (U6c-2) Search's columns are Core's SearchTable.Column, by raw value, handed to the shared header
    "Mac/Search/MacSearchPage.swift": (CORE / "SearchTable.swift", "public enum Column: String",
                                       "name, kind, artist, year, place, actions"),
    # (Mac Sources on the page, S2) the album page's sources: Core's MacGet.Column, by raw value - nine, or five of them
    "Mac/Search/MacSourcesTable.swift": (CORE / "MacGetTable.swift", "public enum Column: String",
                                         "match, folder, from, tracks, quality, size, speed, starts, get"),
}


def test_each_column_is_kept_under_a_key_that_never_changes():
    files = mac_files()
    assert "let key: String" in member(code(COLUMN_LIST), "struct MacListColumn: Equatable {")
    for name, keys in COLUMN_KEYS.items():
        #? (C1) a column that starts hidden says so after its key
        assert re.findall(r'MacListColumn\(title: [^()]*(?:\([^()]*\))?[^()]*?, key: "(\w+)"(?:, startsHidden: true)?\)',
                          files[name]) == keys, name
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
    fit = flat(member(code(HEADER), "    func fit(_ total: Double) -> MacColumnFit {"))
    assert ("let kept = key.map { (list: String) -> MacColumns.Kept in MacColumnStore.shared.kept(list) } ?? "
            "MacColumns.Kept()") in fit
    #? (C1) a column that starts hidden drawn once ticked - nothing ticked read on a list that hides nothing - and the
    #? ticked ones given up from the right past the leasts, over the page's width, the name's least by the rows' size
    assert ("let grow = coverGrowth ?? rowSize.coverGrowth let ticked = MacColumns.shown(every, hidden: hideable ? "
            "kept.hidden : [], ticked: hideable ? kept.ticked : []) let shown = MacColumns.given(every, shown: ticked, "
            "total: total, grow: grow) let drawn = shown.map { (index: Int) -> MacColumns.Column in every[index] }") in fit
    #? (U6c-1, answer 8) laid over `laid` - the page's width, `total`, on every list but one that asks
    #? `scrollsAtLeast` (Requests'), where it is their least when the page is narrower
    assert "let laid = scrollsAtLeast ? max(total, MacColumns.leastTotal(drawn, kept: kept, grow: grow)) : total" in fit
    assert "let base = MacColumns.widths(drawn, kept: kept, total: laid, grow: grow)" in fit
    assert "var scrollsAtLeast = false " in flat(columns)
    assert "drags: key == nil ? [] : MacColumns.drags(drawn)" in fit
    # with nothing kept the widths are MacTable's, as every list had them (MacColumnsTests holds the numbers)
    widths = flat(member(code(CORE / "MacColumns.swift"),
                         "public static func widths(_ columns: [Column], kept: Kept, total: Double, grow: Double) -> "
                         "[Double] {"))
    #? (C1) or a column that starts hidden drawn - ticked: squeezed so the name keeps its least; nothing ticked, as before
    assert widths.startswith("guard kept.sized || columns.contains(where: \\.startsHidden) else { "
                             "return MacTable.widths(columns.map(\\.width), total: total) }")
    # (answer 2) the leasts grow with the name's cover (Row Size's), never the header's own height
    #? (U6c-1, answer 2) the rows' size's - or a list's own cover's growth where it asks one (Requests' 22 cover)
    assert "let grow = coverGrowth ?? rowSize.coverGrowth" in fit
    assert "var coverGrowth: Double? = nil " in flat(columns)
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
    header = code(HEADER)
    handles = flat(member(header, "@ViewBuilder private func handles(_ fit: MacColumnFit) -> some View {"))
    assert (".updating($drag) { (now: DragGesture.Value, state: inout MacColumnDrag?, _: inout Transaction) in "
            "state = MacColumnDrag(rule: rule, by: Double(now.translation.width)) "
            "MacResizeCursor.hold(cursorKey(rule)) }") in handles
    assert ".onEnded { (now: DragGesture.Value) -> Void in dragged(rule, by: Double(now.translation.width), fit: fit) }" in handles
    assert header.count("MacColumnStore.shared.keep(") == 2 and "MacColumnStore.shared.keep(" not in columns
    # (its review) the rule's own two columns kept - never one a narrow window squeezed beside no rule dragged
    # (MacColumnsTests' aDragKeepsItsOwnTwoColumnsNeverOneANarrowWindowSqueezed) - and (App Design's ruling, 4 Dec)
    # as they were let go: the widths the drag left, not the kept ones moved by its distance
    # (MacColumnsTests' aDraggedColumnKeepsTheWidthItWasLetGoAt)
    #? (U6c-1's fix round, App Design's 2 of 5 Dec) both - a drag's end and VoiceOver's adjust, the same path - holding
    #? the name at the width it was let go on a list that scrolls sideways (Requests'), and only there: false on every
    #? other list, whose keeping is as before (MacColumnsTests' everyOtherListKeepsNoFlexibleWidthAndItsLeastTotalIsAsBefore)
    #? (its second fix, App Design's of 5 Dec) and only while the table scrolls as it's let go - `fit.scrolls`, laid
    #? wider than the page - a hold let go while it doesn't (MacRequestsListTests'
    #? aDragOnAPageThatIsntScrollingNeverMakesANarrowerOneScroll and
    #? aHoldMadeWhileScrollingIsLetGoByADragOfItsRuleOnAPageThatIsnt)
    assert flat(header).count("MacColumnStore.shared.keep(MacColumns.keeping(now, rule: rule, of: fit.drawn, "
                              "into: fit.kept, holdsName: scrollsAtLeast, scrolling: fit.scrolls), for: key)") == 2
    assert flat(header).count("holdsName:") == 2 and "holdsName:" not in columns
    assert flat(header).count("scrolling:") == 2 and "scrolling:" not in columns
    # scrolling: the laid width past the page's, said in one place - false wherever `laid` is `total`
    assert flat(header).count("scrolls: laid > total)") == 1 and "scrolls: laid" not in columns
    assert "controls: controls, total: laid, scrolls: laid > total)" in flat(
        member(header, "    func fit(_ total: Double) -> MacColumnFit {"))
    assert "self.scrolls = scrolls" in flat(member(header, "\nstruct MacColumnFit {"))
    assert "guard now != fit.base else { return }" in member(header, "private func dragged(")
    # (its review) VoiceOver's adjust keeps nothing for a step that moved nothing, as a drag's end
    assert "guard now != fit.base else { return }" in member(header, "private func adjust(")
    fit = flat(member(header, "    func fit(_ total: Double) -> MacColumnFit {"))
    assert ("let widths = drag.map { (now: MacColumnDrag) -> [Double] in MacColumns.dragged(base, rule: now.rule, by: "
            "now.by, leasts: leasts, mosts: mosts) } ?? base") in fit
    # the store is read through the list's own `fit` and the two pages that drop columns for room - nowhere else, and
    # never on the iPhone - and (U5c's review) its hidden columns alone by the two pages naming an order out of sight
    # in the status bar (test_an_order_out_of_sight_is_named_after_the_status_bars_own_items)
    for name, text in ((str(path.relative_to(APP)), path.read_text(encoding="utf-8"))
                       for path in sorted(APP.rglob("*.swift"))):
        if "MacColumnStore" in text:
            assert name in ("Mac/Components/MacColumnList.swift", "Mac/Components/MacColumnStore.swift",
                            "Mac/Library/MacPlaylistsPage.swift", "Mac/Manage/MacPeoplePage.swift",
                            "Mac/Artist/MacArtistPage.swift", "Mac/Settings/MacDownloadedPage.swift",
                            #? (U6c-1) Requests names its order out of sight too, as Playlists does
                            "Mac/Requests/MacRequestsPage.swift",
                            #? (U6c-2) the shared header's fit, where the list's own `fit` went - and Search's table,
                            #? which drops columns for room at their kept widths, as Playlists' does
                            "Mac/Components/MacColumnHeader.swift", "Mac/Search/MacSearchPage.swift",
                            #? (C1) the two song lists, whether Artist is ticked - the Title's artist left out then
                            "Mac/Album/MacAlbumPage.swift", "Mac/Album/MacPlaylistPage.swift",
                            #? (Albums' Format, Quality and Size) Albums, whether one of the three is ticked - asked then
                            "Mac/Library/MacAlbumsPage.swift"), name
    for page, read in ((ARTIST_PAGE, 'MacColumnStore.shared.kept("artist.discography").hidden'),
                       (DOWNLOADED, "MacColumnStore.shared.kept(Self.list(tab)).hidden"),
                       (REQUESTS_PAGE, "MacColumnStore.shared.kept(Self.list).hidden"),
                       #? (U6c-2) Search's: what's kept, for its give-way (SearchTable.handed), read once
                       (SEARCH_PAGE, "kept: MacColumnStore.shared.kept(MacSearchPage.list))"),
                       (APP / "Mac" / "Album" / "MacAlbumPage.swift",
                        'MacColumnStore.shared.kept("album").ticked.contains("artist")'),
                       (APP / "Mac" / "Album" / "MacPlaylistPage.swift",
                        'MacColumnStore.shared.kept("playlist").ticked.contains("artist")'),
                       (LIBRARY / "MacAlbumsPage.swift",
                        'MacColumnStore.shared.kept("albums").ticked.isDisjoint(with: AlbumFilesWords.keys)')):
        assert code(page).count("MacColumnStore") == 1 and read in code(page), page.name


def test_a_rule_drags_by_its_own_strip_and_lights_while_it_does():
    columns = code(HEADER)
    handles = flat(member(columns, "@ViewBuilder private func handles(_ fit: MacColumnFit) -> some View {"))
    # (answers 2 and 16) only a rule between two sizeable columns, an 8 pt strip centred on it (MacLook.columnHandle);
    # the drag in the window's space, so the strip moving under the pointer never feeds back; no click of its own
    assert "ForEach(fit.drags.indices, id: \\.self) { (rule: Int) in if fit.drags[rule] {" in handles
    assert "Color.clear .frame(width: CGFloat(MacLook.columnHandle)) .frame(maxHeight: .infinity)" in handles
    # (11 Dec) the resize cursor beside the light, let go with it (test_ios_mac_resize_cursor.py)
    assert (".onHover { (inside: Bool) -> Void in hover.over(rule, inside) } .onContinuousHover { (phase: HoverPhase) "
            "-> Void in MacResizeCursor.hover(cursorKey(rule), phase, dragging: drag?.rule == rule) } "
            ".onDisappear { hover.over(rule, false) MacResizeCursor.letGo(cursorKey(rule)) }"
            in handles), "(its review) a strip gone under the pointer - its column hidden, a page pushed - unlit"
    # (App Design's answer 16, restated - one behaviour with U5b's frame edges) lit while the pointer is over its strip
    # and while it drags; out on release; lit again as the pointer re-enters: the gesture's state reset - a drag let go
    # or cancelled - puts the light out wherever the pointer is, and only .onHover lights it again
    assert handles.endswith(".onChange(of: drag == nil) { (_: Bool, released: Bool) -> Void in guard released else "
                            "{ return } hover.out() fit.drags.indices.forEach { MacResizeCursor.letGo(cursorKey($0)) } "
                            "}")
    hovers = flat(member(columns, "\nfinal class MacColumnHover {"))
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
    header = flat(member(columns, "    func header(_ fit: MacColumnFit) -> some View {"))
    assert "MacHeaderRule(rule: at, hover: hover, drags: fit.draggable(at), dragging: drag?.rule == at)" in header
    assert ("func draggable(_ rule: Int) -> Bool { drags.indices.contains(rule) && drags[rule] }"
            in flat(member(columns, "\nstruct MacColumnFit {")))
    assert columns.count("MacHeaderRule(") == 1, "drawn in the header alone"
    assert "MacHeaderRule(" not in code(COLUMN_LIST) and "MacHeaderRule(" not in code(SEARCH_PAGE)
    # the pointer's coming and going is the rules' own: only MacHeaderRule reads where it is
    #? (U6c-2) the light is still the list's own @State, handed to the header it builds - and Search's table's its own
    assert columns.count("hover.rule") == 1 and "@State private var hover = MacColumnHover()" in code(COLUMN_LIST)
    assert "hover.rule" not in code(COLUMN_LIST) and "hover.rule" not in code(SEARCH_PAGE)
    assert "@State private var hover = MacColumnHover()" in code(SEARCH_PAGE)
    # the header 24 tall, whatever Row Size says - neither it nor its strips read the row size
    assert ".frame(height: CGFloat(MacLook.headerHeight))" in header
    assert "rowSize" not in header and ".overlay(alignment: .topLeading) { handles(fit) }" in header


def test_voiceover_reads_each_columns_header_on_its_own():
    columns = code(HEADER)
    header = flat(member(columns, "    func header(_ fit: MacColumnFit) -> some View {"))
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
    header = flat(member(code(HEADER), "    func header(_ fit: MacColumnFit) -> some View {"))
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
    sorts = flat(member(code(HEADER), "private func sorts(_ index: Int) -> (() -> Void)? {"))
    assert "guard let sort, sort.kinds[columns[index].key] != nil else { return nil }" in sorts
    # (its review) set only for a list in a box of its own - a list that flows in its page is the page's to scroll,
    # and nothing there would ever let go of it
    #? (U6c-1) through `reordering`, which Default Order shares: the ids noted, then the page's own choice
    assert "return reordering { sort.clicked(column) }" in sorts
    reordering = flat(member(columns, "private func reordering(_ choose: @escaping () -> Void) -> () -> Void {"))
    assert reordering == "{ if flow == nil { sortedFrom = built.layouts.layout(rows, lines: lines).ids } choose() }"
    box = flat(member(columns, "@ViewBuilder private var box: some View {"))
    # - (U6b's review) the pointer's light let go first: the rows move with no scroll event
    assert (".onChange(of: layout.ids) { (_: [String], now: [String]) -> Void in guard let from = sortedFrom else { "
            "return } sortedFrom = nil guard MacColumns.reordered(from, now), let selected else { return } "
            "pointer.clear() proxy.scrollTo(selected) }") in box
    # (its review) a click whose order left the rows as they were lets go of it, so a later answer reordering the same
    # rows never scrolls
    assert (".onChange(of: sort?.sorted) { (_: MacColumns.Sorted?, _: MacColumns.Sorted?) -> Void in if sortedFrom == "
            "layout.ids { sortedFrom = nil } }") in box
    assert re.findall(r"\bsortedFrom = (?!=)[^\n]*", columns) == [
        "sortedFrom = nil", "sortedFrom = nil }", "sortedFrom = built.layouts.layout(rows, lines: lines).ids }"]


# ---------------------------------------------------------------------------------------- hiding, the menus


def test_the_headers_right_click_hides_and_resets():
    columns = code(HEADER)
    header = flat(member(columns, "    func header(_ fit: MacColumnFit) -> some View {"))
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
                        MacColumnStore.shared.toggle(choice.key, in: key, of: rules)
                    }))
                }
                Divider()
            }
            Button(MacMenu.Words.resetColumns.titled) { MacColumnStore.shared.reset(key) }
                .disabled(!menu.kept)
            if let put = putsDefault {
                Button(MacMenu.Words.defaultOrder.titled, action: put)
                    .disabled(sort?.sorted == nil)
            }
        }""")
    #? (U6c-1, App Design's answer 5 of 5 Dec) then Default Order, on a list whose default order has no column alone
    #? (MacListSort.defaultOrder - Requests'), dimmed while it is the order - nothing on any other list
    puts = flat(member(columns, "private var putsDefault: (() -> Void)? {"))
    assert puts == "guard let put = sort?.defaultOrder else { return nil } return reordering(put)"
    assert "var defaultOrder: (() -> Void)? = nil" in flat(member(code(COLUMN_LIST), "struct MacListSort {"))
    # Reset Columns puts back the list's widths and shows every column it hid - never its order (answer 5)
    store = flat(member(code(STORE), "final class MacColumnStore {"))
    assert "func reset(_ list: String) { keep(MacColumns.Kept(), for: list) }" in store
    assert "sort" not in store
    #? (C1) a tick or untick by the list's columns - a column that starts hidden flips `ticked`, any other `hidden`
    #? (MacColumnsTests' tickingWritesTickedAndNothingElse); Reset Columns' Kept() empties `ticked` with the rest
    assert ("func toggle(_ column: String, in list: String, of columns: [MacColumns.Column]) { "
            "keep(MacColumns.toggled(kept(list), key: column, of: columns), for: list) }") in store
    front = flat(member(code(STORE), "final class MacColumnsFront: MacColumnsMenu {"))
    assert "func toggle(_ key: String) { MacColumnStore.shared.toggle(key, in: list, of: columns) }" in front


def test_view_columns_is_the_list_in_fronts():
    columns = code(COLUMN_LIST)
    # (answer 7) a list that offers hiding registers while any line of it is on screen - its box, or each line of a list
    # that flows in its page - and only that list
    #? (U6c-2) said once, in the shared header; the list asks its own (`head`) - nothing of the rule left behind
    assert "    var offersHiding: Bool { key != nil && hideable }" in code(HEADER)
    assert "private var offersHiding: Bool { head.offersHiding }" in flat(columns)
    box = flat(member(columns, "@ViewBuilder private var box: some View {"))
    #? (Mac Sources on the page, slice B's review) and a box kept installed but hidden (DockLayer: Requests' downloads
    #? under your own search's Sources, a Get's sources under Tracklist) isn't View > Columns' list: it goes as it hides,
    #? comes as it shows. Told by `shown`, never by `on`: MacColumnsShowing's `if on` would make the box again - its
    #? ScrollView, its scroll place and its rows - which is what DockLayer keeps (a scratch Catalyst probe, 16 Dec)
    assert box.endswith('.modifier(MacColumnsShowing(front: front, line: "box", level: level, on: offersHiding, '
                        'shown: tabShown))')
    calls = [call for path in APP.rglob("*.swift")
             for call in re.findall(r"MacColumnsShowing\(front:[^\n]*", code(path))]
    assert len(calls) == 5 and not any(re.search(r"\bon: [^,]*[sS]hown", call) for call in calls), calls
    flowing = flat(member(columns, "@ViewBuilder private func flowing(_ flow: MacListFlow) -> some View {"))
    assert flowing.count("MacColumnsShowing(") == 3 and "shown:" not in flowing
    showing = flat(member(code(HEADER), "\nstruct MacColumnsShowing: ViewModifier {"))
    assert "let on: Bool var shown = true" in showing
    assert (".onAppear { if shown { front.came(line, level: level) } } .onChange(of: shown) { (_: Bool, now: Bool) -> "
            "Void in if now { front.came(line, level: level) } else { front.went(line) } } "
            ".onDisappear { front.went(line) }") in showing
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
    fit = flat(member(code(HEADER), "    func fit(_ total: Double) -> MacColumnFit {"))
    assert 'if offersHiding { front.told(key ?? "", columns: every, words: words) }' in fit
    assert ("private var words: [String] { columns.indices.map { (index: Int) -> String in columns[index].title.titled } }"
            in flat(code(HEADER)))
    # the list itself never reads what it tells: nothing of its own redraws for it - (U6c-2) nor the header, nor
    # Search's table
    for read in ("front.list", "front.columns", "front.words"):
        for path in (COLUMN_LIST, HEADER, SEARCH_PAGE):
            assert read not in code(path), (read, path.name)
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
        button(sections.reset)
        if let order = MacMenu.defaultOrder(state) { button(order) }""")
    #? (U6c-1, App Design's answer 5) Default Order mirrored under Reset Columns through the same hand-over: the front
    #? told it with its columns, the menu's state reading it, its click the list's own
    front = flat(member(code(STORE), "final class MacColumnsFront: MacColumnsMenu {"))
    assert ("func toldOrder(_ offered: Bool?, put: (() -> Void)?) { if defaultOffered != offered { defaultOffered = "
            "offered } putBack = put }") in front
    #? (U6c-1's fix round, App Design's 4 of 5 Dec) told in `fit()` at every draw: the one observed write is the Bool,
    #? and only when it changes; the closure, written every draw, kept out of observation - so a draw never invalidates
    #? the menus and is drawn again by them
    assert "private(set) var defaultOffered: Bool? " in front
    assert "@ObservationIgnored private var putBack: (() -> Void)? " in front
    assert front.count("defaultOffered = ") == 1 and front.count("putBack = ") == 1
    assert "var menu = MacColumns.menu(columns, words: words, kept: MacColumnStore.shared.kept(list)) menu.defaultOrder = defaultOffered return menu" in front
    assert "func defaultOrder() { putBack?() }" in front
    fit = flat(member(code(HEADER), "    func fit(_ total: Double) -> MacColumnFit {"))
    assert ("if offersHiding { let put = putsDefault front.toldOrder(put == nil ? nil : sort?.sorted != nil, put: put) }"
            in fit)
    assert "case .defaultOrder:\n            MacRefresh.shared.columnsInFront?.defaultOrder()" in code(COMMANDS)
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
    fit = flat(member(code(HEADER), "\nstruct MacColumnFit {"))
    assert "self.controls = Set(shown.indices.filter { (at: Int) -> Bool in controls.contains(shown[at]) })" in fit


# ---------------------------------------------------------------------------------------- sorting from the header (U5c)
# notes/ios.md "Sorting from the header (U5c)". Core's rules - the click, each joined list's table, the arrows, the
# comparators (total, ties in the list's own order, missing last), the defaults, the codecs and the rows kept once - are
# Swift Testing's (MacListOrdersTests); these hold the pages' wiring of them.

LIBRARY = APP / "Mac" / "Library"
ARTIST_PAGE = APP / "Mac" / "Artist" / "MacArtistPage.swift"
DOWNLOADED = APP / "Mac" / "Settings" / "MacDownloadedPage.swift"
#? (U5c) the two lists joined to a Sort pop-up of their own: the Core list, the shared order's type, where it's kept
#? (LibraryModel's, ArtistsModel's - the phone's), the pop-up's label and the name its choice reads as
JOINED = {
    "MacAlbumsPage.swift": ("Albums", "AlbumSort", "library.sort", "LibraryWords.sortLabel", "sort"),
    "MacArtistsPage.swift": ("Artists", "ArtistOrder", "artists.order", "ArtistWords.sortLabel", "order"),
}


def test_the_pop_ups_foot_item_is_under_a_line_and_only_with_a_mac_only_order():
    # (answer 9) the pop-up keeps its items; while a Mac-only order is the order, one more at its foot under a line,
    # ticked, and its face's words - one tick only: the Picker's selection reads nil then, so nothing above is ticked
    for page, (core, shared, stored, label, name) in JOINED.items():
        text = flat(code(LIBRARY / page))
        assert (f"DWPopUp(words: (foot(mac) ?? {stored}.label).titled) {{ Picker({label}, selection: Binding(get: {{ "
                f"() -> {shared}? in mac == nil ? {stored} : nil }}, set: {{ ({name}: {shared}?) -> Void in "
                f"chooseSort({name}) }})) {{ ForEach({shared}.allCases, id: \\.self) {{ ({name}: {shared}) in "
                f"Text({name}.label.titled).tag(Optional({name})) }} }} .pickerStyle(.inline) if let words = foot(mac) "
                "{ Divider() Toggle(words.titled, isOn: .constant(true)) } }") in text, page
        assert text.count("Divider()") == 1 and text.count("Toggle(") == 1, page
        assert f".accessibilityValue(spoken(mac) ?? {stored}.label)" in text, page
        # the foot's words: its column's title and its direction's (Core's foot: "Plays, Most First")
        foot = flat(member(code(LIBRARY / page), "private func foot(_ mac: MacColumns.Sorted?) -> String? {"))
        assert foot == (f"guard let mac, let kind = MacListOrders.{core}.kinds[mac.key] else {{ return nil }} return "
                        "MacListOrders.foot(Self.title(mac.key), kind, mac.direction)"), page
    # the discography's: the phone's items, unticked through the Mac's own choice (`footed`), and the same foot - added
    # on the Mac's side, never inside AlbumOrderItems
    head = flat(member(code(ARTIST_PAGE), "private var albumsHead: some View {"))
    assert head.startswith(
        "let mac = self.mac let choice = macChoice(mac) return sectionHead(ArtistWords.albumsHeading) { "
        "DWPopUp(words: (foot(mac) ?? desk.albumOrder.shown.words).titled, size: .small) { "
        "AlbumOrderItems(choice: choice) if let words = foot(mac) { Divider() Toggle(words.titled, isOn: "
        ".constant(true)) } }")
    assert ".accessibilityValue(spoken(mac) ?? desk.albumOrder.shown.words) .albumOrderRoom(desk.albumOrder)" in head
    #? (A4b, moved by intent - App Design's third fit) and the tightest toolbar's •••: Singles & EPs a toggle, then a
    #? line over the •••'s own items
    artist = flat(code(ARTIST_PAGE))
    assert artist.count("Divider()") == 2 and artist.count("Toggle(") == 2
    #? (A4b's fix round) the line only over the •••'s own items
    assert "Toggle(ArtistPageFacts.Words.singlesAndEPs.titled," in artist and (
        "} .disabled(switchesOff) if desk.offered.any || pinTarget != nil { Divider() } }") in artist
    assert "Divider()" not in code(APP / "Artist" / "AlbumOrderMenu.swift")


def test_choosing_any_item_drops_the_mac_only_order_and_so_does_a_click_landing_on_a_shared_one():
    # (answer 9) choosing any item - the one stored too - drops it; a header's click landing on a shared order sets that
    # and clears it; one landing on a Mac-only order keeps that and leaves the shared order as it was
    for page, (core, shared, stored, _, name) in JOINED.items():
        source = code(LIBRARY / page)
        assert flat(member(source, f"private func chooseSort(_ {name}: {shared}?) {{")) == (
            f"guard let {name} else {{ return }} if {stored} != {name} {{ {stored} = {name} }} macOrder = \"\""), page
        assert flat(member(source, "private func clicked(_ key: String) {")) == (
            f"switch MacListOrders.{core}.landed(key, {name}: {stored}, mac: mac) {{ case .shared(let {name}): "
            f"{stored} = {name} macOrder = \"\" case .macOnly(let sorted): macOrder = MacListOrders.written(sorted) "
            "case nil: break }"), page
    # (its review, finding 2) the discography's as Core's Discography.click says - which chooses only an order that
    # isn't the one shown (MacListOrdersTests aHeaderClickNeverRewritesAChoiceMadeElsewhere)
    assert flat(member(code(ARTIST_PAGE), "private func clicked(_ key: String) {")) == (
        "guard let click = MacListOrders.Discography.click(key, shown: desk.albumOrder.shown, mac: mac) else { return } "
        "macOrder = click.macOrder if let order = click.choose { desk.albumOrder.choose(order) }")
    assert "Discography.landed(" not in code(ARTIST_PAGE)
    assert flat(member(code(ARTIST_PAGE), "private func macChoice(_ mac: MacColumns.Sorted?) -> AlbumOrderChoice {")) == (
        "let page = desk.albumOrder return AlbumOrderChoice(shown: page.shown, offered: page.offered, room: page.room, "
        "choose: { (order: AlbumOrder) -> Void in macOrder = \"\" page.choose(order) }, footed: mac != nil)")


def test_the_arrow_is_on_the_mac_only_orders_column_else_the_shared_orders():
    for page, (core, _, stored, _, _) in JOINED.items():
        assert flat(member(code(LIBRARY / page), "private var listSort: MacListSort {")) == (
            f"let mac = self.mac return MacListSort(kinds: MacListOrders.{core}.kinds, sorted: mac ?? "
            f"MacListOrders.{core}.arrow({stored}), clicked: {{ (key: String) -> Void in clicked(key) }})"), page
    assert flat(member(code(ARTIST_PAGE), "private var listSort: MacListSort {")) == (
        "let mac = self.mac return MacListSort(kinds: MacListOrders.Discography.kinds, sorted: mac ?? "
        "MacListOrders.Discography.arrow(desk.albumOrder.shown), clicked: { (key: String) -> Void in clicked(key) })")


#? (U5c, the reviewer's ask) each list's rows: where its order is made, inside the cache's `value` alone
ROWS = {
    LIBRARY / "MacAlbumsPage.swift": "private var rows: [IndexAlbum] {",
    LIBRARY / "MacArtistsPage.swift": "private var rows: [Artist] {",
    LIBRARY / "MacPlaylistsPage.swift": "private var rows: [Playlist] {",
    ARTIST_PAGE: "private var rows: [ArtistJoin.Row] {",
    DOWNLOADED: "private static func ordered<Row: Identifiable>(",
}
SORTS = r"MacListOrders\.(?:order|Albums\.sorted|Artists\.sorted)\("


def test_every_list_is_sorted_once_and_everything_reads_the_one_sorted_list():
    # sorted once per answer and order (MacListOrders.Kept, its `sorts` counted in Core), never as the page is drawn:
    # each page's one sort is inside its cache's `value`, and nothing else on the page sorts its rows
    for path, opening in ROWS.items():
        body = flat(member(code(path), opening))
        assert len(re.findall(SORTS, body)) == 1, path.name
        assert len(re.findall(r"\.value\([^{]*\{ " + SORTS, body)) == 1, path.name
        assert len(re.findall(SORTS, flat(code(path)))) == 1, path.name
        assert "@State private var sorting" in code(path) or "@State private var sortingAlbums" in code(path), path.name
    # the list, the Grid, Play (the selection), the status bar and Info read `rows`
    for page in JOINED:
        text = flat(code(LIBRARY / page))
        assert "let rows = self.rows" in text and "tiles(rows)" in text, page
        assert "status(rows)" in text and re.search(r"\.macSelects\(selected(?:Album|Artist)\(rows\)", text), page
    # the discography's keys (↑ ↓ Home End), Return's row and the selection kept read the same rows as the list
    artist = flat(code(ARTIST_PAGE))
    assert "case .discography: return rows.map(\\.id)" in artist
    #? (A4b, moved by intent) Return's row: the albums found's own, read as they are drawn - (the second round)
    #? `foundDrawn`, the page whole, never rows of a table not drawn
    assert ("case .discography, .found: let listed = table == .found ? foundDrawn?.rows ?? [] : rows guard let row = "
            "listed.first(where: { (row: ArtistJoin.Row) -> Bool in row.id == id })") in artist
    assert "let rows = self.rows if !rows.isEmpty || desk.theirs != nil { albumsHead }" in artist
    assert "desk.rows.first(" not in artist and "desk.rows.map(" not in artist
    # Downloaded's two tabs: what Find finds, each in its own order, kept apart
    downloaded = flat(code(DOWNLOADED))
    assert "by: order(.albums), kept: sortingAlbums)" in downloaded
    assert "by: order(.playlists), kept: sortingPlaylists)" in downloaded


def test_a_sort_in_flow_mode_leaves_the_page_where_it_is():
    # (App Design at U5a's heads-up) the discography flows in its page: a header's click there remembers no ids, so its
    # new order scrolls nothing - a box's list alone brings its selection back into view
    #? (U6c-1) the ids noted in `reordering`, which a header's click and Default Order share
    assert ("if flow == nil { sortedFrom = built.layouts.layout(rows, lines: lines).ids } choose()"
            in flat(code(COLUMN_LIST)))
    artist = code(ARTIST_PAGE)
    assert ('flow: flow(.discography), key: "artist.discography", hideable: true, sort: listSort, selected: $selected,'
            in flat(artist))
    # the page scrolls for a selection moving alone - never for an order - (A4b, moved by intent) and to its top as
    # words begin in its box (R3), the band and both found tables in view; nothing of Top Songs is in the tree then
    assert len(re.findall(r"proxy\.scrollTo\(", artist)) == 2
    assert "if now { proxy.scrollTo(ShelfAnchor.top, anchor: .top) }" in flat(artist)
    assert re.findall(r"onChange\(of: ([\w.]+)\) \{[^}]*\bbring\(", flat(artist)) == [
        "selected", "selectedTop", "selectedMost", "selectedFound", "songs.selected"]
    assert not re.search(r"onChange\(of: (?:macOrder|mac\b|rows\b|listSort|sorting)", artist)


def test_a_mac_only_order_writes_only_this_macs_keys():
    # kept per Mac beside the shared order, never read by a phone: one @AppStorage on each page, under Core's deadwax-mac-
    # keys - nothing of the phone's (deadwax-player-order, deadwax-player-artist-order, deadwax-artist-album-order)
    stores = {
        LIBRARY / "MacAlbumsPage.swift": "@AppStorage(MacListOrders.Albums.storageKey) private var macOrder = \"\"",
        LIBRARY / "MacArtistsPage.swift": "@AppStorage(MacListOrders.Artists.storageKey) private var macOrder = \"\"",
        ARTIST_PAGE: "@AppStorage(MacListOrders.Discography.storageKey) private var macOrder = \"\"",
        DOWNLOADED: "@AppStorage(MacListOrders.Downloaded.storageKey) private var orders = \"\"",
        LIBRARY / "MacPlaylistsPage.swift": "@AppStorage(MacListOrders.Playlists.storageKey) private var orderKept = \"\"",
        #? (U6c-1) and Requests' order, "" for the board's own
        REQUESTS_PAGE: "@AppStorage(MacListOrders.Requests.storageKey) private var orderKept = \"\"",
    }
    for path, line in stores.items():
        text = code(path)
        assert text.count("@AppStorage(") == 1 and line in text, path.name
        #? (U6c-1) Requests' page already read Cancel's confirmation from UserDefaults (U2c), before this order - the
        #? one read it has, and nothing of the order's
        if path == REQUESTS_PAGE:
            assert re.findall(r"UserDefaults[^)]*\)", text) == [
                "UserDefaults.standard.string(forKey: ConfirmCancel.storageKey)"], path.name
            continue
        assert "UserDefaults" not in text, path.name
    core = code(CORE / "MacListOrders.swift")
    assert re.findall(r'public static let storageKey = "([^"]+)"', core) == [
        "deadwax-mac-albums-order", "deadwax-mac-artists-order", "deadwax-mac-artist-albums-order",
        "deadwax-mac-downloaded-order", "deadwax-mac-playlists-order",
        #? (U6c-1) Requests', kept per Mac as the others
        "deadwax-mac-requests-order"]
    assert "UserDefaults" not in core
    # the phone's models learn nothing of it
    for model in ("LibraryModel.swift", "ArtistsModel.swift"):
        text = code(APP / "Models" / model)
        assert "MacListOrders" not in text and "macOrder" not in text and "footed" not in text, model


def test_the_phones_pickers_and_items_are_as_they_were():
    # the phone's Sort pickers bind straight to the stored orders, as before; AlbumOrderItems learns one flag, `footed`,
    # that only the Mac's pop-up sets - a phone's choice never has it, so its ticks read as they did
    menu = code(APP / "Artist" / "AlbumOrderMenu.swift")
    assert "var footed = false" in menu
    assert "Binding(get: { choice.shown == order && !choice.footed }," in flat(menu)
    setters = [str(path.relative_to(APP)) for path in sorted(APP.rglob("*.swift")) if re.search(r"\bfooted:", code(path))]
    assert setters == ["Mac/Artist/MacArtistPage.swift"]
    albums = flat(code(APP / "Library" / "AlbumsScreen.swift"))
    artists = flat(code(APP / "Library" / "ArtistsScreen.swift"))
    assert albums.count("Picker(LibraryWords.sortLabel, selection: $library.sort) {") == 2
    assert artists.count("Picker(ArtistWords.sortLabel, selection: $artists.order) {") == 2
    for text in (albums, artists):
        assert "MacListOrders" not in text and "footed" not in text


def test_downloaded_and_playlists_keep_todays_order_until_a_header_is_clicked():
    # (U3, U5) Downloaded: each tab's own order in the one value - On This Mac, coming first, as it comes; Playlists:
    # Whose, yours first - today's groups - as they come
    downloaded = flat(code(DOWNLOADED))
    assert flat(member(code(DOWNLOADED), "private func listSort(_ tab: MacDownloaded.Tab) -> MacListSort {")) == (
        "let kinds = MacListOrders.Downloaded.kinds(tab) return MacListSort(kinds: kinds, sorted: order(tab), clicked: "
        "{ (key: String) -> Void in guard let kind = kinds[key] else { return } let next = MacListOrders.clicked(key, "
        "kind: kind, now: order(tab)) orders = MacListOrders.Downloaded.written(orders, tab: tab, next) })")
    assert "guard sorted != MacListOrders.Downloaded.standing else { return rows }" in downloaded
    assert "sort: listSort(tab)," in downloaded and downloaded.count("sort: listSort(tab),") == 2
    playlists = code(LIBRARY / "MacPlaylistsPage.swift")
    assert "guard sorted != MacListOrders.Playlists.standing else { return today }" in flat(playlists)
    assert flat(member(playlists, "private var listSort: MacListSort {")) == (
        "let kinds = MacListOrders.Playlists.kinds(device: Platform.device) return MacListSort(kinds: kinds, sorted: "
        "order, clicked: { (key: String) -> Void in guard let kind = kinds[key] else { return } orderKept = "
        "MacListOrders.written(MacListOrders.clicked(key, kind: kind, now: order)) })")


# ---------------------------------------------------------------------------------- its review: the fix round (4 Dec)
# notes/ios.md "Its review: the fix round (4 Dec)". Core's halves - Discography.click, sortedBy and unseen - are Swift
# Testing's (MacListOrdersTests "its review"); these hold the pages to them.


def test_the_sorted_rows_are_the_signed_in_persons():
    # (finding 1) Albums' and Artists' sorted rows are kept under who is signed in, as their LoadKey and ChosenKey are:
    # a sign-out empties the serials, so the next person's first list would meet the last person's key and their rows.
    # The other three lists' keys hold their rows' ids and the sorted column's facts, which differ per person already.
    built = {
        #? (Albums' Format, Quality and Size) and the files' answer's serial, sorted by one of the three
        "MacAlbumsPage.swift": "let key = SortedKey(person: server.person, scope: scope, serial: drawn.serial, sort: "
                               "drawn.sort, typed: drawn.typed, mac: mac, files: byFiles ? "
                               "MacAlbumFiles.shared.state.serial(scope.rawValue) : 0)",
        "MacArtistsPage.swift": "let key = SortedKey(person: server.person, artists: drawn.artists, found: "
                                "drawn.view.found, totals: totalsOf, mac: mac)",
    }
    for page, line in built.items():
        source = code(LIBRARY / page)
        assert flat(member(source, "struct SortedKey: Equatable {")).startswith("let person: Int "), page
        assert flat(source).count("SortedKey(") == 1 and line in flat(source), page
        assert "ChosenKey(person: server.person," in source, page


#? (finding 3) the three pages whose order can be out of sight with nothing naming it, and their status bars' items
UNSEEN = {
    #? (A4b) the page's own items while its box is empty, what it found in their place while it holds words
    ARTIST_PAGE: "} ?? ArtistPageFacts.status(counts, songs: desk.songs) + "
                 "unseenOrder))",
    DOWNLOADED: "return MacStatusItems.Items(leading: said.leading + outOfSight, trailing: said.trailing)",
    LIBRARY / "MacPlaylistsPage.swift": ".macStatus(MacStatusItems.Items(leading: MacAlbumFacts.playlistsStatus(rows) "
                                        "+ unseenOrder(rows)))",
}
#? (finding 3) where each of them works its item out
UNSEEN_AT = {
    ARTIST_PAGE: "private var unseenOrder: [String] {",
    DOWNLOADED: "private func unseenOrder(_ tab: MacDownloaded.Tab) -> String? {",
    LIBRARY / "MacPlaylistsPage.swift": "private func unseenOrder(_ rows: [Playlist]) -> [String] {",
}


def test_an_order_out_of_sight_is_named_after_the_status_bars_own_items():
    # (finding 3, App Design's ruling) one item after the list's own: Core's unseen, once a page, with the page's own
    # default (none for the discography, whose pop-up, when drawn, names the order instead), only while it lists rows
    for path, status in UNSEEN.items():
        text = flat(code(path))
        assert status in text, path.name
        assert text.count("MacListOrders.unseen(") == 1, path.name
    artist = flat(member(code(ARTIST_PAGE), UNSEEN_AT[ARTIST_PAGE]))
    assert artist == (
        "guard !desk.rows.isEmpty, let words = MacListOrders.unseen(mac, standing: nil, popUp: desk.albumOrder.offered, "
        "kinds: MacListOrders.Discography.kinds, hidden: { () -> Set<String> in "
        "MacColumnStore.shared.kept(\"artist.discography\").hidden }, title: { (key: String) -> String in "
        "Self.title(key) }) else { return [] } return [words]")
    assert 'key: "artist.discography",' in flat(code(ARTIST_PAGE))
    downloaded = flat(code(DOWNLOADED))
    assert ".macStatus(status(shelf, listed: shown == .albums ? !albums.isEmpty : !playlists.isEmpty))" in downloaded
    assert ("let outOfSight = listed ? unseenOrder(shown).map { (words: String) -> [String] in [words] } ?? [] : []"
            in downloaded)
    assert flat(member(code(DOWNLOADED), UNSEEN_AT[DOWNLOADED])).startswith(
        "MacListOrders.unseen(order(tab), standing: MacListOrders.Downloaded.standing, popUp: false, kinds: "
        "MacListOrders.Downloaded.kinds(tab), hidden: { () -> Set<String> in "
        "MacColumnStore.shared.kept(Self.list(tab)).hidden },")
    playlists = LIBRARY / "MacPlaylistsPage.swift"
    assert flat(member(code(playlists), UNSEEN_AT[playlists])).startswith(
        "guard !rows.isEmpty, let words = MacListOrders.unseen(order, standing: MacListOrders.Playlists.standing, "
        "popUp: false, kinds: MacListOrders.Playlists.kinds(device: Platform.device), hidden: { () -> Set<String> in "
        "MacColumnStore.shared.kept(Self.list).hidden },")
    # never Albums or Artists: their Sort pop-up is always drawn, and names a Mac-only order on its face
    for page in JOINED:
        assert "MacListOrders.unseen(" not in code(LIBRARY / page) and "unseenOrder" not in code(LIBRARY / page), page
    # it reads the order kept and the hidden columns alone: nothing in it sorts or measures (each page's one sort is
    # test_every_list_is_sorted_once_and_everything_reads_the_one_sorted_list's), and no SortedKey learns of it
    for path, opening in UNSEEN_AT.items():
        body = member(code(path), opening)
        assert not re.search(r"\.(?:map|first|sorted|filter)\(|\.value\(|GeometryReader|width|SortedKey", body), path.name
        assert "unseen" not in member(code(path), "struct SortedKey: Equatable {"), path.name


# ---------------------------------------------------------------------------------------- the shared header (U6c-2)
# notes/ios.md "Search's columns (U6c-2)"; u6c-build.md, App Design's answers of 5 Dec - answer 1 (a): Search keeps its
# own drawing of its rows (SearchContent, the phone's) and takes the shared list's header and its row ground with hover.
# The header and its fit moved out of MacColumnList into MacColumnHeader line for line (test_ios_artist_look.py digests
# the header there, its digest unchanged); Core's give-way at kept widths is Swift Testing's (SearchTableTests).


def test_every_list_draws_the_shared_header_built_from_its_own_asks():
    columns = flat(code(COLUMN_LIST))
    #? every ask the header reads handed by its own name, the drag the list's own @GestureState (`$drag`), the light
    #? and View > Columns' reach its own @State - so a list that asks nothing is drawn exactly as before
    assert ("private var head: MacColumnHeader { MacColumnHeader(columns: columns, controls: controls, key: key, "
            "hideable: hideable, sort: sort, coverGrowth: coverGrowth, rowSize: rowSize, scrollsAtLeast: scrollsAtLeast, "
            "drag: $drag, hover: hover, front: front, reordering: reordering) }") in columns
    #? the box's and the section's lines as they were: `self.fit(...)`, `header(fit)` and `offersHiding` reach the
    #? shared ones through one-line forwarders
    assert "private func fit(_ total: Double) -> MacColumnFit { head.fit(total) }" in columns
    assert "private func header(_ fit: MacColumnFit) -> some View { head.header(fit) }" in columns
    assert "private var offersHiding: Bool { head.offersHiding }" in columns
    assert columns.count("MacColumnHeader(") == 1
    #? nothing of the header's left behind in the list
    for gone in ("private var rules", "private var words", "func handles(", "func columnsMenu(", "func said(",
                 "func sorts(", "var putsDefault", "func adjust(", "func dragged(", "struct MacColumnFit",
                 "struct MacColumnDrag", "class MacColumnHover", "struct MacHeader", "struct MacColumnsShowing"):
        assert gone not in columns, gone
    #? the header holds the owner's drag as its own GestureState, set from the one handed in - never a copy of its value
    header = flat(code(HEADER))
    assert "@MainActor struct MacColumnHeader {" in header and "@GestureState var drag: MacColumnDrag? " in header
    assert "_drag = drag " in header and "drag: GestureState<MacColumnDrag?>," in header
    #? a page that hands no `reordering` notes nothing: the choice itself, as given
    assert "reordering: @escaping (@escaping () -> Void) -> () -> Void = { (choose: @escaping () -> Void) in choose })" in header
    #? the header is no view of its own: drawn where its owner draws it, so every list's header sits as it did
    assert "struct MacColumnHeader: View" not in header and "var body: some View" not in member(
        code(HEADER), "struct MacColumnHeader {")


def test_searchs_table_takes_the_shared_header():
    page = flat(code(SEARCH_PAGE))
    # (answer 1 (a)) one header, the shared one, from the shared fit; Search's own strip gone - (U6c-2's fix round)
    # drawn in the table's own view, MacSearchTableBox
    box = member(code(SEARCH_PAGE), "private struct MacSearchTableBox: View {")
    listed = flat(member(box, "    var body: some View {"))
    assert ("let handed = SearchTable.handed(total, size: rowSize, kept: MacColumnStore.shared.kept(MacSearchPage.list)) "
            "let head = self.head(handed) let fit = head.fit(total) "
            "let columns = fit.shown.map { (index: Int) -> SearchTable.Column in handed[index] } "
            "let widths = fit.widths.map { (width: Double) -> CGFloat in CGFloat(width) } let width = fit.total") in listed
    assert "VStack(spacing: 0) { head.header(fit) ScrollViewReader {" in listed
    assert page.count("head.header(") == 1 and "private func header(" not in page
    assert "accessibilityHidden(true) }" not in listed, "the strip read by VoiceOver now, a column at a time"
    #? the rows laid at the very widths the header draws - a rule's live drag on top - and the table as wide as the
    #? strip, scrolling sideways past it as before
    assert "MacSearchColumns(columns: columns, widths: widths, striped: striped)" in listed
    assert ".frame(width: CGFloat(width), height: page.size.height)" in listed and ".scrollDisabled(width <= total)" in listed
    # keyed "search" - its own: no other list kept under it
    assert 'static let list = "search"' in page
    keys = [found for text in mac_files().values()
            for found in re.findall(r'static let list = "([\w.-]+)"|\bkey: "([\w.-]+)",', text)]
    assert [k for pair in keys for k in pair if k].count("search") == 1
    # every column but Name and the buttons hides (answer 12); no sort - "keep ranked" (Q3): no arrow, no click; the
    # request cover's growth on the name's least; never squeezed (the table scrolls sideways past its least)
    head = flat(member(box, "private func head(_ handed: [SearchTable.Column]) -> MacColumnHeader {"))
    assert ("MacListColumn(title: SearchTable.title(column), width: SearchTable.width(column), key: column.rawValue)"
            in head)
    assert ("return MacColumnHeader(columns: columns, controls: Set(handed.firstIndex(of: .actions).map { [$0] } ?? []), "
            "key: MacSearchPage.list, hideable: true, sort: nil, coverGrowth: rowSize.requestCoverGrowth, "
            "rowSize: rowSize, scrollsAtLeast: true, drag: $drag, hover: hover, front: front)") in head
    assert "MacListSort" not in page and "reordering" not in page
    # its own drag, light and View > Columns' reach, as every list's - (U6c-2's fix round) the table's own view's
    for state in ("@GestureState private var drag: MacColumnDrag? = nil", "@State private var hover = MacColumnHover()",
                  "@State private var front = MacColumnsFront()", "@Environment(\\.macSheetLevel) private var level"):
        assert flat(box).count(state) == 1 and page.count(state) == 1, state
    # (answer 7) View > Columns reaches it while it shows - it always offers hiding
    assert listed.endswith('.modifier(MacColumnsShowing(front: front, line: "table", level: level, on: true))')
    # (answer 12) the hidden columns handed on, which the header hides itself and offers back; one given up for room
    # never handed, so never named in View > Columns - Playlists' rule, in Core
    handed = flat(member(code(CORE / "SearchTable.swift"), "public static func handed("))
    assert "fits.contains(column) || kept.hidden.contains(column.rawValue)" in handed
    columns = flat(member(code(CORE / "SearchTable.swift"), "public static func columns("))
    assert "MacColumns.shown(all.map(rule), hidden: kept.hidden)" in columns
    assert "MacColumns.leastTotal(shown.map(rule), kept: kept, grow: size.requestCoverGrowth) > total" in columns
    rule = flat(member(code(CORE / "SearchTable.swift"), "public static func rule(_ column: Column) -> MacColumns.Column {"))
    assert rule == ("MacColumns.Column(key: column.rawValue, title: title(column), width: width(column), control: "
                    "column == .actions)")


#? (U6c-2's fix round - notes/ios.md "Search's columns (U6c-2)", "Its fix round"; App Design's ruling on the review's
#? finding 4) Search's table - the shared header and the rows' container round SearchContent - is a view of its own,
#? MacSearchTableBox, which holds the drag as MacColumnList does: a rule's drag re-runs its body and the rows that read
#? the widths, never MacSearchPage's - its toolbar, status bar, `order`, `striped` and the desk. The page hands it the
#? desk and the stripes, made in its own body, so SearchContent and the headings aren't drawn again for a drag, and keeps
#? the keyboard, type to select and the letting go round it. Nothing phone-shared changes for it.
def test_a_drag_re_runs_searchs_table_never_its_page():
    source = code(SEARCH_PAGE)
    page = member(source, "struct MacSearchPage: View {")
    box = member(source, "private struct MacSearchTableBox: View {")
    # the page's own body reads no drag, no rule light and no reach: the box's alone
    assert not re.search(r"\bdrag\b", page), "MacSearchPage reads the drag"
    for word in ("@GestureState", "MacColumnDrag", "MacColumnHover", "MacColumnsFront", "MacColumnHeader",
                 "MacColumnsShowing", "macSheetLevel", "head.header("):
        assert word not in page, word
    assert flat(box).count("@GestureState private var drag: MacColumnDrag? = nil") == 1
    assert source.count("@GestureState") == 1
    assert "drag: $drag, hover: hover, front: front)" in flat(box)
    # nor does the box answer a drag's change with work of its own: the drag reaches the header and the widths alone
    assert "onChange(of: drag" not in flat(box)
    # the page draws the box, handing it what it makes in its own body; round it the page's keys, as before (U6a)
    listed = flat(member(page, "    private func list(_ order: [String]) -> some View {"))
    assert listed.startswith("MacSearchTableBox(table: table, desk: desk, striped: striped) { groundClicked() } "
                             ".focusable() .focused($focused) .focusEffectDisabled() .listKeys {"), listed
    assert listed.endswith(".macLetsGo(true, holding: table.selected != nil) { table.selected = nil }"), listed
    # the box makes none of the page's: no order, no stripes, no desk, no status - so a drag never works them out
    for made in ("SearchTable.order(", "SearchTable.striped(", "SearchTableDesk(", "SearchTable.status(", "drawnRows",
                 "ViewThatFits", "MacSearchKeys"):
        assert made not in box, made
    assert flat(box).count("let desk: SearchTableDesk") == 1 and flat(box).count("let striped: Set<String>") == 1
    assert "SearchContent() .environment(\\.searchTable, desk)" in flat(box)
    # nothing phone-shared for it: SearchContent, SearchTableDesk and SearchTableRow named only, as before
    assert "struct SearchContent" not in source and "struct SearchTableDesk" not in source
