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
SOURCES_TAB = APP / "Mac" / "Search" / "MacSourcesTab.swift"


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
            "line(row, striped: layout.striped(placed.at), widths: widths) .modifier(menu(row)) .id(row.id) } } }") in box
    # the keys through the layout's rows, the selection kept among them as they change (MacTable.kept), as before
    assert flat(".listKeys { (key: ListKey) -> KeyPress.Result in pressed(key, ids: layout.ids) } "
                ".onChange(of: layout.ids) { (_: [String], now: [String]) -> Void in "
                "let kept = MacTable.kept(selected, in: now) if kept != selected { selected = kept } }") in box
    flowing = flat(member(columns, "@ViewBuilder private func flowing(_ flow: MacListFlow) -> some View {"))
    assert flowing == flat("""
        let layout = built.layouts.layout(rows, lines: lines)
        let widths = MacTable.widths(columns.map { (column: MacListColumn) -> MacTable.Width in column.width },
                                     total: flow.width)
        let keyed = built.keyed(layout, flow: flow)
        header(widths)
        ForEach(keyed) { (entry: MacListFlow.Keyed) in
            switch entry.item {
            case .group(let title):
                heading(title)
            case .row(let id):
                if let row = layout.row(id, in: rows) {
                    line(row, striped: layout.striped(entry.at), widths: widths)
                        .modifier(menu(row))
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
    line = flat(member(columns, "private func line(_ row: Row, striped: Bool, widths: [Double]) -> some View {"))
    for live in ("let filled = ticks.map { (page: MacListTicks<Row>) -> Bool in page.ticked(row) } ?? on",
                 ".frame(height: CGFloat(rowSize.rowHeight))", "cell(row, index)",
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
    line = flat(member(columns, "private func line(_ row: Row, striped: Bool, widths: [Double]) -> some View {"))
    assert (".onTapGesture { click(MacTable.clicked(row.id, count: 1), row: row) } .simultaneousGesture(SpatialTapGesture"
            "(count: 2).onEnded { (tap: SpatialTapGesture.Value) -> Void in guard MacTable.opens(at: Double(tap.location.x)"
            ", widths: widths, controls: controls) else { return } click(MacTable.clicked(row.id, count: 2), row: row) })"
            ) in line


# ---------------------------------------------------------------------------- fix 8: the side panel keeps its tabs


def panel_code() -> str:
    panels = code(PANELS)
    return panels[panels.index("struct MacPanel: View {"):panels.index("private struct DockEscapeKey: View {")]


def test_the_side_panel_keeps_lyrics_info_and_sources_under_the_tab_showing():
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
    # nothing drawn but through a layer: each tab's page made in one place, once
    for page in ("UpNextScreen()", "LyricsPanel()", "DockInfo()", "DockEQ()", "MacSourcesTab()"):
        assert code(PANELS).count(page) == 1, page
        assert page in member(panel, "@ViewBuilder private func page(_ tab: MacDock.Tab) -> some View {"), page
    # a kept tab is never seen, clicked, focused, keyed or read by VoiceOver, and knows it is hidden
    layer = flat(member(code(PANELS), "private struct DockLayer: ViewModifier {"))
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
        about[.sources] = sourcesAbout
        return about""")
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
    assert re.findall(r"\.task\(id: ([^)]*\)?[^{]*)\{", info_view) == [
        "shown?.track.id) ", '"\\(server.person)|\\(shown?.track.id ?? "")|\\(reachability.online)|\\(creditsWrites)") ',
        "rawAsk(tab)) ", "tab) "]
    album_info = (APP / "Album" / "AlbumInfoView.swift").read_text(encoding="utf-8")
    assert re.findall(r"\.task\(id: (\w+)\)", album_info) == ["askKey"]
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
    # the lines' clock stopped while hidden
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
    tab = flat(code(SOURCES_TAB))
    assert "@Environment(\\.dockTabShown) private var shown" in tab
    assert ".onDisappear { if shown && navigation.macPanel == nil { navigation.endSources() } }" in tab
    assert tab.count("endSources") == 1
    # kept only while the search stands as it was: everything its page says or does as it changes is in the key
    sources = flat(member(panel_code(), "private var sourcesAbout: String? {"))
    assert sources == flat("""
        let get = navigation.macSources?.request
        let search = get?.search.search
        return MacDock.About.sources(get: get?.id, pending: search?.pending ?? true, landed: get?.search.landed ?? 0,
                                     failed: search?.error != nil, format: search?.format?.rawValue,
                                     notPicked: get?.search.notPicked, online: reachability.online,
                                     floor: settings.settings?.floor.rawValue, person: server.person,
                                     seesDetail: server.access.seesDetail, joins: server.access.can(.request))""")
    # ... which are these three: the floor's word, VoiceOver's announcement and deadwax back - any other would need adding
    page = (APP / "Get" / "SourcesSheet.swift").read_text(encoding="utf-8")
    assert re.findall(r"\.onChange\(of: ([^)]+?)\)? \{", page) == ["settings.settings?.floor", "announcement", "online"]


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
