"""
The Mac's pointer (U6b - notes/ios.md "The Mac's pointer (U6b)"; App Design's answers 9-12 of 4 Dec and its answer to the
build's questions the same day; canvas Version 108's board "Mac · The pointer", dw.css's "The Mac's pointer (U6b, 4 Dec)").
Read from the Swift source and dw.css, as the other ios tests read theirs:

- hover: a list's rows and the sidebar's rows lit under the pointer - never the row selected, never a heading - from a
  per-list MacHover read only by small ground views, so the pointer makes no layout and redraws no line's body (Speed B);
  a lit row let go at a scroll (MacScrollWatch: a window recognizer that refuses every event, the Mac's alone);
- the buttons' lift, DWButtonBody's Mac path alone - the phone's path as it was;
- Grid's selection (the selection itself is test_ios_library_look.py's test_the_macs_grid_selects_as_its_list_does):
  LibraryTile's `selected` the Mac page's alone, the tile's words and ground, a double-click on the words - and, since
  7 Dec (James: "Library only"), on the cover or picture too, the tile's own click there, but an album's ▶;
- tooltips on the lists' name cells and the Grid tiles' names.

Core's rules for them are Swift Testing's (MacGridTileTests, ArtistTotalsTests' playSaysHowToHaveSomethingToPlay).
"""

import hashlib
import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
DW = IOS / "design" / "dw.css"
POINTER = APP / "Mac" / "Components" / "MacPointer.swift"
COLUMN_LIST = APP / "Mac" / "Components" / "MacColumnList.swift"
SEARCH_PAGE = APP / "Mac" / "Search" / "MacSearchPage.swift"
SIDEBAR = APP / "Root" / "MacSidebarView.swift"
BUTTON = APP / "Look" / "DWButtonStyle.swift"
TILES = APP / "Library" / "LibraryTiles.swift"
PLATFORM = APP / "Shared" / "Platform.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_mac_pointer_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


mac_look = _load("test_ios_mac_look")
phone_look = _load("test_ios_phone_look")


def bare(path: Path) -> str:
    """The source as code alone: its comments and its literals' contents blanked."""
    return phone_look.bare(path.read_text(encoding="utf-8"))


def flat(text: str) -> str:
    return " ".join(text.split())


def body(code: str, opening: str) -> str:
    """What `opening`'s braces hold, the braces with it: `opening` ends at, or just before, its `{`."""
    assert code.count(opening) == 1, f"{opening}: {code.count(opening)}"
    start = code.index(opening)
    brace = code.index("{", start + len(opening) - 1)
    depth = 0
    for end in range(brace, len(code)):
        depth += {"{": 1, "}": -1}.get(code[end], 0)
        if depth == 0:
            return code[start:end + 1]
    raise AssertionError("unbalanced braces")


def palette_colour(name: str, mac: bool = False) -> list:
    expression, _ = mac_look.palette(mac_look.MAC_PALETTE if mac else mac_look.PALETTE)[name]
    return mac_look.swift_colours(expression)


# ----------------------------------------------------------------------------- dw.css's block, as the canvas drew it

def test_dw_css_holds_the_pointers_block_at_its_end():
    text = DW.read_text(encoding="utf-8")
    at = text.index("/* The Mac's pointer (U6b, 4 Dec")
    block = text[at:]
    # the block alone, last, its phone resets with it (App Design's answer 11: copied from the canvas whole)
    assert block.rstrip().endswith(".dw.ph .btn.on:hover { border: 0; background: none; }")
    for selector in (".row:hover", ".nav:hover", ".btn:hover", ".btn.pri:hover", ".btn.red:hover", ".btn.on:hover",
                     ".mtile > .w::before", ".mtile.on > .w::before", ".mtile.on > .cover", ".dw.ph .row:hover"):
        assert selector in block, selector
    assert text.count("The Mac's pointer (U6b") == 1


def test_one_faint_ground_for_rows_the_sidebar_and_tile_words():
    # (App Design's answer 11) the rows', the sidebar's and a tile's words' are one colour: MacPalette's pointerGround,
    # held to `.row:hover` by the palette test - and here to the other two rules
    ground = palette_colour("pointerGround", mac=True)
    assert ground == [(255, 255, 255, 0.055)]
    for selector in (".row:hover", ".nav:hover", ".mtile > .w:hover::before"):
        assert mac_look.colours(mac_look.rule(selector)["background"]) == ground, selector
    # the row selected and the sidebar's row where you are keep their own look under the pointer
    for selector in (".row.on:hover", ".nav.on:hover"):
        assert mac_look.rule(selector)["background"] == "var(--selbg)", selector
    # a heading never lights: its hover is its own face
    assert mac_look.colours(mac_look.rule(".row.grp:hover")["background"]) == palette_colour("groupRowFace", mac=True)


def test_a_buttons_lift_is_dw_css_and_an_on_button_keeps_its_look():
    # the faces and the plain edge are their own palette lines (the palette test holds each to its rule); the purple's
    # and the red's edges under the pointer are their own edges, so they lift their face alone
    assert mac_look.colours(mac_look.rule(".btn.pri:hover")["border-color"]) == palette_colour("primaryEdge")
    assert mac_look.colours(mac_look.rule(".btn.red:hover")["border-color"]) == palette_colour("redEdge")
    on = mac_look.rule(".btn.on:hover")
    assert on["border-color"] == "var(--selbd)" and on["background"] == "var(--selbg)"
    # each lift a palette line of its rule
    lines = mac_look.palette()
    assert lines["buttonHoverEdge"][1] == "dw: .btn:hover border-color"
    assert lines["buttonHoverFace"][1] == "dw: .btn:hover background"
    assert lines["primaryHoverFace"][1] == "dw: .btn.pri:hover background"
    assert lines["redHoverFace"][1] == "dw: .btn.red:hover background"
    assert mac_look.palette(mac_look.MAC_PALETTE)["pointerGround"][1] == "dw: .row:hover background"


# ----------------------------------------------------------------------------- the buttons: the Mac's path alone

#? DWButtonStyle's phone path (test_ios_phone_look.phone_path, less MAC_ONLY's faces the phone never draws) as it was at
#? aa3e5cca, before U6b - digested the same way
PHONE_BUTTON_BEFORE = "0caabd3e6a28b0fb"
#? U6b's own lines on that path, each once: the state, the modifier, the lift's rule, and the modifier's phone half -
#? `content` alone
PHONE_BUTTON_U6B = ["@State private var over = false", ".modifier(DWPointerOver(over: $over))",
                    "private var lifted: Bool { over && enabled }",
                    "private struct DWPointerOver: ViewModifier { @Binding var over: Bool func body(content: Content) "
                    "-> some View { content } }"]


def phone_button() -> str:
    code = phone_look.phone_path(bare(BUTTON))
    for start, opener in phone_look.MAC_ONLY["Look/DWButtonStyle.swift"]:
        code = phone_look.cut(code, start, opener)
    return flat(code)


def test_the_phones_button_is_as_it_was():
    code = phone_button()
    for line in PHONE_BUTTON_U6B:
        assert code.count(line) == 1, line
        code = code.replace(line, "")
    assert hashlib.sha256(flat(code).encode("utf-8")).hexdigest()[:16] == PHONE_BUTTON_BEFORE
    # and nothing of the pointer: no hover heard, no lift drawn
    whole = phone_button()
    assert ".onHover" not in whole and "Hover" not in whole.replace("DWPointerOver", "")
    assert "lifted ?" not in whole


def test_the_phones_button_reading_finds_a_change():
    # the reading above catches the phone's face changed, and a hover heard on the phone
    text = BUTTON.read_text(encoding="utf-8")
    for old, new in (("            } else {\n                DWRaised(shape: DWCorners.buttonShape, face: DWPalette.redFace,",
                      "            } else {\n                DWRaised(shape: DWCorners.buttonShape, face: DWPalette.redHoverFace,"),
                     ("        } else {\n            content\n        }",
                      "        } else {\n            content.onHover { (inside: Bool) -> Void in over = inside }\n        }")):
        assert text.count(old) == 1, old
        code = phone_look.phone_path(phone_look.bare(text.replace(old, new)))
        for start, opener in phone_look.MAC_ONLY["Look/DWButtonStyle.swift"]:
            code = phone_look.cut(code, start, opener)
        code = flat(code)
        for line in PHONE_BUTTON_U6B:
            code = code.replace(line, "")
        assert hashlib.sha256(flat(code).encode("utf-8")).hexdigest()[:16] != PHONE_BUTTON_BEFORE, new


def test_the_mac_lifts_each_kind_but_on_never_while_dimmed():
    code = flat(bare(BUTTON))
    face = flat(body(bare(BUTTON), "private var face: some View"))
    assert "private var lifted: Bool { over && enabled }" in code
    assert ("DWRaised(shape: DWCorners.buttonShape, face: lifted ? DWPalette.buttonHoverFace : DWPalette.buttonFace, "
            "sheen: DWPalette.buttonSheen, edge: lifted ? DWPalette.buttonHoverEdge : DWPalette.buttonEdge, "
            "drop: DWPalette.buttonDrop, pressed: pressed)") in face
    assert "face: lifted ? DWPalette.primaryHoverFace : DWPalette.primaryFace, sheen: DWPalette.primarySheen, " \
           "edge: DWPalette.primaryEdge," in face
    assert "face: lifted ? DWPalette.redHoverFace : DWPalette.redFace, sheen: DWPalette.buttonSheen, " \
           "edge: DWPalette.redEdge," in face
    on = face[face.index("case .on:"):]
    assert "lifted" not in on, "a button that is on keeps its look"
    # the pointer heard on the Mac alone - (its review) at every move, written only as it changes, and let go at the
    # next scroll through Platform's helper (App/Look names no Mac type: test_ios_mac_reach.py)
    pointer = flat(body(bare(BUTTON), "private struct DWPointerOver: ViewModifier"))
    assert ("if Platform.mac { content .onContinuousHover { (phase: HoverPhase) -> Void in switch phase { case .active: "
            "if !over { over = true } case .ended: if over { over = false } } } .scrollLetsGo(over) { over = false } } "
            "else { content }") in pointer
    assert ".onHover" not in flat(bare(BUTTON)) and "MacScrollLetsGo" not in flat(bare(BUTTON))
    platform = PLATFORM.read_text(encoding="utf-8")
    mac_half = flat(phone_look.bare(platform[platform.index("#if targetEnvironment(macCatalyst)"):
                                             platform.index("\n#else\n")]))
    phone_half = flat(phone_look.bare(platform[platform.index("\n#else\n"):]))
    assert ("func scrollLetsGo(_ lit: Bool, _ letGo: @escaping () -> Void) -> some View { "
            "modifier(MacScrollLetsGo(lit: lit, letGo: letGo)) }") in mac_half
    assert "func scrollLetsGo(_ lit: Bool, _ letGo: @escaping () -> Void) -> some View { self }" in phone_half
    # the lifts are read nowhere else: DWButtonBody's Mac path alone draws them
    for name in ("buttonHoverEdge", "buttonHoverFace", "primaryHoverFace", "redHoverFace"):
        users = [str(path.relative_to(APP)) for path in sorted(APP.rglob("*.swift"))
                 if f"DWPalette.{name}" in path.read_text(encoding="utf-8")]
        assert users == ["Look/DWButtonStyle.swift"], (name, users)


# ----------------------------------------------------------------------------- rows and the sidebar: Speed B

def test_the_pointer_makes_no_layout_and_redraws_no_line():
    # (Speed B, as the brief states it) the pointer over a row tells the list's MacHover, read only by the row's ground:
    # no line's body reads it, and nothing it touches makes a layout
    columns = bare(COLUMN_LIST)
    assert "@State private var pointer = MacHover()" in columns
    assert columns.count("built.layouts.layout(") == 3, "the box's, a section's and a header click's, as before"
    line = flat(body(columns, "private func line(_ row: Row, striped: Bool, fit: MacColumnFit) -> some View"))
    assert line.count("pointer") == 2, "told, and handed to the ground - never read"
    # (its review) told at every move, so a row a scroll let go lights again under a still-moving pointer - and only
    # told: the closure writes through MacHover, which writes only a change
    assert ".onContinuousHover { (phase: HoverPhase) -> Void in pointer.over(row.id, phase) }" in line
    assert ".onHover" not in line and line.count("Hover") == 2, "onContinuousHover and HoverPhase, nothing else"
    assert "MacRowGround(key: row.id, striped: striped, hover: pointer)" in line
    assert "pointer.key" not in columns and ".key" not in line
    # the grounds read the key; nothing else does, in any list
    for path in sorted(APP.rglob("*.swift")):
        code = bare(path)
        if path != POINTER:
            assert not re.search(r"\b(pointer|hover)\.key\b", code), path
    grounds = bare(POINTER)
    assert len(re.findall(r"\bhover\.key\b", grounds)) == 3, "MacRowGround's, MacNavGround's and MacTileGround's"
    # MacHover sets its key only as it changes (onContinuousHover says every move) - (its review) the phase's form
    # through the same guarded one, and clear() only from a key
    over = flat(body(grounds, "func over(_ key: AnyHashable, _ inside: Bool)"))
    assert "if self.key != key { self.key = key }" in over and "else if self.key == key { self.key = nil }" in over
    phase = flat(body(grounds, "func over(_ key: AnyHashable, _ phase: HoverPhase)"))
    assert phase == ("func over(_ key: AnyHashable, _ phase: HoverPhase) { switch phase { case .active: over(key, true) "
                     "case .ended: over(key, false) } }"), phase
    assert flat(body(grounds, "func clear()")) == "func clear() { if key != nil { key = nil } }"
    assert len(re.findall(r"\bself\.key = |\bkey = nil\b", grounds)) == 4, "over's two, out's and clear's writes"
    for opening in ("private func line(", "@ViewBuilder private var box: some View"):
        part = flat(body(columns, opening + ("_ row: Row, striped: Bool, fit: MacColumnFit) -> some View"
                                             if opening.endswith("(") else "")))
        assert "MacHover(" not in part, opening


def test_never_the_row_selected_nor_a_heading():
    columns = bare(COLUMN_LIST)
    line = flat(body(columns, "private func line(_ row: Row, striped: Bool, fit: MacColumnFit) -> some View"))
    ground = line[line.index(".background {"):line.index(".overlay(alignment: .bottom)")]
    # the selected (filled) and the cursor's (on) look as before; the pointer's ground only in the last branch, where
    # the stripe was
    assert re.fullmatch(r"\.background \{ if filled \{ .* \} else if on \{ .* \} else \{ MacRowGround\(key: row\.id, "
                        r"striped: striped, hover: pointer\) \} \} ", ground), ground
    assert "MacPalette.rowStripe" in ground and ground.count("MacPalette.rowStripe") == 1, "the cursor's own stripe"
    heading = flat(body(columns, "private func heading(_ title: String) -> some View"))
    assert "Hover" not in heading and "Ground" not in heading
    # the ground: the pointer's in the stripe's place, else the stripe, else nothing
    row = flat(body(bare(POINTER), "struct MacRowGround: View"))
    assert "(lit ? MacPalette.pointerGround : striped ? MacPalette.rowStripe : Color.clear)" in row
    # the sidebar: every row but the one where you are, and the pins - never a heading
    sidebar = bare(SIDEBAR)
    assert "@State private var pointer = MacHover()" in sidebar
    row = flat(body(sidebar, "private func row(_ each: MacSidebar.Row, words: String? = nil, current: MacSidebar.Row?,"))
    assert ".background { if lit { SelectedFill() } else { MacNavGround(key: AnyHashable(each), hover: pointer) } }" in row
    assert ".onContinuousHover { (phase: HoverPhase) -> Void in pointer.over(AnyHashable(each), phase) }" in row
    pin = flat(body(sidebar, "private func pinRow(_ pin: Pin, personal: Bool) -> some View"))
    assert ".background { MacNavGround(key: AnyHashable(pin.id), hover: pointer) }" in pin
    assert ".onContinuousHover { (phase: HoverPhase) -> Void in pointer.over(AnyHashable(pin.id), phase) }" in pin
    for heading in ("private func foldHead(", "private func heading(_ words: String) -> some View"):
        part = flat(body(sidebar, heading))
        assert "Hover" not in part and "MacNavGround" not in part, heading
    assert len(re.findall(r"\.onContinuousHover", sidebar)) == 2 and ".onHover" not in sidebar


def test_a_lit_ground_lets_go_at_a_scroll_and_as_it_goes():
    grounds = bare(POINTER)
    # (its review) internal, so Platform's Mac half can lay it on a lifted button (`scrollLetsGo`)
    assert "private struct MacScrollLetsGo" not in grounds
    lets_go = flat(body(grounds, "struct MacScrollLetsGo: ViewModifier"))
    # the count read only while lit: a scroll redraws a lit ground at most
    assert (".onChange(of: lit ? MacScrolls.shared.count : nil) { (was: Int?, now: Int?) -> Void in "
            "if was != nil, now != nil { letGo() } }") in lets_go
    for ground in ("struct MacRowGround: View", "struct MacNavGround: View", "private struct MacTileGround: View"):
        part = flat(body(grounds, ground))
        assert ".modifier(MacScrollLetsGo(lit: lit) { hover.out(key) })" in part, ground
        assert ".onDisappear { hover.out(key) }" in part, ground
        assert ".allowsHitTesting(false)" in part, ground


def test_a_row_the_list_moves_itself_lets_go():
    # (U6b's review, fix 2) the list moving its rows itself sends no scroll event - its selection scrolled into view (a
    # click, a key), Row Size, a header's sort: whatever the pointer lit lets go first, the row then under the pointer
    # lighting as it moves. (Find narrowing the rows under a still pointer, and the Grid reflowing on a resize, are
    # leftovers - check 960 asks; nothing reads a position per frame to chase them.)
    #? (U6c-1, App Design's answer 10 - notes/ios.md "Requests on the shared list (U6c-1)") and a fourth: whenever the
    #? rows change (`layout.ids` - Find narrowing, a download arriving or finishing, a new answer), on every list in a
    #? box of its own - which closes Find's leftover; the Grid's reflow stays one (check 960)
    columns = bare(COLUMN_LIST)
    assert columns.count("proxy.scrollTo(") == 3
    box = flat(body(columns, "@ViewBuilder private var box: some View"))
    assert box.count("pointer.clear() proxy.scrollTo(") == 3, "each of the box's three scrolls"
    assert ".onChange(of: layout.ids) { (_: [String], now: [String]) -> Void in pointer.clear() let kept =" in box
    assert columns.count("pointer.clear()") == 4
    # written only while a row is lit: a change of rows under no lit row writes nothing, so redraws nothing
    clear = flat(body(bare(POINTER), "func clear()"))
    assert clear == "func clear() { if key != nil { key = nil } }"


#? (U6c-2 - notes/ios.md "Search's columns (U6c-2)"; App Design's answer 1 (a) of 5 Dec) Search's table keeps its own
#? drawing of its rows (SearchContent, the phone's) and takes the shared list's row ground: its own MacHover (the
#? table's, MacSearchTable.pointer), told by each row and read only by MacRowGround - never the row selected, never a
#? heading - and let go wherever the table moves its rows itself, as the shared list's is
def test_searchs_rows_light_and_let_go_as_the_shared_lists_do():
    page = bare(SEARCH_PAGE)
    table = flat(body(page, "@MainActor @Observable final class MacSearchTable"))
    assert "let pointer = MacHover()" in table
    row = flat(body(page, "struct MacSearchRow<Name: View>: View"))
    ground = row[row.index(".background {"):row.index(".overlay(alignment: .bottom)")]
    # the selected look as before; the pointer's ground in the stripe's place - the stripe kept for a row drawn
    # outside the table (none on the Mac today: every MacSearchRow is the table's)
    assert ground == (".background { if on { Rectangle() .fill(DWPalette.selbg) .overlay(Rectangle().strokeBorder("
                      "DWPalette.selbd, lineWidth: 1)) } else if let table { MacRowGround(key: id, striped: striped, "
                      "hover: table.pointer) } else if striped { MacPalette.rowStripe } } "), ground
    # told at every move, MacHover writing only a change - and only told: no row's body reads it
    assert (".contentShape(Rectangle()) .onContinuousHover { (phase: HoverPhase) -> Void in table?.pointer.over(id, "
            "phase) } .onTapGesture { clicked(count: 1) }") in row
    assert row.count("pointer") == 2 and ".onHover" not in row and "MacHover(" not in row
    heading = flat(body(page, "struct MacSearchGroupLine: View"))
    assert "Hover" not in heading and "Ground" not in heading
    # the table moving its rows itself: each of its four scrolls lets the light go first - a selection brought into
    # view, Row Size, Search chosen again (the animated scroll to the top) and the jump to the top for a kind or new
    # words - and (as the shared list's answer 10) the rows changing under a still pointer: a new answer, a kind
    assert page.count("proxy.scrollTo(") == 4
    #? (U6c-2's fix round) the table's three in its own view (MacSearchTableBox), which holds the drag
    listed = flat(body(page, "private struct MacSearchTableBox: View"))
    assert listed.count("table.pointer.clear() proxy.scrollTo(") == 2
    assert "table.pointer.clear() withAnimation { proxy.scrollTo(ShelfAnchor.top, anchor: .top) }" in listed
    jump = flat(body(page, "private func jump(_ proxy: ScrollViewProxy)"))
    assert jump.startswith("private func jump(_ proxy: ScrollViewProxy) { table.pointer.clear() var instant")
    assert (".onChange(of: order) { (_: [String], now: [String]) -> Void in table.pointer.clear() table.selected = "
            "MacTable.kept(table.selected, in: now) }") in flat(page)
    assert page.count("pointer.clear()") == 5


# ----------------------------------------------------------------------------- the scroll watch (condition 4)

def test_the_scroll_watch_refuses_every_event_and_is_the_macs_alone():
    grounds = bare(POINTER)
    watch = flat(body(grounds, "final class MacScrollWatch: UIPanGestureRecognizer, UIGestureRecognizerDelegate"))
    assert ("init() { super.init(target: nil, action: nil) allowedScrollTypesMask = .all cancelsTouchesInView = false "
            "delaysTouchesBegan = false delaysTouchesEnded = false delegate = self }") in watch
    # every event refused - a scroll counted first - and every touch and press: it never receives one, so it never
    # begins, recognizes or claims anything
    assert ("override func shouldReceive(_ event: UIEvent) -> Bool { if event.type == .scroll { "
            "MainActor.assumeIsolated { MacScrolls.shared.scrolled() } } return false }") in watch
    assert ("func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool { false }"
            in watch)
    assert ("func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldReceive press: UIPress) -> Bool { false }"
            in watch)
    assert ("func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: "
            "UIGestureRecognizer) -> Bool { true }") in watch
    # no state set, no failure required, nothing waiting on it; no swizzle, no private API, no scroll position read
    for never in ("state =", "require(toFail", "shouldRequireFailureOf", "shouldBeRequiredToFailBy", "touchesBegan",
                  "addTarget", "method_exchangeImplementations", "NSSelectorFromString", "perform(", "contentOffset",
                  "translation(", "velocity(", "CADisplayLink", "setValue("):
        assert never not in grounds, never
    # put on a window once, beside ClickKeysReader, by ClickKeys alone - started from Platform's Mac half alone
    columns = bare(COLUMN_LIST)
    watched = flat(body(columns, "private static func watch(_ window: UIWindow?)"))
    assert "if !watching { window.addGestureRecognizer(MacScrollWatch()) }" in watched
    every = [str(path.relative_to(APP)) for path in sorted(APP.rglob("*.swift")) if "MacScrollWatch()" in bare(path)]
    assert every == ["Mac/Components/MacColumnList.swift"], every
    platform = PLATFORM.read_text(encoding="utf-8")
    mac_half = platform[platform.index("#if targetEnvironment(macCatalyst)"):platform.index("\n#else\n")]
    phone_half = platform[platform.index("\n#else\n"):]
    assert "ClickKeys.start()" in mac_half and "ClickKeys.start()" not in phone_half
    starts = [str(path.relative_to(APP)) for path in sorted(APP.rglob("*.swift")) if "ClickKeys.start()" in bare(path)]
    assert starts == ["Shared/Platform.swift"], starts


# ----------------------------------------------------------------------------- Grid's tiles

def test_the_tiles_selected_look_is_the_mac_pages_alone():
    # App Design's answer of 4 Dec, 1: LibraryTile's `selected`, after `dimmed`, false as it always was; its name and
    # its artist line in the selection's colour while it is selected - the download mark and Downloaded's line as before
    tiles = bare(TILES)
    tile = tiles[tiles.index("struct LibraryTile: View {"):tiles.index("struct LibraryChevron")]
    assert re.search(r"var dimmed = false\s+var selected = false\s+let open: \(\) -> Void", tile)
    assert ".foregroundStyle(selected ? DWPalette.selt : DWPalette.text)" in tile
    assert "ArtistLine(artist: album.artist ?? \"\", download: download, colour: selected ? DWPalette.selt : DWPalette.t2)" \
        in flat(tile)
    line = flat(body(tiles, "private struct ArtistLine: View"))
    assert "var colour = DWPalette.t2" in line and ".foregroundStyle(colour)" in line
    assert line.count("DWPalette.t2") == 1
    # only MacAlbumsPage passes it: every phone caller as it was
    callers = {}
    for path in sorted(APP.rglob("*.swift")):
        for call in re.findall(r"LibraryTile\(album:[^{]*\{", flat(bare(path))):
            callers.setdefault(str(path.relative_to(APP)), []).append(call)
    passing = {name for name, calls in callers.items() if any("selected:" in call for call in calls)}
    assert passing == {"Mac/Library/MacAlbumsPage.swift"}, callers
    assert "Library/AlbumsScreen.swift" in callers and len(callers["Library/AlbumsScreen.swift"]) == 2


def test_a_tiles_words_select_and_open_and_so_does_its_cover():
    grounds = bare(POINTER)
    words = flat(body(grounds, "struct MacTileWords: ViewModifier"))
    # no click of its own: the click is the tile's button's (the page's action); only a double-click - (7 Dec, moved
    # from "only on the words": James, "Library only" - the Grids are the Library's, so the cover or picture is the
    # tile's own click too) anywhere on the tile but an album's ▶ (Core's MacGridTile.opens: never before the cover is
    # measured, never on the ▶'s square, MacCoverPlay's)
    assert "onTapGesture" not in words and "TapGesture()" not in words
    assert (".simultaneousGesture(SpatialTapGesture(count: 2).onEnded { (tap: SpatialTapGesture.Value) -> Void in "
            "if MacGridTile.opens(x: Double(tap.location.x), y: Double(tap.location.y), cover: Double(side), "
            "play: play) { open() } })") in words
    assert "var play = false" in words and "MacGridTile.onWords(Double(tap" not in words
    # the pointer still lights the words alone (dw.css's `.mtile > .w:hover`): the hover is unchanged
    assert "hover.over(key, MacGridTile.onWords(Double(at.y), cover: Double(side)))" in words
    # the album's tile has the ▶ (MacCoverPlay, LibraryTile's cover); the artist's has none
    albums = flat(bare(APP / "Mac" / "Library" / "MacAlbumsPage.swift"))
    assert ".modifier(MacTileWords(key: album.id, selected: on, hover: pointer, play: true) { open(album) })" in albums
    assert ("MacTileWords(key: artist.id, selected: on, hover: pointer, cover: CGFloat(MacFrame.tileMin), "
            "round: true) { open(artist) })") in flat(bare(APP / "Mac" / "Library" / "MacArtistsPage.swift"))
    # the look drawn takes no click and no pointer: the ground behind, the edge over the cover only while selected
    assert ".background(alignment: .top) { MacTileGround(key: key, selected: selected, hover: hover) .padding(EdgeInsets(" \
           "top: side + CGFloat(MacLook.tileWordsGap) - rise, leading: -reach, bottom: -rise, trailing: -reach)) }" in words
    assert ".overlay(alignment: .top) { if selected { edge(side) } }" in words
    edge = flat(body(grounds, "private func edge(_ side: CGFloat) -> some View"))
    assert "DWPalette.selbd" in edge and ".allowsHitTesting(false)" in edge and ".accessibilityHidden(true)" in edge
    ground = flat(body(grounds, "private struct MacTileGround: View"))
    assert "let lit = !selected && hover.key == AnyHashable(key)" in ground
    assert ("if selected { Rectangle().fill(DWPalette.selbg) Rectangle().strokeBorder(DWPalette.selbd, lineWidth: 1) } "
            "else if lit { MacPalette.pointerGround }") in ground
    # (7 Dec, moved from "the cover's click is still the viewer's": James, "Library only") no click of the cover's own
    # on either Grid's tile - LibraryTile without tileCoverOpens (MacTileCover gone with it), the Artists Grid without
    # artistTileOpens - so a click there is the tile's button's, which selects. MacArtistTile stays for Similar Artists,
    # an artist's page's, outside the Library (test_ios_cover_full_size.py's test_outside_the_library_covers_still_open)
    tile = flat(bare(TILES))
    assert "tileCoverOpens" not in tile and "leadingCoverClick" not in tile and "coverAction" not in tile
    clicks = bare(APP / "Mac" / "Components" / "MacCoverClick.swift")
    assert "MacTileCover" not in clicks and "TileCoverHit" not in clicks
    part = flat(body(clicks, "struct MacArtistTile: ViewModifier"))
    assert ".onTapGesture { open() }" in part and ".allowsHitTesting(opens)" in part
    artists = flat(bare(APP / "Mac" / "Library" / "MacArtistsPage.swift"))
    assert "artistTileOpens" not in artists and "coverClick" not in artists
    # the artist's tile's words selected in the selection's colour; the words under the picture by .mtile > .w's gap
    assert ".foregroundStyle(on ? DWPalette.selt : DWPalette.head)" in artists
    assert ".foregroundStyle(on ? DWPalette.selt : DWPalette.t2)" in artists
    assert "VStack(spacing: CGFloat(MacLook.tileWordsGap)) {" in artists


# ----------------------------------------------------------------------------- tooltips (Q12)

#? each list's name cells and the Grid tiles' names: the whole words, always (SwiftUI can't say a Text was cut short)
HELP = {
    "Mac/Library/MacAlbumsPage.swift": ["Text(album.name ?? \"\") .help(album.name ?? \"\")",
                                        "{ open(album) }) .help(album.name ?? \"\")",
                                        # (U6b's review) the Artist column
                                        "Text(album.artist ?? \"\") .help(album.artist ?? \"\")",
                                        # (C1) the Genre column, hidden until ticked
                                        "Text(album.genre ?? \"\") .help(album.genre ?? \"\")",
                                        # (Albums' Format, Quality and Size) Format's and Quality's: every kind, a
                                        # line each, while either is marked ("+1"), nothing while neither is
                                        "MacReadout(words: cell.words) .help(cell.help)",
                                        'case "format": readout(', 'case "quality": readout('],
    "Mac/Library/MacArtistsPage.swift": ["Text(artist.name ?? \"\") .help(artist.name ?? \"\")",
                                         ".lineLimit(1) .help(artist.name ?? \"\")"],
    "Mac/Library/MacPlaylistsPage.swift": ["Text(playlist.name) .help(playlist.name)"],
    "Mac/Settings/MacDownloadedPage.swift": ["Text(row.album?.name ?? PlayerWords.untitled) "
                                            ".help(row.album?.name ?? PlayerWords.untitled)",
                                            "Text(row.name) .help(row.name)",
                                            # (U6b's review) the Artist column
                                            "Text(row.album?.artist ?? \"\") .foregroundStyle(DWPalette.t2) "
                                            ".help(row.album?.artist ?? \"\")"],
    "Mac/Album/MacPlaylistPage.swift": ["Text(song.title ?? \"\") .help(song.title ?? \"\")",
                                        ".foregroundStyle(DWPalette.t2) .help(artist)",
                                        # (C1) the Artist column, hidden until ticked: the album page's cell
                                        'case "artist": MacSongArtist(song: song)',
                                        "Text(song.album ?? \"\") .foregroundStyle(DWPalette.t2) .help(song.album ?? \"\")"],
    "Mac/Album/MacAlbumPage.swift": ["Text(song.title ?? \"\") .help(song.title ?? \"\")",
                                     ".foregroundStyle(DWPalette.t2) .help(artist)",
                                     # (C1) the Artist column, hidden until ticked - one cell for both song lists
                                     'case "artist": MacSongArtist(song: song)',
                                     "struct MacSongArtist: View { let song: Song var body: some View { "
                                     "Text(song.artist ?? \"\").help(song.artist ?? \"\").foregroundStyle(DWPalette.t2) } }"],
    #? (Quality in the album editor) Edit album's Tags: Title's whole words, Quality taking room from it, and Quality's
    #? format and quality always; the header's line every kind of file when they differ
    "Mac/Edit/MacTagsTab.swift": ["Text(file.title ?? file.filename) .help(file.title ?? file.filename)",
                                  "MacReadout(words: cell.words) .help(cell.help) .accessibilityLabel(cell.spoken)"],
    "Mac/Edit/MacEditHeader.swift": ["Text(facts.words)", ".help(facts.help) .accessibilityLabel(facts.spoken)"],
}


def test_every_name_has_its_tooltip():
    for name, wanted in HELP.items():
        # the words read whole (a literal's contents are the point here), the comments set aside
        code = flat(re.sub(r"//[^\n]*", "", (APP / name).read_text(encoding="utf-8")))
        for each in wanted:
            assert each in code, (name, each)
    # never inside LibraryTile: the Mac page lays it on the tile
    assert ".help(" not in bare(TILES)
