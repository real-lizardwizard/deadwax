"""The sidebar and the panel drag (U5b - notes/ios.md "The sidebar and the panel drag (U5b)", App Design's answers 13-17,
19 and 20 of 4 Dec): on the Mac the sidebar's right edge drags it 200 to 280 and the side panel's left edge drags it
400 to 520, each kept on this Mac; the sidebar shows or hides as it was left, and the panel opens again on the tab last
shown (never Sources). The iPhone reads and writes none of it.

Read from the source, as every test of the app's look is: nothing here builds or runs the app (the builds and the Mac
checks 912-921 do). Core's rules - the limits, what's kept read back, the Mac's crossing against the web's vectors, a
drawer's 200, a drag's ends, VoiceOver's step - are DeadwaxKit's MacFrameSizesTests. The sidebar's least (200) is
measured here, in the app's own fonts (ios_fonts.py)."""

import importlib.util
import math
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"

FRAME = "Root/DesktopFrame.swift"
STORE = "Root/MacFrameStore.swift"
ROUTES = "Shared/Routes.swift"
PANELS = "Player/MacPanels.swift"
SIDEBAR = "Root/MacSidebarView.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_mac_frame_sizes_{name}",
                                                  Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")
fonts = _load("ios_fonts")


def bare(text: str) -> str:
    """The source as code alone: its comments and its literals' contents blanked."""
    return reader.views(text)[1]


def flat(code: str) -> str:
    return re.sub(r"\s+", " ", code)


def source(name: str) -> str:
    return (APP / name).read_text(encoding="utf-8")


def core(name: str) -> str:
    return (CORE / name).read_text(encoding="utf-8")


def app_sources() -> dict[str, str]:
    return {path.relative_to(APP).as_posix(): bare(path.read_text(encoding="utf-8"))
            for path in sorted(APP.rglob("*.swift"))}


def body(code: str, opening: str) -> str:
    """What `opening`'s braces hold, the braces with it: `opening` ends at, or just before, its `{`."""
    start = code.index(opening)
    brace = code.index("{", start + len(opening) - 1)
    depth = 0
    for end in range(brace, len(code)):
        depth += {"{": 1, "}": -1}.get(code[end], 0)
        if depth == 0:
            return code[start:end + 1]
    raise AssertionError(f"{opening}: never closed")


def look(name: str) -> float:
    return float(re.search(rf"public static let {name}: Double = ([0-9.]+)\n", core("MacLook.swift")).group(1))


def size(case: str) -> float:
    """A Mac text size, Typeface.Mac.Size's."""
    mac = body(source("Shared/Typeface.swift"), "enum Mac {")
    return float(re.search(rf"case {case} = ([0-9.]+)", mac).group(1))


# ----------------------------------------------------------------------------- the sidebar's least, measured

# Every row of the sidebar that isn't a name someone chose (a playlist's or a pin's, cut to fit by design): each as Core
# words it and as the sidebar draws it (`.titled`), its count beside it where it has one - at its widest, "99+".
FIXED_ROWS = [("Requests", "Requests", True), ("Albums", "Albums", False), ("Artists", "Artists", False),
              ("Songs", "Songs", False), ("Downloaded", "Downloaded", False),
              ("All playlists", "All Playlists", False), ("Edit an album", "Edit an Album", False),
              ("Needs a look", "Needs a Look", True), ("Library care", "Library Care", False),
              ("People", "People", False), ("Server settings", "Server Settings", False),
              ("Event log", "Event Log", False), ("Settings", "Settings", False)]


def test_the_sidebar_reads_whole_at_its_least():
    """(App Design's answer 13; check 913) The sidebar drags down to 200 - or, were a page's name in it cut there, to
    the narrowest width where none is. Measured in the app's fonts: every fixed row in its semibold (a row lit, the
    widest it draws), its count at "99+", the Library heading with its Yours | All switch, Manage's folded head with
    its count and chevron, the wordmark - none needs more than 165 of the 200, so the least is 200."""
    side = bare(source(SIDEBAR))
    core_words = "\n".join(path.read_text(encoding="utf-8") for path in sorted(CORE.glob("*.swift")))
    # the sidebar's own paddings (.side: 12px 10px 8px), a row's (.nav: 0 8px) and a heading's (.navh: 13px 8px 4px)
    assert ".padding(EdgeInsets(top: 12, leading: 10, bottom: 8, trailing: 10))" in side
    assert ".padding(.leading, sub ? 20 : 8)" in side and ".padding(.trailing, 8)" in side
    assert side.count(".padding(EdgeInsets(top: 13, leading: 8, bottom: 4, trailing: 8))") == 2
    assert "HStack(spacing: 8) {" in side
    around = 10 + 10 + 8 + 8
    base, label, count, brand = size("base"), size("label"), size("count"), size("brand")
    # .count: padding 0 5px, min-width 18px, in the mono face at 11, semibold
    chip = source("Look/DWChip.swift")
    assert ".padding(.horizontal, 5)" in chip and ".frame(minWidth: 18)" in chip
    badge = max(18.0, fonts.readout("99+", count, bold=True) + 2 * 5)
    assert "99+" in core_words
    needs = {}
    for words, drawn, counted in FIXED_ROWS:
        assert f'"{words}"' in core_words, words
        assert drawn.lower() == words.lower()
        needs[drawn] = around + fonts.words(drawn, base, "semibold") + (8 + badge if counted else 0)
    # Library's heading: its words, 8, the switch (.seg button: 0 8px a segment on the Mac, the control 1 in each side)
    assert re.search(r"segmentPadding: 8,", core("DWLook.swift"))
    assert ".padding(.horizontal, 1)" in source("Look/DWSegmented.swift")
    switch = sum(fonts.words(one, label, "semibold") + 2 * 8 for one in ("Yours", "All")) + 2
    assert '"Yours"' in core_words and '"All"' in core_words and '"Library"' in core_words
    needs["Library heading"] = around + fonts.words("Library", label, "semibold") + 8 + switch
    # Manage folded: its words, 8, its count, 8, the chevron (an 8-point symbol: counted at half as wide again)
    assert '"Manage"' in core_words
    assert "Typeface.symbol(size: 8, weight: .bold)" in side
    needs["Manage folded"] = around + fonts.words("Manage", label, "semibold") + 8 + badge + 8 + 8 * 1.5
    # the wordmark (.brand: padding 0 8px, 19 bold)
    assert '"deadwax"' in core_words
    needs["deadwax"] = 10 + 8 + fonts.words("deadwax", brand, "bold") + 8 + 10
    widest = max(needs, key=needs.get)
    least = look("sidebarLeast")
    assert least == max(200.0, math.ceil(needs[widest])), (widest, needs[widest])
    assert all(need <= least for need in needs.values()), needs
    #? the measure as it stands (4 Dec): the Library heading the widest, 164.3 - 35 to spare at 200
    assert widest == "Library heading" and round(needs[widest], 1) == 164.3


# ----------------------------------------------------------------------------- the limits

def test_the_sizes_are_macLooks_and_name_no_number_of_their_own():
    """(Answers 13, 14, 16 and 19) Every width MacFrameSizes holds is a MacLook token's (tested against App Design's
    answers by test_ios_mac_look.py): the ranges, a drawer's 200, a drag's step."""
    sizes = bare(core("MacFrameSizes.swift"))
    assert set(re.findall(r"\b\d+(?:\.\d+)?\b", sizes)) == {"0"}, "a raw width in MacFrameSizes (0: a page's least)"
    for reads in ("MacLook.sidebarLeast...MacLook.sidebarMost", "MacLook.panelWidth...MacLook.panelMost",
                  "page - MacLook.pageBesideDrawer", "MacLook.edgeStep"):
        assert reads in sizes, reads
    assert ("MacFrame.panelStyle(width: width - (sidebar - MacLook.sidebarWidth) - (panel - MacLook.panelWidth))"
            in sizes), "the Mac's crossing: MacFrame's at the default widths"
    assert (look("sidebarLeast"), look("sidebarWidth"), look("sidebarMost")) == (200, 220, 280)
    assert (look("panelWidth"), look("panelMost"), look("pageBesideDrawer")) == (400, 520, 200)


def test_the_strip_lies_inside_the_part_it_sizes():
    """(Answer 16) The strip that drags an edge is MacLook.edgeHandle (8) wide and lies inside the part it sizes, from
    its rule: within the sidebar's own trailing padding (10), and within every inset the panel's tabs and pages keep
    from its left edge - so none of the page is under it, nor the sidebar's rows, nor the panel's tabs or controls.
    (U5b's review) A Queue row's cell gives the strip its empty inset, and a docked Lyrics line (LyricsView's Button,
    phone-shared, its hit area from the panel's edge) its first 8 points; check 921 clicks a line's words."""
    handle = look("edgeHandle")
    side = bare(source(SIDEBAR))
    trailing = float(re.search(r"\.padding\(EdgeInsets\(top: 12, leading: 10, bottom: 8, trailing: (\d+)\)\)",
                               side).group(1))
    assert handle <= trailing
    #? the sidebar's own rule stays its own, at its right - the lit rule drawn over it
    assert ".overlay(alignment: .trailing) { DWRule(colour: DWPalette.frame, vertical: true) }" in side
    panels = source(PANELS)
    dock = body(bare(panels), "enum DockLook {")
    insets = {name: float(value) for name, value in
              re.findall(r"static let (side|headerSide|rowInset|rowSide): CGFloat = (\d+)", dock)}
    insets["lyricsHeader"] = float(re.search(r"static let lyricsHeader = EdgeInsets\(top: \d+, leading: (\d+),",
                                             dock).group(1))
    #? (Mac Sources on the page, S4) the panel's head is its name, 12 in (`headerSide`, above): no folder tabs in the
    #? panel any more, so their inset is no longer the panel's
    assert "MacFolderTabs" not in bare(panels) and ".padding(.horizontal, DockLook.headerSide)" in bare(panels)
    assert set(insets) == {"side", "headerSide", "rowInset", "rowSide", "lyricsHeader"}
    assert all(handle <= inset for inset in insets.values()), insets
    # the strip within each part: the sidebar's at its right, over its rule; the panel's at its left, from its rule
    frame = bare(source(FRAME))
    edge = body(frame, "struct FrameEdge: View {")
    assert "ZStack(alignment: part == .sidebar ? .trailing : .leading) {" in edge
    assert ".frame(width: CGFloat(MacLook.edgeHandle))" in edge


# ----------------------------------------------------------------------------- the frame

def test_the_frame_draws_the_widths_kept_or_dragged():
    """(Answers 13-15) The desktop frame draws the sidebar and the panel at the widths this Mac keeps - a drag's while
    one runs - the panel held as a drawer to leave 200 of the page, and its place the Mac's own crossing."""
    frame = bare(source(FRAME))
    root = frame[frame.index("struct DesktopFrame"):frame.index("struct FrameEdge: View {")]
    for line in ("@State private var sidebarDrag: Double?", "@State private var panelDrag: Double?",
                 "@State private var overEdge: FrameEdge.Part?",
                 "private var sidebarWidth: Double { sidebarDrag ?? frameSizes.sidebarWidth }",
                 "MacFrameSizes.panelDrawn(panelDrag ?? frameSizes.panelWidth, page: pageWidth)",
                 "MacFrameSizes.page(window: width, sidebar: sidebarWidth, shown: navigation.macSidebarShown)",
                 "MacFrameSizes.panelStyle(width: width, sidebar: sidebarWidth, panel: panelWidth)",
                 "private var frameSizes: MacFrameStore { MacFrameStore.shared }"):
        assert line in root, line
    view = body(root, "var body: some View {")
    sidebar = body(view, "if navigation.macSidebarShown {")
    order = [sidebar.index(part) for part in ("MacSidebarView()", ".frame(width: CGFloat(sidebarWidth))",
                                              ".overlay(alignment: .trailing) { sidebarEdge }")]
    assert order == sorted(order)
    panel = body(view, "if let panel {")
    order = [panel.index(part) for part in ("rule", "MacPanel(tab: panel, width: panelWidth)", ".shadow(",
                                            ".overlay(alignment: .leading) { panelEdge }")]
    assert order == sorted(order)
    assert "CGFloat(panelWidth) + hairline : 0)" in view
    # no raw width of MacLook's left in the frame: the sidebar and the panel as drawn, nothing else
    assert "MacLook.sidebarWidth" not in root and "MacLook.panelWidth" not in root
    assert "MacFrame.panelStyle(" not in root
    # the page is handed no width: a drag changes the frame's widths alone, never the page's views
    page = body(root, "private var page: some View {")
    for name in ("sidebarWidth", "panelWidth", "sidebarDrag", "panelDrag", "pageWidth"):
        assert name not in page, name
    # the system's split views and inspector stay out: the frame is the hand-made HStack it always was
    for name in ("NavigationSplitView", ".inspector(", "HSplitView"):
        assert name not in frame, name


def test_a_drag_moves_only_the_widths_and_keeps_once_as_it_ends():
    """(What to guard) A drag changes only the frame's width under the pointer (`sidebarDrag`, `panelDrag`) as it
    moves, and the width is kept (MacFrameStore's keep) once, as it ends - the panel dragged from the width drawn as it
    began; VoiceOver's step kept at once."""
    frame = bare(source(FRAME))
    for edge, kept, drag in (("private var sidebarEdge: some View {", "keep(sidebar:", "sidebarDrag"),
                             ("private var panelEdge: some View {", "keep(panel:", "panelDrag")):
        part = body(frame, edge)
        moved = part[part.index("dragged:"):part.index("ended:")]
        ended = part[part.index("ended:"):part.index("cancelled:")]
        cancelled = part[part.index("cancelled:"):part.index("stepped:")]
        stepped = part[part.index("stepped:"):]
        assert "frameSizes.keep(" not in moved and f"{drag} = MacFrameSizes." in moved
        assert ended.count("frameSizes.keep(") == 1 and kept in ended and f"{drag} = nil" in ended
        assert ended.index("frameSizes.keep(") < ended.index(f"{drag} = nil")
        # (U5b's review, fix 1) a drag cancelled keeps nothing and lets its width go
        assert "frameSizes.keep(" not in cancelled and f"{drag} = nil" in cancelled
        assert stepped.count("frameSizes.keep(") == 1 and kept in stepped and drag not in stepped
    sidebar = body(frame, "private var sidebarEdge: some View {")
    assert "MacFrameSizes.sidebarDragged(from: frameSizes.sidebarWidth, by: by)" in sidebar
    assert "MacFrameSizes.sidebarStepped(from: frameSizes.sidebarWidth, wider: wider)" in sidebar
    panel = body(frame, "private var panelEdge: some View {")
    assert "let drawn = MacFrameSizes.panelDrawn(frameSizes.panelWidth, page: pageWidth)" in panel
    assert "MacFrameSizes.panelDragged(from: drawn, by: by, page: pageWidth)" in panel
    assert "MacFrameSizes.panelStepped(from: drawn, wider: wider, page: pageWidth)" in panel
    # the widths are kept nowhere else: only the edges' ends and steps write them
    assert frame.count("frameSizes.keep(") == 4


def test_a_drag_cancelled_leaves_the_edge_unlit_and_its_width_as_kept():
    """(U5b's review, fix 1, as App Design ruled) SwiftUI calls no `onEnded` for a drag cancelled - its strip taken
    away under it (Escape, a tab's key or the Queue ending closing the panel; ⌃⌘S putting the sidebar away) - so a drag
    width cleared only there stayed: the edge lit as it came back and the part drawn at the drag's width (the
    sidebar's feeding the crossing). FrameEdge holds the travel in `@GestureState` - put back to nil however the drag
    stops - and reports that as `cancelled`, as its going does: the part's drag width let go and the edge unlit."""
    frame = bare(source(FRAME))
    edge = body(frame, "struct FrameEdge: View {")
    assert "@GestureState private var travel: Double?" in edge and "let cancelled: () -> Void" in edge
    gesture = edge[edge.index(".gesture(DragGesture("):edge.index(".onEnded {")]
    assert (".updating($travel) { (drag: DragGesture.Value, held: inout Double?, _: inout Transaction) -> Void in\n"
            "                        held = Double(drag.translation.width)\n") in gesture
    assert ".onChange(of: travel == nil) { (_: Bool, released: Bool) -> Void in\n            if released { letGo() }" \
        in edge
    assert ".onDisappear { letGo() }" in edge
    let_go = body(edge, "private func letGo() {")
    # unlit - the hover let go as the drag width is - and the part's drag width let go
    assert "if over == part { over = nil }" in let_go and "cancelled()" in let_go
    assert let_go.count("cancelled()") == 1 and edge.count("letGo()") == 3
    for edge_view, drag in (("private var sidebarEdge: some View {", "sidebarDrag"),
                            ("private var panelEdge: some View {", "panelDrag")):
        part = body(frame, edge_view)
        cancelled = part[part.index("cancelled: { () -> Void in"):part.index("stepped:")]
        assert flat(cancelled) == f"cancelled: {{ () -> Void in {drag} = nil }}, ", cancelled
        # lit while it drags: the drag width let go is the edge unlit
        assert f"{drag} != nil" in part


def test_a_capped_drawer_keeps_only_a_width_it_moved_to():
    """(U5b's review, fix 2) A drawer in a small window is drawn narrower than the width kept, and a drag or a step on
    its edge starts from the width drawn: one that ends there - held at the cap, or back where it began - keeps nothing,
    so the width kept stands (MacFrameSizes.panelKept; Core's aCappedDrawerKeepsOnlyAWidthItMovedTo holds App Design's
    cases: 520 kept, drawn 460 at 880 with the sidebar at 220 - a drag to 440 keeps 440, one or a step ending at 460
    keeps nothing). The sidebar has no cap - drawn at the width kept in every window - so the store's own guard is the
    same rule for it."""
    frame = bare(source(FRAME))
    panel = body(frame, "private var panelEdge: some View {")
    ended = panel[panel.index("ended:"):panel.index("cancelled:")]
    stepped = panel[panel.index("stepped:"):]
    assert flat(ended) == ("ended: { (by: Double) -> Void in let to = MacFrameSizes.panelDragged(from: drawn, by: by, "
                           "page: pageWidth) if let moved = MacFrameSizes.panelKept(to, drawn: drawn) { "
                           "frameSizes.keep(panel: moved) } panelDrag = nil }, "), ended
    assert flat(stepped) == ("stepped: { (wider: Bool) -> Void in let to = MacFrameSizes.panelStepped(from: drawn, "
                             "wider: wider, page: pageWidth) if let moved = MacFrameSizes.panelKept(to, drawn: drawn) { "
                             "frameSizes.keep(panel: moved) } }) }"), stepped
    sizes = bare(core("MacFrameSizes.swift"))
    assert "public static func panelKept(_ to: Double, drawn: Double) -> Double? {\n        to == drawn ? nil : to" in sizes
    # the sidebar: never drawn but at the width kept, so nothing to hold back - the store writes only a change
    assert "private var sidebarWidth: Double { sidebarDrag ?? frameSizes.sidebarWidth }" in frame
    assert "guard held != sidebarWidth else { return }" in bare(source(STORE))


def test_the_edge_is_lit_under_the_pointer_and_while_dragged_and_a_click_does_nothing():
    """(Answer 16) Under the pointer (`.onHover`, as the Queue's keys hear it) and while it drags, an edge's rule is
    drawn in the selection's edge colour, one point wide, the part's height; a press that doesn't move is no drag, and
    there is no click or double-click. (11 Dec, James's word overruling answer 16's "no resize pointer") The resize
    cursor is Platform's MacResizeCursor, AppKit's through the runtime and held in Platform's Mac half alone - so
    nothing of SwiftUI's pointerStyle, UIKit's pointer or NSCursor is in FrameEdge itself (test_ios_mac_resize_cursor.py
    pins its calls)."""
    frame = bare(source(FRAME))
    edge = body(frame, "struct FrameEdge: View {")
    assert "enum Part: Hashable {" in edge and "case sidebar, panel" in edge
    assert ".onHover { (inside: Bool) -> Void in" in edge
    assert "if inside {\n                        over = part\n                    } else if over == part {" in edge
    # put away under the pointer it hears no leaving: its lighting let go as it goes, so it isn't lit as it comes back
    assert ".onDisappear { letGo() }" in edge and "if over == part { over = nil }" in body(edge, "private func letGo() {")
    assert ".gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)" in edge
    assert ".onChanged { (drag: DragGesture.Value) -> Void in dragged(Double(drag.translation.width)) }" in edge
    assert ".onEnded { (drag: DragGesture.Value) -> Void in ended(Double(drag.translation.width)) })" in edge
    lit = body(edge, "if lit {")
    assert "DWRule(colour: DWPalette.selbd, vertical: true)" in lit and ".allowsHitTesting(false)" in lit
    assert "struct DWRule: View {" in bare(source("Look/DWRaised.swift"))
    assert ".frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)" in bare(source("Look/DWRaised.swift"))
    assert ".frame(maxHeight: .infinity)" in edge
    assert "lit: overEdge == .sidebar || sidebarDrag != nil" in frame
    assert "lit: overEdge == .panel || panelDrag != nil" in frame
    for name in ("onTapGesture", "TapGesture", "count: 2", "pointerStyle", "NSCursor", "UIPointer", "hoverEffect"):
        assert name not in edge, name
    assert frame.count("FrameEdge(") == 2


def test_voiceover_adjusts_an_edge():
    """(Answer 19, as recommended) To VoiceOver each edge is one adjustable element - its name, its width - a step
    (MacLook.edgeStep, 10) wider or narrower at a time."""
    frame = bare(source(FRAME))
    edge = body(frame, "struct FrameEdge: View {")
    for line in (".accessibilityElement(children: .ignore)",
                 ".accessibilityLabel(part == .sidebar ? MacFrameSizes.Words.sidebar : MacFrameSizes.Words.panel)",
                 ".accessibilityValue(value)",
                 ".accessibilityAdjustableAction { (direction: AccessibilityAdjustmentDirection) -> Void in",
                 "case .increment: stepped(true)", "case .decrement: stepped(false)"):
        assert line in edge, line
    assert "value: MacFrameSizes.Words.points(sidebarWidth)" in frame
    assert "value: MacFrameSizes.Words.points(panelWidth)" in frame
    words = core("MacFrameSizes.swift")
    assert 'public static let sidebar = "Sidebar width"' in words
    assert 'public static let panel = "\\(MacDock.Words.spoken) width"' in words


# ----------------------------------------------------------------------------- what's kept

def test_the_widths_are_kept_in_one_store_the_frame_alone_reads():
    """(Answers 13 and 14) MacFrameStore keeps the two widths on this Mac (UserDefaults), as MacRowSizeStore keeps
    Row Size: read as the app opens, held to their limits, written only as they change - and only the frame asks it."""
    store = bare(source(STORE))
    for line in ("@MainActor", "@Observable", "final class MacFrameStore {", "static let shared = MacFrameStore()",
                 "private(set) var sidebarWidth: Double", "private(set) var panelWidth: Double",
                 "@ObservationIgnored private let defaults: UserDefaults",
                 "MacFrameSizes.sidebarWidth(saved: defaults.object(forKey: MacFrameSizes.sidebarWidthKey) as? Double)",
                 "MacFrameSizes.panelWidth(saved: defaults.object(forKey: MacFrameSizes.panelWidthKey) as? Double)"):
        assert line in store, line
    for side in ("sidebar", "panel"):
        keep = body(store, f"func keep({side} width: Double) {{")
        assert f"let held = MacFrameSizes.{side}Width(saved: width)" in keep
        assert f"guard held != {side}Width else {{ return }}" in keep
        assert f"defaults.set(held, forKey: MacFrameSizes.{side}WidthKey)" in keep
        assert keep.index("guard held") < keep.index("defaults.set(") < keep.index(f"{side}Width = held")
    assert store.count("defaults.set(") == 2
    # the store named by the frame alone, its keys by the store alone; nothing else keeps them
    sources = app_sources()
    named = sorted(name for name, code in sources.items() if "MacFrameStore" in code)
    assert named == sorted([STORE, FRAME]), named
    for key in ("MacFrameSizes.sidebarWidthKey", "MacFrameSizes.panelWidthKey"):
        assert [name for name, code in sources.items() if key in code] == [STORE], key
    for key in ("MacFrameSizes.sidebarShownKey", "MacFrameSizes.panelTabKey"):
        assert [name for name, code in sources.items() if key in code] == [ROUTES], key
    assert not any("@AppStorage(MacFrameSizes" in code for code in sources.values())


def test_the_sidebar_shown_and_the_tab_are_kept_on_the_mac_alone():
    """(Answers 17 and 20) AppNavigation keeps whether the sidebar shows and the panel's tab on the Mac as they change,
    and reads them back as the app opens - the tab never Sources; the iPhone reads and writes neither. A sign-out
    (`reset`) closes the panel as it always did, and closed is what's kept; the sidebar stays as it is."""
    routes = bare(source(ROUTES))
    shown = routes[routes.index("var macSidebarShown = AppNavigation.keptSidebarShown() {"):]
    shown = body(shown, "var macSidebarShown = AppNavigation.keptSidebarShown() {")
    assert "guard Platform.mac, macSidebarShown != oldValue else { return }" in shown
    assert "UserDefaults.standard.set(macSidebarShown, forKey: MacFrameSizes.sidebarShownKey)" in shown
    tab = body(routes, "private(set) var macPanel: MacDock.Tab? = AppNavigation.keptPanel() {")
    assert "guard Platform.mac, macPanel != oldValue else { return }" in tab
    assert "UserDefaults.standard.set(MacFrameSizes.saved(macPanel), forKey: MacFrameSizes.panelTabKey)" in tab
    kept = body(routes, "nonisolated private static func keptSidebarShown() -> Bool {")
    assert kept.index("guard Platform.mac else { return true }") < kept.index("MacFrameSizes.sidebarShown(saved: ")
    assert "UserDefaults.standard.object(forKey: MacFrameSizes.sidebarShownKey) as? Bool" in kept
    kept = body(routes, "nonisolated private static func keptPanel() -> MacDock.Tab? {")
    assert kept.index("guard Platform.mac else { return nil }") < kept.index("MacFrameSizes.tab(saved: ")
    assert "UserDefaults.standard.string(forKey: MacFrameSizes.panelTabKey)" in kept
    # a sign-out closes the panel as before - and so keeps it closed - and leaves the sidebar as it is
    reset = body(routes, "func reset() {")
    assert "macPanel = nil" in reset and "macSidebarShown" not in reset
    assert routes.count("UserDefaults.standard.set(") == 2


def test_the_panel_is_as_wide_as_the_frame_hands_it():
    """(Answer 14) MacPanel takes its width from the frame - its one change in U5b: the tabs, their pages and the kept
    layers (Speed B) are as they were, so a drag rebuilds none of them."""
    panels = bare(source(PANELS))
    panel = body(panels, "struct MacPanel: View {")
    assert "let tab: MacDock.Tab\n    let width: Double" in re.sub(r"\n\s*\n", "\n", panel)
    assert ".frame(width: CGFloat(width))" in panel
    assert "MacLook.panelWidth" not in panels
    frame = bare(source(FRAME))
    assert frame.count("MacPanel(") == 1 and "MacPanel(tab: panel, width: panelWidth)" in frame


def test_the_iphone_draws_none_of_it():
    """(Answer 20) Nothing on the phone changes: the edges, the store and the sizes are named only by the desktop
    frame, AppNavigation's Mac-only properties and the store itself."""
    sources = app_sources()
    for name, allowed in (("FrameEdge", [FRAME]), ("MacFrameStore", [STORE, FRAME]),
                          ("MacFrameSizes", [STORE, FRAME, ROUTES])):
        found = sorted(file for file, code in sources.items() if name in code)
        assert found == sorted(allowed), (name, found)
