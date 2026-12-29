"""
Pins in the iPhone and Mac apps (notes/ios.md "Pins in the apps (27 Nov)"), held in the apps' source - what no test
can run without a simulator, which is never used here:

- the Library's pages (Albums, Artists, their Pinned part, the tiles and the line) read NO layout: no frame, top, safe
  area or scroll geometry, no onGeometryChange, nothing waiting on the main loop - the Library's top froze the app on
  open on 1 Dec (notes/ios.md "The Library's hang on open, and its top out of iOS's bar (1 Dec)"), and pins must add
  nothing of that kind there;
- the Pinned part is drawn where Core says (PinShelf, which PinsTests hold: the person's order, nothing with nothing
  pinned, nothing once words are typed into Find, above an empty list too), on the phone's Library pages alone, as an
  optional sibling before the list - the list in one place whether it is there or not;
- one PinsModel, made once, let go with the person, its every ask and change in turn and taken only when newest - the
  check that drops an answer asked under the last person made the moment each request returns; each person's last
  answer kept on disk and drawn before anything is asked (the review's fix 1); Edit's list the model's, a drag gesture
  state; Edit and the Mac sidebar's Unpin - a whole-list PUT - waiting for deadwax's own answer, never a kept one, and a
  pin made while Edit is open joining it (the re-review's A and B);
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
    # the only state it holds is the drag, as gesture state - a drag cancelled (a call coming in, Notification Centre,
    # the scroll view taking the touch) puts it back by itself, never left set with Edit stuck; Edit's list is the
    # model's (PinsModel.edits), so words typed into Find, which put the part away, keep it
    assert re.findall(r"@State private var (\w+)", part) == []
    assert "@GestureState private var dragged: Dragged?" in part
    assert part.count(".updating($dragged) {") == 1 and "dragged = " not in part
    assert ".allowsHitTesting(dragged == nil || dragged?.key == pin.key)" in part
    assert "private var edit: PinEdit? { pins.edits[kind] }" in part and "private var editing: Bool { edit != nil }" in part


def test_the_pinned_part_is_drawn_where_core_says_on_the_phones_library_alone():
    albums = flat(code("Library/AlbumsScreen.swift"))
    artists = flat(code("Library/ArtistsScreen.swift"))
    # the phone's Library pages of a scope - never a pushed list, Downloaded or the Mac
    assert "private var pinsHere: Bool { page != nil && !Platform.mac && scope != nil }" in albums
    assert "private var pinsHere: Bool { page != nil && !Platform.mac }" in artists
    # which pins, in what order, and whether at all: Core's, with Find's words as typed
    # above the list and above an empty one, Yours and All alike (PinShelf.drawnAbove, which PinsTests hold)
    assert ("let pinned = pinsHere && PinShelf.drawnAbove(listState) ? PinShelf.albums(pins.pins, in: drawn?.albums ?? "
            "[], finding: Find.finding(typed)) : []") in albums
    assert ("let pinned = pinsHere && !drawn.standIn ? PinShelf.artists(pins.pins, in: drawn.artists, finding: "
            "Find.finding(typed)) : []") in artists
    # the part an optional sibling BEFORE the body, never a branch around it: the body - the list, or an empty one - is
    # drawn in one place whether the part is there or not (an if/else would make the grid anew as the part comes or
    # goes), only its top moving
    assert ("VStack(alignment: .leading, spacing: 0) { if !pinned.isEmpty { LibraryPinnedPart(kind: .album, shown: "
            "pinned.map(\\.pin), personal: personal, online: online) { pinnedAlbums(pinned, personal: personal, online: "
            "online) } } listBody(listState, drawn: drawn, failure: failure, personal: personal, online: online) "
            ".padding(.top, pinned.isEmpty ? 0 : PinnedLook.shelfTop) }") in albums
    assert albums.count("albums(drawn, personal: personal, online: online)") == 1
    assert albums.count("listBody(listState,") == 1 and "if pinned.isEmpty" not in albums
    body = albums[albums.index("private func listBody("):albums.index("private func albums(")]
    assert "case .emptyLibrary: EmptyLibraryNote() case .noAlbums: ShelfNote(LibraryWords.noAlbums)" in body
    assert ("if !pinned.isEmpty { LibraryPinnedPart(kind: .artist, shown: pinned.map(\\.pin), personal: personal, "
            "online: online) { pinnedArtists(pinned, personal: personal, online: online) } } if drawn.artists.isEmpty {"
            ) in artists
    assert artists.count("rows(drawn, personal: personal, online: online)") == 1
    assert artists.count("LibraryPinnedPart(") == 1 and "if pinned.isEmpty" not in artists
    # the pins drawn as the list is: tiles in Grid, rows in List; artists as rows
    pinned = albums[albums.index("private func pinnedAlbums("):albums.index("private func openPinned(")]
    assert "case .grid: LazyVGrid(columns: Self.columns" in pinned and "LibraryTile(album: album" in pinned
    assert "case .list: LazyVStack(alignment: .leading, spacing: 0)" in pinned and "LibraryRow(album: album" in pinned
    assert "PinnedArtistRow(artist: one.artist" in artists
    # a pin that won't open says why, in a listener's words
    assert "player.say(PinWords.wontOpen(one.pin, personal: personal))" in albums
    assert "player.say(PinWords.wontOpen(one.pin, personal: personal))" in artists
    # asked afresh as the page shows - and as the app comes back to the front, as Artists asks its own list, so a pin
    # made on another device while this one was left on the page is there when it's back
    for page in (albums, artists):
        assert ".task(id: PinsPageAsk(person: server.person, online: reachability.online, showing:" in page
        assert page.count("pins.ask(fresh: true, online: reachability.online)") == 2
    assert ("onChange(of: scenePhase) { _, phase in guard phase == .active, pinsHere, showing, reachability.online else "
            "{ return } pins.ask(fresh: true, online: reachability.online) }") in albums
    assert ("guard phase == .active, shown, current, reachability.online else { return } Task { await ask(fresh: false) "
            "} if pinsHere { pins.ask(fresh: true, online: reachability.online) } }") in artists
    # the line's count is the list's: the meta line is as it was, nothing of the pins in it
    for page in (albums, artists):
        meta = page[page.index("private func meta("):]
        meta = meta[:meta.index("LibraryLineEnd(")]
        assert "pins" not in meta.lower()
    # Edit: Done is one arrange (one PUT); its words Core's; its list the model's
    part = flat(code("Library/LibraryPinned.swift"))
    assert part.count("pins.arrange(") == 1
    assert "pins.arrange(kind, online: online)" in part
    assert "pins.beginEdit(kind, keys:" in part
    assert "pins.moveInEdit(kind, from: from, to: to, rows: rows)" in part
    assert "pins.removeFromEdit(kind, pin.key)" in part
    assert "Button((editing ? PinWords.done : PinWords.edit).titled)" in part
    assert ".foregroundStyle(DWPalette.acc)" in part
    assert "Text((kind == .album ? PinWords.allAlbums : PinWords.allArtists).titled)" in part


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
    # a new person's reset drops an answer asked under the last one - checked the moment each request returns, before
    # anything is taken: the only guard across a sign-out, whose reset starts a new book (taken = 0) that would take
    # any answer at all
    assert "let answer = try await client.pins() guard under == self.generation else { return }" in model
    assert "let answer = try await request() guard under == self.generation else { return }" in model
    assert model.count("} catch { guard under == self.generation") == 2
    assert model.count("guard let self, under == self.generation else { return }") == 2
    # offline, nothing is sent
    for opening in ("func set(", "func unpin("):
        body = model[model.index(opening):]
        assert re.match(r"[^{]*\{ guard online,", body), opening
    assert re.match(r"[^{]*\{ restoreKept\(\) guard online,", model[model.index("func ask("):])
    # Edit's list is the model's, by kind, let go with the person; Done offline keeps it open and says so (the web's
    # "Not saved." in ErrorWords' words) - it never throws the edit away without a word
    assert "private(set) var edits: [PinKind: PinEdit] = [:]" in model
    reset = model[model.index("func reset() {"):model.index("private func diskKey(")]
    assert "edits = [:]" in reset
    arrange = model[model.index("func arrange("):model.index("func unpin(")]
    assert ("guard let edit = edits[kind] else { return } guard online, let client = server.client else { "
            "edits[kind]?.held() problems[kind] = PinWords.notSavedOffline return } cancelEdit(kind) "
            "guard edit.changed else { return }") in arrange
    # a PUT is made from the word in hand as it goes, and names it as `known` - deadwax's word: both whole-list PUTs
    # are only begun once it has answered (test_edit_and_the_sidebars_unpin_wait_for_deadwax)
    assert model.count("let word = self?.book.word ?? []") == 2 and "book.confirmed?.pins" not in model


def test_the_pinned_part_draws_from_what_is_kept_before_any_answer():
    """
    The review's fix 1: each person's last answer kept on disk, drawn at once as the app opens and as the person
    changes, deadwax's answer updating it in place - so the Pinned part comes with the page rather than landing over
    it. PinsTests hold the book (PinBook.restore: shown before any answer, never over deadwax's) and the record
    (KeptPins: only for whose it is); this holds the model's wiring.
    """
    model = flat(code("Models/PinsModel.swift"))
    # what the pages and the sidebar draw is the book's: deadwax's word, else the kept one
    assert "var pins: [Pin]? { book.shown }" in model
    for name, read in (("Library/AlbumsScreen.swift", "PinShelf.albums(pins.pins,"),
                       ("Library/ArtistsScreen.swift", "PinShelf.artists(pins.pins,"),
                       ("Root/MacSidebarView.swift", "if let shown = pins.pins,")):
        assert read in flat(code(name)), name
    # read back as the app opens - before any ask - and before each ask, offline too
    assert ("init(server: ServerModel, files: PinsFiles = PinsFiles()) { self.server = server self.files = files "
            "restoreKept() }") in model
    assert re.match(r"[^{]*\{ restoreKept\(\)", model[model.index("func ask("):])
    # as the person changes: a turn after the reset, once ServerModel says who (another server changes the person
    # before it does, so the last person's is never read for the next)
    reset = model[model.index("func reset() {"):model.index("private func diskKey(")]
    assert "book = PinBook()" in reset
    assert reset.index("keptFor = nil") < reset.index("Task { @MainActor [weak self] () -> Void in self?.restoreKept() }")
    # once per person, for exactly them: this server and whoever /me says is signed in
    assert ("guard let address = server.address, let me = server.me else { return nil } return PinsFiles.Key(server: "
            "address.key, user: me.user)") in model
    assert ("let key = diskKey() guard key != keptFor else { return } keptFor = key book.restore(key.flatMap { (one: "
            "PinsFiles.Key) -> PinsAnswer? in files.read(one) })") in model
    # every answer taken is kept - no pins included - for the person who asked, written in turn off the main actor
    assert model.count("let disk = diskKey()") == 2
    assert model.count("if self.book.take(answer, asked: asked) { self.keep(answer, as: disk)") == 2
    assert "writing = Task.detached(priority: .utility) { () async -> Void in await before?.value files.write(" in model
    # on disk beside the album lists, a file per person (KeptPins): a file not theirs deleted, never drawn; left on disk
    # at a sign-out, as the lists are - nothing but PinsFiles.read removes one
    files = model[model.index("struct PinsFiles: Sendable {"):]
    assert "init(base: URL? = AlbumIndexFiles.defaultBase())" in files
    assert ("guard let kept = KeptPins.read(data, server: key.server, user: key.user) else { "
            "try? FileManager.default.removeItem(at: url) return nil }") in files
    assert "try kept.encoded().write(to: url, options: .atomic)" in files and "excludeFromBackup" in files
    assert model.count("removeItem") == 1


def test_the_pin_controls_and_the_macs_sidebar():
    controls = flat(code("Shared/PinControls.swift"))
    # the phone's: a bare glyph, pin or pin.fill; the Mac's: Pin or Pinned, lit as a chosen thing
    assert "Image(systemName: state.pinned ? PinWords.pinnedSymbol : PinWords.symbol)" in controls
    assert "Button((state.pinned ? PinWords.pinned : PinWords.pin).titled)" in controls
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
    # (A4b, moved by intent) folded and tightest one case: the tightest's ••• the switches' too (App Design's third fit)
    assert ("MacPinButton(target: pinTarget) case .folded, .tight: if desk.offered.any || pinTarget != nil || "
            "(fit == .tight && desk.theirs != nil) {") in artist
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
    # asked for each person, as deadwax comes back, and as the app comes back to the front (each only once the answer
    # in hand is over PinsModel.keptSeconds old)
    assert "pins.ask(fresh: false, online: reachability.online)" in side
    assert ("onChange(of: scenePhase) { (_: ScenePhase, phase: ScenePhase) -> Void in guard phase == .active else "
            "{ return } pins.ask(fresh: false, online: reachability.online) }") in side
    assert ".onMove" not in side and "onDrag" not in side and "draggable" not in side
    # the sidebar's Unpin is one PUT of the list without it (a gone album's pin may have nothing a toggle can name)
    unpin = controls[controls.index("struct PinUnpinItem: View {"):]
    assert "pins.unpin(pin, online: reachability.online)" in unpin
    assert ".disabled(!reachability.online || pin.pending || !pins.answered)" in unpin


def test_edit_and_the_sidebars_unpin_wait_for_deadwax():
    """
    The re-review's A: Edit's Done and the Mac sidebar's Unpin each PUT the whole list, which deadwax lays over its own
    as meant - one made from the pins kept from last time, or after a read that failed, undoes a reorder made elsewhere
    since (Monday A, B, C kept; Tuesday the web drags C up; Wednesday's Unpin of B before /pins answers stores A, C).
    So both wait for deadwax's own answer (`answered`: PinBook.answered, which PinsTests hold), not `known`, which a
    failed read makes true too; a toggle, naming one thing, still waits for `known`. And the re-review's B: a pin made
    while Edit is open joins its rows at the top once an answer has it.
    """
    model = flat(code("Models/PinsModel.swift"))
    assert "var answered: Bool { book.answered }" in model
    unpin = model[model.index("func unpin("):model.index("private func send(")]
    assert "{ guard online, let client = server.client, !pin.pending, book.answered else { return }" in unpin
    # the toggles' state still waits for `known` alone
    state = model[model.index("struct PinControlState"):model.index("struct PinsFiles")]
    assert state.count("pins.known") == 2 and "answered" not in state
    # Edit: dimmed until deadwax has answered (Done is never held - it only ever closes an edit begun after an answer),
    # and its tap checks again before an edit begins
    part = flat(code("Library/LibraryPinned.swift"))
    # - (Q17) and until it has answered the last Done, whose order it may be about to bring back
    assert ".disabled(!editing && (!online || !pins.canEdit(kind)))" in part
    assert "func canEdit(_ kind: PinKind) -> Bool { book.answered && !book.arranging(kind) }" in model
    tapped = part[part.index("private func editTapped() {"):]
    tapped = tapped[:tapped.index("pins.beginEdit(")]
    assert "pins.arrange(kind, online: online) return }" in tapped
    assert tapped.index("guard online, pins.canEdit(kind) else { return }") < tapped.index("guard pins.canSave else {")
    assert "pins.known" not in part
    # the sidebar's Unpin: dimmed until then too
    unpin_item = flat(code("Shared/PinControls.swift"))
    unpin_item = unpin_item[unpin_item.index("struct PinUnpinItem: View {"):]
    assert ".disabled(!reachability.online || pin.pending || !pins.answered)" in unpin_item
    # B: every answer taken joins any Edit that is open - after each take, never before it
    assert model.count("if self.book.take(answer, asked: asked) { self.keep(answer, as: disk) self.joinEdits(answer)") == 2
    join = model[model.index("private func joinEdits(_ answer: PinsAnswer) {"):]
    join = join[:join.index("func arrange(")]
    assert "pin.kind == kind" in join
    # (Q17) and one whose refused Done was kept after all closes - looked at once the answer's pins have joined it
    assert "if edit.taking(keys) { edits[kind] = edit } if edit.landed(in: keys) { cancelEdit(kind) }" in join


def test_the_guide_says_where_pins_are_and_what_is_left_to_check():
    docs = (REPO / "docs" / "ios.md").read_text(encoding="utf-8")
    # the guide: the Library's part, the album's and the artist's top rows, Get's page, the Mac's sidebar and toolbars
    library = docs[docs.index("### Pins\n"):docs.index("### Shuffling your library")]
    for words in ("**Pinned**", "**Edit**", "**All Albums**", "**Done**", "Removed from the collection",  # Title Case
                  "Not ready to play yet"):
        assert words in library, words
    # what the review's fixes changed: Find puts the pins away once you type (a departure from pins.md's "while Find is
    # open", for App Design); kept on the phone and shown with the page; Done offline; Albums offline is Downloaded
    said = flat(library)
    for words in ("Once you type in Find the pins are put away", "tapping the magnifying glass alone leaves them",
                  "over an empty list too", "the phone keeps each person's from last time and shows them at once",
                  "Only the very first time someone opens the app on a phone",
                  "Not saved. Can't connect to deadwax. Check your connection, then try again.",
                  "the Albums page is Downloaded", "Downloaded has no pins",
                  # the re-review's A and B
                  "**Edit** waits, dimmed, until deadwax has answered",
                  "A pin made while Edit is open, on this device or another, joins its rows at the top"):
        assert words in said, words
    assert "A pin made a moment ago joins Edit's rows once deadwax has it." not in said
    assert "then the **pin** ([Pins](#pins))" in docs
    assert "  - **Pinned**, only once something is pinned (see [Pins](#pins))" in docs
    # the checks: their own #### section after Faster's and before what it can't do, 680-689 each with its state
    # (Not done yet, or Partly done / Done as James finds them), the last both phones with the Mac's sidebar in it
    order = [docs.index(heading) for heading in ("#### Faster (670-676)", "#### Pins (680-689)",
                                                 "## What it can't do yet")]
    assert order == sorted(order)
    checks = docs[order[1]:order[2]]
    for number in range(680, 690):
        assert re.search(rf"^- \*\*{number} [^*]+\.\*\* \*\*(Not done yet\.|Partly done|Done[^*]*)\*\*", checks, re.M), number
    last = checks[checks.index("- **689 Both phones.** **Not done yet.**"):]
    assert "the Mac's sidebar" in last
    flat_checks = flat(checks)
    assert "(Edit album > **Delete Album…** > Delete permanently)" in flat_checks
    assert "Albums is Downloaded, with no Pinned part" in flat_checks
    assert "only once the pins it has are more than 30 seconds old" in flat_checks
    # the re-review's A, on a phone and on the Mac
    assert "the old order shows with **Edit** dimmed until deadwax answers" in flat_checks
    assert "**Unpin** is dimmed until the Mac has deadwax's answer" in flat_checks
    assert "You > " not in checks and "You > " not in library
