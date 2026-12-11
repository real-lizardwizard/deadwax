"""
The iPhone Library's pages clear the play bar at their foot (notes/ios.md "The Library's foot"; James, 10 Dec: "The play
bar at the bottom cuts off the bottom of the library if you scroll all the way down").

Every page a tab's stack shows takes its room from `clearsPlayer()` on itself (TabStack's root, appRoutes' pushed
pages) - but the Library's pager's pages had it only by inheritance, through the horizontal ScrollView, and their
lists ran under the bar. Since 11 Dec the pager takes none of the stack's bottom safe area on the phone (`pagerToFoot`,
every region - a `.container` there would let the keyboard's inherited inset back) and each page takes its own, once,
where every page of it is drawn (`pageFoot`): the notice's and the bar's room (`playerClearance`) over the window's foot
(`screenFoot`, set by MainTabs alone: the home indicator's, or the keyboard's over the window and never less). Debug's
Library Foot line reads a page's foot and its bottom safe area, nothing that moves with a swipe or a scroll.

Read from the Swift source, both paths: the phone's, and the Mac's - the helpers `self` there and `screenFoot` never set,
MainTabs being the phone's alone - so the Mac's borrowed pages are as they were.
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
PAGES = ("Library/AlbumsScreen.swift", "Library/ArtistsScreen.swift", "Library/SongsScreen.swift",
         "Playlists/PlaylistsScreen.swift")


def code(name: str) -> str:
    """A Swift file of App/ with its // comments blanked."""
    return re.sub(r"//[^\n]*", "", (APP / name).read_text(encoding="utf-8"))


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def app() -> dict[str, str]:
    """Every Swift file of App/, by its path under it, comments blanked."""
    names = [path.relative_to(APP).as_posix() for path in sorted(APP.rglob("*.swift"))]
    return {name: code(name) for name in names}


def body(text: str, start: str) -> str:
    """What the braces after `start` hold, up to their partner."""
    opened = text.index("{", text.index(start))
    depth = 0
    for index in range(opened, len(text)):
        depth += {"{": 1, "}": -1}.get(text[index], 0)
        if depth == 0:
            return text[opened + 1:index]
    raise AssertionError("unbalanced braces")


def test_every_pager_page_takes_its_room_once_where_all_are_drawn():
    files = app()
    view = flat(files["Library/LibraryView.swift"])
    # the pages are drawn in one place, the pager's ForEach - whatever pageView draws, a page a new LibraryPage case
    # brings included, takes the room there, inside the frame the pager gives it
    calls = [(name, found.start()) for name, text in files.items()
             for found in re.finditer(r"(?<!func )\bpageView\((?!of:)", text)]
    assert [name for name, _ in calls] == ["Library/LibraryView.swift"]
    assert ("pageView(each, albums: list, can: can, current: each == shownPage) .pageFoot(room) "
            ".containerRelativeFrame([.horizontal, .vertical])") in view
    # the room: the notice's and the bar's over the window's foot
    assert "let room = playerClearance + screenFoot" in view
    assert ("@Environment(\\.playerClearance) private var playerClearance "
            "@Environment(\\.screenFoot) private var screenFoot") in view
    # never twice: one page's room, one caller - no page of the pager, and nothing pushed, takes it or clearsPlayer too
    assert [name for name, text in files.items() for _ in re.finditer(r"\.pageFoot\(", text)] == [
        "Library/LibraryView.swift"]
    for name in PAGES:
        assert ".clearsPlayer()" not in files[name] and ".pageFoot(" not in files[name], name
    assert ".clearsPlayer()" not in files["Library/LibraryView.swift"]
    # the pager to the window's foot, once, on its own ScrollView
    assert [name for name, text in files.items() for _ in re.finditer(r"\.pagerToFoot\(\)", text)] == [
        "Library/LibraryView.swift"]
    pager = view[view.index("private func pager(albums: AlbumList)"):view.index("private func pageView(")]
    assert pager.index("ScrollView(.horizontal)") < pager.index(".pagerToFoot()") < pager.index(".pagerPhase(")


def test_the_pager_takes_none_of_the_stacks_foot_on_the_phone_and_the_mac_is_as_it_was():
    tabs = code("Root/MainTabs.swift")
    # both paths: the Mac's `self`; the phone's every bottom region ignored - no region named, the keyboard's too
    assert flat(body(tabs, "@ViewBuilder func pagerToFoot() -> some View")) == (
        "if Platform.mac { self } else { ignoresSafeArea(edges: .bottom) }")
    assert flat(body(tabs, "@ViewBuilder func pageFoot(_ room: CGFloat) -> some View")) == (
        "if Platform.mac { self } else { modifier(PageFoot(room: room)) }")
    # the page's room: clearsPlayer's clear inset, `room` tall, nothing to see or tap
    foot = flat(body(tabs, "private struct PageFoot: ViewModifier"))
    assert foot.endswith(".safeAreaInset(edge: .bottom, spacing: 0) { Color.clear .frame(height: room) "
                         ".allowsHitTesting(false) .accessibilityHidden(true) } }"), foot


def test_the_room_is_the_windows_and_set_on_the_phone_alone():
    files = app()
    tabs = flat(files["Root/MainTabs.swift"])
    assert "@Entry var screenFoot: CGFloat = 0" in tabs
    # set once, by MainTabs: the home indicator's room, or the keyboard's and never less
    setters = [name for name, text in files.items() for _ in re.finditer(r"\.environment\(\\\.screenFoot,", text)]
    assert setters == ["Root/MainTabs.swift"]
    assert ".environment(\\.screenFoot, keyboardUp ? max(keyboard, home) : home)" in tabs
    # ...which only the phone draws: the Mac's is the desktop frame
    root = flat(files["Root/RootView.swift"])
    assert "if MacFrame.drawsDesktop(Platform.device) { DesktopFrame() } else { MainTabs() }" in root
    assert [name for name, text in files.items() if "MainTabs()" in text] == ["Root/RootView.swift"]
    # the keyboard's room: its end frame in the app's window, from its show and its changes alone
    writes = re.findall(r"\bkeyboard\s*=(?!=)\s*([^\n]+)", files["Root/MainTabs.swift"])
    assert writes == ["Self.keyboardOverlap(note)", "Self.keyboardOverlap(note)"]
    overlap = flat(body(files["Root/MainTabs.swift"], "private static func keyboardOverlap("))
    assert "note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect" in overlap
    assert ("return max(0, window.bounds.maxY - window.convert(end, from: window.screen.coordinateSpace).minY)"
            in overlap)


def test_debugs_foot_line_reads_a_foot_and_an_inset_alone():
    files = app()
    foot = flat(body(files["Root/MainTabs.swift"], "private struct PageFoot: ViewModifier"))
    # a page's foot in the window and its bottom safe area - nothing a swipe or a scroll moves, so it writes when the
    # layout changes - read inside the page's inset, and written only when it changed
    assert ("Color.clear .ignoresSafeArea(edges: .bottom) .onGeometryChange(for: [CGFloat].self) { (page: GeometryProxy) "
            "-> [CGFloat] in [page.frame(in: .global).maxY, page.safeAreaInsets.bottom] }") in foot
    assert not re.search(r"minX|midX|contentOffset|UIScrollView|UIViewRepresentable|\.offset\(", foot)
    assert foot.index(".background {") < foot.index(".safeAreaInset(")
    assert "if debug.libraryFoot != line { debug.libraryFoot = line }" in foot
    assert [name for name, text in files.items() if re.search(r"\blibraryFoot\s*=(?!=)", text)] == [
        "Root/MainTabs.swift"]
    # Debug's line, the phone's alone, beside the Row line
    debug = (APP / "You" / "DebugView.swift").read_text(encoding="utf-8")
    assert 'if !Platform.mac {\n                HoldoutFact("Foot", model.libraryFoot ?? "Not read yet")\n            }' in debug
