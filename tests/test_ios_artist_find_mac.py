"""
The artist's own search, on the Mac (A4b) - notes/ios.md "The artist's own search on the Mac, A4b (10 Dec)";
~/Desktop/Code/deadwax-plans/artist-apps-build.md's A4 and "Rulings at A4b's start note".

The search's rules, words and status are DeadwaxCore's (ArtistFind, ArtistFindWords - ArtistFindMacTests run them); the
find model, its kept session and the song doors are A4a's, untouched. What only the Mac's page decides is read here from
the Swift source: the box in the toolbar's three fits with a page's Find's keys (Escape's two steps, Return asking
first), the switches dimmed by one rule in the toolbar and the •••, the two found tables in place of the page, the songs'
Album in Search's Kind slot (never its Artist cell, never what VoiceOver reads), the status, the keys and MBArtistView's
⌘F.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
STORES = APP / "Shared" / "MacKeyStores.swift"
MAC = APP / "Mac" / "Artist" / "MacArtistPage.swift"
FIND = APP / "Mac" / "Artist" / "MacArtistFind.swift"
VIEW = APP / "Artist" / "ArtistView.swift"
PARTS = APP / "Artist" / "ArtistFindParts.swift"
SEARCH_PAGE = APP / "Mac" / "Search" / "MacSearchPage.swift"
SEVEN = ("Mac/Library/MacAlbumsPage.swift", "Mac/Library/MacArtistsPage.swift", "Mac/Library/MacPlaylistsPage.swift",
         "Mac/Settings/MacDownloadedPage.swift", "Mac/Manage/MacEventLogPage.swift",
         "Mac/Manage/MacLibraryCarePage.swift", "Mac/Edit/MacFolderList.swift")


def code(path: Path) -> str:
    """A Swift file with its // and /// comments blanked (none of the lines read here holds a // in a string)."""
    return re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8"))


def block(text: str, opening: int) -> str:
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
    assert text.count(opening) == 1, f"{opening} is declared {text.count(opening)} times"
    start = text.index(opening)
    return block(text, text.index("{", start + len(opening) - 1))


def flat(text: str) -> str:
    return " ".join(text.split())


# ------------------------------------------------------------------------------------------------ the keys

def test_a_finds_hooks_gain_a_searchs_return_and_escape_and_the_seven_pass_neither():
    stores = code(STORES)
    hooks = flat(member(stores, "struct FindHooks {"))
    assert hooks == ("let enter: @MainActor () -> Bool var submit: (@MainActor () -> Void)? = nil "
                     "var escape: (@MainActor () -> Bool)? = nil")
    keys = flat(member(stores, "struct FindKeys: ViewModifier {"))
    # Return: the search's own ask first, then the hand-over as every Find's
    assert ".onSubmit { find.submit?() focused.wrappedValue = !find.enter() }" in keys
    # Escape (App Design's Q1, B): words emptied with the cursor kept, else the cursor let go - nil, as before
    assert "Button(action: { if find.escape?() != true { focused.wrappedValue = false } }) {" in keys
    # the seven Finds as they were: none hands either hook
    for name in SEVEN:
        text = flat(code(APP / name))
        for at in [m.start() for m in re.finditer(r"find: FindHooks \{", text)]:
            hook = text[at:at + text[at:].index(" })") + 3]
            assert "submit" not in hook and "escape" not in hook, name
        assert "FindHooks(" not in text, name


def test_the_box_is_a_pages_find_with_escapes_two_steps():
    box = flat(member(code(FIND), "struct MacArtistFindBox: View {"))
    assert "TextField(ArtistFindWords.placeholder," in box and ".findKeys(hooks, focused: focused)" in box
    assert "set: { (typed: String) -> Void in find.type(typed) }" in box
    assert ".accessibilityLabel(ArtistFindWords.label(name))" in box
    assert "if !find.text.isEmpty { Button { find.clear() }" in box and ".accessibilityLabel(SearchWords.clear)" in box
    assert ".frame(width: MacArtistFindDrawn.box)" in box and "static let box: CGFloat = 250" in code(FIND)
    hooks = flat(member(code(MAC), "private var hooks: FindHooks {"))
    # (R4) the albums found first, else the songs, on the row each takes it on; nothing found and the cursor stays
    assert ("guard let table = [Table.found, .songs].first(where: { (table: Table) -> Bool in !ids(table).isEmpty }) "
            "else { return false }") in hooks
    assert "select(table, MacTable.entering(selection(table), in: ids(table))) keysAsked += 1 return true" in hooks
    # (R2) Return asks both halves through its own hook, not a second onSubmit
    assert "submit: { desk.find.submit() }" in hooks and "onSubmit" not in code(FIND)
    assert ("escape: { () -> Bool in guard !desk.find.text.isEmpty else { return false } desk.find.clear() "
            "return true }") in hooks


def test_the_box_stands_before_what_folds_in_all_three_fits():
    mac = flat(code(MAC))
    assert "ViewThatFits(in: .horizontal) { tools(.full) tools(.folded) tools(.tight) }" in mac
    tools = flat(member(code(MAC), "@ViewBuilder private func tools(_ fit: Fit) -> some View {"))
    box = tools.index("if boxShown { MacArtistFindBox(find: desk.find, name: desk.model.name, hooks: hooks, "
                      "focused: $boxHere) }")
    assert tools.index("Spacer(minLength: 0)") < box < tools.index("switch fit {")
    assert tools.count("MacArtistFindBox(") == 1
    # (R5) shown while the page is whole, or it holds words
    assert flat(member(code(MAC), "private var boxShown: Bool {")) == (
        "if case .theirs = standing { return true } return !desk.find.text.isEmpty")


def test_the_switches_are_off_by_one_rule_in_the_toolbar_and_the_more_menu():
    text = code(MAC)
    assert "private var switchesOff: Bool { desk.find.searching }" in flat(text)
    tools = flat(member(text, "@ViewBuilder private func tools(_ fit: Fit) -> some View {"))
    # the toolbar's two: in every fit but the tightest
    assert "if let theirs = desk.theirs, fit != .tight { MacGroove() DWSegmented(" in tools
    assert tools.count(".disabled(switchesOff) .opacity(switchesOff ? DWPalette.off : 1)") == 2
    # (App Design's third fit) beside a side panel the two in the ••• first, then a line, then its own - only where the
    # toolbar would draw them, off by the same rule
    assert ("case .folded, .tight: if desk.offered.any || pinTarget != nil || (fit == .tight && desk.theirs != nil) "
            "{ Menu { if fit == .tight { switchItems } toolItems }") in tools
    items = flat(member(text, "@ViewBuilder private var switchItems: some View {"))
    assert items.startswith("if let theirs = desk.theirs { Group { Picker(ArtistPageFacts.Words.studioLabel,")
    assert "Text(ArtistPageFacts.Words.studioOnly.titled).tag(true) Text(ArtistPageFacts.Words.everything.titled).tag(false)" in items
    assert ".pickerStyle(.inline) Toggle(ArtistPageFacts.Words.singlesAndEPs.titled," in items
    assert items.endswith("} .disabled(switchesOff) Divider() }")
    # the rule read nowhere else: no other `searching` dims anything
    assert flat(text).count(".disabled(switchesOff)") == 3 and flat(text).count("desk.find.searching") == 2


# ------------------------------------------------------------------------------------------------ what it found

def test_what_was_found_stands_in_for_the_page_under_the_band():
    page = flat(member(code(MAC), "@ViewBuilder private var page: some View {"))
    found = page.index("case .theirs where desk.found != nil: if let found = desk.found { foundTables(found) }")
    # the three states first; then the page's own
    assert page.index("case .outOfReach:") < page.index("case .gone:") < page.index("case .failed(") < found
    assert found < page.index("case .theirs: if !desk.line.isEmpty")
    tables = flat(member(code(MAC), "@ViewBuilder private func foundTables(_ found: ArtistFound) -> some View {"))
    order = [tables.index(part) for part in (
        "if found.onlyHeld { quiet(ArtistFindWords.onlyHeld(personal: desk.personal)) }",
        "sectionHead(TitleCase.named(words) { ArtistFindWords.albumsFor($0) }, asIs: true) { EmptyView() }",
        "MacColumnList(columns: Self.columns, rows: found.rows, controls: [Self.buttonsColumn],",
        "ArtistFindAlbumsFoot(foot: found.foot, font: Typeface.Mac.text(.base), again: desk.findAgain)",
        "sectionHead(TitleCase.named(words) { ArtistFindWords.songsFor($0) }, asIs: true) { EmptyView() }",
        "MacArtistFoundSongs(find: desk.find, found: found, table: songs, flow: flow(.songs))",
        "quiet(ArtistFindWords.macQuiet(known: desk.mbid != nil))")]
    assert order == sorted(order)
    # (Q5) the discography's own key, so its widths and hidden columns are shared; no order of its own
    call = tables[tables.index("MacColumnList("):tables.index("cell(row, column)")]
    assert 'flow: flow(.found), key: "artist.discography", hideable: true, selected: $selectedFound,' in call
    assert "sort:" not in call and "rightClick(row)" in call and "voice(row)" in call
    # the headings' typed words as typed: titled around them (TitleCase.named), drawn as given
    assert "Text(asIs ? words : words.titled)" in flat(code(MAC))
    assert flat(code(MAC)).count("asIs: true") == 2


def test_the_desk_hands_the_mac_the_phones_own_search():
    view = flat(code(VIEW))
    # the Mac's search is drawn now: the page as it stands seen on both devices
    assert ".modifier(ArtistFindHooks(find: find, context: findContext," in view
    assert ("find: find, found: find.searching ? found(albums: albums, online: online, personal: personal) : nil, "
            "findAgain: { findAgain() })") in view
    desk = flat(member(code(VIEW), "struct ArtistDesk {"))
    assert desk.endswith("let find: ArtistFindModel let found: ArtistFound? let findAgain: () -> Void")
    # the phone's drawing reads the same `found`, worked out in one place
    results = flat(member(code(VIEW), "private func findResults(albums: [Album], online: Bool, personal: Bool) -> some View {"))
    assert results.startswith("let found = self.found(albums: albums, online: online, personal: personal) let rows = found.rows")
    assert view.count("find.found(ArtistJoin.rows(") == 1 and view.count("find.reading(") == 1


def test_the_songs_are_searchs_own_rows_their_album_in_the_kind_slot():
    songs = code(FIND)
    table = flat(member(songs, "struct MacArtistFoundSongs: View {"))
    assert "static let columns: [SearchTable.Column] = [.name, .kind, .year, .place, .actions]" in table
    # a header fixed as drawn: nothing kept, dragged, hidden or sorted
    assert "controls: [Self.columns.count - 1], key: nil, hideable: false, sort: nil," in table
    for number in ("album: Double = 260", "year: Double = 64", "place: Double = 250", "buttons: Double = 150"):
        assert f"static let {number}" in songs
    assert "case .kind: return MacListColumn(title: ArtistPageFacts.Words.album, width: .fixed(MacArtistFindDrawn.album)," in table
    # Search's rows, through the find's doors and the page's table, in Search's desk
    assert ("SearchRowView(row: line.row, marks: found.marks, top: false) .padding(.horizontal, SearchLook.side) "
            ".environment(\\.searchTable, desk) .environment(\\.macSearchColumns, layout) .environment(table) "
            ".environment(find.doors)") in table
    assert "AnyView(MacSearchTableRow(row: Self.album(row, albums[row.id])))" in table
    assert "let albums = ArtistFind.songAlbums(rows, found.marks)" in table
    assert "ArtistFindSongsFoot(find: find, reading: found.reading, personal: found.marks.personal," in table


def test_voiceover_reads_the_album_as_the_album_and_never_the_artist():
    # (App Design's Q4 condition) the album's words ride in the Kind slot alone: the Artist cell - which a cover's
    # viewer names its artist from (MacSearchTableRow's coverArtist) - is Search's, and what VoiceOver reads is the row's
    # own line, made by Search, untouched
    album = flat(member(code(FIND), "static func album(_ row: SearchTableRow, _ album: String?) -> SearchTableRow {"))
    assert "cells: SearchTable.Cells(kind: album, artist: made.artist, year: made.year, place: made.place," in album
    assert album.count("artist:") == 1 and "spoken: row.spoken," in album
    assert re.search(r"artist:\s*album", code(FIND)) is None and "cells.artist" not in code(FIND)
    row = flat(member(code(SEARCH_PAGE), "struct MacSearchRow<Name: View>: View {"))
    assert ".accessibilityElement(children: .ignore) .accessibilityLabel(spoken)" in row
    assert "return row.cells.artist" in flat(code(SEARCH_PAGE))


def test_the_status_says_what_was_found_instead():
    mac = flat(code(MAC))
    assert (".macStatus(MacStatusItems.Items(leading: desk.found.map { (found: ArtistFound) -> [String] in "
            "ArtistFind.macStatus(found.rows, songs: found.reading.rows.count, mine: found.reading.mine, "
            "personal: desk.personal) } ?? ArtistPageFacts.status(counts, songs: desk.songs) + unseenOrder))") in mac


def test_the_two_found_tables_take_the_keys_as_the_pages_lists():
    mac = flat(code(MAC))
    assert "private enum Table: String { case top, discography, most, found, songs }" in mac
    assert ".onChange(of: selectedFound) { (_: String?, now: String?) -> Void in bring(.found, now, proxy) }" in mac
    assert ".onChange(of: songs.selected) { (_: String?, now: String?) -> Void in bring(.songs, now, proxy) }" in mac
    # the songs' rows are Search's, lit by the page's MacSearchTable: as Search's table (U6c-2), its light lets go
    # wherever the page moves them itself - rows coming, going or moving, and a row brought into view (keys, Row Size)
    assert (".onChange(of: ids(.songs)) { (_: [String], now: [String]) -> Void in songs.pointer.clear() "
            "keep(.songs, in: now) }") in mac
    assert ("guard let id else { return } if table == .songs { songs.pointer.clear() } "
            "proxy.scrollTo(MacListFlow.key(table.rawValue, id))") in flat(member(code(MAC), "private func bring("))
    assert mac.count("pointer.clear()") == 2
    assert ".onChange(of: songs.clicks) { (_: Int, _: Int) -> Void in flow(.songs).clicked() }" in mac
    assert ".onChange(of: keysAsked) { (_: Int, _: Int) -> Void in keysHere = true }" in mac
    assert "case .songs: return ArtistFind.songLines(desk.found?.reading.rows ?? [])" in mac
    assert "case .songs: songs.open(id)" in mac
    # a song's line keyed in the page's scroll view as the lists' rows are, so `bring` finds it
    assert "var id: String { flow.key(SearchTable.lineID(row, top: false)) }" in flat(code(FIND))
    # nothing awaited in any tap: no task, no await, in the Mac's search
    for text in (code(FIND), member(code(MAC), "private var hooks: FindHooks {"),
                 member(code(MAC), "@ViewBuilder private var switchItems: some View {")):
        assert "await" not in text and "Task" not in text


def test_musicbrainzs_artist_page_takes_command_f_through_a_page_of_its_own():
    # (App Design's Q2 (b)) MBArtistView's box: ⌘F through MacRefresh, A4a's Return and Escape untouched
    box = flat(member(code(PARTS), "struct ArtistFindBox: View {"))
    assert ".modifier(ArtistFindCommandF(focused: focused))" in box
    assert ".onSubmit { find.submit() focused.wrappedValue = false }" in box and "findKeys" not in box
    command = flat(member(code(PARTS), "private struct ArtistFindCommandF: ViewModifier {"))
    assert "page.find = { () -> Void in focused.wrappedValue = true Platform.selectAllSoon() } page.level = level" in command
    assert ".onAppear { if Platform.mac { MacRefresh.shared.appeared(page) } } .onDisappear { MacRefresh.shared.went(page) }" in command


def test_the_songs_foot_moved_whole_and_the_phone_draws_it_as_before():
    parts = code(PARTS)
    songs = flat(member(parts, "struct ArtistFindSongs: View {"))
    assert "ArtistFindSongsFoot(find: find, reading: reading, personal: marks.personal, font: font)" in songs
    assert "foot(" not in songs.replace("ArtistFindSongsFoot(", "")
    foot = flat(member(parts, "struct ArtistFindSongsFoot: View {"))
    assert ("let words = find.words if let error = reading.yoursFailed { ArtistFindTrouble(note: ErrorNote(error, "
            "retry: true)) { find.askYours(words, again: true) } } foot(words)") in foot
    assert "ShelfNote(ArtistFindWords.noSongs(words, known: known, personal: personal))" in foot
