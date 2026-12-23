"""
The app's second speed slice, Speed B - what's redrawn (notes/ios.md "Speed B: what's redrawn (4 Dec)";
~/Desktop/Code/deadwax-plans/speed-app.md, its "Speed B: App Design's word (4 Dec)"). Read from the Swift source, as
the other ios tests read theirs: the app's wiring of each fix. Core's rules for them are Swift Testing's
(MacTableLayoutTests, MacDockKeptTests).
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
COLUMN_LIST = APP / "Mac" / "Components" / "MacColumnList.swift"
PANELS = APP / "Player" / "MacPanels.swift"
#? (Mac Sources on the page, S3) where the dock's Sources tab (MacSourcesTab) went: the Get on its page, the album's and
#? Requests'
GET_SOURCES = APP / "Mac" / "Search" / "MacGetSources.swift"
REQUESTS = APP / "Mac" / "Requests" / "MacRequestsPage.swift"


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
            "line(row, striped: layout.striped(placed.at), fit: fit) .modifier(menu(row)) .id(row.id) } } }") in box
    # the keys through the layout's rows, the selection kept among them as they change (MacTable.kept), as before
    #? (U6c-1, App Design's answer 10) the pointer's light let go first as they change - MacHover's own write, made
    #? only while a row is lit: nothing of the layout's
    assert flat(".listKeys { (key: ListKey) -> KeyPress.Result in pressed(key, ids: layout.ids) } "
                ".onChange(of: layout.ids) { (_: [String], now: [String]) -> Void in pointer.clear() "
                "let kept = MacTable.kept(selected, in: now) if kept != selected { selected = kept } }") in box
    flowing = flat(member(columns, "@ViewBuilder private func flowing(_ flow: MacListFlow) -> some View {"))
    assert flowing == flat("""
        let layout = built.layouts.layout(rows, lines: lines)
        let fit = self.fit(flow.width)
        let keyed = built.keyed(layout, flow: flow)
        header(fit)
            .modifier(MacColumnsShowing(front: front, line: "\\(flow.name)^", level: level, on: offersHiding))
        ForEach(keyed) { (entry: MacListFlow.Keyed) in
            switch entry.item {
            case .group(let title):
                heading(title)
                    .modifier(MacColumnsShowing(front: front, line: entry.id, level: level, on: offersHiding))
            case .row(let id):
                if let row = layout.row(id, in: rows) {
                    line(row, striped: layout.striped(entry.at), fit: fit)
                        .modifier(menu(row))
                        .modifier(MacColumnsShowing(front: front, line: entry.id, level: level, on: offersHiding))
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


def test_typing_letting_go_and_a_finds_hand_over_make_no_layout():
    # (U6a - notes/ios.md "The Mac's keys and selection (U6a)") a word typed, Escape or the ground letting the selection
    # go, and a Find handing the list its keyboard each move the selection alone: the box makes its layout once, as
    # before, and none of them makes another or maps the rows anew - each reads the layout the box made, its rows read
    # by id as a line's are
    columns = code(COLUMN_LIST)
    assert columns.count("built.layouts.layout(") == 3, "the box's, a section's and a header click's (U5a), as before"
    box = flat(member(columns, "@ViewBuilder private var box: some View {"))
    assert (".typeSelects { (characters: String, held: MacMenu.Modifiers) -> KeyPress.Result in "
            "typed(characters, held: held, in: layout) }") in box
    assert ".onChange(of: focusAsked) { (_: Int, _: Int) -> Void in entered(layout.ids) }" in box
    # (Mac Sources on the page, S2) its hold on Escape only while it shows: a list kept hidden under another tab (the
    # album page's sources under Tracklist) holds none - one outside any DockLayer reads `dockTabShown` true, as before
    assert ".macLetsGo(letsGo, holding: selected != nil && tabShown) { selected = nil }" in box
    assert ".background { if letsGo { MacListGround { groundClicked() } } }" in box
    for opening in ("private func typed(_ characters: String, held: MacMenu.Modifiers, in layout: MacTable.Layout) "
                    "-> KeyPress.Result {", "private func entered(_ ids: [String]) {", "private func groundClicked() {"):
        part = flat(member(columns, opening))
        for made in ("layouts.layout(", "MacTable.Layout(", "MacTable.stripes(", "MacTable.rows(", "rows.map",
                     "Dictionary(", "lines"):
            assert made not in part, (opening, made)
    assert flat(member(columns, "private func typed(_ characters: String, held: MacMenu.Modifiers, in layout: "
                                "MacTable.Layout) -> KeyPress.Result {")) == flat("""
        guard let named, let typed = word.typed(characters, held: held) else { return .ignored }
        let names = layout.ids.map { (id: String) -> String in layout.row(id, in: rows).map(named) ?? "" }
        if case .moved(let now) = MacListKeys.typed(typed, in: layout.ids, names: names) { selected = now }
        return .handled""")
    # the word typed so far is held in a class the body never reads: a keystroke redraws nothing but the selection
    assert "@State private var word = MacTypedWord()" in columns
    assert "final class MacTypedWord {" in columns and "word." not in box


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
    line = flat(member(columns, "private func line(_ row: Row, striped: Bool, fit: MacColumnFit) -> some View {"))
    #? (U6c-1, answer 2) the height a list's own where it asks one (Requests'), Row Size's otherwise - read live as
    #? before, never from the layout; (answers 7 and 9) the note under the cells and the dimming read from the row now
    for live in ("let filled = ticks.map { (page: MacListTicks<Row>) -> Bool in page.ticked(row) } ?? on",
                 ".frame(height: CGFloat(rowHeight ?? rowSize.rowHeight))", "cell(row, index)",
                 ".modifier(MacRowBelow(asked: below != nil, view: below?(row, filled), width: fit.span))",
                 ".modifier(MacRowDims(dims: dimmed?(row)))",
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
    line = flat(member(columns, "private func line(_ row: Row, striped: Bool, fit: MacColumnFit) -> some View {"))
    assert (".onTapGesture { click(MacTable.clicked(row.id, count: 1), row: row) } .simultaneousGesture(SpatialTapGesture"
            "(count: 2).onEnded { (tap: SpatialTapGesture.Value) -> Void in "
            #? (F4c) nor under the cells, on a list whose rows hold a button there (Needs a look's Find Another Copy)
            "if buttonsBelow, tap.location.y > CGFloat(rowHeight ?? rowSize.rowHeight) { return } "
            "guard MacTable.opens(at: Double(tap.location.x)"
            ", widths: fit.widths, controls: fit.controls) else { return } click(MacTable.clicked(row.id, count: 2), "
            "row: row) })"
            ) in line


# ---------------------------------------------------------------------------- fix 8: the side panel keeps its tabs


def panel_code() -> str:
    panels = code(PANELS)
    return panels[panels.index("struct MacPanel: View {"):panels.index("private struct DockEscapeKey: View {")]


def test_the_side_panel_keeps_lyrics_and_info_under_the_tab_showing():
    panel = panel_code()
    body = flat(member(panel, "var body: some View {"))
    # the kept tabs are the panel's own state - let go with the panel - and Core's rule says which are drawn
    assert "@State private var kept = MacDock.Kept()" in panel
    assert body.startswith("let moment = MacDock.Kept.Moment(showing: tab, about: about) VStack(spacing: 0) {"), body[:90]
    # every tab drawn is a layer of its own, identified by its tab: the one showing, and those kept under it
    assert ("ZStack { ForEach(kept.drawn(moment), id: \\.self) { (each: MacDock.Tab) in layer(each) "
            ".frame(maxWidth: .infinity, maxHeight: .infinity) .modifier(DockLayer(shown: each == tab)) } } "
            ".frame(maxWidth: .infinity, maxHeight: .infinity)") in body
    # a tab switched, a song changed, a row selected, a search answered: Core's rule, with a field's cursor heard
    assert (".onChange(of: moment, initial: true) { (was: MacDock.Kept.Moment, now: MacDock.Kept.Moment) -> Void in "
            "kept.moved(from: was, to: now, typing: TextEditing.shared.typing) }") in body
    # nothing drawn but through a layer: each tab's page made in one place, once - ((Mac Sources on the page, S3)
    # Sources no tab now: its Get on its page, kept under Tracklist or Downloads by the same DockLayer)
    for page in ("UpNextScreen()", "LyricsPanel()", "DockInfo()", "DockEQ()"):
        assert code(PANELS).count(page) == 1, page
        assert page in member(panel, "@ViewBuilder private func page(_ tab: MacDock.Tab) -> some View {"), page
    assert "MacSourcesTab" not in code(PANELS)
    # a kept tab is never seen, clicked, focused, keyed or read by VoiceOver, and knows it is hidden
    # ((Mac Sources on the page, S1) no longer private: the album page's Tracklist and Sources are layered by it too)
    layer = flat(member(code(PANELS), "struct DockLayer: ViewModifier {"))
    assert layer == flat("""
        let shown: Bool

        func body(content: Content) -> some View {
            content
                .opacity(shown ? 1 : 0)
                .allowsHitTesting(shown)
                .disabled(!shown)
                .accessibilityHidden(!shown)
                .zIndex(shown ? 1 : 0)
                .environment(\\.dockTabShown, shown)
        }"""), layer
    assert "@Entry var dockTabShown = true" in code(PANELS)


def test_a_kept_info_is_never_the_last_songs():
    """App Design's (4 Dec): a kept tab gets no onAppear and no .task(id:) on a switch back, so a kept Info would show
    the last song's Info if it were kept across the song changing. Info is kept only while it is about the very song
    (or row) it showed - the subject DockInfo draws, by its id - so the song changing while it is hidden lets it go, and
    it is made afresh, asking as it always did, when it shows again (MacDockKeptTests.aKeptInfoIsNeverTheLastSongs)."""
    panels = code(PANELS)
    panel = panel_code()
    about = flat(member(panel, "private var about: [MacDock.Tab: String] {"))
    assert about == flat("""
        var about: [MacDock.Tab: String] = [.lyrics: MacDock.About.lyrics(song: player.current?.track.id)]
        about[.info] = infoAbout
        return about""")
    # ((S3) Sources' key gone with its tab: its Get kept on its page while the Get is open, whichever tab shows)
    info = flat(member(panel, "private var infoAbout: String? {"))
    # the very subject DockInfo draws, by the same rule and the same reads
    subject = ("MacDock.infoSubject(selected: selected.map(Self.kind), playing: player.current != nil, "
               "selectedSong: selected.flatMap(Self.song)?.id, playingSong: player.current?.track.id)")
    assert subject in flat(member(panels, "private struct DockInfo: View {"))
    assert subject.replace("Self.", "DockInfo.") in info
    # about the song playing unless a row is: its id, its album's writes - the selection's own otherwise
    assert info.startswith("let selected = selection?.subject")
    assert "var id = player.current?.track.id var album = player.current?.track.albumId" in info
    assert ("if case .selected = subject, let selected { switch selected { case .album(let route): id = route.id "
            "album = route.id case .artist(let route): id = route.id album = nil case .song(let song): id = song.id "
            "album = song.album.id } }") in info
    assert ("let written = (album.flatMap { (each: String) -> Int? in navigation.albumWrites[each] } ?? 0) "
            "+ navigation.managingWrites") in info
    assert info.endswith("return MacDock.About.info(subject, id: id, person: server.person, online: reachability.online, "
                         "written: written)")
    # what Info's pages ask by is in that key - another person, deadwax back, the song, the album written - so a hidden
    # Info never asks unseen; an ask by anything else would need it added (these are every ask the three pages make)
    info_view = (APP / "Info" / "InfoView.swift").read_text(encoding="utf-8")
    #   (the last is Debug's second hand, and Album info's `tabShown` its download progress - neither asks deadwax)
    assert re.findall(r"\.task\(id: ([^)]*\)?[^{]*)\{", info_view) == [
        "shown?.track.id) ", '"\\(server.person)|\\(shown?.track.id ?? "")|\\(reachability.online)|\\(creditsWrites)") ',
        "rawAsk(tab)) ", '"\\(tab)|\\(tabShown)") ']
    album_info = (APP / "Album" / "AlbumInfoView.swift").read_text(encoding="utf-8")
    assert re.findall(r"\.task\(id: (\w+)\)", album_info) == ["askKey", "tabShown"]
    assert 'reachability.online ? "\\(server.person)|\\(album.id)" : nil' in album_info
    artist = flat(member(panels, "private struct DockArtistInfo: View {"))
    assert '.task(id: "\\(page)|\\(question.token)|\\(reachability.online)")' in artist
    assert 'private var page: String { "dock|\\(artist.id)" }' in artist


def test_kept_lyrics_are_off_while_hidden_and_follow_the_song():
    lyrics = code(PANELS)
    lyrics = lyrics[lyrics.index("struct LyricsPanel: View {"):]
    assert "@Environment(\\.dockTabShown) private var tabShown" in lyrics
    body = flat(member(lyrics, "var body: some View {"))
    # on as it shows - made, or shown again without being made - off as it hides or goes; never Now Playing's lyrics
    # turned off by a hidden tab let go
    assert body.endswith(".onAppear { guard tabShown else { return } lyrics.showing = true lyrics.opened() } "
                         ".onChange(of: tabShown) { (_: Bool, now: Bool) -> Void in lyrics.showing = now "
                         "if now { lyrics.opened() } } .onDisappear { if tabShown { lyrics.showing = false } }"), body[-300:]
    # `covered` while hidden: LyricsView draws no LitClock then, so the player's clock isn't read (the review's finding 1,
    # test_a_hidden_lyrics_reads_no_clock_and_lights_the_sung_line_as_it_shows)
    assert "LyricsView(lyrics: shown, covered: !tabShown, docked: true)" in lyrics
    # the model follows the song playing whether the lyrics show or not: what a kept Lyrics shows again is the song's
    model = (APP / "Models" / "LyricsModel.swift").read_text(encoding="utf-8")
    assert "if self.player.current?.track.id != self.song { self.refresh() }" in model


def test_a_kept_sources_holds_nothing_and_ends_nothing_while_hidden():
    panels = code(PANELS)
    holds = flat(member(panels, "private struct DockHoldsEscape: ViewModifier {"))
    assert "@Environment(\\.dockTabShown) private var shown" in holds
    assert ("let holding = held && shown content .onAppear { holds?.hold(holder, holding) } "
            ".onChange(of: holding) { (_: Bool, now: Bool) -> Void in holds?.hold(holder, now) } "
            ".onDisappear { holds?.hold(holder, false) }") in holds
    # (Mac Sources on the page, S3) the dock's Sources tab gone, with its `sourcesAbout` key and its end of the Get as
    # the panel was put away: the Get on its page (the album's, Requests') holds no Escape and ends nothing, hidden or
    # shown - its end is AppNavigation's (getMoved, sourcesQueued, a new Get) - and the page is never let go for its
    # search moving on, so nothing hidden needs a key to be let go by: what it says is held back while hidden below
    for path in (GET_SOURCES, REQUESTS):
        text = flat(code(path))
        assert "endSources" not in text and "dockHoldsEscape" not in text and ".onDisappear" not in text, path.name
    assert not (APP / "Mac" / "Search" / "MacSourcesTab.swift").exists()
    assert "sourcesAbout" not in code(PANELS) and "About.sources" not in code(CORE / "MacDockKept.swift")
    # what its page says or does as the search changes ... which are these three: the floor's word, VoiceOver's announcement and deadwax back - any other would need adding
    # ((Mac Sources on the page, S2's review) and `tabShown`, which needs none: it is the tab's own hiding, not the
    # search changing, and it only lets Search Again's cursor go - nothing said, nothing asked)
    # ((F4c) and `model.landed`, another answer landing, which needs none: it only takes away why the last press of a Get
    # in a search for another copy couldn't be asked - nothing said, nothing asked)
    page = (APP / "Get" / "SourcesSheet.swift").read_text(encoding="utf-8")
    assert re.findall(r"\.onChange\(of: ([^)]+?)\)? \{", page) == [
        "settings.settings?.floor", "announcement", "tabShown", "online", "model.landed"]
    assert ".onChange(of: model.landed) { (_: Int, _: Int) -> Void in notAsked = nil }" in flat(page)
    assert (".onChange(of: tabShown) { (_: Bool, shown: Bool) -> Void in if !shown { againFocused = false } }"
            in flat(page))


# ---------------------------------------------------------------------------- fix 8 after review: a hidden tab's work
#
# Speed B's review (4 Dec) found a page kept hidden still at work: the lyrics redrawn at each new line, Info's Debug
# ticking and Album info following a download, Sources speaking. Each stands while hidden by reading `dockTabShown` (or
# LyricsView's `docked` and `covered`), whose values everywhere but a hidden tab of the Mac's panel make it the code it
# was - the phone's path each file's own test below pins.

LYRICS_VIEW = APP / "Player" / "LyricsView.swift"
INFO_VIEW = APP / "Info" / "InfoView.swift"
ALBUM_INFO = APP / "Album" / "AlbumInfoView.swift"
SOURCES_PAGE = APP / "Get" / "SourcesSheet.swift"

# the lines' clock as it was at 249d70f3, and still is wherever it is drawn
CLOCK = """
    TimelineView(.animation(minimumInterval: 0.1, paused: !runs)) { context in
        LitClock(lines: lines, synced: synced, moment: context.date) { lit = $0 }
    }
    .accessibilityHidden(true)"""


def swift_files() -> dict[str, str]:
    return {str(path.relative_to(APP)): code(path) for path in sorted(APP.rglob("*.swift"))}


def lyrics_view() -> str:
    text = code(LYRICS_VIEW)
    return text[text.index("struct LyricsView: View {"):text.index("private enum DockLyricsLook {")]


def test_only_a_tab_the_side_panel_keeps_hidden_is_told_so():
    """Every guard below reads `dockTabShown`, true unless MacPanel's DockLayer says otherwise - and DockLayer is drawn
    only in the Mac's side panel and (Mac Sources on the page, S1) the Mac's album page you don't have, its Tracklist
    and its Get's sources - so on the phone, in a sheet and in the tab showing each guard is the old code."""
    files = swift_files()
    assert "@Entry var dockTabShown = true" in files["Player/MacPanels.swift"]
    told = {name: text.count(".environment(\\.dockTabShown,") for name, text in files.items()}
    assert {name: count for name, count in told.items() if count} == {"Player/MacPanels.swift": 1}
    assert ".environment(\\.dockTabShown, shown)" in member(files["Player/MacPanels.swift"],
                                                           "struct DockLayer: ViewModifier {")
    assert files["Player/MacPanels.swift"].count(".modifier(DockLayer(") == 1
    #? ((Mac Sources on the page, S3) and Requests' Downloads and Sources while your own search is open - (slice B's
    #? review) and its toolbar's groove, filter (or its pop-up) and Clear Done hidden while Sources shows, kept in the row
    #? so its fit never changes: none of the four reads `dockTabShown`, so each guard below stays the old code there)
    assert {name: text.count(".modifier(DockLayer(") for name, text in files.items() if ".modifier(DockLayer(" in text} == {
        "Player/MacPanels.swift": 1, "Mac/Search/MacGetPage.swift": 2, "Mac/Requests/MacRequestsPage.swift": 6}
    assert "struct MacPanel: View {" in files["Player/MacPanels.swift"]
    readers = sorted(name for name, text in files.items() if "@Environment(\\.dockTabShown)" in text)
    # (S2) and MacColumnList: a list kept hidden holds no Escape (the album page's sources under Tracklist)
    # ((S3) MacSourcesTab, which read it to end its Get as the panel went, gone)
    assert readers == ["Album/AlbumInfoView.swift", "Get/SourcesSheet.swift", "Info/InfoView.swift",
                       "Mac/Components/MacColumnList.swift", "Player/MacPanels.swift"], readers


def test_a_hidden_lyrics_reads_no_clock_and_lights_the_sung_line_as_it_shows():
    """Finding 1: hidden, a new sung line changes nothing drawn and calls no scrollTo; shown again, the line being sung is
    lit and followed into view (check 893). The chain, link by link: where the song is reaches the lyrics only through
    LitClock; LitClock is drawn only where the lines can be seen; `lit` changes only by LitClock, the opening and a tap;
    the fade is on `lit`; the only scroll for a new line is the lit line's onChange."""
    view = lyrics_view()
    body = flat(member(view, "var body: some View {"))
    # LitClock drawn only where the lines can be seen: never in the dock with its tab kept hidden
    assert f".background {{ if !(docked && covered) {{ {flat(CLOCK)} }} }}" in body
    assert code(LYRICS_VIEW).count("LitClock(lines:") == 1
    # where the song is reaches the lyrics' own view by no other way: its position never read there, its clock read once,
    # as the lines open (the view's own onAppear - a kept view's comes once, not at a tab's switch)
    assert "player.position" not in view
    assert view.count("player.clock()") == 1
    assert (".onAppear { hold = LyricsHold() lit = synced ? Lyrics.litAt(lines, at: player.clock()) : .unlit "
            "DispatchQueue.main.async { follow(proxy, smooth: false) placed = true } }") in body
    # what is lit changes by LitClock, the opening and a tap alone (a hidden layer takes no tap: DockLayer)
    assert re.findall(r"[^\n]*(?<![\w.])lit = [^\n]*", view) == [
        "    @State private var lit = Lit.unlit",
        "                        LitClock(lines: lines, synced: synced, moment: context.date) { lit = $0 }",
        "                lit = synced ? Lyrics.litAt(lines, at: player.clock()) : .unlit",
        "        lit = Lyrics.litAt(lines, at: time)",
    ]
    assert "lit = Lyrics.litAt(lines, at: time)" in flat(member(view, "private func playFrom(_ index: Int, proxy: ScrollViewProxy) {"))
    # the fade follows `lit`, and a new lit line is the one thing that scrolls to it as the song moves
    assert ".animation(.easeOut(duration: 0.14), value: lit)" in body
    assert (".onChange(of: lit.range?.first) { guard hold.follows(now: Self.nowMs(), playing: player.isPlaying) "
            "else { return } hold.follow() follow(proxy, smooth: placed) }") in body
    follow = member(view, "private func follow(_ proxy: ScrollViewProxy, smooth: Bool) {")
    assert view.count("proxy.scrollTo(") == follow.count("proxy.scrollTo(") == 2
    # LitClock as it was: the player's clock is all it reads to light a line, and appearing - the tab shown again - it
    # lights the line being sung at once; the next song's ask as the position moves (off while hidden: LyricsPanel)
    assert flat(member(code(LYRICS_VIEW), "private struct LitClock: View {")) == flat("""
        let lines: [LyricLine]
        let synced: Bool
        let moment: Date
        let changed: (Lit) -> Void

        @Environment(PlayerModel.self) private var player
        @Environment(LyricsModel.self) private var model

        var body: some View {
            let now = synced ? Lyrics.litAt(lines, at: player.clock()) : Lit.unlit
            Color.clear
                .onAppear { changed(now) }
                .onChange(of: now) { _, new in changed(new) }
                .onChange(of: player.position) { model.ahead() }
        }""")
    # the dock's lyrics are `covered` exactly while their tab is hidden
    panels = code(PANELS)
    assert "LyricsView(lyrics: shown, covered: !tabShown, docked: true)" in member(panels, "struct LyricsPanel: View {")


def test_the_phones_lyrics_clock_is_as_it_was():
    """The phone's lyrics (and any LyricsView not in the dock) are never `docked`, so `!(docked && covered)` is true and
    the clock is drawn as it was - covered there by Up Next or Info, only its timeline stands (`runs`)."""
    files = swift_files()
    made = {name: re.findall(r"LyricsView\(lyrics:[^\n]*", text) for name, text in files.items()}
    made = {name: lines for name, lines in made.items() if lines}
    assert all("docked:" not in line for name, lines in made.items() for line in lines
               if name != "Player/MacPanels.swift"), made
    assert made["Player/MacPanels.swift"] == ["LyricsView(lyrics: shown, covered: !tabShown, docked: true)"]
    assert made["Player/NowPlayingView.swift"] == ["LyricsView(lyrics: shown, covered: sheetUp)"]
    view = lyrics_view()
    assert "init(lyrics: SongLyrics, covered: Bool, docked: Bool = false) {" in view
    assert re.findall(r"[\w.]*docked = [^\n]*", view) == ["self.docked = docked"]
    # with `docked` false the guard is true whatever `covered` is: the clock, the very lines it was
    assert f"if !(docked && covered) {{ {flat(CLOCK)} }}" in flat(member(view, "var body: some View {"))
    assert ("synced && Lyrics.clockRuns(shows: true, playing: player.isPlaying, covered: covered, "
            "visible: scenePhase == .active)") in view


def test_a_hidden_info_stops_its_debug_second_hand_and_its_download_progress():
    """Finding 2: Info's Debug ticks, and Album info follows a download, only while they can be seen - stopped while the
    panel keeps Info hidden and started again as it shows. Album info's progress is right as it shows: followProgress
    reads the session at once, before its first wait - not a quarter-second poll later."""
    info = code(INFO_VIEW)
    assert "@Environment(\\.dockTabShown) private var tabShown" in info
    assert info.count("ticking(") == 2
    assert '.task(id: "\\(tab)|\\(tabShown)") { await ticking(tab, shown: tabShown) }' in info
    assert flat(member(info, "private func ticking(_ tab: InfoTab, shown: Bool) async {")) == flat("""
        guard tab == .debug, shown else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { return }
            tick &+= 1
        }""")
    album = code(ALBUM_INFO)
    assert "@Environment(\\.dockTabShown) private var tabShown" in album
    assert album.count("followProgress()") == 1
    assert ".task(id: tabShown) { guard tabShown else { return } await downloads.followProgress() }" in flat(album)
    # shown again: the session read at once - the loop's first step is a read, its wait after it
    downloads = flat(member(code(APP / "Downloads" / "DownloadModel.swift"), "func followProgress() async {"))
    assert downloads.endswith("while !Task.isCancelled { await readProgress() try? await Task.sleep(nanoseconds: "
                              "250_000_000) }"), downloads


def test_the_phones_info_debug_second_hand_is_as_it_was():
    """On the phone `tabShown` is always true: Debug's task is started again exactly as `tab` changes, and ticks while
    Debug is chosen - the guard `tab == .debug` it was."""
    info = code(INFO_VIEW)
    assert info.count("tabShown") == 3  # the property, and the task's id and its argument
    assert re.search(r"guard tab == \.debug, shown else \{ return \}", info)


def test_the_phones_album_info_follows_progress_as_it_was():
    """On the phone `tabShown` is always true: the task's id never changes, so it runs once from the page's appearing
    to its going - as `.task { await downloads.followProgress() }` did."""
    album = code(ALBUM_INFO)
    assert album.count("tabShown") == 3  # the property, the task's id and its guard
    assert re.findall(r"\.task(?:\(id: (\w+)\))? \{", album) == ["askKey", "tabShown"]


def test_a_hidden_sources_says_nothing_to_voiceover():
    """Finding 3: nothing is announced from a page the panel keeps hidden - neither an outcome landing (Add's answer
    after a tab switch: the box become "Already in your library") nor deadwax going. What changed while hidden is
    dropped, not said as Sources shows again: `announcement`'s onChange fires on a change alone."""
    page = code(SOURCES_PAGE)
    assert "@Environment(\\.dockTabShown) private var tabShown" in page
    #? (F4c) the third answers a press of Get and Replace, which no hidden page has
    assert page.count("Notice.announce(") == 3
    assert "notAsked = why Notice.announce(why.said)" in flat(member(page, "private func replaceCopy() {"))
    body = flat(member(page[page.index("struct SourcesPage: View {"):page.index("struct SourcesSheet: View {")],
                       "var body: some View {"))
    assert ".onChange(of: announcement) { _, said in if !said.isEmpty, tabShown { Notice.announce(said) } }" in body
    assert ".onChange(of: online) { _, back in notAsked = nil guard back else { if tabShown { Notice.announce(StoreLine.offline) } return }" in body
    # dropped, not kept for later: nothing else hears the tab showing again. ((Mac Sources on the page, S2's review) the
    # fourth hears it hiding alone - Search Again's cursor let go - and says nothing)
    assert page.count("tabShown") == 4
    assert "if !shown { againFocused = false }" in flat(page)


def test_the_phones_sources_speaks_as_it_was():
    """On the phone - and in a Get's sheet on the Mac - `tabShown` is always true: each outcome is said as it lands,
    and deadwax going is said, as before."""
    page = code(SOURCES_PAGE)
    assert re.findall(r"Notice\.announce\(([^)]*)\)", page) == ["said", "StoreLine.offline", "why.said"]
    assert "if !said.isEmpty, tabShown { Notice.announce(said) }" in flat(page)
    assert "if tabShown { Notice.announce(StoreLine.offline) } return" in flat(page)


# ---------------------------------------------------------------------------- fix 9: the owned-albums index off main


def test_the_owned_albums_index_is_built_off_the_main_actor_and_swapped_in_whole():
    search = code(APP / "Models" / "SearchModel.swift")
    asked = flat(member(search, "private func askOwned() {"))
    assert asked == flat("""
        guard !askingOwned, let client = server.client else { return }
        askingOwned = true
        let epoch = self.epoch
        let tag = ownedTag
        Task { [weak self] in
            let fetched = try? await client.owned(ifNoneMatch: tag)
            guard let self, epoch == self.epoch else { return }
            var built: OwnedIndex?
            if case .fresh(let answer, _)? = fetched {
                let held = self.owned
                built = await Task.detached(priority: .userInitiated) { () -> OwnedIndex? in
                    answer == held ? nil : OwnedIndex(answer.albums)
                }.value
                guard epoch == self.epoch else { return }
            }
            self.askingOwned = false
            defer { self.ownedAnswers += 1 }
            guard case .fresh(let answer, let etag)? = fetched else { return }
            self.ownedTag = etag
            if let built {
                self.owned = answer
                self.ownedIndex = built
                self.ownedVersion += 1
                self.state.ownedArtists = answer.artists
            }
        }"""), asked
    # the index made in one place - the detached task - and nowhere on the main actor
    assert search.count("OwnedIndex(") == 1 and search.count("Task.detached") == 1
    # the person changing lets the ask go: a late build for them never lands (the epoch), and the next ask may start
    reset = flat(member(search, "func reset() {"))
    assert reset.startswith("epoch += 1") and "askingOwned = false" in reset
    assert "ownedIndex = nil ownedVersion += 1" in reset
    # what waits for /library/owned waits while it is asked and built
    waits = flat(member(search, "private func waitForOwned() async {"))
    assert "while askingOwned, waited < limit, !Task.isCancelled {" in waits
    # Core's index is a value that crosses actors
    core = (CORE / "Owned.swift").read_text(encoding="utf-8")
    assert "public struct OwnedIndex: Sendable, Equatable {" in core
    assert "public struct OwnedAnswer: Decodable, Sendable, Equatable {" in core
