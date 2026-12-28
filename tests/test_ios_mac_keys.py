"""
The Mac's keys and selection, U6a (notes/ios.md "The Mac's keys and selection (U6a)"; deadwax-plans/u6-build.md, its
"App Design's answers" of 4 Dec). Read from the Swift source, as the other ios tests read theirs: the app's wiring of
each key. Core's rules for them are Swift Testing's - MacKeysTests (type to select, Forward's pages, the list's entry
row, the numbers), MacMenuTests (the sections, Back and Forward, one key per item), MacSidebarTests and MacDockTests
(Escape's one owner).
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
PLATFORM = APP / "Shared" / "Platform.swift"
STORES = APP / "Shared" / "MacKeyStores.swift"
DESELECT = APP / "Mac" / "Frame" / "MacDeselect.swift"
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
    """Whitespace folded to single spaces."""
    return " ".join(text.split())


def calls(path: Path) -> list:
    """Each `MacColumnList(...)` call's arguments in a file, up to its cell closure, flattened."""
    text = flat(code(path))
    return re.findall(r"MacColumnList\((.*?)\) \{ \(", text)


def mac_files() -> dict:
    return {str(path.relative_to(APP)): path for path in sorted((APP / "Mac").rglob("*.swift"))}


# ---------------------------------------------------------------------------- answer 1: which lists let go

#? App Design's answer 1: a selection picked to act on or to read about lets go - Albums, Artists, Playlists, Downloaded
#? (both tabs), an album's songs, a playlist's - and the artist page's three lists and Search's and Requests' tables, each
#? through its own page (below) - (U6c-1) Requests' since through the shared list, as the others. Never a list whose selection is what the page beside it shows or edits: Edit an album's
#? folders, Needs a look, People - and the builder's own finds of that kind, said in the notes: Get's tracklist (the album
#? you don't have: its selection the song the page was opened from), Release's tracks (Edit album's Release tab, which
#? selects nothing) and Tags' (ticks, untouched).
LETS_GO = {"Mac/Library/MacAlbumsPage.swift": 1, "Mac/Library/MacArtistsPage.swift": 1,
           "Mac/Library/MacPlaylistsPage.swift": 1, "Mac/Settings/MacDownloadedPage.swift": 2,
           "Mac/Album/MacPlaylistPage.swift": 1, "Mac/Album/MacAlbumPage.swift": 1,
           #? (U6c-1 - notes/ios.md "Requests on the shared list (U6c-1)") Requests' table, on the shared list now
           "Mac/Requests/MacRequestsPage.swift": 1,
           # (Mac Sources on the page, S2) the album page's sources: the open row is the selection, and Escape folds
           # it away (App Design's ruling 8) - held only while the table shows (test_ios_mac_get_sources.py)
           "Mac/Search/MacSourcesTable.swift": 1}
NEVER = ("Mac/Edit/MacFolderList.swift", "Mac/Manage/MacNeedsALook.swift", "Mac/Manage/MacPeoplePage.swift",
         "Mac/Edit/MacReleaseTab.swift", "Mac/Edit/MacTagsTab.swift", "Mac/Search/MacGetPage.swift")
#? answer 3: every list with a words column names its rows - the "never" lists too, Get's among them, where it moves the
#? selection as the arrows do - but Release's (no selection to move) and Tags' (ticks, untouched)
NAMED = {"Mac/Library/MacAlbumsPage.swift": ["(album: IndexAlbum) -> String in album.name ?? \"\""],
         "Mac/Library/MacArtistsPage.swift": ["(artist: Artist) -> String in artist.name ?? \"\""],
         "Mac/Library/MacPlaylistsPage.swift": ["(playlist: Playlist) -> String in playlist.name"],
         "Mac/Settings/MacDownloadedPage.swift": ["(row: AlbumRow) -> String in row.album?.name ?? \"\"",
                                                  "(row: PlaylistRow) -> String in row.name"],
         "Mac/Album/MacPlaylistPage.swift": ["(line: Line) -> String in line.song.title ?? \"\""],
         "Mac/Album/MacAlbumPage.swift": ["(line: Line) -> String in line.song.title ?? \"\""],
         "Mac/Edit/MacFolderList.swift": ["(album: ScanAlbum) -> String in album.album.isEmpty ? album.path : album.album"],
         "Mac/Manage/MacNeedsALook.swift": ["(row: NeedsLook.DrawnRow) -> String in NeedsLook.title(row.album)"],
         "Mac/Manage/MacPeoplePage.swift": ["(person: PeoplePerson) -> String in person.name"],
         "Mac/Search/MacGetPage.swift": ["(line: Line) -> String in line.title"],
         #? (U6c-1) Requests' on the album's title, as its own type to select read it
         "Mac/Requests/MacRequestsPage.swift": ["(row: RequestRow) -> String in row.title"],
         # (Mac Sources on the page, S2's review, App Design) the album page's sources on the folder's name: a name
         # typed opens its row, as the arrows do - through the open row, the list's selection
         "Mac/Search/MacSourcesTable.swift": ["(row: Candidate) -> String in row.directoryName"]}


def test_only_a_selection_picked_to_act_on_lets_go():
    found_lets_go, found_named = {}, {}
    for name, path in mac_files().items():
        if name == "Mac/Components/MacColumnList.swift":
            continue
        for call in calls(path):
            if "letsGo: true" in call:
                found_lets_go[name] = found_lets_go.get(name, 0) + 1
            assert "letsGo: false" not in call, name
            named = re.search(r"named: \{ (.*?) \}", call)
            if named:
                found_named.setdefault(name, []).append(named.group(1))
    assert found_lets_go == LETS_GO
    assert found_named == NAMED
    for name in NEVER:
        assert all("letsGo:" not in call for call in calls(APP / name)), name
        assert ".macLetsGo(" not in code(APP / name), name
    # the lists on a page that draws them itself: the artist page's three (one hold for the three, as its keys are one
    # page's) and Search's table - each always
    #? (U6c-1) Requests' table no more: the shared list's own, through `letsGo: true` (LETS_GO)
    #? (A4b, moved by intent) and the two its own search found, the songs' selection Search's table's
    artist = flat(code(APP / "Mac/Artist/MacArtistPage.swift"))
    assert (".macLetsGo(true, holding: selected != nil || selectedTop != nil || selectedMost != nil || selectedFound != nil "
            "|| songs.selected != nil) { letGo() }" in artist)
    assert ("private func letGo() { selected = nil selectedTop = nil selectedMost = nil selectedFound = nil "
            "songs.selected = nil }") in artist
    assert ".macLetsGo(true, holding: table.selected != nil) { table.selected = nil }" in flat(
        code(APP / "Mac/Search/MacSearchPage.swift"))
    assert ".macLetsGo(" not in code(APP / "Mac/Requests/MacRequestsPage.swift")
    # every MacColumnList but those: as before, its selection never Escape's
    columns = flat(code(COLUMN_LIST))
    # ((S2) and never while it is kept hidden under another tab: `dockTabShown` is true outside a DockLayer, so for
    # every list there this is the old line)
    assert ".macLetsGo(letsGo, holding: selected != nil && tabShown) { selected = nil }" in columns
    assert "var letsGo = false " in columns


def test_letting_go_is_the_page_in_fronts_and_the_lists_own():
    deselect = flat(code(DESELECT))
    # the lists showing, the latest in front (Core's MacInFront, as Info's selection): a page covered, or another tab,
    # has gone and says nothing - a list that never lets go never says anything
    assert "private var pages = MacInFront<UUID, UUID?>()" in deselect
    assert "var holding: Bool { (pages.front ?? nil) != nil }" in deselect
    assert ("func letGo() { guard let front = pages.front ?? nil else { return } holders[front]?.holder?.letGo?() }"
            in deselect)
    assert ("@ViewBuilder func macLetsGo(_ on: Bool, holding: Bool, letGo: @escaping @MainActor () -> Void) -> some "
            "View { if on { modifier(MacLetsGo(holding: holding, letGo: letGo)) } else { self } }") in deselect
    letting = flat(member(code(DESELECT), "private struct MacLetsGo: ViewModifier {"))
    for said in (".onAppear { MacDeselect.shared.appeared(holder, holding: holding) }",
                 ".onChange(of: holding) { (_: Bool, now: Bool) -> Void in MacDeselect.shared.changed(holder, "
                 "holding: now) }", ".onDisappear { MacDeselect.shared.went(holder.id) }"):
        assert said in letting, said
    # a holder let go with its view, so one whose window closed under it can't linger
    assert "deinit { let id = self.id Task { @MainActor in MacDeselect.shared.went(id) } }" in deselect


# ---------------------------------------------------------------------------- answer 1: Escape's one owner


def test_escape_has_one_owner_field_selection_panel_page():
    frame = flat(code(APP / "Root/DesktopFrame.swift"))
    # the selection's key: the frame's, hidden, on the main window - standing aside while a page in the dock holds
    # Escape (its own key has it) and under a sheet (the sheet's own window has Escape first)
    assert ".background { DeselectKey() }" in frame
    key = flat(member(code(APP / "Root/DesktopFrame.swift"), "private struct DeselectKey: View {"))
    assert key == flat("""
        @Environment(AppNavigation.self) private var navigation
        var body: some View {
            Button(action: { MacDeselect.shared.letGo() }) {
                Color.clear
            }
            .escapeCloses(!MacDeselect.shared.dockHolds && !MacRefresh.shared.sheetUp
                          && MacFrame.escape(typing: TextEditing.shared.typing, visualizer: navigation.macVisualizer,
                                             selected: MacDeselect.shared.holding, panel: navigation.macPanel) == .selection)
            .focusable(false)
            .frame(width: 0, height: 0)
            .opacity(0)
            .accessibilityHidden(true)
        }""")
    # the panel's and the page's read the same selection, so a selection comes before either (no list handles Escape
    # itself: test_ios_mac's ESCAPES counts every owner)
    panels = flat(code(APP / "Player/MacPanels.swift"))
    assert ("MacFrame.escape(typing: TextEditing.shared.typing, visualizer: navigation.macVisualizer, "
            "selected: MacDeselect.shared.holding, panel: navigation.macPanel) == .panel)") in panels
    assert ".onChange(of: holds.any, initial: true) { (_: Bool, now: Bool) -> Void in MacDeselect.shared.dockHolds = now }" \
        in panels
    playlist = flat(code(APP / "Playlists/PlaylistView.swift"))
    assert ("MacFrame.escape(typing: TextEditing.shared.typing, visualizer: navigation.macVisualizer, "
            "selected: Platform.selectionLetsGo, panel: navigation.macPanel) == .page)") in playlist
    # a page's Find: Escape lets the cursor go while it has it - the field's turn first - (A4b, moved by intent - App
    # Design's Q1, B) unless its `escape` hook took it (the artist's search, its words emptied, the cursor kept): nil for
    # the seven, so theirs as before (tests/test_ios_artist_find_mac.py)
    find = flat(member(code(STORES), "struct FindKeys: ViewModifier {"))
    assert (".background { Button(action: { if find.escape?() != true { focused.wrappedValue = false } }) { Color.clear } "
            ".escapeCloses(focused.wrappedValue) .focusable(false) .frame(width: 0, height: 0) .opacity(0) "
            ".accessibilityHidden(true) }") in find
    # no list keeps Escape for itself - (U8d's fix round) the Mac's Requests' toolbar boxes are a field: theirs lets the
    # cursor go while one has it, FindKeys' way (tests/test_ios_manual_search.py)
    for name, path in mac_files().items():
        text = code(path)
        if ".escapeCloses(" in text:
            assert name in ("Mac/Edit/MacAlbumEditor.swift", "Mac/Edit/MacTagsTab.swift",
                            "Mac/Requests/MacRequestsPage.swift"), name
    requests = flat(code(APP / "Mac/Requests/MacRequestsPage.swift"))
    assert requests.count(".escapeCloses(") == 1 and ".escapeCloses(focused != nil)" in requests


# ---------------------------------------------------------------------------- answer 2: a click on the ground


def test_a_plain_click_on_the_ground_lets_go_and_gives_the_list_the_keyboard():
    ground = flat(member(code(DESELECT), "struct MacListGround: View {"))
    # a tap - never a right-click - with nothing held: a ⌘-click (or ⇧, ⌥, ⌃) does nothing
    assert ("Color.clear .contentShape(Rectangle()) .onTapGesture { guard ClickKeys.held.isEmpty else { return } "
            "clicked() } .accessibilityHidden(true)") in ground
    columns = code(COLUMN_LIST)
    box = flat(member(columns, "@ViewBuilder private var box: some View {"))
    # behind the rows, the box's height at least, only on a list that lets go
    assert (".frame(minHeight: letsGo ? max(0, room.size.height - CGFloat(MacLook.headerHeight)) : nil, "
            "alignment: .top) .background { if letsGo { MacListGround { groundClicked() } } }") in box
    assert flat(member(columns, "private func groundClicked() {")) == "focused = true selected = nil"
    search = flat(code(APP / "Mac/Search/MacSearchPage.swift"))
    assert ".background { MacListGround { groundClicked() } }" in search
    assert "private func groundClicked() { focused = true table.selected = nil }" in search
    #? (U6c-1) Requests' ground the shared list's now, through `letsGo: true` - the page draws none of its own
    requests = flat(code(APP / "Mac/Requests/MacRequestsPage.swift"))
    assert "MacListGround" not in requests and "groundClicked" not in requests
    artist = flat(code(APP / "Mac/Artist/MacArtistPage.swift"))
    assert (".frame(minHeight: CGFloat(tall), alignment: .top) .background { MacListGround { groundClicked() } }"
            in artist)
    assert "private func groundClicked() { letGo() keysHere = true }" in artist


# ---------------------------------------------------------------------------- answer 3: type to select


def test_type_to_select_moves_the_selection_as_the_arrows_do():
    platform = code(PLATFORM)
    mac, phone = platform.split("\n#else\n")
    helper = flat(member(mac, "func typeSelects(_ typed: @escaping (String, MacMenu.Modifiers) -> KeyPress.Result) "
                              "-> some View {"))
    #? (V4a's review) every key as it goes down (EnabledKeys' nil `keys`), ignored while disabled
    assert helper.startswith("modifier(EnabledKeys(keys: nil) { (press: KeyPress) -> KeyPress.Result in")
    assert "return typed(press.characters, held)" in helper
    # the list's: a word typed, through MacListKeys - the same `.moved` the arrows answer, the selection set as theirs is
    columns = flat(code(COLUMN_LIST))
    assert ("static func typed(_ word: String, in ids: [String], names: [String]) -> Answer { guard let at = "
            "MacTypeSelect.match(word, in: names), ids.indices.contains(at) else { return .ignored } "
            "return .moved(ids[at]) }") in columns
    # the word timed by the uptime, a clock that only goes forward, in a class the body never reads
    assert ("final class MacTypedWord { private var select = MacTypeSelect() func typed(_ characters: String, held: "
            "MacMenu.Modifiers) -> String? { select.typed(characters, held: held, at: "
            "ProcessInfo.processInfo.systemUptime) } }") in columns
    # each page that draws its own list: its names in its keys' order, its selection set as its arrows set it
    search = flat(code(APP / "Mac/Search/MacSearchPage.swift"))
    assert ("if case .moved(let now) = MacListKeys.typed(typed, in: order, names: names) { table.selected = now }"
            in search)
    # (U6a's review) Search's order worked out once a drawing, and handed to type to select
    page = code(APP / "Mac/Search/MacSearchPage.swift")
    opening = page.index("var body: some View {", page.index("struct MacSearchPage: View {"))
    body = flat(block(page, page.index("{", opening)))
    assert body.startswith("let state = search.state let order = self.order MacPage {")
    assert body.count("self.order") == 1 and "list(order)" in body
    assert ("typed(characters, held: held, in: order)" in search
            and "private func typed(_ characters: String, held: MacMenu.Modifiers, in order: [String]) -> "
                "KeyPress.Result {" in search)
    assert "SearchTable.names($0, online: reachability.online)" in search
    #? (U6c-1) Requests' type to select the shared list's now, on the album's title (`named`, NAMED) - the page
    #? keeps no word or key handler of its own
    requests = flat(code(APP / "Mac/Requests/MacRequestsPage.swift"))
    assert "named: { (row: RequestRow) -> String in row.title }," in requests
    for gone in ("MacListKeys.typed(", ".typeSelects", "MacTypedWord"):
        assert gone not in requests, gone
    artist = flat(code(APP / "Mac/Artist/MacArtistPage.swift"))
    assert ("guard let table = keysFor, let typed = word.typed(characters, held: held) else { return .ignored } "
            "if case .moved(let now) = MacListKeys.typed(typed, in: ids(table), names: names(table)) "
            "{ select(table, now) } return .handled") in artist
    assert ("case .top: return desk.top.map(\\.title) case .discography: return rows.map { (row: ArtistJoin.Row) -> "
            "String in ArtistPageFacts.title(row) } case .most: return desk.mostPlayed.map(\\.title)") in artist
    #? (A4b) and the two its own search found: an album's title as the discography's, a song's as Search's table's
    #? (A4b's second round, moved by intent) read as they are drawn (foundDrawn) - tests/test_ios_artist_find_mac.py
    assert ("case .found: return (foundDrawn?.rows ?? []).map { (row: ArtistJoin.Row) -> String in "
            "ArtistPageFacts.title(row) } case .songs: return (foundDrawn?.reading.rows ?? []).map(\\.title)") in artist
    # the phone: nothing
    assert re.search(r"func typeSelects\(_ typed: @escaping \(String, MacMenu\.Modifiers\) -> KeyPress\.Result\) -> "
                     r"some View \{\s*self\s*\}", phone)


# ---------------------------------------------------------------------------- answers 4 and 5: Find


SEVEN = {"Mac/Library/MacAlbumsPage.swift": 1, "Mac/Library/MacArtistsPage.swift": 1,
         "Mac/Library/MacPlaylistsPage.swift": 1, "Mac/Settings/MacDownloadedPage.swift": 1,
         "Mac/Manage/MacEventLogPage.swift": 1, "Mac/Manage/MacLibraryCarePage.swift": 1,
         "Mac/Edit/MacFolderList.swift": 1}


def test_the_seven_finds_and_no_other_field():
    found = {}
    for path in sorted(APP.rglob("*.swift")):
        if path.name == "DWField.swift":
            continue
        text = flat(code(path))
        count = text.count("find: FindHooks {")
        if count:
            found[str(path.relative_to(APP))] = count
            # each a DWField's own argument: the field's call is the last opened before it
            for at in [m.start() for m in re.finditer(r"find: FindHooks \{", text)]:
                assert text.rfind("DWField(", 0, at) > text.rfind("MacColumnList(", 0, at), path.name
    assert found == SEVEN
    # the phone's one DWField, Library care's Narrow to, as it was
    assert "find:" not in flat(code(APP / "Manage/LibraryCareScreen.swift"))
    field = flat(code(APP / "Look/DWField.swift"))
    assert "var find: FindHooks? = nil" in field and ".findKeys(find, focused: $focused)" in field
    # Return: the list takes the keyboard and the field lets the cursor go; nothing found, and it keeps it; ↓ the same,
    # where SwiftUI hands the field's ↓ over (Platform's findDown)
    keys = flat(member(code(STORES), "struct FindKeys: ViewModifier {"))
    #? (A4b, moved by intent - App Design's R2) a search's own ask first, through its `submit` hook - nil for the seven
    assert ".onSubmit { find.submit?() focused.wrappedValue = !find.enter() }" in keys
    assert (".findDown { () -> Bool in guard find.enter() else { return false } focused.wrappedValue = false "
            "return true }") in keys
    # a list's own: on its selection while listed, else its first (MacTable.entering) - the field's Return only bumps a
    # count, so the list moves its own selection, as its keys do
    columns = code(COLUMN_LIST)
    assert flat(member(columns, "private func entered(_ ids: [String]) {")) == flat(
        "focused = true let now = MacTable.entering(selected, in: ids) if now != selected { selected = now }")
    # the Grid takes no keys: Return there leaves the cursor in Find
    for name in ("Mac/Library/MacAlbumsPage.swift", "Mac/Library/MacArtistsPage.swift"):
        assert ("find: FindHooks { guard library.layout == .list, !rows.isEmpty else { return false } "
                "focusAsked += 1 return true }") in flat(code(APP / name)), name
    # Library care's Narrow to has no list under it
    assert "find: FindHooks { false }" in flat(code(APP / "Mac/Manage/MacLibraryCarePage.swift"))


def test_command_f_goes_to_the_pages_own_find_else_the_sidebars_search():
    commands = flat(code(APP / "Shared/MacCommands.swift"))
    #? (V4a) the visualizer put away first - (V4a's review) and from it, the page's Find asked again after FindFocus's
    #? 150 ms, as its field comes out from under `.disabled`; with it not up, at once as before
    assert ("case .find: let up = navigation.macVisualizer navigation.macVisualizer = false if let find = "
            "MacRefresh.shared.findInFront { if up { Task { @MainActor in try? await Task.sleep(for: .milliseconds(150)) "
            "MacRefresh.shared.findInFront?() } } else { find() } } else { navigation.find() }" in commands)
    assert ("var findInFront: (@MainActor () -> Void)? { let deepest = self.deepest return pages.last { (page: Page) "
            "-> Bool in !page.sheet && page.find != nil && page.level == deepest }?.find }") in commands
    # the page's own: the cursor in it, its words selected; a page's Find registers as it shows and goes as it goes
    keys = flat(member(code(STORES), "struct FindKeys: ViewModifier {"))
    assert "page.find = { () -> Void in focused.wrappedValue = true Platform.selectAllSoon() }" in keys
    assert ".onAppear { MacRefresh.shared.appeared(page) } .onDisappear { MacRefresh.shared.went(page) }" in keys
    # the sidebar's search too (⌘F there, and ⌘2): its words selected
    focus = flat(member(code(APP / "Shared/MacCommands.swift"), "struct FindFocus: ViewModifier {"))
    assert "navigation.findTaken() Platform.selectAllSoon()" in focus
    # the select-all: only ever sent to a field with the cursor, a quarter of a second at most - (U6a's review, L2) once a
    # field has begun editing since the ask, so never the field the cursor is leaving; at the last look, to the field
    # with the cursor when none began (it was the field asked for already)
    mac, phone = code(PLATFORM).split("\n#else\n")
    soon = flat(member(mac, "@MainActor static func selectAllSoon() {"))
    assert soon == flat("""
        let before = TextEditing.shared.begun
        Task { @MainActor in
            for ask in 1...MacLook.selectAllAsks {
                try? await Task.sleep(for: .seconds(MacLook.selectAllWait))
                let began = TextEditing.shared.begun != before
                guard TextEditing.shared.typing, began || ask == MacLook.selectAllAsks else { continue }
                UIApplication.shared.sendAction(#selector(UIResponder.selectAll(_:)), to: nil, from: nil, for: nil)
                return
            }
        }""")
    # every begin-editing notice counted, nothing drawn from the count
    editing = flat(member(code(APP / "Shared/MacCommands.swift"), "final class TextEditing {"))
    assert "@ObservationIgnored private(set) var begun = 0" in editing
    assert "if began { editing.add(field) } else { editing.remove(field) } } if began { begun &+= 1 }" in editing
    assert re.search(r"@MainActor static func selectAllSoon\(\) \{\}", phone)


def test_the_sidebars_search_hands_searchs_table_the_keyboard():
    sidebar = flat(code(APP / "Root/MacSidebarView.swift"))
    # Return asks as before; with results already in for the words, the table takes the keyboard - else the cursor stays
    assert ("let inAlready = search.state.askedForQuery navigation.showSearch() search.submitted() "
            "focused = !(inAlready && MacSearchKeys.shared.ask())") in sidebar
    assert ".findDown { () -> Bool in guard MacSearchKeys.shared.ask() else { return false } focused = false " \
           "return true }" in sidebar
    search = flat(code(APP / "Mac/Search/MacSearchPage.swift"))
    assert ("func ask() -> Bool { guard rows else { return false } asked += 1 return true }") in search
    assert (".onChange(of: MacSearchKeys.shared.asked) { (_: Int, _: Int) -> Void in guard let first = order.first "
            "else { return } focused = true table.selected = first }") in search
    assert ".onAppear { MacSearchKeys.shared.rows = !order.isEmpty } .onDisappear { MacSearchKeys.shared.rows = false }" \
        in search


# ---------------------------------------------------------------------------- answers 6 and 7: the menus


def test_back_is_held_by_every_page_that_hides_its_back():
    # the four AppBack draws, through its Mac branch - and on the phone `self`
    back = flat(code(APP / "Shared/AppBack.swift"))
    assert "navigationBarBackButtonHidden(hidden) .holdsMacBack(hidden)" in back
    users = {}
    for path in sorted(APP.rglob("*.swift")):
        count = code(path).count(".appBackHidden(")
        if count and path.name != "AppBack.swift":
            users[str(path.relative_to(APP))] = count
    assert users == {"Playlists/PlaylistView.swift": 1, "Manage/PeopleScreen.swift": 2,
                     "You/ChangePasswordScreen.swift": 1}
    # the Mac's two that hide iOS's own back, each right after it
    assert ".navigationBarBackButtonHidden(holds) .modifier(MacHoldsBack(held: holds))" in flat(
        code(APP / "Mac/Edit/MacEditWindow.swift"))
    assert (".navigationBarBackButtonHidden(flow.writing != nil) .modifier(MacHoldsBack(held: flow.writing != nil))"
            in flat(code(APP / "Mac/Manage/MacPeoplePage.swift")))
    hidden = 0
    for path in sorted(APP.rglob("*.swift")):
        text = code(path)
        if path.name in ("AppBack.swift", "Platform.swift"):
            continue
        hidden += text.count(".navigationBarBackButtonHidden(")
    assert hidden == 2, "every page that hides iOS's own back holds the Mac's too"
    # read as the menu is drawn and again as it runs: `perform` checks `enabled` (test_ios_mac), and goBack's enabled
    # reads holdsBack (MacMenuTests)
    commands = flat(code(APP / "Shared/MacCommands.swift"))
    assert "holdsBack: MacBackHold.shared.held" in commands
    assert ("let now = MacMenu.item(command, state) guard now.enabled, now.command == command else { return } "
            "switch command {") in commands
    holds = flat(member(code(STORES), "struct MacHoldsBack: ViewModifier {"))
    assert (".onAppear { MacBackHold.shared.hold(holder.id, held) } .onChange(of: held) { (_: Bool, now: Bool) -> Void "
            "in MacBackHold.shared.hold(holder.id, now) } .onDisappear { MacBackHold.shared.hold(holder.id, false) }"
            in holds)


def test_forward_is_per_section_cleared_by_a_push_and_a_sign_out():
    stores = flat(code(STORES))
    assert "private var sections: [AppTab: MacHistory<AppRoute>] = [:]" in stores
    # (U6a's review, H2) in memory, each section's pages under a stamp - the person's session and, the Library's alone,
    # its root page - moved and read only under it (Core's MacHistory, MacKeysTests: both handler orders)
    assert ("static func stamp(_ tab: AppTab, session: Int, root: LibraryPage?) -> MacHistoryStamp { "
            "MacHistoryStamp(session: session, root: tab == .library ? root : nil) }") in stores
    assert ("func next(_ tab: AppTab, session: Int, root: LibraryPage?) -> AppRoute? { "
            "sections[tab]?.next(under: Self.stamp(tab, session: session, root: root)) }") in stores
    assert ("func moved(_ tab: AppTab, from old: [AppRoute], to now: [AppRoute], session: Int, root: LibraryPage?) { "
            #? (F4c) another copy's sources left out: that page is there only while its Get is
            "func pages(_ stack: [AppRoute]) -> [AppRoute] { stack.filter { (route: AppRoute) -> Bool in "
            "!route.isAnotherCopy } } "
            "sections[tab, default: MacHistory()].moved(from: pages(old), to: pages(now), "
            "under: Self.stamp(tab, session: session, root: root)) }") in stores
    # no store-wide session of its own any more: nothing a handler's order could make record the last person's pages
    assert "began(" not in stores and "private var session" not in stores
    # the person changing and a new Library page drop pages at once, leaving the stamps
    assert ("func personChanged(_ session: Int) { for tab in Array(sections.keys) { "
            "sections[tab]?.personChanged(to: session) } }") in stores
    assert "func rootChanged() { sections[.library]?.clear() }" in stores
    # Back pops the section showing alone; Forward opens on it - never another section
    assert "func back(_ navigation: AppNavigation) { switch navigation.tab {" in stores
    for tab in ("library", "search", "requests", "you"):
        assert (f"case .{tab}: if !navigation.{tab}.isEmpty {{ navigation.{tab}.removeLast() }}") in stores, tab
    assert ("func forward(_ navigation: AppNavigation) { guard let next = next(navigation.tab, session: "
            "navigation.session, root: navigation.macLibraryPage) else { return } navigation.open(next, putBack: true) }") in stores
    # every stack watched from the frame, the bar's back included (any pop is a move MacHistory reads), under the
    # session and the Library's page in hand; the session and the Library's page watched too
    watch = flat(member(code(STORES), "private struct MacHistoryWatch: ViewModifier {"))
    assert (".onChange(of: navigation.session) { (_: Int, now: Int) -> Void in "
            "MacHistoryStore.shared.personChanged(now) }") in watch
    assert (".onChange(of: navigation.macLibraryPage) { (_: LibraryPage?, _: LibraryPage?) -> Void in "
            "MacHistoryStore.shared.rootChanged() }") in watch
    for tab in ("library", "search", "requests", "you"):
        assert f".onChange(of: navigation.{tab}) {{ (old: [AppRoute], now: [AppRoute]) -> Void in moved(.{tab}, old, now) }}" \
            in watch, tab
    assert ("MacHistoryStore.shared.moved(tab, from: old, to: now, session: navigation.session, root: "
            "navigation.macLibraryPage)") in watch
    assert ".macHistory()" in flat(code(APP / "Root/DesktopFrame.swift"))
    # the menu reads Forward the same way
    assert ("forward: MacHistoryStore.shared.next(navigation.tab, session: navigation.session, root: "
            "navigation.macLibraryPage) != nil, visualizer: navigation.macVisualizer)") in flat(code(APP / "Shared/MacCommands.swift"))


def test_a_section_key_never_pops_its_section():
    commands = flat(code(APP / "Shared/MacCommands.swift"))
    # chosen only when another section shows: AppNavigation.select on the tab showing goes back to its root
    assert "if navigation.tab != tab { navigation.select(tab) } if command == .searchSection { navigation.find() }" \
        in commands
    assert ("static func section(_ tab: AppTab) -> MacSidebar.Tab { switch tab { case .library: return .library "
            "case .search: return .search case .requests: return .requests case .you: return .settings } }") in commands


# ---------------------------------------------------------------------------- answer 13: the phone


def test_the_phone_is_as_it_was():
    mac, phone = code(PLATFORM).split("\n#else\n")
    for helper in ("func typeSelects(_ typed: @escaping (String, MacMenu.Modifiers) -> KeyPress.Result) -> some View",
                   "func findKeys(_ find: FindHooks?, focused: FocusState<Bool>.Binding) -> some View",
                   "func holdsMacBack(_ held: Bool) -> some View",
                   "func findDown(_ down: @escaping @MainActor () -> Bool) -> some View"):
        assert flat(member(phone, helper + " {")) == "self", helper
    assert "static let selectionLetsGo = false" in phone
    assert "@MainActor static var selectionLetsGo: Bool { MacDeselect.shared.holding }" in flat(mac)
