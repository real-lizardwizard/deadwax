"""
Pins in the iPhone and Mac apps (notes/ios.md "Pins in the apps (27 Nov)"), held in the apps' source - what no test
can run without a simulator, which is never used here:

- the Library's pages (Albums, Artists, their Pinned part, the tiles and the line) read NO layout: no frame, top, safe
  area or scroll geometry, no onGeometryChange, nothing waiting on the main loop - the Library's top froze the app on
  open on 1 Dec (notes/ios.md "The Library's hang on open, and its top out of iOS's bar (1 Dec)"), and pins must add
  nothing of that kind there;
- the Pinned part is drawn where Core says (PinShelf, which PinsTests hold: the person's order, nothing with nothing
  pinned, nothing while Find is open), on the phone's Library pages alone, the page exactly as it was without it;
- one PinsModel, made once, let go with the person, its every ask and change in turn and taken only when newest;
- the Pin control on each page - the phone's bare glyph (test_ios_flat_bars holds its place in the bars), the Mac's
  button lit as a chosen thing - the menus' item, and the Mac sidebar's Pinned between Library and Playlists;
- docs/ios.md says where pins are, and its checks 680-689 are what is left for a phone and the Mac.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_pins_look_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


swift = _load("ios_swift")


def code(name: str) -> str:
    """A file of the app as code alone: comments and string literals' characters blanked."""
    return swift.code_only((APP / name).read_text(encoding="utf-8"))


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


#? the Library's pages pins draw on, and the parts they draw with
LIBRARY_PAGES = ("Library/AlbumsScreen.swift", "Library/ArtistsScreen.swift", "Library/LibraryPinned.swift",
                 "Library/LibraryTiles.swift", "Library/LibraryLine.swift")
#? anything that reads where a view is, how big it is, or what is around it - or waits on the main loop to
LAYOUT_READS = re.compile(
    r"onGeometryChange|onScrollGeometryChange|GeometryReader|GeometryProxy|safeArea(?:Insets|Padding)|frame\(in:|"
    r"\.minY|\.maxY|\.midY|convert\(|containerRelativeFrame|UIViewRepresentable|KeyWindow|DispatchQueue|asyncAfter|"
    r"visualEffect|coordinateSpace\(|anchorPreference|PreferenceKey|onPreferenceChange|scrollPosition|"
    r"onScrollPhaseChange|onScrollVisibilityChange")


def test_the_librarys_pages_read_no_layout():
    for name in LIBRARY_PAGES:
        found = sorted({match.group(0) for match in LAYOUT_READS.finditer(code(name))})
        assert not found, f"{name} reads a layout: {found}"
    # Edit's drag is the finger's travel over a row's fixed height: a metric scaled with the text, never measured
    part = flat(code("Library/LibraryPinned.swift"))
    assert "@ScaledMetric(relativeTo: .body) private var pitch: CGFloat = PinnedLook.editRow" in part
    assert ".frame(height: pitch)" in part
    assert "DragGesture(minimumDistance: 0, coordinateSpace: .global)" in part
    assert "PinRules.dropIndex(start:" in part and "PinRules.dragOffset(index:" in part
    # the only state it writes from a drag is the drag itself, and Edit's list
    assert re.findall(r"@State private var (\w+)", part) == ["editing", "draft", "from", "dragged"]


def test_the_pinned_part_is_drawn_where_core_says_on_the_phones_library_alone():
    albums = flat(code("Library/AlbumsScreen.swift"))
    artists = flat(code("Library/ArtistsScreen.swift"))
    # the phone's Library pages of a scope - never a pushed list, Downloaded or the Mac
    assert "private var pinsHere: Bool { page != nil && !Platform.mac && scope != nil }" in albums
    assert "private var pinsHere: Bool { page != nil && !Platform.mac }" in artists
    # which pins, in what order, and whether at all: Core's, with Find's words as typed
    assert ("let pinned = pinsHere ? PinShelf.albums(pins.pins, in: drawn.albums, finding: Find.finding(typed)) : []"
            ) in albums
    assert ("let pinned = pinsHere && !drawn.standIn ? PinShelf.artists(pins.pins, in: drawn.artists, finding: "
            "Find.finding(typed)) : []") in artists
    # nothing pinned: the list exactly as it was drawn before
    assert ("if pinned.isEmpty { albums(drawn, personal: personal, online: online) } else { VStack(alignment: .leading, "
            "spacing: 0) { LibraryPinnedPart(kind: .album, shown: pinned.map(\\.pin), personal: personal, online: "
            "online) { pinnedAlbums(pinned, personal: personal, online: online) } albums(drawn, personal: personal, "
            "online: online) .padding(.top, PinnedLook.shelfTop) } }") in albums
    assert ("if !pinned.isEmpty { LibraryPinnedPart(kind: .artist, shown: pinned.map(\\.pin), personal: personal, "
            "online: online) { pinnedArtists(pinned, personal: personal, online: online) } } rows(drawn, personal: "
            "personal, online: online)") in artists
    # the pins drawn as the list is: tiles in Grid, rows in List; artists as rows
    pinned = albums[albums.index("private func pinnedAlbums("):albums.index("private func openPinned(")]
    assert "case .grid: LazyVGrid(columns: Self.columns" in pinned and "LibraryTile(album: album" in pinned
    assert "case .list: LazyVStack(alignment: .leading, spacing: 0)" in pinned and "LibraryRow(album: album" in pinned
    assert "PinnedArtistRow(artist: one.artist" in artists
    # a pin that won't open says why, in a listener's words
    assert "player.say(PinWords.wontOpen(one.pin, personal: personal))" in albums
    assert "player.say(PinWords.wontOpen(one.pin, personal: personal))" in artists
    # asked afresh as the page shows
    for page in (albums, artists):
        assert ".task(id: PinsPageAsk(person: server.person, online: reachability.online, showing:" in page
        assert "pins.ask(fresh: true, online: reachability.online)" in page
    # the line's count is the list's: the meta line is as it was, nothing of the pins in it
    for page in (albums, artists):
        meta = page[page.index("private func meta("):]
        meta = meta[:meta.index("LibraryLineEnd(")]
        assert "pins" not in meta.lower()
    # Edit: Done is one arrange (one PUT); its words Core's
    part = flat(code("Library/LibraryPinned.swift"))
    assert part.count("pins.arrange(") == 1
    assert "pins.arrange(kind, draft: draft, from: from, online: online)" in part
    assert "Button(editing ? PinWords.done : PinWords.edit)" in part
    assert ".foregroundStyle(DWPalette.acc)" in part
    assert "Text(kind == .album ? PinWords.allAlbums : PinWords.allArtists)" in part


def test_one_pins_model_asked_in_turn_and_drawn_only_from_its_newest_answer():
    app = flat(code("DeadwaxApp.swift"))
    assert app.count("PinsModel(server: server)") == 1
    changes = app[app.index("server.whenPersonChanges {"):]
    assert "pins.reset()" in changes[:changes.index("_server = State(")]
    model = flat(code("Models/PinsModel.swift"))
    # every ask and change waits for the one before; each takes a number as it goes, and its answer is taken only when
    # it is newer than the last taken (PinBook.take, which PinsTests hold)
    assert model.count("inTurn {") == 2
    assert model.count("let asked = self.book.send()") == 2
    assert model.count("self.book.take(answer, asked: asked)") == 2
    # a new person's reset drops an answer asked under the last one
    assert model.count("under == self.generation") >= 4
    # offline, nothing is sent
    for opening in ("func ask(", "func set(", "func arrange(", "func unpin("):
        body = model[model.index(opening):]
        assert re.match(r"[^{]*\{ guard online,", body), opening


def test_the_pin_controls_and_the_macs_sidebar():
    controls = flat(code("Shared/PinControls.swift"))
    # the phone's: a bare glyph, pin or pin.fill; the Mac's: Pin or Pinned, lit as a chosen thing
    assert "Image(systemName: state.pinned ? PinWords.pinnedSymbol : PinWords.symbol)" in controls
    assert "Button(state.pinned ? PinWords.pinned : PinWords.pin)" in controls
    assert ".buttonStyle(DWButtonStyle(kind: state.pinned ? .on : .normal))" in controls
    # every control's tap is one call, one POST (PinsModel.set)
    assert controls.count("pins.set(") == 1 and controls.count("PinTap.toggle(") == 3
    assert controls.count(".disabled(!state.tappable)") == 3
    # the Mac's three pages: the button last on the album's and the Get page's, in the artist's tools
    album = flat(code("Mac/Album/MacAlbumPage.swift"))
    assert "MacPinButton(target: desk.menu?.pin) case .folded:" in album
    get = flat(code("Mac/Search/MacGetPage.swift"))
    assert "MacPinButton(target: PinTarget.release(page.chosenId, title: page.title, artist: page.artist)) } }" in get
    artist = flat(code("Mac/Artist/MacArtistPage.swift"))
    assert "MacPinButton(target: pinTarget) case .folded: if desk.offered.any || pinTarget != nil {" in artist
    # the menus: an album's ••• and right-click (QueueMenuItems), the artist's •••
    menu = flat(code("Player/QueueMenu.swift"))
    assert "if let pin = request.pin { PinMenuItem(target: pin) }" in menu
    assert "request.pin = gone ? nil : PinTarget.album(album)" in menu
    assert "request.pin = model.goneButHere ? nil : PinTarget.album(album, store: model.store)" in flat(
        code("Album/AlbumView.swift"))
    assert "if let pinTarget { PinMenuItem(target: pinTarget) }" in flat(code("Artist/ArtistView.swift"))
    # the sidebar: Pinned between Library and Playlists, no head with nothing pinned; a click opens, a right-click unpins
    side = flat(code("Root/MacSidebarView.swift"))
    order = [side.index(part) for part in ("library(side: side,", "pinnedGroup(personal: personal)",
                                           "playlistsGroup(listed,")]
    assert order == sorted(order)
    assert "if let shown = pins.pins, !shown.isEmpty { VStack(alignment: .leading, spacing: 1) { heading(PinWords.pinned)" in side
    assert "navigation.macOpenPin(" in side and ".macContextMenu { PinUnpinItem(pin: pin) }" in side
    assert ".onMove" not in side and "onDrag" not in side and "draggable" not in side
    # the sidebar's Unpin is one PUT of the list without it (a gone album's pin may have nothing a toggle can name)
    unpin = controls[controls.index("struct PinUnpinItem: View {"):]
    assert "pins.unpin(pin, online: reachability.online)" in unpin
    assert ".disabled(!reachability.online || pin.pending)" in unpin


def test_the_guide_says_where_pins_are_and_what_is_left_to_check():
    docs = (REPO / "docs" / "ios.md").read_text(encoding="utf-8")
    # the guide: the Library's part, the album's and the artist's top rows, Get's page, the Mac's sidebar and toolbars
    library = docs[docs.index("### Pins\n"):docs.index("### Shuffling your library")]
    for words in ("**Pinned**", "**Edit**", "**All albums**", "**Done**", "Removed from the collection",
                  "Not ready to play yet", "while Find\n  is open"):
        assert words in library, words
    assert "then the **pin** ([Pins](#pins))" in docs
    assert "  - **Pinned**, only once something is pinned (see [Pins](#pins))" in docs
    # the checks: their own #### section after Faster's and before what it can't do, 680-689 each not done yet, the
    # last both phones with the Mac's sidebar in it
    order = [docs.index(heading) for heading in ("#### Faster (670-676)", "#### Pins (680-689)",
                                                 "## What it can't do yet")]
    assert order == sorted(order)
    checks = docs[order[1]:order[2]]
    for number in range(680, 690):
        assert re.search(rf"^- \*\*{number} [^*]+\.\*\* \*\*Not done yet\.\*\*", checks, re.M), number
    last = checks[checks.index("- **689 Both phones.** **Not done yet.**"):]
    assert "the Mac's sidebar" in last
    assert "You > " not in checks and "You > " not in library
