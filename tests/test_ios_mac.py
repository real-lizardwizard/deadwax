"""
The Mac app, slice 1 (notes/ios.md "The Mac app, slice 1: it runs and plays"): the iPhone app's own code built for the
Mac through Mac Catalyst. What the App's sources must hold for it, read as Swift reads them (tests/test_ios_no_web_app.py's
reading: comments and string literals blanked, so a word in either is never code).

  - One switch, said once (the Mac app's plan 3.3): `#if targetEnvironment(macCatalyst)` in one App file,
    App/Shared/Platform.swift, and nowhere else; never `os(macOS)` (false on Catalyst - DeadwaxAudio's two picks of the
    macOS SDK's API for the package's own `swift test` on a Mac aside), `canImport(AppKit)` or AppKit (true there, and
    unusable), nor the Mac idiom asked; and no platform condition in DeadwaxCore, which takes the device as a value.
  - Pull to refresh only on the iPhone: every `.refreshable` through Platform.swift's one helper, which is SwiftUI's own
    on the iPhone and nothing in the Mac idiom (where UIKit refuses the refresh control with an exception).
  - The sign-in: the Keychain on the iPhone exactly as before, a file on the Mac (Core's SessionFile), through one
    SessionStore - read, saved and removed where the Keychain's was, and nothing about it logged.
  - The Mac's Now Playing says paused when it is (playbackState), the Mac is "Mac" to another device as the web calls
    it, and the window and menus are the Mac's alone.
  - (Slice 3, notes/ios.md "The Mac app, slice 3: the desktop frame") The Mac's window is always the desktop frame - the
    sidebar, the page, the side panels and the player bar - and never opens Now Playing; only the app's own window
    scene is shaped; the iPhone's tabs exactly as they were.
  - (Slice 7, notes/ios.md "The Mac app, slice 7: managing on a big screen") File > Save changes (⌘S) is Server settings'
    own button, from its page in front; the event log's lines selected and copied with the system's Edit > Copy; Edit
    album's sheet sized by the window; Manage's pages readable; Tab between the editor's fields; Return never applying;
    a run under way saying what ⌘Q does - each the iPhone's as before.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
KIT = IOS / "DeadwaxKit" / "Sources"
CORE = KIT / "DeadwaxCore"
PLATFORM = "Shared/Platform.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_mac_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")


def bare(text: str) -> str:
    """The source as code alone: its comments and its literals' contents blanked."""
    return reader.views(text)[1]


def app_sources() -> dict[str, str]:
    return {path.relative_to(APP).as_posix(): path.read_text(encoding="utf-8") for path in sorted(APP.rglob("*.swift"))}


def kit_sources() -> dict[str, str]:
    return {path.relative_to(IOS).as_posix(): path.read_text(encoding="utf-8") for path in sorted(KIT.rglob("*.swift"))}


# ----------------------------------------------------------------------------- one switch, said once

#? DeadwaxAudio's two: an API the macOS SDK has and the iOS SDK hasn't (or the other way), so the package builds for
#? its own `swift test` on a Mac. False on Catalyst, which builds against iOS's API - neither is a Mac decision.
OS_MACOS_ALLOWED = {
    "DeadwaxKit/Sources/DeadwaxAudio/StreamFetch.swift": 1,     # #if !os(macOS): the file protection class, iOS's
    "DeadwaxKit/Sources/DeadwaxAudio/EQUnit.swift": 1,          # #if os(macOS): .loadInProcess, macOS's alone
}
NEVER = {
    "canImport(AppKit)": re.compile(r"canImport\s*\(\s*AppKit\s*\)"),
    "import AppKit": re.compile(r"\bimport\s+AppKit\b"),
    "the Mac idiom asked": re.compile(r"userInterfaceIdiom\b[^\n]*\.mac\b|\.mac\b[^\n]*userInterfaceIdiom"),
    "isMacCatalystApp": re.compile(r"\bisMacCatalystApp\b"),
    "isiOSAppOnMac": re.compile(r"\bisiOSAppOnMac\b"),
}
CATALYST = re.compile(r"targetEnvironment\s*\(\s*macCatalyst\s*\)")
OS_MACOS = re.compile(r"\bos\s*\(\s*macOS\s*\)")


def test_one_switch_said_once_in_one_app_file():
    app = {name: bare(text) for name, text in app_sources().items()}
    kit = {name: bare(text) for name, text in kit_sources().items()}
    said = {name: len(CATALYST.findall(code)) for name, code in {**app, **kit}.items() if CATALYST.search(code)}
    assert said == {PLATFORM: 1}, f"targetEnvironment(macCatalyst) only in App/{PLATFORM}, once: {said}"
    platform = app[PLATFORM]
    assert re.search(r"^#if targetEnvironment\(macCatalyst\)$", platform, re.M)
    assert platform.count("\n#else\n") == 1 and platform.count("\n#endif\n") == 1
    assert len(re.findall(r"^\s*#if\b", platform, re.M)) == 1, "Platform.swift's one #if is the switch"
    # never another way of asking
    for name, code in {**app, **kit}.items():
        for what, pattern in NEVER.items():
            assert not pattern.search(code), f"{name}: {what} - the Mac is asked only through Platform.mac"
        found = len(OS_MACOS.findall(code))
        assert found == OS_MACOS_ALLOWED.get(name, 0), f"{name}: os(macOS) is false on Catalyst - use Platform.mac"
    # the App has no other compile condition of its own
    for name, code in app.items():
        if name != PLATFORM:
            assert not re.search(r"^\s*#if\b", code, re.M), f"{name}: an #if in the App outside Platform.swift"


def test_core_takes_the_device_as_a_value():
    for path in sorted(CORE.rglob("*.swift")):
        code = bare(path.read_text(encoding="utf-8"))
        conditions = re.findall(r"^\s*#(?:if|elseif)\b(.*)$", code, re.M)
        # DeckMaths' libc for its maths, on each platform the package builds - no rule depends on it; (P3a, App Design's)
        # ImageIO's strip and redraw of a picture of your own, the Apple half of OwnPicture's pure rules; (T8) and a cover's
        # middle square for the Apple TV's Top Shelf
        allowed = {"DeckMaths.swift": {" canImport(Darwin)", " canImport(Glibc)", " canImport(Musl)"},
                   "OwnPicturePreparing.swift": {" canImport(ImageIO)"},
                   "TopShelfPicture.swift": {" canImport(ImageIO)"}}.get(path.name, set())
        assert set(conditions) <= allowed, f"{path.name}: {conditions} - Core takes the device as a value (Device)"
    device = (CORE / "Device.swift").read_text(encoding="utf-8")
    assert "public enum Device: String, Sendable, CaseIterable {" in device
    #? (T0) and the Apple TV's, a target of its own whose Platform says it (test_ios_tv.py): the App's never does
    assert re.findall(r"^\s*case (\w+)$", bare(device), re.M) == ["iPhone", "mac", "tv"]
    platform = app_sources()[PLATFORM]
    assert "static var device: Device { mac ? .mac : .iPhone }" in platform
    assert not re.search(r"\bos\(tvOS\)", "".join(bare(text) for text in app_sources().values()))


def test_platform_is_the_iphones_exactly_as_before_on_the_iphone():
    """Platform.swift's iPhone side: nothing of the Mac's - SwiftUI's own pull to refresh, the scene as it was, nothing
    done at launch."""
    code = bare(app_sources()[PLATFORM])
    mac, phone = code.split("\n#else\n")
    phone = phone.split("\n#endif\n")[0]
    assert "static let mac = false" in phone and "static let mac = true" in mac
    assert re.search(r"func pullToRefresh\(_ action: @escaping @MainActor @Sendable \(\) async -> Void\) -> some View \{\s*"
                     r"refreshable\(action: action\)\s*\}", phone)
    assert re.search(r"func macWindow\(_ menus: MacCommands\) -> some Scene \{\s*self\s*\}", phone)
    assert re.search(r"static func launching\(\) \{\}", phone)
    # (slice 2) every helper the Mac's alone: the view itself on the iPhone - no key, no menu, no long press added.
    # (U3a's review) One exception since 3 Dec: `albumLongPress`, the phone's long press on its album tiles and rows
    # (App Design's answer 7), asserted on its own below - the one long press the iPhone's half adds, and it adds it
    # through AlbumLongPress alone
    assert "LongPressGesture" not in phone and "onLongPressGesture" not in phone
    assert phone.count("AlbumLongPress(") == 1
    for helper in (r"refreshCommand\(_ action: @escaping @MainActor @Sendable \(\) async -> Void\)",
                   r"macContextMenu<Items: View>\(@ViewBuilder _ items: \(\) -> Items\)",
                   # (U3a) a Grid tile's too (`tile`): its cover's play button, the Mac's alone
                   r"albumRightClick\(_ route: AlbumRoute, tile: Bool = false\)",
                   r"playlistRightClick\(_ route: PlaylistRoute\)",
                   r"escapeCloses\(_ on: @autoclosure \(\) -> Bool = true\)", r"returnCancels\(\)",
                   # (the Mac redesign, R1) Return on a redesigned dialog's one action, ← and → on the Mac's own
                   # controls
                   r"returnPresses\(\)", r"arrowKeys\(_ move: @escaping \(Int\) -> KeyPress\.Result\)",
                   # (R8's review) a table's ↑ ↓ Home End and Return, the Mac's alone
                   r"listKeys\(_ press: @escaping \(ListKey\) -> KeyPress\.Result\)",
                   # (U3b) the Mac's queue's Delete - the phone's queue takes a song out in Edit
                   r"deleteKey\(_ press: @escaping \(\) -> KeyPress\.Result\)",
                   # (R1's review) a launch screen's name for the window
                   r"namesWindow\(_ name: String\?\)",
                   r"findField\(_ focused: FocusState<Bool>\.Binding\)",
                   r"oneWindow\(\)", r"macSheet\(\)", r"keepsWindowOpen\(_ on: @autoclosure \(\) -> Bool\)",
                   r"readableOnMac\(\)", r"shapesWindow\(\)",
                   # (slice 6) the EQ's files: no Open panel, Save panel or drop of the Mac's on the iPhone
                   r"eqOpenPanel\(_ shown: Binding<Bool>, chosen: @escaping \(URL\) -> Void\)",
                   r"eqFileDrop\(_ dropped: @escaping \(EQImportItem\) -> Void\)",
                   r"eqSavePanel\(_ file: Binding<EQExportFile\?>\)",
                   # (slice 7) managing: no sheet size, menu page, Tab or Copy of the Mac's on the iPhone
                   r"sizedSheet\(_ size: MacFrame\.Size\)", r"macSettingsPage\(\)",
                   r"tabs<Field: Hashable>\(_ focused: FocusState<Field\?>\.Binding, in order: \[Field\]\)",
                   r"copiesSelection<ID: Hashable>\(_ selection: Binding<Set<ID>>, of ids: \[ID\],\s*"
                   r"text: @escaping \(Set<ID>\) -> String\?\)",
                   # (U7a) every cover opens full size, the Mac's alone: the window's presenter, a cover's click, a
                   # row's VoiceOver action, a row's and a tile's click laid over them (test_ios_cover_full_size.py)
                   r"coverPresenter\(\)",
                   r'opensFullSize\(_ source: CoverSource, album: String, artist: String, caption: String = ""\)',
                   # (U7a's review) a whole row that is its picture's
                   r"rowOpensFullSize\(_ source: CoverSource, album: String, artist: String\)",
                   r"coverClick\(_ source: CoverSource, album: String, artist: String\)",
                   r"coverAction\(_ source: CoverSource, album: String, artist: String\)",
                   r"leadingCoverClick\(_ source: CoverSource, album: String, artist: String, side: CGFloat,\s*"
                   r"inset: CGFloat = 0\)",
                   # (7 Dec) `tileCoverOpens` taken out of both halves: its one caller was LibraryTile, the
                   # Library's, whose cover is the tile's own click again (James: "Library only")
                   # (U7a-3) an artist's tile - Similar Artists'
                   r"artistTileOpens\(_ source: CoverSource, artist: String, side: CGFloat\)",
                   # (U4b) the album editor as the menus reach it: no ⌘S, ⌘1-⌘5 or ⌘[ ⌘] of the Mac's on the iPhone
                   r"macEditorPage\(_ keys: any MacEditorMenu\)"):
        assert re.search(r"func " + helper + r" -> some View \{\s*self\s*\}", phone), helper
        assert re.search(r"func " + helper + r" -> some View \{", mac), helper
    assert re.search(r"static func dialogCancel\(\) -> some View \{\s*EmptyView\(\)\s*\}", phone)
    # (slice 3) Search's field: the navigation bar's, always drawn, exactly as SearchScreen had it - none on the Mac
    assert re.search(r"func searchField\(text: Binding<String>, prompt: String\) -> some View \{\s*"
                     r"searchable\(text: text, placement: \.navigationBarDrawer\(displayMode: \.always\), "
                     r"prompt: Text\(prompt\)\)\s*\}", phone)
    assert re.search(r"func searchField\(text: Binding<String>, prompt: String\) -> some View \{\s*self\s*\}", mac)
    assert "keyboardShortcut" not in phone and "contextMenu" not in phone and "commands" not in phone
    # (slice 7) nor a key press, a responder, the clipboard, a sheet's size or a list's selection
    for mac_only in ("onKeyPress", "UIResponder", "UIPasteboard", "canPerformAction", "becomeFirstResponder",
                     "presentationSizing", "List(selection:", "MacSettingsPage",
                     # (U4b) nor the keys held with a click, nor the editor's page in the menus
                     "ClickKeys", "UIGestureRecognizer", "modifierFlags", "MacEditorPage"):
        assert mac_only not in phone, mac_only
    # (U4b) the keys held with a click: read on the Mac alone, started from its launch (below) - App/Mac's ClickKeys,
    # MacColumnList's, the one list that reads them; on the iPhone nothing starts it
    columns = bare(app_sources()["Mac/Components/MacColumnList.swift"])
    assert "MacListClick(count: count, keys: ClickKeys.held)" in columns
    assert "ClickKeys.held = ClickKeys.modifiers(modifierFlags)\n        state = .failed" in columns
    assert "fileprivate(set) static var held: MacMenu.Modifiers = []" in columns
    assert "ClickKeys" not in phone
    # the Mac's: no refresh control at all - (slice 2) the same action on ⌘R - the window phone-shaped, New Window and
    # Help gone, and deadwax's menus
    assert re.search(r"func pullToRefresh\(_ action: @escaping @MainActor @Sendable \(\) async -> Void\) -> some View \{\s*"
                     r"refreshCommand\(action\)\s*\}", mac)
    assert re.search(r"func refreshCommand\([^)]*\)[^{]*\{\s*modifier\(MacRefreshing\(action: action\)\)\s*\}", mac)
    assert re.search(r"func macContextMenu<[^{]*\{\s*contextMenu\(menuItems: items\)\s*\}", mac)
    # (U3a) a Grid tile's right-click draws the Mac's play button on its cover; a row's none
    assert re.search(r"func albumRightClick\(_ route: AlbumRoute, tile: Bool = false\) -> some View \{\s*"
                     r"var click = AlbumRightClick\(route: route\)\s*if tile \{\s*"
                     r"click\.cover = \{ \(play: CoverPlay\) -> AnyView in MacCoverPlay\.drawn\(play\) \}\s*\}\s*"
                     r"return modifier\(click\)\s*\}", mac)
    # (U3a, App Design's answer 7 of 3 Dec) the phone's long press on its album tiles and rows - the one helper the
    # phone's alone that the Mac doesn't draw: nothing on the Mac, which has the right-click
    assert re.search(r"func albumLongPress\(_ route: AlbumRoute\) -> some View \{\s*"
                     r"modifier\(AlbumLongPress\(route: route\)\)\s*\}", phone)
    assert re.search(r"func albumLongPress\(_ route: AlbumRoute\) -> some View \{\s*self\s*\}", mac)
    # (the review) Escape's and the window's conditions are autoclosures: read on the Mac alone, never on the iPhone
    assert re.search(r"func escapeCloses\([^{]*\{\s*keyboardShortcut\(on\(\) \? \.cancelAction : nil\)\s*\}", mac)
    assert re.search(r"func macSheet\(\) -> some View \{\s*modifier\(MacSheet\(\)\)\s*\}", mac)
    assert re.search(r"func keepsWindowOpen\([^{]*\{\s*modifier\(WindowKeptOpen\(on: on\(\)\)\)\s*\}", mac)
    assert re.search(r"func returnCancels\(\) -> some View \{\s*keyboardShortcut\(\.defaultAction\)\s*\}", mac)
    assert re.search(r"func oneWindow\(\) -> some View \{\s*handlesExternalEvents\(preferring: \[\"\*\"\], allowing: \[\"\*\"\]\)\s*\}",
                     app_sources()[PLATFORM].split("\n#else\n")[0])
    assert re.search(r"\.commands \{\s*CommandGroup\(replacing: \.newItem\) \{\}\s*CommandGroup\(replacing: \.help\) \{\}\s*menus\s*\}", mac)
    launching = mac.split("static func launching()")[1].split("\n    }\n")[0]
    for start in ("TextEditing.shared.start()", "WindowWork.shared.start()", "ClickKeys.start()"):
        assert start in launching, start
    # (the merge of 72079a8) ⌘R's pages aren't let go as a scene comes or goes: on the Mac every sheet is a scene
    assert "MacRefresh" not in launching
    assert "refreshable" not in mac
    assert "CommandGroup(replacing: .newItem) {}" in mac and "CommandGroup(replacing: .help) {}" in mac
    # (slice 3) the desktop frame's window: as large as you like above the least that holds the sidebar, a page and
    # the bar - it was phone-shaped (390 x 640 to 600 wide, opening 430 x 860) until slice 3
    for size in ("static let smallest = CGSize(width: MacFrame.smallestWidth, height: MacFrame.smallestHeight)",
                 "static let widest = CGFloat.greatestFiniteMagnitude",
                 "static let opening = CGSize(width: MacFrame.openingWidth, height: MacFrame.openingHeight)"):
        assert size in mac, size
    assert "390" not in mac and "600" not in mac and "860" not in mac
    assert "sizeRestrictions?.minimumSize" in mac and "sizeRestrictions?.maximumSize" in mac
    assert "titlebar?.titleVisibility = .hidden" in mac
    # a presented page: its presenter's models handed on, the Mac's alone (Presenting.swift)
    assert re.search(r"func carryingApp\(_ carried: AppCarried\) -> some View \{\s*self\s*\}", phone)
    assert re.search(r"func carryingApp\(_ carried: AppCarried\) -> some View \{\s*modifier\(CarriesApp\(carried: carried\)\)\s*\}", mac)


def test_the_app_is_wired_to_platform():
    app = app_sources()
    root = bare(app["DeadwaxApp.swift"])
    assert root.count(".macWindow(MacCommands(player: player, navigation: navigation, server: server, lyrics: lyrics,\n"
                      "                                serverSettings: serverSettings, reachability: reachability))") == 1, \
        "the scene's Mac window and (slice 2) its menus - (slice 3) the lyrics' state for View > Lyrics - (slice 7) " \
        "Server settings' rule and call for File > Save changes"
    assert root.count(".oneWindow()") == 1
    assert root.count("Platform.launching()") == 1
    delegate = root[root.index("final class AppDelegate"):]
    assert "Platform.launching()" in delegate, "at launch, before the first window connects"
    player = bare(app["Models/PlayerModel.swift"])
    assert "label: Resume.label(for: Platform.device)" in player
    for name, text in app.items():
        assert not re.search(r"Resume\.label\b(?!\(for:)", bare(text)), f"{name}: the label goes by the device"
    # DeckVoiceHost's one import more: CoreAudio brings UnsafeMutableAudioBufferListPointer on Catalyst
    host = (KIT / "DeadwaxAudio" / "DeckVoiceHost.swift").read_text(encoding="utf-8")
    assert re.findall(r"^import (\w+)$", host, re.M) == ["AVFAudio", "AudioToolbox", "CAudioRing", "CoreAudio", "DeadwaxCore"]


# ----------------------------------------------------------------------------- pull to refresh, the iPhone's alone

#? every page with a pull to refresh (19 pulls in 17 files): each through the one helper
PULLS = {
    "Artist/ArtistView.swift": 1, "Downloads/DownloadsScreen.swift": 1, "Edit/ChooseFolderView.swift": 1,
    "Edit/ReleasePage.swift": 1, "Library/AlbumsScreen.swift": 1, "Library/ArtistsScreen.swift": 1,
    "Library/LibraryView.swift": 1, "Library/SongsScreen.swift": 1, "Manage/HeldByNobodyScreen.swift": 1,
    "Manage/NeedsLookScreen.swift": 1, "Manage/PeopleScreen.swift": 2, "Playlists/PlaylistsScreen.swift": 1,
    "You/AccountSection.swift": 1, "You/GettingAlbumsSection.swift": 1, "You/YouView.swift": 2,
    #? (the redesign, R14) the Mac's People: its View > Refresh (⌘R), as the phone's two pages' pulls
    "Mac/Manage/MacPeoplePage.swift": 1,
    #? (R12) the Mac's Needs a look: ⌘R, as the phone's page's pull
    "Mac/Manage/MacNeedsALook.swift": 1,
}


def test_every_pull_to_refresh_goes_through_the_one_helper():
    found = {}
    for name, text in app_sources().items():
        code = bare(text)
        if name == PLATFORM:
            assert code.count("refreshable(action: action)") == 1 and len(re.findall(r"\brefreshable\b", code)) == 1
            continue
        assert not re.search(r"\brefreshable\b", code), f"{name}: .refreshable directly - UIKit refuses it on the Mac"
        assert "UIRefreshControl" not in code, name
        count = code.count(".pullToRefresh {")
        if count:
            found[name] = count
    assert found == PULLS


#? (slice 2) the pages whose phone pull shuffles: ⌘R is their •••'s Refresh, the very action it calls
REFRESH_COMMANDS = {"Library/LibraryView.swift": 1, "Album/AlbumView.swift": 1, "Playlists/PlaylistView.swift": 1}


def test_command_r_is_every_pull_and_every_pages_refresh():
    """⌘R (the Mac app's plan 1.3): wherever the phone has a pull to refresh - through the very helper, so no page can
    have one without the other - and the three pages whose pull shuffles, their •••'s own Refresh."""
    found = {}
    for name, text in app_sources().items():
        if name == PLATFORM:
            continue
        code = bare(text)
        count = code.count(".refreshCommand { refresh() }")
        assert count == code.count(".refreshCommand"), f"{name}: ⌘R is the page's own refresh()"
        if count:
            found[name] = count
            # the same action the •••'s Refresh calls
            assert "request.refresh = { refresh() }" in code or "Button(action: refresh)" in code, name
    assert found == REFRESH_COMMANDS
    commands = bare(app_sources()["Shared/MacCommands.swift"])
    # the page shown is the one that last appeared and hasn't gone; one at a time
    assert commands.count(".onAppear { MacRefresh.shared.appeared(page) }") == 4, \
        "a page with a Refresh, a sheet's root - (slice 7) a page of Server settings - (U4b) the album editor's page"
    assert commands.count(".onDisappear { MacRefresh.shared.went(page) }") == 4
    run = commands[commands.index("func run() {"):]
    run = run[:run.index("\n    }\n")]
    assert "guard !running, let page = front, page.action != nil else { return }" in run
    assert run.index("running = true") < run.index("await page.action?()") < run.index("running = false")
    # (the review) the page in front is the latest page as many sheets deep as the deepest thing showing: a sheet with no
    # Refresh dims it; a page inside a sheet that has one is the page in front
    #? (slice 7) Server settings' pages are ⌘S's, never ⌘R's: Refresh is as it was on them
    #? (U4b) nor the album editor's: Needs a look's ⌘R is its own beside it
    #? (U5a) nor a list that offers hiding (View > Columns' reach of it): the page it's drawn on keeps its ⌘R
    #? (U6a) nor a page's Find (Edit > Find's reach of it): the page it's drawn on keeps its ⌘R
    front = " ".join(_body(commands, "private var front: Page? {").split())
    assert ("return pages.last { (page: Page) -> Bool in !page.sheet && !page.settings && page.editor == nil && "
            "!page.list && page.find == nil && page.level == deepest }") in front
    assert "var sheetUp: Bool { deepest > 0 }" in commands
    refreshing = commands[commands.index("struct MacRefreshing: ViewModifier {"):commands.index("struct MacSheet: ViewModifier {")]
    assert "@Environment(\\.macSheetLevel) private var level" in refreshing and "page.level = level" in refreshing
    sheet = commands[commands.index("struct MacSheet: ViewModifier {"):commands.index("struct MacSettingsPage: ViewModifier {")]
    for line in ("page.sheet = true", "page.level = level + 1", ".environment(\\.macSheetLevel, level + 1)"):
        assert line in sheet, line
    # (the review, then the merge of 72079a8) a page that never said it went - its window closed under it - is let go
    # with its view: each page its view's @State, held here weakly, and let go as it goes. Not as a scene comes or goes:
    # on the Mac every sheet is a scene of its own, and that would forget the pages under it
    refresh = commands[commands.index("final class MacRefresh"):commands.index("private struct MacSheetLevel")]
    assert "private var shown: [Shown] = []" in refresh and "weak var page: Page?" in refresh
    assert "private var pages: [Page] { shown.compactMap { (each: Shown) -> Page? in each.page } }" in refresh
    assert "shown.last" not in refresh and "shown.map" not in refresh, "only the pages still there count"
    assert "deinit {\n            if listed { Task { @MainActor in MacRefresh.shared.letGo() } }" in refresh
    assert "UIScene" not in refresh and "forgetAll" not in commands and "func start()" not in refresh
    appeared = refresh[refresh.index("func appeared(_ page: Page) {"):refresh.index("func went(")]
    assert "page.listed = true" in appeared
    went = refresh[refresh.index("func went(_ page: Page) {"):refresh.index("func letGo()")]
    assert "page.listed = false" in went
    for name in ("MacRefreshing", "MacSheet", "MacSettingsPage"):
        modifier = commands[commands.index(f"struct {name}: ViewModifier {{"):]
        assert "@State private var page = MacRefresh.Page()" in modifier[:modifier.index("func body")], name


# ----------------------------------------------------------------------------- the menus and keys (slice 2)

def test_the_menus_are_mac_menus_and_nothing_else():
    """MacCommands draws Core's MacMenu and nothing of its own: every item's words, key, dimming and tick MacMenu's, and
    every click the player's own call - the one its button makes."""
    code = bare(app_sources()["Shared/MacCommands.swift"])
    commands = code[code.index("struct MacCommands: Commands {"):code.index("final class TextEditing")]
    # no words of its own: no string literal in the menus at all (a literal reads "" once its contents are blanked)
    assert '"' not in commands, "a string literal in the menus: their words are MacMenu's"
    assert re.findall(r"\b(Button|Toggle|Menu|CommandMenu)\(([^,){]*)", commands) == [
        #? (the Mac's Row Size) View > Row Size, a submenu of MacMenu's words (test_ios_mac_rows)
        ("Menu", "MacMenu.Words.rowSize.titled"),
        #? (U5a, App Design's answer 7 of 4 Dec - notes/ios.md "Columns that drag (U5a)") View > Columns under it, the
        #? one submenu whose items are the page's: the list in front's columns that can hide, each a tick of the words
        #? its header draws (titled there), then Reset Columns, MacMenu's - and its columns' ticks (test_ios_mac_columns)
        ("Menu", "MacMenu.Words.columns.titled"),
        ("CommandMenu", "MacMenu.Words.controls.titled"), ("Menu", "MacMenu.Words.repeatMenu.titled"),
        ("Toggle", "column.words"),
        ("Button", "item.words.titled"), ("Toggle", "item.words.titled"),
    ]
    assert commands.count(".keyboardShortcut(Self.shortcut(item.shortcut))") == 2
    assert commands.count(".keyboardShortcut(") == 2 and commands.count(".disabled(!item.enabled)") == 2
    assert "Binding(get: { item.ticked }" in commands
    # the system's menus kept but New Window, Help and Format; Settings…, Find, Refresh in their places; Controls
    for group in ("CommandGroup(replacing: .appSettings) {\n            item(.settings, state)",
                  "CommandGroup(replacing: .textEditing) {\n            item(.find, state)",
                  "CommandGroup(replacing: .textFormatting) {}",
                  "CommandGroup(after: .toolbar) {\n            item(.refresh, state)",
                  "CommandGroup(after: .newItem) {\n            item(.importEQFile, state)\n            Divider()\n"
                  "            item(.saveChanges, state)\n        }",
                  "CommandGroup(replacing: .sidebar) {\n            let sections = MacMenu.view(state)"):
        assert group in commands, group
    #? (slice 3's review, smoke-run) the sidebar place replaced, never added beside: the system's Show Sidebar kept has
    #? ⌃⌘S too, and UIKit throws at launch over the two. View's Enter Full Screen is a place of its own, still there
    assert "after: .sidebar" not in commands and "before: .sidebar" not in commands
    assert "replacing: .windowSize" not in commands and "replacing: .toolbar" not in commands
    # (slice 3) View's frame: Show/Hide Sidebar a button, each panel a tick - (V4a) and the Visualizer a tick
    frame = commands[commands.index("private func frameItems("):commands.index("private func item(")]
    assert ("if each.command.panel != nil || each.command == .visualizer {\n                tick(each)\n            } else {\n"
            "                button(each)") in frame
    # (U4b) View's album editor, under Row Size: MacMenu's two sections, each after a divider - each tab a tick,
    # Previous Album and Next Album buttons
    view = commands[commands.index("CommandGroup(after: .toolbar) {"):commands.index("CommandGroup(replacing: .sidebar)")]
    assert re.search(r"let editor = MacMenu\.editor\(state\)\s*ForEach\(Array\(editor\.enumerated\(\)\), id: \\\.offset\) "
                     r"\{ \(_: Int, section: \[MacMenu\.Item\]\) in\s*Divider\(\)\s*editorItems\(section\)\s*\}\s*\}$",
                     view.rstrip())
    editor = commands[commands.index("private func editorItems("):commands.index("private func rowSizes(")]
    #? (U6a) and with no editor in front the same items are the sections (ticks) and Back and Forward (buttons)
    assert ("if each.command.tab != nil || each.command.section != nil {\n                tick(each)\n            } else {"
            "\n                button(each)") in editor
    # the state each time it's drawn, from the player and the window
    state = commands[commands.index("private var state: MacMenu.State {"):commands.index("var body: some Commands {")]
    for read in ("queued: player.hasQueue", "playing: player.isPlaying", "shuffle: player.shuffle",
                 "paged: player.paged?.scope", "repeatMode: player.repeatMode", "length: player.duration",
                 "PlayedAlbum.route($0, player: player)", "typing: TextEditing.shared.typing",
                 "tabs: server.launch == .ready && server.signInOver == nil", "refresh: MacRefresh.shared.state",
                 "nowPlaying: navigation.nowPlayingShown", "sheet: MacRefresh.shared.sheetUp",
                 "sidebarShown: navigation.macSidebarShown", "panel: navigation.macPanel", "lyrics: lyrics.have",
                 # (slice 7) Server settings' page in front, and its button's own rule
                 "serverSettings: MacRefresh.shared.settingsInFront",
                 "saveOpen: serverSettings.saveOpen(online: reachability.online)",
                 # (Last.fm, A3) Autoplay's tick while Last.fm is on, and Shuffle dimmed for a station's queue
                 "lastfm: server.access.lastfm == .on", "autoplay: player.autoplay", "station: player.hasStation",
                 # (U5a) the list in front that offers hiding: View > Columns'
                 "columns: MacRefresh.shared.columnsInFront?.menu",
                 # (U6a) the section showing, Back's page to pop and its hold, Forward's page - the person's
                 "section: Self.section(navigation.tab), pushed: !navigation.shownStack.isEmpty",
                 "holdsBack: MacBackHold.shared.held",
                 # (U6a's review) Forward's next page under the person's session and the Library's root page
                 "forward: MacHistoryStore.shared.next(navigation.tab, session: navigation.session,",
                 "root: navigation.macLibraryPage) != nil,",
                 # (V4a) the visualizer over the window, a field of its own
                 "visualizer: navigation.macVisualizer)"):
        assert read in state, read
    # (U4b) the album editor in front, on Settings - the one tab it is drawn on - as its own page has it
    # (U6a's review, H1) and its page, whether or not its album has come - what decides whose its keys are
    #? (V4a) neither while the visualizer is up: no editor in front then, so ⌘1-⌘4 are the sections
    assert re.search(r"editor: navigation\.tab == \.you && !navigation\.macVisualizer\s*\? MacRefresh\.shared\.editorInFront\?"
                     r"\.menu\(server\.access\.permissions\) : nil,\s*(//[^\n]*\n\s*)*editorShown: navigation\.tab == \.you "
                     r"&& !navigation\.macVisualizer\s*&& MacRefresh\.shared\.editorInFront != nil,\s*"
                     r"(//[^\n]*\n\s*)*columns: MacRefresh\.shared\.columnsInFront\?\.menu,", state)
    # each click as the player's button makes it, read again as it lands
    perform = commands[commands.index("private func perform("):commands.index("static func shortcut(")]
    # (U6a's review, M1) and still the item's own command: an item drawn before its keys changed hands does nothing -
    # never switched on `now.command`, which would make a stale Previous Album a Back
    assert re.search(r"let now = MacMenu\.item\(command, state\)\n(\s*//[^\n]*\n)*\s*guard now\.enabled, "
                     r"now\.command == command else \{ return \}\n\s*switch command \{", perform)
    assert "switch now.command" not in perform
    for call in ("navigation.showSettings()", "navigation.find()", "MacRefresh.shared.run()", "player.toggle()",
                 "player.next()", "player.previous()",
                 "MacMenu.skip(command, from: player.shownPosition, length: player.duration) { player.seek(to: to) }",
                 "player.toggleShuffle()", "player.setRepeat(mode)", "navigation.openAlbum(route)",
                 "navigation.macSidebarShown.toggle()", "if let panel = command.panel { navigation.togglePanel(panel) }",
                 # (slice 7) Server settings' save bar's own call - (U4b) or the album editor's foot's own Apply
                 "case .saveChanges:\n            if MacRefresh.shared.settingsInFront {\n                serverSettings.save()"
                 "\n            } else {\n                MacRefresh.shared.editorInFront?.apply(server.access.permissions)"
                 "\n            }",
                 # (U4b) the editor's tab set as its tab button sets it, and queue mode's steps through the host's own
                 "case .releaseTab, .tagsTab, .artworkTab, .lyricsTab, .deleteTab:\n"
                 "            if let part = command.tab { MacRefresh.shared.editorInFront?.choose(part) }",
                 "case .previousAlbum:\n            MacRefresh.shared.editorInFront?.step(-1)",
                 "case .nextAlbum:\n            MacRefresh.shared.editorInFront?.step(1)",
                 # (Last.fm, A3) the Queue's chip's own call
                 "case .autoplay:\n            player.setAutoplay(!player.autoplay)",
                 # (U5a) View > Columns' Reset Columns: the list in front's own store
                 "case .resetColumns:\n            MacRefresh.shared.columnsInFront?.reset()",
                 #? (U6c-1, App Design's answer 5) and Default Order under it, the list in front's own - Requests'
                 "case .defaultOrder:\n            MacRefresh.shared.columnsInFront?.defaultOrder()",
                 # (U6a) Find to the page's own Find, else the sidebar's search, as before
                 #? (V4a) the visualizer put away first - (V4a's review) and from it the page's Find asked after
                 #? FindFocus's wait, read again then (tests/test_ios_mac_keys.py)
                 "case .find:\n            let up = navigation.macVisualizer\n            navigation.macVisualizer = false\n"
                 "            if let find = MacRefresh.shared.findInFront {",
                 "                } else {\n                    find()\n                }\n            } else {\n"
                 "                navigation.find()\n            }",
                 #? (V4a) View > Visualizer, and its key
                 "case .visualizer:\n            navigation.macVisualizer.toggle()",
                 # (U6a) a section as it was left - chosen only when it isn't the one showing, so never popped - and
                 # Search with the sidebar's search
                 "case .librarySection, .searchSection, .requestsSection, .settingsSection:\n"
                 "            guard let section = command.section else { return }\n"
                 "            let tab = Self.tab(section)\n"
                 "            navigation.macVisualizer = false\n"
                 "            if navigation.tab != tab { navigation.select(tab) }\n"
                 "            if command == .searchSection { navigation.find() }",
                 # (U6a) Back and Forward within the section showing, through its history
                 "case .goBack:\n            MacHistoryStore.shared.back(navigation)",
                 "case .goForward:\n            MacHistoryStore.shared.forward(navigation)"):
        assert call in perform, call
    # no volume of deadwax's own (audio fidelity first), and nothing of the engine's
    assert not re.search(r"(?i)volume|gain", code)
    # every MacMenu command is drawn once
    core = (CORE / "MacMenu.swift").read_text(encoding="utf-8")
    cases = re.findall(r"^\s*case ([a-z][\w, ]*)$", bare(core[core.index("public enum Command"):core.index("public static let repeats")]), re.M)
    every = [name.strip() for line in cases for name in line.split(",")]
    assert every == ["settings", "find", "refresh", "playPause", "next", "previous", "forward", "back", "shuffle",
                     "repeatOff", "repeatAll", "repeatOne",
                     #? (Last.fm, A3) Controls > Autoplay, a tick after Repeat's submenu
                     "autoplay",
                     "goToCurrentSong", "sidebar", "upNext", "lyrics", "info",
                     #? (R3) View > EQ (⌥⌘E), the side panel's EQ tab
                     "eq",
                     #? (V4a) View > Visualizer (⌥⌘V), after the four
                     "visualizer",
                     "importEQFile", "saveChanges",
                     #? (the Mac's Row Size) View > Row Size's three and its two steps
                     "smallRows", "mediumRows", "largeRows", "biggerRows", "smallerRows",
                     #? (U4b) View's album editor: its five tabs, then queue mode's two steps
                     "releaseTab", "tagsTab", "artworkTab", "lyricsTab", "deleteTab", "previousAlbum", "nextAlbum",
                     #? (U5a, answer 7) View > Columns' last item, under its divider
                     "resetColumns",
                     #? (U6c-1, App Design's answer 5) and under it, on a list whose default order has no column
                     #? (Requests'), Default Order
                     "defaultOrder",
                     #? (U6a, answers 6 and 7) the sections on ⌘1-⌘4, and Back and Forward on ⌘[ ⌘] - the editor's
                     #? items' keys, drawn in their place with no editor in front (MacMenu.doing)
                     "librarySection", "searchSection", "requestsSection", "settingsSection", "goBack", "goForward"]
    for name in every:
        assert f"case .{name}" in perform or f".{name}," in perform or f", .{name}" in perform, name


def test_a_text_field_keeps_its_keys():
    code = bare(app_sources()["Shared/MacCommands.swift"])
    editing = code[code.index("final class TextEditing"):code.index("final class MacRefresh")]
    for notice in ("UITextField.textDidBeginEditingNotification", "UITextField.textDidEndEditingNotification",
                   "UITextView.textDidBeginEditingNotification", "UITextView.textDidEndEditingNotification"):
        assert notice in editing, notice
    assert "NSHashTable<AnyObject>.weakObjects()" in editing and "isFirstResponder == true" in editing
    assert "if typing != now { typing = now }" in editing
    # (the review) and again each time the window comes to the front, so the keys can't stay off
    assert "forName: UIScene.didActivateNotification" in editing
    assert "TextEditing.shared.changed(nil, began: false)" in editing


def test_find_puts_the_cursor_in_the_sidebars_field():
    """(Slice 3) Search's field on the Mac is the desktop frame's sidebar's: Find shows the sidebar and puts the cursor
    there, the page left as it is. Search's page draws its field on the iPhone alone - (R7's review) its own, the look's
    box (tests/test_ios_search_look.py holds it), in the phone's half - and the iPhone's Find path is the slice-2 one,
    never reached there."""
    app = app_sources()
    search = bare(app["Search/SearchScreen.swift"])
    assert ".findField(" not in search and ".searchable(" not in search and ".searchField(" not in search
    assert search.count("TextField(") == 1
    assert re.search(r"if let desk, Platform\.mac \{\s*desk\(\)\s*\} else \{\s*phone\s*\}", search)
    assert re.search(r"\.safeAreaInset\(edge: \.top, spacing: 0\) \{\s*field\s*\}", search)
    sidebar = bare(app["Root/MacSidebarView.swift"])
    assert sidebar.count(".findField($focused)") == 1
    field = sidebar[sidebar.index("private struct SidebarSearchField"):]
    assert field.index("TextField(MacSidebar.Words.searchPlaceholder") < field.index(".findField($focused)")
    assert "@FocusState private var focused: Bool" in field and ".escapeCloses(focused)" in field
    assert "search.type(typed)" in field and "navigation.showSearch()" in field and "search.submitted()" in field
    assert sum(bare(text).count(".findField(") for name, text in app.items() if name != PLATFORM) == 1
    routes = bare(app["Shared/Routes.swift"])
    find = routes[routes.index("func find() {"):]
    find = find[:find.index("\n    }\n")]
    #? (V4a) the visualizer put away first, on the Mac
    assert ("if MacFrame.drawsDesktop(Platform.device) {\n            macVisualizer = false\n            macSidebarShown = true\n"
            "        } else {") in find
    assert "nowPlayingShown = false" in find and "tab = .search" in find and "backToRoot(&search)" in find
    assert find.index("macSidebarShown = true") < find.index("tab = .search")
    assert "findWanted = true" in find
    show = routes[routes.index("func showSearch() {"):]
    show = show[:show.index("\n    }\n")]
    assert "tab = .search" in show and "if !search.isEmpty { backToRoot(&search) }" in show
    settings = routes[routes.index("func showSettings() {"):]
    settings = settings[:settings.index("\n    }\n")]
    assert "tab = .you" in settings and "nowPlayingShown = false" in settings
    reset = routes[routes.index("func reset() {"):]
    reset = reset[:reset.index("\n    }\n")]
    assert "findWanted = false" in reset and "macLibraryPage = nil" in reset
    focus = bare(app["Shared/MacCommands.swift"])
    focus = focus[focus.index("struct FindFocus: ViewModifier"):]
    assert "content\n            .focused(focused)" in focus and "searchFocused" not in focus and "#available" not in focus
    assert "focused.wrappedValue = true" in focus
    assert "navigation.findTaken()" in focus


def test_the_sidebars_field_shows_search_only_for_new_words():
    """(The sidebar's pop, 5 Dec; notes/ios.md "The sidebar's search no longer pops Search's pages (sidebar-pop)")
    Catalyst's field writes its binding with the words unchanged each time it gains or loses the cursor - a sheet
    opening over an album opened from Search's results takes it - and the setter showed Search on every write that
    wasn't blank, popping the album. Now the setter works out whether the words changed - Core's
    MacSidebar.typingShowsSearch (MacSidebarTests), what Search will hold against what it holds - before `type` takes
    them (after it they'd always be the same, and typing would never show Search), and shows Search only through it.
    Return is U6a's, as before (test_ios_mac_keys.py)."""
    app = app_sources()
    field = bare(app["Root/MacSidebarView.swift"])
    field = field[field.index("private struct SidebarSearchField"):]
    setter = field[field.index("set: { (typed: String) -> Void in"):field.index("}), prompt: Text(")]
    lines = [line.strip() for line in setter.splitlines()[1:] if line.strip()]
    assert lines == ["let changed = MacSidebar.typingShowsSearch(typed: SearchModel.clamped(typed), was: search.text)",
                     "search.type(typed)",
                     "if changed { navigation.showSearch() }"], lines
    # the field shows Search through the rule and through Return, nowhere else
    assert field.count("navigation.showSearch()") == 2
    assert "navigation.showSearch()" in field[field.index(".onSubmit {"):field.index(".findDown {")]
    # what Search will hold is SearchModel's clamp, the one `type` takes the words through
    model = bare(app["Models/SearchModel.swift"])
    typing = model[model.index("func type(_ typed: String) {"):]
    assert typing.index("let clamped = Self.clamped(typed)") < typing.index("text = clamped") \
        < typing.index("guard let effect = state.typed(clamped) else { return }")
    # the rule: new words, not blank as Search trims them
    core = bare((CORE / "MacSidebar.swift").read_text(encoding="utf-8"))
    rule = core[core.index("public static func typingShowsSearch(typed: String, was: String) -> Bool {"):]
    rule = rule[:rule.index("\n    }\n")]
    assert rule.split("{", 1)[1].split() == "!WebText.same(typed, was) && !JSText.trim(typed).isEmpty".split()


def test_the_sidebars_field_lets_go_of_the_cursor_when_a_page_is_pushed_onto_search():
    """(The sidebar's let-go, 5 Dec; notes/ios.md "The sidebar's search lets go on a push (sidebar-letgo)") A row's
    button (Get) never takes the keyboard, so the field kept the cursor on the album it opened - Escape emptied Search's
    words (the clear button's `.escapeCloses(focused)`) and ↑ ↓ and type to select went into the field. Now a page
    pushed onto Search's stack while the field has the cursor takes it away: the field's own FocusState set false, on
    the stack growing alone - Core's MacSidebar.letsGoOnPush (MacSidebarTests), never a pop, a page replaced or a tab
    changed - and nothing takes the keyboard in its place. Nothing else in the field changes: its setter, Return, ↓,
    the clear button's Escape and Find are pinned as before (test_the_sidebars_field_shows_search_only_for_new_words,
    test_find_puts_the_cursor_in_the_sidebars_field, test_ios_mac_keys.py)."""
    app = app_sources()
    field = bare(app["Root/MacSidebarView.swift"])
    field = field[field.index("private struct SidebarSearchField"):]
    # one watch, on Search's stack's count, through the rule, its one write the field's own focus let go
    assert field.count(".onChange(") == 1
    watch = field[field.index(".onChange(of: navigation.search.count) { (was: Int, now: Int) -> Void in"):]
    watch = watch[:watch.index("\n            if !search.text.isEmpty {")]
    assert watch.split() == (".onChange(of: navigation.search.count) { (was: Int, now: Int) -> Void in "
                             "if MacSidebar.letsGoOnPush(was: was, now: now, holding: focused) { focused = false } "
                             "}").split(), watch
    # on the field itself, after Find's focus is bound to it
    assert field.index(".findField($focused)") < field.index(".onChange(of: navigation.search.count)") \
        < field.index("if !search.text.isEmpty {")
    # the stack read nowhere else in the field, and the field's writes to its cursor only these three: Return's, ↓'s and
    # the let-go - nothing in it ever takes the cursor but Find and a click (no `focused = true`, no `.focused(` here)
    assert field.count("navigation.search") == 1 and field.count("navigation.") == 3
    writes = [write.rstrip() for write in re.findall(r"\bfocused = [^\n}]*", field)]
    assert writes == ["focused = !(inAlready && MacSearchKeys.shared.ask())", "focused = false",
                      "focused = false"], writes
    assert ".focused(" not in field and "focused = true" not in field
    # the rule: a push - the stack grown - while the field has the cursor, nothing else
    core = bare((CORE / "MacSidebar.swift").read_text(encoding="utf-8"))
    rule = core[core.index("public static func letsGoOnPush(was: Int, now: Int, holding: Bool) -> Bool {"):]
    rule = rule[:rule.index("\n    }\n")]
    assert rule.split("{", 1)[1].split() == "holding && now > was".split()
    # the Mac's alone: the sidebar is drawn only by the desktop frame
    assert sum(text.count("MacSidebarView()") for text in app.values()) == 1
    assert "MacSidebarView()" in app["Root/DesktopFrame.swift"]


def test_the_window_comes_back_on_the_page_it_showed():
    library = bare(app_sources()["Library/LibraryView.swift"])
    # (3 Dec) each in the part of the body's chain that holds it (test_ios_library_look.py's
    # test_the_librarys_body_is_one_chain_in_parts_in_its_order holds each part the body's, in order)
    appearing = library[library.index("    private var appearing: some View {"):library.index("    private var lookedAgain:")]
    assert "if page == nil { show(navigation.macLibraryPage ?? LibraryPages.first(shownOrder)) }" in appearing
    page = library[library.index("    private var pageFollowed: some View {"):library.index("    private var personFollowed:")]
    assert re.search(r"\.onChange\(of: page\) \{ \(_: LibraryPage\?, now: LibraryPage\?\) -> Void in\s+"
                     r"if Platform\.mac \{ navigation\.macLibraryPage = now \}\s+\}", page)
    # (slice 3) a sidebar row's page shown - written only on the Mac, so never on the iPhone
    assert ".onChange(of: navigation.macLibraryPage) { (_: LibraryPage?, asked: LibraryPage?) -> Void in" in page
    assert "if let asked, asked != page { show(LibraryPages.showing(asked, in: shownOrder)) }" in page
    assert library.count("macLibraryPage") == 3, "written only on the Mac: nil on the iPhone, the first page as before"


# ----------------------------------------------------------------------------- right-click (slice 2)

#? a song's row: its own •••'s request, on a right-click
#? (R5) the Mac's album page and playlist page: each hero's (the album's or the playlist's own •••, as a tile's), and
#? SongRightClick, their song rows' (MacColumnList's `menu`)
SONG_ROWS = {"Album/TrackRow.swift": 1, "Library/SongsScreen.swift": 1, "Playlists/PlaylistView.swift": 1,
             "Search/SearchScreen.swift": 1, "Artist/TopSongsSection.swift": 1, "Mac/Album/MacAlbumPage.swift": 2,
             "Mac/Album/MacPlaylistPage.swift": 1}
#? an album's tile or row: the album page's •••; a playlist's row: its page's - (U3a, App Design's answer 5) the
#? sidebar's playlist rows too, the Playlists page's own PlaylistRightClick
ALBUM_TILES = {"Library/LibraryTiles.swift": 2, "Search/SearchScreen.swift": 1, "Artist/ArtistView.swift": 1}
PLAYLIST_ROWS = {"Playlists/PlaylistsScreen.swift": 1, "Root/MacSidebarView.swift": 1}
#? (U3a, App Design's answer 7 of 3 Dec) the phone's long press on an album: the four views it names - LibraryTile,
#? LibraryRow, ArtistAlbumRow, Search's album rows - each through Platform's albumLongPress (AlbumLongPress.swift)
ALBUM_LONG_PRESSES = {"Library/LibraryTiles.swift": 2, "Search/SearchScreen.swift": 1, "Artist/ArtistView.swift": 1}
#? (R8's review) a request's row on the Mac: RequestAction's, the list its buttons and its ••• are
REQUEST_ROWS = "Mac/Requests/MacRequestsPage.swift"
#? the phone's own long presses, from before: the EQ's Back to AutoEq and the event log's Copy - a right-click there too;
#? (R3b's review) and the phone's EQ groups' three, the List's swipes and long press there (a filter's Delete, Other
#? outputs' Rename and Forget, Correction's Back to AutoEq's) - drawn only on the phone. (R17) The Mac's EQ page draws
#? two of its own, a right-click there: Correction's Back to AutoEq's, as its List's row had, and a filter's Delete, its
#? List's swipe; and the presets' page (both devices'), Your presets' Rename and Delete - the List's swipe there.
#? (U3a, App Design's answer 7 of 3 Dec, taking back slice 2's "the iPhone's tiles and rows get none") an album's tile
#? or row on the phone: its •••'s items, Play and Shuffle first (AlbumLongPress, on ALBUM_LONG_PRESSES' four views)
PHONE_LONG_PRESSES = {"EQ/EQScreen.swift": 5, "EQ/EQPresetsScreen.swift": 1, "Manage/EventLogScreen.swift": 1,
                      "Shared/AlbumLongPress.swift": 1}
#? (Pins, 27 Nov) the pins' two right-clicks, each through Platform's helper and each one item: an artist's row's Pin or
#? Unpin - the artist page's •••'s own item (PinMenuItem) - and a sidebar pin's Unpin
PIN_RIGHT_CLICKS = {"Shared/PinControls.swift": r"PinMenuItem\(target: \.artistRow\(artist\)\)",
                    "Root/MacSidebarView.swift": r"PinUnpinItem\(pin: pin\)"}
#? (U3b, App Design's answer 8 of 3 Dec) a song to come in the Mac's queue: Remove, its one item - not a song's menu (the
#? queue's rows have no •••); History's and the older songs' rows none (tests/test_ios_mac_queue.py)
QUEUE_RIGHT_CLICKS = {"UpNext/UpNextScreen.swift": r"removeItem\(row, at: index, in: rows\)"}
#? (U4b, App Design's answer 14 of 3 Dec) a folder's row on the Mac's editor lists - Edit an album's folder list and
#? Needs a look's list, one modifier (MacFolderRowMenu) both draw: Open Album, Copy Path, It's Fine as It Is - never
#? Tags' list, whose clicks are its ticks (tests/test_ios_edit_parts_look.py)
EDITOR_RIGHT_CLICKS = {"Mac/Edit/MacFolderList.swift": r"MacFolderRowItems\(album: album, host: host\)"}
#? (U5a, App Design's answers 5 and 6 of 4 Dec - notes/ios.md "Columns that drag (U5a)") a list's header: the columns
#? that can hide, each a tick, then Reset Columns - MacColumnList's own, every list's with a key (tests/test_ios_mac_columns)
#? - (U6c-2) drawn by the shared header, MacColumnHeader, where the header moved line for line: every list's, and
#? Search's table's
COLUMN_RIGHT_CLICKS = {"Mac/Components/MacColumnHeader.swift": r"columnsMenu\(\)"}


def test_a_right_click_is_the_menus_own_items():
    """Built from the ••• menus' own items (QueueMenuItems), never a second list: the ••• draws them, and so does every
    right-click - a song row's from its own request, a tile's from the request its album page's ••• is built by."""
    app = app_sources()
    menu = bare(app["Player/QueueMenu.swift"])
    queue = menu[menu.index("struct QueueMenu<Label: View>: View {"):menu.index("struct QueueMenuItems: View {")]
    assert "QueueMenuItems(request: request)" in queue and "Button(" not in queue, "the ••• draws the items, and only them"
    items = menu[menu.index("struct QueueMenuItems: View {"):]
    assert "Button(AddToQueue.words.titled, systemImage: AddToQueue.symbol)" in items
    # no context menu but these, each with the items - and the phone's own two long presses, exactly as they were.
    # (U3a) Every right-click's Add to a Playlist the submenu (`rightClick: true`); the phone's long press the •••'s
    # own, the sheet
    for name, text in app.items():
        code = bare(text)
        if name == PLATFORM:
            assert code.count("contextMenu(") == 1
        elif name == "Shared/MacRightClick.swift":
            assert code.count(".contextMenu {") == 2
            assert code.count("QueueMenuItems(request: request, rightClick: true)") == 2 == code.count("QueueMenuItems(")
        elif name == "Shared/AlbumLongPress.swift":
            assert code.count(".contextMenu {") == 1 == PHONE_LONG_PRESSES[name]
            assert code.count("QueueMenuItems(") == 1 and "QueueMenuItems(request: request)" in code
        else:
            assert code.count("contextMenu") == PHONE_LONG_PRESSES.get(name, 0), \
                f"{name}: a right-click only through Platform's helpers"
    found = {}
    for name, text in app.items():
        if name == PLATFORM:
            continue
        code = bare(text)
        if name == REQUEST_ROWS:
            # (R8's review) a request's row: its own list, RequestAction's - what its buttons, its ••• and VoiceOver
            # offer, never a second one (tests/test_ios_requests_look.py holds the three to it)
            assert code.count(".macContextMenu") == 1
            assert (".macContextMenu { ForEach(offered, id: \\.self) { (action: RequestAction) in "
                    "Button(action.words(row).titled) { act(action, row) } } }") in re.sub(r"\s+", " ", code)
            continue
        uses = re.findall(r"\.macContextMenu \{ ([^}]*) \}", code)
        assert len(uses) == code.count(".macContextMenu"), name
        if uses:
            found[name] = len(uses)
            for use in uses:
                shape = (PIN_RIGHT_CLICKS | QUEUE_RIGHT_CLICKS | EDITOR_RIGHT_CLICKS | COLUMN_RIGHT_CLICKS).get(
                    name, r"QueueMenuItems\(request: menu(\(song\))?, rightClick: true\)")
                assert re.fullmatch(shape, use), f"{name}: {use}"
    assert found == SONG_ROWS | {name: 1 for name in PIN_RIGHT_CLICKS | QUEUE_RIGHT_CLICKS | EDITOR_RIGHT_CLICKS | COLUMN_RIGHT_CLICKS}
    tiles = {name: bare(text).count(".albumRightClick(") for name, text in app.items() if name != PLATFORM}
    assert {name: n for name, n in tiles.items() if n} == ALBUM_TILES
    rows = {name: bare(text).count(".playlistRightClick(") for name, text in app.items() if name != PLATFORM}
    assert {name: n for name, n in rows.items() if n} == PLAYLIST_ROWS
    # (U3a) the sidebar's: each listed playlist's row, the Playlists page's own right-click
    sidebar = re.sub(r"\s+", " ", bare(app["Root/MacSidebarView.swift"]))
    assert ("ForEach(listed, id: \\.id) { (playlist: Playlist) in row(.playlist(playlist.id), words: playlist.name, "
            "current: current, at: at) .playlistRightClick(PlaylistRoute(playlist)) }") in sidebar
    presses = {name: bare(text).count(".albumLongPress(") for name, text in app.items() if name != PLATFORM}
    assert {name: n for name, n in presses.items() if n} == ALBUM_LONG_PRESSES
    # the album's and the playlist's ••• are built in one place, for the page's bar and the right-click alike
    album = bare(app["Album/AlbumView.swift"])
    assert "QueueMenuRequest.album(album, gone: model.goneButHere" in album
    playlist = bare(app["Playlists/PlaylistView.swift"])
    assert "QueueMenuRequest.playlist(model.answer, name: model.name, songs: model.songs)" in playlist
    clicks = bare(app["Shared/MacRightClick.swift"])
    presser = bare(app["Shared/AlbumLongPress.swift"])
    # (the review) the album page's gone-but-here carried, never a fixed false - (U3a) the phone's long press's too
    for code in (clicks, presser):
        assert "QueueMenuRequest.album(album, gone: gone," in code and "gone: false," not in code.split("func request(")[1][:200]
    assert "downloads.keptAlbum(had.id) != nil, downloads.here(had.song ?? []).count > 0" in clicks
    # (the review) asked again at every rest, the answer in hand kept for what it was asked for alone: who, the album's id
    # now (an apply's new one), its writes - a playlist's changes here. (U3a) The album's ask is AlbumMenuAsk's, the
    # right-click's and the phone's long press's alike, each on the same rest
    assert "let id = navigation.albumId(route.id)" in clicks
    assert "MenuStamp(person: server.person, id: id, writes: navigation.albumWrites[id] ?? 0)" in clicks
    assert "MenuStamp(person: server.person, id: route.id, writes: changes)" in clicks
    assert ".onChange(of: playlists.lastChange)" in clicks and "if change?.id == route.id { changes += 1 }" in clicks
    assert "let menuRest: Duration = .milliseconds(250)" in clicks
    # (U3a's review) an album's keyed on the pointer or, a Grid tile's, VoiceOver's focus (`resting`); a playlist's on
    # the pointer
    assert clicks.count(".task(id: MenuAsking(over: resting, stamp: stamp)) {") == 1
    assert clicks.count(".task(id: MenuAsking(over: over, stamp: stamp)) {") == 1
    assert presser.count(".task(id: MenuAsking(over: pressing, stamp: stamp)) {") == 1
    for code, n in ((clicks, 2), (presser, 1)):
        assert code.count("try? await Task.sleep(for: menuRest)") == n
    # (U3a's review) the right-click's twice: its rest, and a Grid tile's VoiceOver action before the songs are in hand
    # - (11 Dec) and the cover's click before them, twice: the ask awaited, and once more for an older stamp's
    for code, n in ((clicks, 4), (presser, 1)):
        assert code.count("let stamp = AlbumMenuAsk.stamp(route, server: server, navigation: navigation)") == 1
        assert code.count("ask.rested(route, server: server, reachability: reachability, downloads: downloads,") == n
        assert "let shown = ask.shown(stamp, downloads: downloads)" in code
    # every rest asks again, not only the first
    assert clicks.count("guard resting, !ask.asking else { return }") == 1 == clicks.count("guard over, !asking else { return }")
    assert presser.count("guard pressing, !ask.asking else { return }") == 1
    assert clicks.count("guard person == server.person, stamp == asked") == 2
    assert clicks.count("guard person == server.person, Self.stamp(route, server: server, navigation: navigation) == asked") == 2
    assert clicks.count("let shown = answered == stamp ? ") == 2
    # (the review) Loading whenever an answer can come - not only once the rest is over
    assert clicks.count("} else if shown == nil, !nothing, reachability.online, server.client != nil {") == 1
    # (U3a's review) and the right-click's VoiceOver action says Loading on the same condition
    for code, n in ((clicks, 2), (presser, 1)):
        assert code.count("} else if shown.album == nil, !shown.nothing, reachability.online, server.client != nil {") == n
    assert "asking {" not in clicks.replace("!asking {", "")
    assert "QueueMenuRequest.playlist(shown, name: shown.playlist.name, songs: shown.songs)" in clicks
    assert "navigation.editingPlaylist != route.id" in clicks
    # the page's Refresh stays the page's: a right-click never offers it
    assert "refresh" not in clicks.replace("Refresh", "")


# ----------------------------------------------------------------------------- Escape and Return (slice 2)

#? every sheet's Close, Cancel or Done, Now Playing's chevron, the covers' Close - and playlist Edit's Cancel
ESCAPES = {
    "Album/AlbumInfoView.swift": 1, "Artist/ArtistImagesSheet.swift": 1, "Artist/ArtistMoveSheet.swift": 3,
    "EQ/EQImport.swift": 2, "EQ/EQRoute.swift": 1, "Edit/EditAlbumSheet.swift": 1, "Edit/ReleasePage.swift": 1,
    #? (R17) the EQ's name sheet's Cancel, where iOS's alert was
    "EQ/EQNameAlert.swift": 1,
    #? (U8c) Search Soulseek's form, and its Cancel, gone: the phone's boxes are on Requests, their sheet SourcesSheet's
    "Get/SourcesSheet.swift": 1, "Library/LibraryView.swift": 1,
    #? (F4c) the question before a copy takes an album's place: its Cancel, which has Return too (below)
    "Get/ReplaceCopySheet.swift": 1,
    "Manage/PeopleSheets.swift": 3, "Manage/ServerSettingsGroupScreen.swift": 1, "Player/CoverViewer.swift": 1,
    "Player/MacPanels.swift": 1, "Root/MacSidebarView.swift": 1,
    "Player/NowPlayingView.swift": 1, "Playlists/PlaylistPicker.swift": 2, "Playlists/PlaylistView.swift": 1,
    "Search/PressingPickerSheet.swift": 1,
    #? (the redesign, R10) the Mac's Edit album: the Done of the sheet a part still today's page opens in - (its
    #? review) the editor's own, MacAlbumEditor's, which the page and R12's MacNeedsALook host. (R11) Compare covers'
    #? alone now - and the Tags tab's own, a file's every tag
    "Mac/Edit/MacAlbumEditor.swift": 1, "Mac/Edit/MacTagsTab.swift": 1,
    #? (R16) the dock has no Done: MacPanels' one Escape is the panel's own key (DockEscapeKey), Info has none, and the
    #? Queue's one was its Done while in Edit - (U3b) none since: the Mac's queue has no Edit, the phone's no Escape
    #? (credits C2) a song's Info as a sheet, from an album page's song row: its bar's Done (songInfoBar), never Info's
    "Info/SongInfo.swift": 1,
    #? (U6a, App Design's answer 1) the main window's selection owner (DesktopFrame's DeselectKey), between a field and
    #? the panel; and a page's Find's own, letting the cursor go (FindKeys - the sidebar's search empties instead)
    "Root/DesktopFrame.swift": 1, "Shared/MacKeyStores.swift": 1,
    #? (U8d's fix round) the Mac's Requests' toolbar boxes: Escape lets the cursor go, FindKeys' way
    "Mac/Requests/MacRequestsPage.swift": 1,
    #? (A4a) an artist's own search's box (MusicBrainz's artist page on the Mac): words emptied, then the cursor let go
    "Artist/ArtistFindParts.swift": 1,
    #? (P3a) Replace the Cover?'s Cancel (a picture of your own) - none while it sends
    "Edit/OwnPictureSheet.swift": 1,
    #? (P3b) Your Password's Cancel (a playlist's picture) - none while it checks
    "Playlists/PlaylistPictureBox.swift": 1,
    #? (V3a) the visualizers' cover's Done (Debug's, the Mac's alone)
    "You/VisualizerCover.swift": 1,
}


#? (the review) Escape where a Close or Cancel throws typed words away without asking: only with nothing typed
GUARDED_ESCAPES = {
    "Manage/PeopleSheets.swift": ["flow.add.password.isEmpty && flow.add.again.isEmpty)",
                                  "flow.resetPasswords.password.isEmpty && flow.resetPasswords.again.isEmpty)"],
    "Artist/ArtistMoveSheet.swift": ["model.map { (model: ArtistWhoModel) -> Bool in model.query == name } ?? true)"],
    "Artist/ArtistImagesSheet.swift": ["model.map { (model: ArtistImagesModel) -> Bool in"],
    #? (R7) and in the Mac's dock only as the main window's Escape owner says it is the panel's
    #? (the panel review's R19) its Close only where there is a bar: in the Mac's dock the tab held Escape while the
    #? words were edited - (Mac Sources on the page, S3) no dock tab now: a Get on its page holds none
    #? (tests/test_ios_get_look.py)
    "Get/SourcesSheet.swift": ["!model.edited)"],
    #? (manual search, slice A1) Search Soulseek's Cancel threw the typed artist and album away - (U8c) gone with its
    #? form: the boxes are on Requests itself, and Choose a Source's Close leaves their words
    "Playlists/PlaylistPicker.swift": ["!(model.making && nameTyped))", "escapes && blank)"],
    #? (slice 3, and its review) the main window's Escape has one owner, MacFrame.escape's: a field with the cursor (the
    #? sidebar's search, a page's), then the side panel's Done, then the page's - a playlist's Edit, its Cancel
    #? (R16) the panel's own key, while no page in the dock holds Escape - (U3b) the Queue's Done, which held it in
    #? Edit, gone with the Mac's Edit
    #? (U6a) a list's selection between the field and the panel: the panel's, the selection's and the page's each only
    #? as the one rule says (the selection's standing aside while a page in the dock holds Escape, and under a sheet)
    "Player/MacPanels.swift": ["!held && MacFrame.escape(typing: TextEditing.shared.typing,"],
    "Playlists/PlaylistView.swift": ["MacFrame.escape(typing: TextEditing.shared.typing, visualizer: navigation.macVisualizer,"],
    "Root/DesktopFrame.swift": ["!MacDeselect.shared.dockHolds && !MacRefresh.shared.sheetUp"],
    #? the sidebar's clear button: Escape empties the field only while it has the cursor - (U6a) and a page's Find
    #? lets the cursor go only while it has it
    "Root/MacSidebarView.swift": ["focused)"],
    "Shared/MacKeyStores.swift": ["focused.wrappedValue)"],
    #? (U8d's fix round) and the Mac's Requests' boxes let the cursor go only while one has it, the words kept
    "Mac/Requests/MacRequestsPage.swift": ["focused != nil)"],
    #? (A4a) and an artist's own search's box only while it has the cursor
    "Artist/ArtistFindParts.swift": ["focused.wrappedValue)"],
}


#? (F4c, App Design's ruling 2) a question that is a sheet of ours and no dialog: Return is its Cancel's, on a second one
#? drawn as nothing, since a button holds one key - and Escape's is the toolbar's (tests/test_ios_find_another_ask.py)
CANCELS_BY_RETURN = {"Get/ReplaceCopySheet.swift": 1}


def test_escape_presses_close_and_return_never_confirms():
    app = app_sources()
    found = {}
    for name, text in app.items():
        if name == PLATFORM:
            continue
        code = bare(text)
        # no key of its own anywhere: Escape and Return only through Platform's helpers, the menus only MacCommands'
        if name != "Shared/MacCommands.swift":
            assert "keyboardShortcut" not in code, f"{name}: a key only through Platform's helpers"
        count = code.count(".escapeCloses(")
        if count:
            found[name] = count
        # every toolbar Cancel or Close has Escape - (U3b) the Queue's exception gone: it has neither
        assert code.count("placement: .cancellationAction") <= count, f"{name}: a sheet's Close without Escape"
        # every dialog's Cancel is pressed by Return - a dialog the system draws a Cancel for gets one on the Mac
        dialogs = code.count(".confirmationDialog(")
        assert dialogs + CANCELS_BY_RETURN.get(name, 0) == (code.count(".returnCancels()")
                                                            + code.count("Platform.dialogCancel()")), name
        for at in [m.end() for m in re.finditer(r"\.returnCancels\(\)", code)]:
            line = code[:at].rsplit("\n", 2)[-2]
            assert "role: .cancel)" in line or (name in CANCELS_BY_RETURN and "role: .cancel, action: cancel)" in line), \
                f"{name}: Return presses a dialog's Cancel only: {line.strip()}"
    assert found == ESCAPES
    # the playlist picker's form inside it: Escape is the picker's own Cancel there, the form's only on its own sheet
    picker = bare(app["Playlists/PlaylistPicker.swift"])
    assert ".escapeCloses(escapes && blank)" in picker and "var escapes = false" in picker
    assert "NewPlaylistFields(escapes: true)" in bare(app["Playlists/PlaylistsScreen.swift"])
    # Escape on Edit album's Close and Artist images' Close: the button itself, before the question it asks
    for name in ("Edit/EditAlbumSheet.swift", "Artist/ArtistImagesSheet.swift"):
        code = bare(app[name])
        assert code.index(".escapeCloses(") < code.index(".confirmationDialog(EditWords.discardTitle")
    platform = bare(app[PLATFORM]).split("\n#else\n")[0]
    assert re.search(r"static func dialogCancel\(\) -> some View \{\s*Button\(QueuePickWords\.cancel\.titled, role: \.cancel\) \{\}"
                     r"\s*\.returnCancels\(\)\s*\}", platform), "the app's own Cancel, never retyped"
    # (the review) where Close or Cancel throws typed words away without asking, Escape waits for nothing typed
    for name, guards in GUARDED_ESCAPES.items():
        found = re.findall(r"\.escapeCloses\(([^\n]*)", bare(app[name]))
        for guard in guards:
            assert any(each.startswith(guard) for each in found), f"{name}: {guard}"
    # (slice 3's review) the main window's owners, each through the one rule - the only Escapes not inside a sheet
    #? (U6a) the rule reads the selection Escape lets go: MacDeselect's in the Mac's own files, Platform's
    #? `selectionLetsGo` (the same, false on the iPhone) in the playlist's page both devices draw
    #? (V4a) and the visualizer's Done before all three, after a field: each reads it
    rule = ("MacFrame.escape(typing: TextEditing.shared.typing, visualizer: navigation.macVisualizer, selected: {}, "
            "panel: navigation.macPanel) == ")
    #? (R16) the panel's through its own key in MacPanel - (U3b) the Queue's Edit's Done no longer before it: Escape in
    #? the Queue puts the panel away, as on every other tab - (U6a) and the selection's, DeselectKey's, before it
    for name, held, selected, owner in (
            ("Player/MacPanels.swift", "!held && ", "MacDeselect.shared.holding", ".panel"),
            ("Root/DesktopFrame.swift", "!MacDeselect.shared.dockHolds && !MacRefresh.shared.sheetUp && ",
             "MacDeselect.shared.holding", ".selection"),
            ("Playlists/PlaylistView.swift", "", "Platform.selectionLetsGo", ".page")):
        flat = re.sub(r"\s+", " ", bare(app[name]))
        assert flat.count(".escapeCloses(" + held + rule.format(selected) + owner + ")") == 1, name
    assert ".escapeCloses(" not in bare(app["Info/InfoView.swift"]), "(R16) Info's Escape is the dock's"
    queue = bare(app["UpNext/UpNextScreen.swift"])
    assert ".escapeCloses(" not in queue and ".dockHoldsEscape(" not in queue, "(U3b) the Queue's Escape is the dock's"
    picker = bare(app["Playlists/PlaylistPicker.swift"])
    assert "typed: Platform.mac ? $nameTyped : nil" in picker, "the iPhone's picker told nothing"
    assert ".onChange(of: blank, initial: true) { (_: Bool, now: Bool) -> Void in typed?.wrappedValue = !now }" in picker
    assert "var edited: Bool { !Sources.queryOverride(query, shownQuery).isEmpty }" in bare(app["Models/SourcesSearch.swift"])


# ----------------------------------------------------------------------------- the sign-in

def test_the_session_is_kept_where_the_device_keeps_it():
    app = app_sources()
    store = bare(app["SessionStore.swift"])
    # each of the three: the Mac's file, else the Keychain as before
    for call, mac, phone in (("read", "macFile?.read(server)", "SessionKeychain.read(server)"),
                             ("save", "macFile.save(value, for: server)", "SessionKeychain.save(value, for: server)"),
                             ("delete", "macFile?.delete(server)", "SessionKeychain.delete(server)")):
        body = store[store.index(f"static func {call}("):]
        body = body[:body.index("\n    }\n")]
        assert "Platform.mac" in body and mac in body and phone in body, call
        assert body.index(mac) < body.index(phone), f"{call}: the Mac's branch first, then the iPhone's, unchanged"
    assert "SessionFile(applicationSupport: support)" in store
    # (review) the sessions folder out of Time Machine, after every save - the phone's Keychain item is ThisDeviceOnly
    save = store[store.index("static func save("):]
    save = save[:save.index("\n    }\n")]
    assert save.index("macFile.save(value, for: server)") < save.index("keptOutOfBackups(macFile.folder)")
    kept = store[store.index("private static func keptOutOfBackups("):]
    kept = kept[:kept.index("\n    }\n")]
    assert "values.isExcludedFromBackup = true" in kept and "folder.setResourceValues(values)" in kept
    keychain = bare(app["SessionKeychain.swift"])
    assert "kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly" in keychain, "what the Mac's folder matches"
    assert ".applicationSupportDirectory, in: .userDomainMask" in store
    # the Keychain is reached only through the store; the model only through the store
    for name, text in app.items():
        if name not in ("SessionStore.swift", "SessionKeychain.swift"):
            assert "SessionKeychain" not in bare(text), f"{name}: the session goes through SessionStore"
    server = bare(app["Models/ServerModel.swift"])
    # where the Keychain was read, saved and cleared before - the launch and another address; a sign-in and Change
    # password; and sign-out, the one place a session is forgotten
    assert server.count("SessionStore.read(") == 2
    assert server.count("SessionStore.save(cookie, for: address.key)") == 2
    assert server.count("SessionStore.delete(") == 1
    sign_out = server[server.index("func signOut() async {"):]
    sign_out = sign_out[:sign_out.index("\n    }\n")]
    assert "SessionStore.delete(address.key)" in sign_out


LOGS = re.compile(r"\b(?:print|debugPrint|dump|NSLog|os_log|Logger|EngineTrace)\b|\.(?:info|debug|notice|error|fault|log)\(")


def test_nothing_about_the_session_is_logged():
    for path in (APP / "SessionStore.swift", APP / "SessionKeychain.swift", CORE / "SessionFile.swift"):
        assert not LOGS.search(bare(path.read_text(encoding="utf-8"))), f"{path.name} logs"
    # and no line of the App that logs mentions the session or a cookie
    for name, text in app_sources().items():
        for line in bare(text).splitlines():
            if LOGS.search(line):
                assert not re.search(r"(?i)session|cookie", line), f"{name}: {line.strip()}"


def test_the_session_file_is_made_for_this_user_alone():
    source = (CORE / "SessionFile.swift").read_text(encoding="utf-8")
    code = bare(source)
    assert "public static let permissions = 0o600" in code and "public static let folderPermissions = 0o700" in code
    save = code[code.index("public func save("):code.index("public func delete(")]
    # an empty server first: its file would be the folder itself
    assert save.index("guard !server.isEmpty else { return false }") < save.index("let manager")
    # made 0600 while still empty, held to it, then written - and only then put in place
    order = [save.index(step) for step in ("contents: nil", "attributes: [.posixPermissions: Self.permissions]",
                                           "Self.ensure(Self.permissions, at: temporary.path)",
                                           "handle.write(contentsOf:", "Self.place(temporary, at: final)")]
    assert order == sorted(order)
    # (review) put in place in one step over an old file, with the new file's own metadata (its 0600); a link or a
    # folder of the name taken away, never written through; and what's in place checked regular and 0600
    place = code[code.index("static func place("):code.index("static func ensure(")]
    assert ("manager.replaceItemAt(final, withItemAt: temporary, backupItemName: nil,\n"
            "                                              options: .usingNewMetadataOnly)") in place
    assert place.index("if let existing, isRegular(existing) {") < place.index("replaceItemAt(")
    assert place.index("try manager.removeItem(at: final)") > place.index("} else {")
    assert "ensure(permissions, at: final.path)" in place
    assert "removeItem(at: final)" not in save, "never removed and then moved: there'd be a moment with no file"
    # read and delete refuse an empty server too
    for call in ("public func read(", "public func delete("):
        body = code[code.index(call):]
        assert body.index("guard !server.isEmpty else { return") < body.index("let manager"), call
    assert "import Foundation" in source and not re.search(r"^import (?!Foundation)", source, re.M)


# ----------------------------------------------------------------------------- Now Playing and the label

def test_the_macs_now_playing_says_whether_it_plays():
    code = bare((APP / "NowPlayingController.swift").read_text(encoding="utf-8"))
    sets = re.findall(r"^\s*(.*playbackState = [^\n]*)$", code, re.M)
    assert [line.strip() for line in sets] == [
        "if Platform.mac { MPNowPlayingInfoCenter.default().playbackState = playing ? .playing : .paused }",
        "if Platform.mac { MPNowPlayingInfoCenter.default().playbackState = .stopped }",
        "if Platform.mac { center.playbackState = .paused }",
    ], "on the Mac only: iOS works it out from the audio session, as before"


def test_the_mac_is_called_what_the_web_calls_it():
    web = (REPO / "ui" / "src" / "lib" / "resume.ts").read_text(encoding="utf-8")
    assert "if (/Macintosh|Mac OS X/.test(userAgent)) return 'Mac'" in web
    core = (CORE / "Resume.swift").read_text(encoding="utf-8")
    assert 'case .mac: return "Mac"' in core and "case .iPhone: return label" in core
    from src.play_queue import LABEL
    assert LABEL.match("Mac") and LABEL.match("iPhone")


# ----------------------------------------------------------------------------- a sheet up, the window kept (the review)

#? every sheet's root, and each full-screen cover's - but Now Playing's, whose Find and Settings… close it
SHEET_ROOTS = {
    #? (credits C2) AlbumView's second, a song row's Song info (SongInfoSheet); InfoView's one, Choose a release's Edit
    #? album over Info itself on the phone (AppNavigation's albumEdit is the tabs', under Now Playing's cover)
    "Album/AlbumView.swift": 2, "Info/InfoView.swift": 1,
    "Artist/ArtistView.swift": 1, "EQ/EQImport.swift": 1, "EQ/EQRoute.swift": 1,
    #? (R17) the EQ's name sheet (Rename…, Save as Preset…), where iOS's alert was
    "EQ/EQNameAlert.swift": 1,
    "Edit/ArtworkLyricsPages.swift": 1, "Edit/ReleasePage.swift": 1, "Edit/TagsPages.swift": 1,
    "Library/LibraryView.swift": 2, "Manage/PeopleScreen.swift": 3, "Player/CoverViewer.swift": 1,
    #? (R3) Now Playing's one sheet (its Queue, Info and EQ) and Add to a playlist - its three sheets were one each
    "Player/NowPlayingView.swift": 2, "Playlists/PlaylistsScreen.swift": 1, "Root/MainTabs.swift": 3,
    "Search/GroupView.swift": 2, "Shared/MacRightClick.swift": 1,
    #? (U3a) the phone's long press on an album's tile or row: Album info, from its menu
    "Shared/AlbumLongPress.swift": 1,
    #? (manual search, slice A1) Search Soulseek, from Requests' first row - (U8c) Choose a Source, from its boxes' Search
    "Requests/RequestsScreen.swift": 1,
    #? (slice 3) the desktop frame's: MainTabs' three over the frame - (its review) the EQ the bar's too, never a second.
    #? (R3's review) Two: the EQ is the dock's EQ tab now, a shared file's preview over it (MacPanels' one)
    "Root/DesktopFrame.swift": 2, "Player/MacPanels.swift": 1,
    #? (the redesign, R8) Choose a source, from the Mac's Requests' toolbar - (U8d) gone: its Search opens Sources in the
    #? side panel, as every other Get on the Mac does
    #? (the redesign, R5) New playlist…, from the Mac's Playlists' toolbar
    "Mac/Library/MacPlaylistsPage.swift": 1,
    #? (the redesign, R10) the Mac's Edit album: a part still today's page (Tags, Artwork, Lyrics, Delete) or Compare
    #? covers, over the page - (its review) the editor's own sheet, MacAlbumEditor's. (R11) Compare covers alone; the
    #? Tags tab's a file's every tag. (U7a) A picture inside it, and Artwork's cover and CD art, open in the one cover
    #? viewer now (the window's presenter, CoverPresenting - its root CoverViewer.swift's one): no sheet of their own
    "Mac/Edit/MacAlbumEditor.swift": 1, "Mac/Edit/MacTagsTab.swift": 1,
    #? (the redesign, R14) the Mac's People: Add a person, Reset password and Remove - the flow's one sheet, each its root
    "Mac/Manage/MacPeoplePage.swift": 3,
    #? (P3a) Replace the Cover? / Use This Picture?, a picture of your own asked about - the phone's Artwork and the Mac's
    "Edit/OwnPictureSheet.swift": 1,
    #? (P3b) Your Password, asked before a playlist's picture is sent - a playlist's Edit, both devices'
    "Playlists/PlaylistView.swift": 1,
    #? (V3a) the visualizers' cover, over Debug (the Mac's): Play/Pause works over it, the page's ⌘R and Find don't
    "You/VisualizerDebugSection.swift": 1,
    #? (F4c) the one question before a copy takes an album's place, over Sources - both devices'
    "Get/SourcesSheet.swift": 1,
    #? (F4c) Sources for another copy, over the page its button is on - the phone's (the Mac's is a page)
    "Get/FindAnother.swift": 1,
}


def test_a_sheet_keeps_the_page_under_it_out_of_the_menus_reach():
    """A sheet never makes the page under it disappear: each sheet's root says it's up (`.macSheet()`), so ⌘R, Find,
    Settings… and Go to Current Song don't act on the page beneath (MacMenu's `sheet`)."""
    found = {}
    for name, text in app_sources().items():
        if name in (PLATFORM, PRESENTING):
            continue
        code = bare(text)
        # (the merge of 72079a8) every presentation is appSheet / appCover - the test below holds that
        sheets = len(re.findall(r"\bapp(?:Sheet|Cover)\((?:isPresented|item):", code))
        roots = code.count(".macSheet()")
        if roots:
            found[name] = roots
        # every presentation has its root marked (Now Playing's cover aside)
        assert sheets - (1 if name == "Root/MainTabs.swift" else 0) <= roots, f"{name}: a sheet without .macSheet()"
    assert found == SHEET_ROOTS
    tabs = bare(app_sources()["Root/MainTabs.swift"])
    cover = tabs[tabs.index(".appCover(isPresented: $navigation.nowPlayingShown) {"):]
    assert cover[:cover.index("}")].split("{", 1)[1].strip() == "NowPlayingView()", "Now Playing is no sheet"
    viewer = bare(app_sources()["Player/CoverViewer.swift"])
    viewer = viewer[viewer.index("appCover(item: viewing, onDismiss: onDismiss) {"):]
    assert viewer[:viewer.index("\n        }\n")].rstrip().endswith(".macSheet()"), "the cover viewer's root"


def test_the_window_is_kept_open_over_work_a_close_would_lose():
    app = app_sources()
    uses = {name: re.findall(r"\.keepsWindowOpen\(([^\n]*)\)\n", bare(text)) for name, text in app.items() if name != PLATFORM}
    assert {name: found for name, found in uses.items() if found} == {
        "Edit/EditAlbumSheet.swift": ["model?.holdsWork == true"],
        #? (the redesign, R10) the Mac's Edit album page, over the same work the sheet holds the window for - (its
        #? review) in MacEditHolding, a modifier of its own: `holds` is `model?.holdsWork == true`
        "Mac/Edit/MacEditWindow.swift": ["holds"],
        "Playlists/PlaylistView.swift": ["model.editing && model.changed"],
    }
    commands = bare(app["Shared/MacCommands.swift"])
    work = commands[commands.index("final class WindowWork"):commands.index("struct WindowKeptOpen")]
    assert "NSHashTable<Holder>.weakObjects()" in work, "a hold goes with its view"
    assert "deinit {\n            Task { @MainActor in WindowWork.shared.apply() }" in work
    # (the merge of 72079a8) only the windows shut here are opened again: a sheet's own scene, on the Mac, is never made
    # closable by this
    assert "let holding = holders.allObjects.contains { (holder: Holder) -> Bool in holder.on }" in work
    assert "guard let behaviors = scene.windowingBehaviors, behaviors.isClosable else { continue }" in work
    assert work.index("behaviors.isClosable = false") < work.index("shut.add(scene)")
    assert "for scene in shut.allObjects {\n                scene.windowingBehaviors?.isClosable = true" in work
    assert work.count("isClosable = true") == 1 and "shut.removeAllObjects()" in work
    kept = commands[commands.index("struct WindowKeptOpen"):]
    assert ".onAppear { WindowWork.shared.hold(holder, on) }" in kept
    assert ".onChange(of: on) { (_: Bool, now: Bool) -> Void in WindowWork.shared.hold(holder, now) }" in kept


def test_the_mac_has_no_turntable():
    """James's direction for the Mac: no turntable - Now Playing is the cover, with no look button, and Settings >
    Playback hasn't the turntable's two rows. The iPhone exactly as before (Platform.mac is false there)."""
    app = app_sources()
    now = bare(app["Player/NowPlayingView.swift"])
    assert "private var look: TurntableSettings.Look { Platform.mac ? .cover : switched ?? deck.opensAs }" in now
    # (R4b) the look button named (NamedLookButton) - still none on the Mac
    assert re.search(r"if !Platform\.mac \{\s*NamedLookButton\(showingTurntable: look == \.turntable, action: lookTapped\)\s*\}", now)
    assert now.count("LookButton(") == 1
    playback = bare(app["You/PlaybackSection.swift"])
    block = playback[playback.index("if !Platform.mac {"):playback.index("Picker(Normalization.title")]
    assert "Picker(TurntableWords.opensAs" in block and "Toggle(TurntableWords.windDown" in block
    # (R9) every mention of the two inside it - Opens as is its row's title and its Picker's name, a SettingsChoiceRow
    assert playback.count("TurntableWords.opensAs") == block.count("TurntableWords.opensAs") == 2
    assert playback.count("TurntableWords.windDown,") == block.count("TurntableWords.windDown,") == 1
    assert "opensAs" not in bare(app["Mac/Settings/MacSettingsRoot.swift"])
    assert "windDown" not in bare(app["Mac/Settings/MacSettingsRoot.swift"])


# ----------------------------------------------------------------------------- every presentation carries the app's models

PRESENTING = "Shared/Presenting.swift"
PRESENTS = re.compile(r"\b(sheet|fullScreenCover|popover|inspector)\s*\(")


def test_every_sheet_and_cover_goes_through_the_carrying_wrappers():
    """On the Mac a presented page starts with an empty environment, and its first @Environment(PlayerModel.self) is a
    crash (17 Nov: opening Now Playing on James's Mac). appSheet and appCover hand the presenter's models on; SwiftUI's
    own are called only inside them, so a sheet added later can't miss it."""
    used = 0
    for name, text in app_sources().items():
        code = bare(text)
        if name == PRESENTING:
            # (Last.fm, slice A4's review) and the Mac album page's About's popover, carried as a sheet is
            assert [m.group(1) for m in PRESENTS.finditer(code)] == ["sheet", "fullScreenCover", "sheet", "fullScreenCover",
                                                                     "popover"]
            assert code.count(".carryingApp(carried)") == 5
            continue
        found = [m.group(0) for m in PRESENTS.finditer(code)]
        assert not found, f"{name}: {found} - present through appSheet / appCover (Shared/Presenting.swift)"
        used += len(re.findall(r"\bapp(?:Sheet|Cover)\((?:isPresented|item):", code))
    assert used >= 23, used


def test_the_carried_models_are_every_model_the_root_shares():
    """A model DeadwaxApp shares but AppModels leaves out would be missing from every sheet on the Mac alone."""
    app = app_sources()
    root = bare(app["DeadwaxApp.swift"])
    group = root[root.index("WindowGroup {"):root.index(".backgroundTask(")]
    shared = re.findall(r"\.environment\((\w+)\)", group)
    #? 25 since F4c: Find Another Copy's one look-up (FindAnotherModel)
    assert len(shared) == 25 and len(set(shared)) == 25, shared
    presenting = bare(app[PRESENTING])
    models = presenting[presenting.index("struct AppModels {"):presenting.index("extension EnvironmentValues")]
    fields = re.findall(r"^\s*let (\w+): \w+$", models, re.M)
    assert fields == shared, "AppModels' fields are DeadwaxApp's .environment(...) models, in its order"
    made = group[group.index("AppModels("):]
    assert re.findall(r"(\w+): (\w+)", made[:made.index("))")]) == [(name, name) for name in shared]
    carries = presenting[presenting.index("struct CarriesApp"):presenting.index("private enum PresentationKind")]
    assert re.findall(r"\.environment\(m\.(\w+)\)", carries) == shared
    for value in (".environment(\\.appModels, m)", ".environment(\\.tabBarRoom, carried.tabBarRoom)",
                  ".environment(\\.playerClearance, carried.playerClearance)",
                  ".environment(\\.macSheetLevel, carried.sheetLevel)", ".tint(Palette.accent)", ".font(Typeface.body)"):
        assert value in carries, value
    # (Mac slice 2) every value the presenter reads is put back, in AppCarried's order: the two layout values and how
    # many sheets deep it is (MacSheet counts one on from it - not carried, a sheet over a sheet would be no deeper)
    carried = presenting[presenting.index("struct AppCarried {"):presenting.index("struct CarriesApp")]
    assert re.findall(r"^\s*let (\w+): ", carried, re.M) == ["models", "tabBarRoom", "playerClearance", "sheetLevel"]
    assert re.findall(r"\.environment\(\\\.(\w+), carried\.(\w+)\)", carries) == [
        ("tabBarRoom", "tabBarRoom"), ("playerClearance", "playerClearance"), ("macSheetLevel", "sheetLevel")]
    # (Last.fm, slice A4's review) and the popover's, the Mac album page's About
    for kind in ("private struct CarriedPresentation", "private struct CarriedItemPresentation",
                 "private struct CarriedPopover"):
        presenter = presenting[presenting.index(kind):]
        presenter = presenter[:presenter.index("\n}\n")]
        reads = re.findall(r"@Environment\(\\\.(\w+)\) private var (\w+)", presenter)
        assert reads == [("appModels", "models"), ("tabBarRoom", "tabBarRoom"), ("playerClearance", "playerClearance"),
                         ("macSheetLevel", "sheetLevel")], (kind, reads)
        assert ("AppCarried(models: models, tabBarRoom: tabBarRoom, playerClearance: playerClearance,\n"
                "                                 sheetLevel: sheetLevel)") in presenter, kind



# ----------------------------------------------------------------------------- the desktop frame (slice 3)

def test_the_mac_is_always_the_desktop_frame_and_the_iphone_its_tabs():
    """The Mac app's plan decision 3: the Mac's window is the desktop frame whatever its width; the iPhone's tabs exactly
    as before. Core decides (MacFrame.drawsDesktop, held to the device)."""
    root = bare(app_sources()["Root/RootView.swift"])
    app = root[root.index("@ViewBuilder private var app: some View {"):]
    app = app[:app.index("\n    }\n")]
    assert re.search(r"if MacFrame\.drawsDesktop\(Platform\.device\) \{\s*DesktopFrame\(\)\s*\} else \{\s*MainTabs\(\)\s*\}", app)
    assert root.count("MainTabs()") == 1 and root.count("DesktopFrame()") == 1
    gate = root[root.index("case .ready:"):]
    assert gate.index("app\n") < gate.index(".accessibilityHidden(server.signInOver != nil)")
    # no system split view and no inspector: the frame is the app's own drawing, as the web's (an inspector or a split
    # view's column would be a presentation or a column whose environment no smoke run has seen)
    for name, text in app_sources().items():
        code = bare(text)
        assert "NavigationSplitView" not in code and not re.search(r"\binspector\s*\(", code), name


def test_only_the_apps_own_window_is_shaped():
    """Shaping every scene that connects or comes to the front would shape whatever a presentation brings to the front
    with the window's least size (on the Mac a sheet is drawn in a window of its own). Only the scene RootView is drawn
    in is shaped - RootView is never inside a presentation."""
    app = app_sources()
    mac = bare(app[PLATFORM]).split("\n#else\n")[0]
    launching = mac[mac.index("static func launching()"):]
    launching = launching[:launching.index("\n    }\n")]
    assert "willConnectNotification" not in launching, "a scene isn't shaped as it connects - it isn't known yet"
    assert "forName: UIScene.didActivateNotification" in launching
    assert "if mainScenes.contains(scene) { shape(scene) }" in launching
    assert "@MainActor private static let mainScenes = NSHashTable<UIWindowScene>.weakObjects()" in mac
    main = mac[mac.index("static func mainScene(_ scene: UIWindowScene) {"):]
    main = main[:main.index("\n    }\n")]
    assert main.index("mainScenes.add(scene)") < main.index("shape(scene)")
    assert mac.count("shape(scene)") == 2, "as RootView is put in it, and as it comes to the front"
    marker = mac[mac.index("private struct MainWindowMarker: UIViewRepresentable {"):]
    assert "override func didMoveToWindow() {" in marker
    assert "if let scene = window?.windowScene { Platform.mainScene(scene) }" in marker
    assert re.search(r"func shapesWindow\(\) -> some View \{\s*background\(MainWindowMarker\(\)\.accessibilityHidden\(true\)\)\s*\}", mac)
    uses = {name: bare(text).count(".shapesWindow()") for name, text in app.items() if name != PLATFORM}
    assert {name: n for name, n in uses.items() if n} == {"Root/RootView.swift": 1}, "RootView alone: never a sheet's page"
    # the window scene's limits are set only in shape()
    for name, text in app.items():
        if name != PLATFORM:
            assert "sizeRestrictions" not in bare(text), name


def test_the_frame_never_opens_now_playing():
    """Decision 5: no Now Playing on the Mac (and no turntable). The frame draws no Now Playing, no mini player and no
    cover for them; should anything set Now Playing shown, it is put back."""
    frame = bare(app_sources()["Root/DesktopFrame.swift"])
    for absent in ("NowPlayingView", "MiniPlayerView", "AppTabBar", ".tabItem", "appCover(", "nowPlayingShown = true"):
        assert absent not in frame, absent
    assert "if shown && !MacFrame.opensNowPlaying(Platform.device) { navigation.nowPlayingShown = false }" in frame
    bar = bare(app_sources()["Player/PlayerBar.swift"])
    assert "nowPlayingShown" not in bar and "NowPlayingView" not in bar
    # a click on the bar's cover opens it full size - the cover viewer, as Now Playing's cover does
    assert ".opensCoverFullScreen(track, into: $viewing)" in bar and ".coverViewer($viewing, onDismiss: {})" in bar
    for name, text in app_sources().items():
        if "nowPlayingShown = true" in bare(text):
            assert name == "Player/MiniPlayerView.swift", f"{name}: only the iPhone's play bar opens Now Playing"


def test_the_frame_holds_the_sidebar_the_page_a_panel_and_the_bar():
    frame = bare(app_sources()["Root/DesktopFrame.swift"])
    body = frame[frame.index("var body: some View {"):frame.index("private var page: some View {")]
    order = [body.index(part) for part in ("if navigation.macSidebarShown {", "MacSidebarView()", "page\n",
                                           #? (R3) the dock, whichever of its tabs shows - (U5b) as wide as it is
                                           #? drawn, 400 to 520 (test_ios_mac_frame_sizes.py)
                                           ".padding(.trailing, MacDock.makesRoom(style, panel) ? "
                                           "CGFloat(panelWidth) + hairline : 0)",
                                           #? (U5b) the panel's overlay, not the sidebar's edge's one-line one
                                           ".overlay(alignment: .trailing) {\n", "if let panel {",
                                           "MacPanel(tab: panel, width: panelWidth)", "PlayerBar()")]
    assert order == sorted(order)
    #? (slice 3's review) the panel drawn in one place, a drawer's or a column's - crossing 1280 never draws it afresh
    assert frame.count("MacPanel(") == 1 and "if MacDock.liesOver(style, panel) {" not in frame
    #? (the panel review's R19, after review) its shadow over the page black at 0.2 as it always was, named in the frame
    assert "MacDock.liesOver(style, panel) ? Self.drawerDrop : Color.clear" in body
    assert "MacFrame.panelWidth" not in frame, "the web's 470 is MacFrame's, unread here"
    #? (R3) what a list on the page in front selects, for the menus: Info opens about it with nothing queued
    assert ("navigation.macSelected = selected" in frame
            and ".onChange(of: selection.subject != nil, initial: true) { (_: Bool, selected: Bool) -> Void in" in frame)
    #? (the Mac redesign, R1) the redesign's sidebar, 220 (MacLook's - the web-held 232 stays MacFrame's, unread here) -
    #? (U5b) 220 until dragged, 200 to 280, and the panel's place the Mac's own crossing (test_ios_mac_frame_sizes.py)
    assert ".frame(width: CGFloat(sidebarWidth))" in body and "MacFrame.sidebarWidth" not in frame
    assert "MacFrameSizes.panelStyle(width: width, sidebar: sidebarWidth, panel: panelWidth)" in frame
    assert ("navigation.macPanelStyle = now" in frame
            and ".onChange(of: style, initial: true) { (_: MacFrame.PanelStyle, now: MacFrame.PanelStyle) -> Void in" in frame)
    #? the page: the tab the sidebar leads to, as its stack stands - (slice 3's review) in the iPhone's TabView, its
    #? bar hidden, so every tab's pages are kept as the tabs keep them and only the one showing is on screen - (the Mac
    #? redesign, R1) each stack the Mac's own, on the Mac's routes, its root its area's (test_ios_mac_reach.py)
    page = frame[frame.index("private var page: some View {"):frame.index("private var strip: CGFloat {")]
    assert ("TabView(selection: Binding(get: { navigation.tab }, set: { (tab: AppTab) -> Void in navigation.select(tab) })) {"
            in page)
    for tab, tag in (("MacTabStack(path: paths.library, ownTop: true) { MacLibrary.root() }", "library"),
                     ("MacTabStack(path: paths.search) { MacSearch.root() }", "search"),
                     ("MacTabStack(path: paths.requests) { MacRequests.root() }", "requests"),
                     ("MacTabStack(path: paths.you) { MacSettings.root() }", "you")):
        assert re.search(re.escape(tab) + r"\s*\.tag\(AppTab\." + tag + r"\)", page), tab
    assert "switch navigation.tab {" not in page and page.count("MacTabStack(") == 4
    tabs = bare(app_sources()["Mac/Frame/MacTabStack.swift"])
    stack = tabs[tabs.index("struct MacTabStack"):]
    assert stack.count(".toolbar(.hidden, for: .tabBar)") == 2, "the system's bar hidden on every stack, root and pages"
    #? (R1) the title strip over it all, the frame laid under the title bar for it, and the status bar under the page
    order = [body.index(part) for part in ("MacTitleStrip(title: title, height: strip)", "if navigation.macSidebarShown {",
                                           "page\n", "if let items = status.shown {", "MacStatusBar(items: items)",
                                           "PlayerBar()", ".ignoresSafeArea(.container, edges: .top)")]
    assert order == sorted(order)
    assert "frame.safeAreaInsets.top" in body and "titleBar = now" in body
    assert "max(CGFloat(MacLook.titleHeight), titleBar)" in frame
    assert ".onChange(of: title, initial: true) { (_: String, now: String) -> Void in\n            Platform.nameWindow(now)" in body
    assert ".environment(status)" in body and ".environment(selection)" in body
    assert "MacTitle.title(navigation, personal: server.access.hasLibrary, savedOrder: savedOrder, playlists: playlists.list)" \
        in frame
    #? Search's own stand-down hears the tab change (SearchScreen), as on the iPhone: the frame's own went with the switch
    assert "standDown" not in frame
    # what MainTabs watches, this watches
    for line in (".onChange(of: watching, initial: true)", ".onAppear { requests.watch(watching) }",
                 ".onDisappear { requests.watch(.hidden) }", "queueCount.changed()", "queueCount.scene(phase)",
                 "if !queued { navigation.queueEnded() }", "sheetOpen: false)"):
        assert line in frame, line
    # MainTabs' sheets, over the frame - (R3's review) but the EQ's: the dock's EQ tab is the Mac's one EQ
    for sheet in (".appSheet(item: $navigation.playlistPick) {",
                  ".appSheet(item: $navigation.albumEdit, onDismiss: { navigation.editorDismissed() }) {"):
        assert sheet in frame, sheet
    assert "eqImportSheet" not in frame


def test_the_panels_are_one_at_a_time_and_never_modal():
    """(R3) The side panel is a dock of folder tabs (MacPanels.swift, notes/ios.md "The redesign, slice R3: the side
    panel's tabs; the Now Playing sheet"): one tab's page at a time, never modal, 400 wide; Core's MacDock decides which
    (MacDockTests)."""
    app = app_sources()
    panels = bare(app["Player/MacPanels.swift"])
    panel = panels[panels.index("struct MacPanel: View {"):panels.index("extension EnvironmentValues")]
    #? the strip: MacFolderTabs over MacDock's tabs - (R19's review) a click a tab's key - (Mac Sources on the page, S4 -
    #? MacPanelName.dc.html) gone: the head is the tab's name, a heading with nothing in it to click; the bar's buttons,
    #? View's keys and Escape open and close the panel, as before
    assert "DockName(words: MacDock.Words.tab(tab).titled)" in panel and "MacFolderTabs" not in panels
    name = panels[panels.index("private struct DockName: View {"):panels.index("struct DockHeader")]
    for part in ("Text(words)", ".font(Typeface.Mac.text(.base).weight(.semibold))", ".foregroundStyle(DWPalette.text)",
                 ".padding(.horizontal, DockLook.headerSide)", ".accessibilityAddTraits(.isHeader)",
                 "DWRule(colour: DWPalette.line)", ".frame(height: CGFloat(MacLook.tabStripHeight))",
                 ".background(MacPalette.tabStripFace)"):
        assert part in name, part
    assert "Button" not in name and "onTapGesture" not in name and "clicked" not in panel
    #? one tab's page, the tab chosen's: a switch on it, each page once
    assert panel.count("switch tab {") == 1
    for page in ("case .upNext:\n            UpNextScreen()", "case .lyrics:\n            LyricsPanel()",
                 "case .info:\n            DockInfo()", "case .eq:\n            DockEQ()"):
        assert page in panel, page
    #? (S3) Sources no tab: its Get on its page (tests/test_ios_mac_get_sources.py)
    assert "case .sources" not in panel
    for page in ("UpNextScreen()", "LyricsPanel()", "DockInfo()", "DockEQ()"):
        assert panels.count(page) == 1, f"{page}: one tab at a time, drawn once"
    #? (U5b) as wide as the frame hands it, 400 to 520 (test_ios_mac_frame_sizes.py)
    assert ".environment(\\.inSidePanel, true)" in panel and ".frame(width: CGFloat(width))" in panel
    assert "MacFrame.panelWidth" not in panels
    assert "@Entry var inSidePanel = false" in panels
    #? (R3's review) one sheet, a shared file's EQ preview over the dock's EQ tab - the panel itself never modal
    assert "isModal" not in panels and panels.count(".appSheet(") == 1
    assert panels.index("private struct DockEQ") < panels.index(".appSheet(") < panels.index("struct LyricsPanel: View {")
    lyrics = panels[panels.index("struct LyricsPanel: View {"):]
    #? (Speed B) on while its tab shows - kept hidden under another, off, its clock stopped (test_ios_speed_b.py)
    assert (".onAppear {\n            guard tabShown else { return }\n            lyrics.showing = true" in lyrics
            and ".onDisappear { if tabShown { lyrics.showing = false } }" in lyrics)
    assert "LyricsView(lyrics: shown, covered: !tabShown, docked: true)" in lyrics and "LyricsWords.nothingPlaying" in lyrics
    #? (R16) no Done on a tab's page: the panel put away by Escape's key in MacPanel - (R17's review) and DockDone, which
    #? the EQ's pages alone had kept, gone with their bar
    assert "DockDone" not in panels
    key = panels[panels.index("private struct DockEscapeKey: View {"):panels.index("final class DockEscapeHolds")]
    assert "navigation.closePanel()" in key
    eq = bare(app["EQ/EQRoute.swift"])
    #? (R17) nor on the EQ's: its root the dock's header, its pages `‹ EQ` - EQDoneButton is the sheet's Done alone
    done_button = eq[eq.index("private struct EQDoneButton"):]
    assert "DockDone(" not in eq and "inSidePanel" not in done_button and "if let done {" in done_button
    #? Info: about the selection, else the song playing, its heading saying which (MacDock's)
    info = panels[panels.index("private struct DockInfo"):panels.index("private struct DockEQ")]
    #? (credits C2, App Design's ruling of 1 Dec) handed the selected song's id and the playing one's: a song row
    #? selected that is the song playing reads as Playing (tests/test_ios_credits_look.py)
    assert ("MacDock.infoSubject(selected: selected.map(Self.kind), playing: player.current != nil,\n"
            "                                          selectedSong: selected.flatMap(Self.song)?.id,") in info
    assert "MacDock.Words.heading(subject)" in info and "@Environment(MacSelection.self)" in info
    assert "case .song?, nil:" in info and "AlbumInfoList(album:" in info
    #? the EQ: the EQ page of the output now on the dock's own stack, its pages pushed on it
    dock_eq = panels[panels.index("private struct DockEQ"):panels.index("struct LyricsPanel: View {")]
    assert "NavigationStack(path: $stack.path) {" in dock_eq and "EQScreen(opened: .now)" in dock_eq
    assert ".environment(stack)" in dock_eq and "EQDestination(route: route)" in dock_eq
    #? an EQ link pushes on the dock's stack there; on the Mac elsewhere it shows the tab (Settings > Playback's EQ row)
    link = eq[eq.index("struct EQLink"):eq.index("struct EQDestination")]
    assert "if done != nil || inSidePanel {" in link and "navigation.showPanel(.eq)" in link
    assert "MacFrame.drawsDesktop(Platform.device)" in link
    # Up Next puts the panel away there as the queue ends, and dismisses its sheet as before on the iPhone - (R16) its
    # Done and Info's are gone from the dock
    for name in ("UpNext/UpNextScreen.swift", "Info/InfoView.swift"):
        code = bare(app[name])
        assert "@Environment(\\.inSidePanel) private var inSidePanel" in code, name
    assert "if inSidePanel { navigation.closePanel() } else { dismiss() }" in bare(app["UpNext/UpNextScreen.swift"])
    routes = bare(app["Shared/Routes.swift"])
    assert "private(set) var macPanel: MacDock.Tab?" in routes
    #? (Mac Sources on the page, S3) no tab is refused or let go with a Get now: `shown` and `kept` went with Sources'
    #? tab, showPanel the tab itself and macSources moving the panel no more
    #? (V4a) over the visualizer a tab asked for is shown, and the visualizer put away by either
    for rule in ("macPanel = MacDock.toggled(macPanel, tab, visualizer: macVisualizer)\n        macVisualizer = false",
                 "func showPanel(_ tab: MacDock.Tab) {\n        macVisualizer = false\n        macPanel = tab\n    }",
                 "macPanel = MacDock.afterQueueEnds(macPanel, selected: macSelected)"):
        assert rule in routes, rule
    assert "macGetOpen" not in routes and "MacDock.kept(" not in routes and "MacDock.shown(" not in routes
    album = routes[routes.index("func openAlbum(_ album: AlbumRoute) {"):]
    assert "if MacDock.liesOver(macPanelStyle, macPanel) { macPanel = nil }" in album[:album.index("\n    }\n")]
    reset = routes[routes.index("func reset() {"):]
    assert "macPanel = nil" in reset[:reset.index("\n    }\n")]
    #? View's four: a tab's key closes its own and switches from another; ⌥⌘E is the EQ's (MacMenuTests)
    commands = bare(app["Shared/MacCommands.swift"])
    assert "case .upNext, .lyrics, .info, .eq:\n            if let panel = command.panel { navigation.togglePanel(panel) }" in commands
    assert "selected: navigation.macSelected" in commands
    #? the bar's ••• Info and EQ show their tab
    bar = bare(app["Player/PlayerBar.swift"])
    assert "onEQ: { navigation.showPanel(.eq) }" in bar and "navigation.eqImportSheet = true" not in bar


def test_the_bars_actions_are_the_players_own():
    """The bar carries out a click through the very calls Now Playing's buttons make: no engine change, no volume."""
    bar = bare(app_sources()["Player/PlayerBar.swift"])
    for call in ("player.toggle()", "player.previous()", "player.next()", "player.toggleShuffle()",
                 "player.setRepeat(nextRepeat(mode))", "player.seek(to:", "navigation.openAlbum(route)",
                 "navigation.togglePanel(.lyrics)", "navigation.togglePanel(.upNext)", "navigation.togglePanel(.info)",
                 "navigation.togglePanel(.eq)", "MacOutput(named: width == 0 || width >= Self.namedFrom)",
                 "NowPlayingMenu(hasAlbum: route != nil",
                 "navigation.playlistPick = PlaylistPickRequest(PlaylistPick(playing: track))", "BarScrubber()",
                 #? (V4a) Lyrics dimmed by its tab being open, not by its lit state, which reads off under the visualizer
                 "Text(LyricsWords.nothingPlaying)", "Lyrics.dimmed(lyrics.have, on: navigation.macPanel == .lyrics)",
                 #? (R4) the display's Next and its "3 of 11 · FLAC 16/44.1", Core's (BarDisplay) from the queue
                 "BarDisplay.next(player.queue, repeat: player.repeatMode)", "BarDisplay.readout(player.queue)"):
        assert call in bar, call
    assert not re.search(r"(?i)volume|gain", bar), "no volume of deadwax's own"
    assert "engine" not in bar and "deck" not in bar, "nothing of the engine's, and no turntable"
    #? (R4) the redesign's 66 (MacLook's, its 1 pt edge on top) and its own 14 either side - the web's bar sizes,
    #? once MacFrame's, gone after its review
    assert ".frame(height: CGFloat(MacLook.barHeight) - 1)" in bar and ".padding(.top, 1)" in bar
    assert ".padding(.horizontal, Self.pad)" in bar and "MacFrame." not in bar


def test_the_sidebar_is_mac_sidebars_rows():
    sidebar = bare(app_sources()["Root/MacSidebarView.swift"])
    for rule in ("MacSidebar.current(at, listed: listed.map(\\.id))", "MacSidebar.overLibraryView(at)",
                 "MacSidebar.sideShown(current, remembered: MacSidebar.side(saved: savedSide), over: over)",
                 "MacSidebar.folds(saved: savedFolds)", "MacSidebar.manageRows(server.access)",
                 "MacSidebar.rows(side, order: order, personal: personal)", "MacSidebar.sideFlip(current, to: to, over: over)",
                 "navigation.macMove(MacSidebar.move(each, at))", "MacSidebar.foldCurrent(fold, folds, current)",
                 "MacSidebar.manageHeadLabel(folded: folds.manage", "MacSidebar.saved(folds.toggled(fold))",
                 "@AppStorage(MacSidebar.sideKey)", "@AppStorage(MacSidebar.foldedKey)", "@AppStorage(LibraryPages.storageKey)",
                 "RequestWords.badgeText(requests.badgeCount)", "queueCount.count.value",
                 ".onAppear { queueCount.shows(.sidebar) }", ".onDisappear { queueCount.hides(.sidebar) }",
                 ".onChange(of: server.person) { (_: Int, _: Int) -> Void in queueCount.shows(.sidebar) }",
                 "row(.settings, current: current, at: at)"):
        assert rule in sidebar, rule
    # the playlists asked for each person - (U3a's review) and again as deadwax comes back, as the pins are
    assert (".task(id: PinsAsk(person: server.person, online: reachability.online)) { guard reachability.online else { "
            "return } await playlists.ask(fresh: false) }") in re.sub(r"\s+", " ", sidebar)
    assert ".task(id: server.person)" not in sidebar
    #? (the Mac redesign, R1) drawn as the canvas draws it: the wordmark, the well's field, text rows with no glyphs - 26
    #? tall, in the selection's colours where you are - the counts' badges, the Library's switch a segmented control
    for drawn in ("Text(MacSidebar.Words.brand)", ".font(Typeface.Mac.text(.brand).weight(.bold))",
                  ".frame(height: CGFloat(MacLook.navRowHeight))", ".frame(height: CGFloat(MacLook.findHeight))",
                  ".background { DWWell(focused: focused) }", "DWCount(count: badge)",
                  "DWSegmented(options: MacSidebar.Side.allCases", ".background(DWPalette.side)",
                  ".overlay(alignment: .trailing) { DWRule(colour: DWPalette.frame, vertical: true) }"):
        assert drawn in sidebar, drawn
    assert "MacSidebar.symbol(" not in sidebar and "Image(systemName: symbol)" not in sidebar, "no glyph on a row"
    assert "Palette." not in sidebar.replace("MacPalette.", "").replace("DWPalette.", ""), "the redesign's colours alone"
    assert "case sidebar" in bare(app_sources()["Manage/QueueCountModel.swift"])
    routes = bare(app_sources()["Shared/Routes.swift"])
    move = routes[routes.index("func macMove(_ move: MacSidebar.Move) {"):]
    move = move[:move.index("\n    }\n")]
    for case in ("case .tab(let tab):", "case .view(let page):", "case .section(let page):",
                 "case .playlist(let id, let how):", "case .manage(let tool, let how):"):
        assert case in move, case
    #? (slice 3's review) a page put on a stack never replaces nor pops one holding work: Core's put, with the count the
    #? tab tapped again keeps (MacSidebarTests holds the rule)
    assert "MacSidebar.put(AppRoute.playlist(PlaylistRoute(id: id)), how, on: &library, kept: kept(library))" in move
    assert "MacSidebar.put(route, how, on: &you, kept: kept(you))" in move
    assert "Self.put(" not in routes and "private static func put(" not in routes
    kept = routes[routes.index("private func kept(_ stack: [AppRoute]) -> Int {"):]
    kept = kept[:kept.index("\n    }\n")]
    for rule in ("PlaylistEdit.pagesKept(ids, editing: editingPlaylist)",
                 "OwnPassword.pagesKept(password, changing: changingPassword)",
                 "People.pagesKept(people, writing: writingPeople)"):
        assert rule in kept, rule
    assert "stack.removeLast(stack.count - kept(stack))" in routes


def test_the_grids_and_the_readable_pages():
    app = app_sources()
    albums = bare(app["Library/AlbumsScreen.swift"])
    columns = albums[albums.index("private static var columns: [GridItem] {"):]
    columns = columns[:columns.index("\n    }\n")]
    assert ("if Platform.mac {\n            return [GridItem(.adaptive(minimum: CGFloat(MacFrame.tileMin)), spacing: gap, "
            "alignment: .top)]") in columns
    assert ("return [GridItem(.flexible(), spacing: gap, alignment: .top), GridItem(.flexible(), spacing: gap, alignment: .top)]"
            in columns), "the iPhone's two columns as before"
    routes = bare(app["Shared/Routes.swift"])
    destinations = routes[routes.index("func appRoutes() -> some View {"):]
    readable = re.findall(r"case \.(\w+)\(let \w+\): [^\n]*\.readableOnMac\(\)", destinations)
    # (Last.fm, slice A2) Similar Artists' See All, the phone's grid at the readable width, beside Top Songs
    assert readable == ["album", "artist", "group", "mbArtist", "topSongs", "similarArtists", "serverSettingsGroup",
                        "person"]
    mac = bare(app[PLATFORM]).split("\n#else\n")[0]
    #? (slice 3's review) the room either side given to the page's scroll view as its content's margins, never the
    #? scroll view narrowed: the page scrolls anywhere across it, its scroll bar at the page's edge
    assert re.search(r"func readableOnMac\(\) -> some View \{\s*modifier\(ReadableOnMac\(\)\)\s*\}", mac)
    readable = mac[mac.index("private struct ReadableOnMac: ViewModifier {"):mac.index("private struct MainWindowMarker")]
    assert ".contentMargins(.horizontal, margin > 0 ? CGFloat(margin) : nil, for: .scrollContent)" in readable
    assert "MacFrame.readableMargin(width: Double(page.size.width))" in readable
    assert "frame(maxWidth: CGFloat(MacFrame.readableWidth))" not in mac


# ----------------------------------------------------------------------------- the Mac's words (slice 4)

#? (slice 4, notes/ios.md "The Mac app, slice 4: the Mac's words") the words that differ on the Mac are Core's, decided
#? from the device it is handed - DeviceWordsTests holds both devices' words on Linux, the iPhone's against a snapshot
#? of c97a824's - and the App hands it Platform.device: one call of each kind, where the brief named the word
DEVICE_WORDS = {
    "Models/ServerModel.swift": [
        "DeadwaxClient(server: address, session: session, transport: transport, device: Platform.device)",
        "rekey.ended(outcome, device: Platform.device)"],
    "You/YouView.swift": ["Text(YouWords.thisDevice(Platform.device).titled)"],
    "You/ThisPhoneSection.swift": [".navigationTitle(YouWords.thisDevice(Platform.device).titled)"],
    "EQ/EQImport.swift": ["Label(EQWords.Import.fromFiles(Platform.device).titled, systemImage: \"doc\")"],
    "EQ/EQScreen.swift": ["EQOtherOutputRow(output: other.output(Platform.device),"],
    "Models/DebugModel.swift": [
        "InstallExpiry.line(expiration: Self.profile()?.expiration, now: Date(), device: Platform.device)"],
    "Root/ServerAddressView.swift": ["Text(AddressWords.footer(Platform.device))",
                                     "ForEach(report.lines(Platform.device), id: \\.self)"],
    "Library/PullShuffleView.swift": ["PullShuffleWords.line(phase, can: can, of: of, device: Platform.device)"],
    #? (2 Dec) the Library's band - the phone's alone, but its words are Core's, handed the device all the same
    "Library/RandomPullBandView.swift": ["RandomPullWords.line(phase, band: band, device: Platform.device)"],
    "You/ChangePasswordScreen.swift": [
        "flow.ended(ticket, outcome, signInOver: server.signInOver != nil, device: Platform.device)"],
    "You/DownloadsRow.swift": ["DownloadWords.storeUnreadable(Platform.device)"],
    "Models/PlayerModel+Engine.swift": ["AudioFailure(DownloadWords.notHereUnreached(Platform.device), kind: .network)"],
}

#? the App's own literals naming a phone: the turntable recording's file name and the user agent written into it (data,
#? read by the bench's replay - and the Mac has no turntable); each as it starts
PHONE_LITERALS = {"Player/Turntable/DeckController.swift": ['"deadwax-turntable-phone-"', '"deadwax iPhone app \\(']}
PHONE_WORD = re.compile(r'"[^"\n]*\bi?[Pp]hones?\b[^"\n]*"')


#? (slice 4's review) a device named in the App, any way: `Device.iPhone` or `Device.mac`, `Device(rawValue:`, or
#? `.iPhone` / `.mac` written as a value anywhere - an argument, labelled or not, a ternary's choice, a return
#? (`Platform.mac`, `x?.mac` and the like are members, not values). Platform.swift alone says which this build is.
NAMES_A_DEVICE = re.compile(r"\bDevice\s*(?:\.\s*(?:iPhone|mac)\b|\(\s*rawValue)|(?<![\w)\]?!])\.(?:iPhone|mac)\b")


def test_the_app_hands_core_the_device_for_its_words():
    app = app_sources()
    for path, calls in DEVICE_WORDS.items():
        for call in calls:
            assert call in app[path], f"{path}: {call}"
    for path, text in app.items():
        if path == PLATFORM:
            continue
        # never a device named in the App: Core is handed this build's, so the iPhone's words are the iPhone's there
        named = NAMES_A_DEVICE.search(bare(text))
        assert not named, (path, named and named.group(0))


def test_no_word_the_app_writes_itself_says_phone():
    for path, text in app_sources().items():
        code = reader.views(text)[0]
        found = PHONE_WORD.findall(code)
        allowed = PHONE_LITERALS.get(path, [])
        assert len(found) == len(allowed) and all(said.startswith(start) for said, start in zip(found, allowed)), (path, found)


def test_nothing_stored_sent_or_keyed_changes_with_the_words():
    outputs = (CORE / "EQOutputs.swift").read_text(encoding="utf-8")
    #? the built-in speaker's key, the EQ's stored settings' - "iPhone speaker" or "Mac speakers" is only its name
    assert 'public static let speakerKey = "speaker"' in outputs
    keys = [path.name for path in sorted(KIT.rglob("*.swift"))
            if re.search(r'"speaker"', reader.views(path.read_text(encoding="utf-8"))[0])]
    assert keys == ["EQOutputs.swift"] and reader.views(outputs)[0].count('"speaker"') == 1, keys
    # the plists ask in words that fit both, and there are no App Intents, Siri or Shortcuts words to say a phone in
    for name in ("Info.plist", "Info-Mac.plist"):
        plist = (IOS / "Config" / name).read_text(encoding="utf-8")
        strings = re.findall(r"<string>([^<]*)</string>", plist)
        assert "deadwax plays your music from your deadwax server on this network." in strings, name
        assert not [s for s in strings if re.search(r"\bi?[Pp]hones?\b|\biOS\b", s)], name
    assert not list(APP.rglob("*.intentdefinition")) and not list(APP.rglob("*.appintents"))
    assert not any(re.search(r"\bimport AppIntents\b|\bAppIntent\b", bare(text)) for text in app_sources().values())


def test_debug_reads_the_macs_profile_where_install_mac_finds_it():
    """(Slice 4's review) Debug's install line reads the build's own provisioning profile: the phone's
    embedded.mobileprovision as before, and on the Mac Contents/embedded.provisionprofile - the file install-mac.sh
    refuses but for --allow-profile - so a Mac build that carries one says its date, not that it never runs out."""
    model = bare(app_sources()["Models/DebugModel.swift"])
    code = reader.views(app_sources()["Models/DebugModel.swift"])[0]
    assert "guard let url = profileURL, let data = try? Data(contentsOf: url) else { return nil }" in model
    url = code[code.index("static var profileURL: URL? {"):]
    url = url[:url.index("\n    }\n")]
    assert ('Platform.mac\n            ? Bundle.main.bundleURL.appendingPathComponent("Contents/embedded.provisionprofile")\n'
            '            : Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")') in url
    script = (IOS / "scripts" / "install-mac.sh").read_text(encoding="utf-8")
    assert '"$app/Contents/embedded.provisionprofile"' in script
    core = (CORE / "InstallExpiry.swift").read_text(encoding="utf-8")
    assert 'return device == .mac ? mac : "No install date to show: this build wasn\'t signed for a phone."' in core


# ----------------------------------------------------------------------------- slice 5: sleep, power and downloads
# (notes/ios.md "The Mac app, slice 5: sleep, power and downloads") IOKit's sleep and power, CoreAudio's default output
# and ProcessInfo's activities are the Mac's alone, so they are said only in Platform.swift's Mac half - their imports
# inside the switch - and Core's MacPower holds every rule they follow.

def _halves() -> tuple[str, str]:
    """Platform.swift's Mac half and iPhone half - the switch's own text alone, not what is above or below it."""
    code = bare(app_sources()[PLATFORM])
    mac = code.split("\n#if targetEnvironment(macCatalyst)\n", 1)[1].split("\n#else\n")[0]
    return mac, code.split("\n#else\n", 1)[1].split("\n#endif\n")[0]


def _body(code: str, start: str) -> str:
    """The text from `start` to the end of the declaration it opens, by its braces."""
    at = code.index(start)
    opened = code.index("{", at)
    depth = 0
    for i in range(opened, len(code)):
        depth += {"{": 1, "}": -1}.get(code[i], 0)
        if depth == 0:
            return code[at:i + 1]
    raise AssertionError(f"unclosed: {start}")


MAC_ONLY = re.compile(r"\b(IORegisterForSystemPower|IOAllowPowerChange|IOPS\w+|AudioObject\w+|kAudio\w+|beginActivity|"
                      r"endActivity|import\s+(?:IOKit|CoreAudio)\b)")


def test_the_macs_power_apis_are_said_in_platforms_mac_half_alone():
    mac, phone = _halves()
    for name, text in app_sources().items():
        code = bare(text)
        if name == PLATFORM:
            # neither the iPhone's half nor anything outside the switch (an import above it would be the phone's too)
            outside = code.replace(mac, "")
            assert not MAC_ONLY.search(outside), MAC_ONLY.search(outside).group(0)
            continue
        found = MAC_ONLY.search(code)
        assert not found, (name, found and found.group(0))
    for module in ("import CoreAudio", "import IOKit.ps", "import IOKit.pwr_mgt"):
        assert re.search(rf"^{re.escape(module)}$", mac, re.M), module
    # the engine has no diff: nothing of slice 5's is in DeadwaxAudio
    for path in sorted((KIT / "DeadwaxAudio").rglob("*.swift")):
        code = bare(path.read_text(encoding="utf-8"))
        assert not re.search(r"\b(MacPower|IOKit|IORegisterForSystemPower|beginActivity|WorkAwake|ScreenAwake)\b", code), path.name


def test_will_sleep_pauses_then_allows_and_a_sleep_is_never_refused():
    mac, _ = _halves()
    told = _body(mac, "static func told(_ message: UInt32, _ argument: UnsafeMutableRawPointer?)")
    assert "switch MacPower.answer(to: message) {" in told
    allow = told[told.index("case .allowNow:"):told.index("case .pauseThenAllow:")]
    assert allow.split() == ["case", ".allowNow:", "IOAllowPowerChange(root,", "Int(bitPattern:", "argument))"], allow
    then = told[told.index("case .pauseThenAllow:"):told.index("case .woke:")]
    assert then.index("willSleep?()") < then.index("IOAllowPowerChange(root, Int(bitPattern: argument))"), \
        "the player pauses, then the sleep is allowed"
    woke = told[told.index("case .woke:"):told.index("case .nothing:")]
    assert woke.split() == ["case", ".woke:", "woke?()"]
    # never a refusal, anywhere
    for name, text in {**app_sources(), **kit_sources()}.items():
        assert "IOCancelPowerChange" not in bare(text), name
    # registered once, on the main run loop
    watch = _body(mac, "static func watch(willSleep: @escaping @MainActor () -> Void, woke: @escaping @MainActor () -> Void)")
    assert "IORegisterForSystemPower(nil, &made," in watch and "MainActor.assumeIsolated { MacSleep.told(message, argument) }" in watch
    assert "CFRunLoopAddSource(CFRunLoopGetMain(), IONotificationPortGetRunLoopSource(made).takeUnretainedValue(), .commonModes)" in watch
    assert "guard root == 0 else { return }" in watch and "EngineTrace.note(MacPower.sleepUnwatched)" in watch
    # the player: paused at will-sleep, and the wake only noted - nothing started
    player = bare(app_sources()["Models/PlayerModel.swift"])
    assert ("Platform.watchSleep(willSleep: { [weak self] in self?.willSleep() }, woke: { EngineTrace.note(MacPower.wakeNote) })"
            in player)
    sleep = _body(player, "private func willSleep()")
    assert "let at = MacPower.willSleep(playing: isPlaying, retrying: retrying, interrupted: interrupted)" in sleep
    assert "if at.pause { pause() }" in sleep and "resume" not in sleep.lower().replace("no resume", "")


def test_the_power_messages_are_io_message_hs():
    core = (CORE / "MacPower.swift").read_text(encoding="utf-8")
    # IOMessage.h: iokit_common_msg(n) = sys_iokit | sub_iokit_common | n; sys_iokit = err_system(0x38) = 0x38 << 26
    common = lambda n: ((0x38 & 0x3F) << 26) | 0 | n  # noqa: E731
    for name, n in (("canSystemSleep", 0x270), ("systemWillSleep", 0x280), ("systemHasPoweredOn", 0x300)):
        found = re.search(rf"public static let {name}: UInt32 = (0x[0-9a-f_]+)$", core, re.M)
        assert found, name
        assert int(found.group(1).replace("_", ""), 16) == common(n), name
    assert common(0x270) == 0xE0000270 and common(0x280) == 0xE0000280 and common(0x300) == 0xE0000300
    for case, message in (("allowNow", "canSystemSleep"), ("pauseThenAllow", "systemWillSleep"), ("woke", "systemHasPoweredOn")):
        assert f"case {message}: return .{case}" in core, case


def test_interrupted_is_cleared_at_sleep_and_none_armed_until_the_next_play():
    """The trap: an interruption's end with "should resume" plays again. If macOS posts one around a sleep, the wake
    would start the music - so at will-sleep `interrupted` is cleared, and until the listener plays again no
    interruption sets it (the engine's pause lands a moment after it is asked for, so "playing" alone could)."""
    core = bare((CORE / "MacPower.swift").read_text(encoding="utf-8"))
    assert "AtSleep(pause: playing || retrying, interrupted: false, sleptSincePlay: true)" in core
    assert "(playing || retrying) && !sleptSincePlay" in core
    player = bare(app_sources()["Models/PlayerModel.swift"])
    sleep = _body(player, "private func willSleep()")
    assert sleep.index("interrupted = at.interrupted") < sleep.index("if at.pause { pause() }")
    assert sleep.index("sleptSincePlay = at.sleptSincePlay") < sleep.index("if at.pause { pause() }")
    interruption = _body(player, "private func interruption(began: Bool, shouldResume: Bool)")
    assert ("interrupted = MacPower.interruptionArms(playing: isPlaying, retrying: retrying, sleptSincePlay: sleptSincePlay)"
            in interruption)
    # set at will-sleep alone; let go at the listener's next play - Play, or a new queue
    assert "@ObservationIgnored private var sleptSincePlay = false" in player
    assert len(re.findall(r"(?<!var )\bsleptSincePlay = ", player)) == 3
    # (T2) Play is resume(), which goes to playOn() - at once but on an Apple TV with deadwax out of reach (test_ios_tv.py)
    assert "return playOn() }" in _body(player, "func resume()")
    assert "sleptSincePlay = false" in _body(player, "private func playOn()")
    assert "sleptSincePlay = false" in _body(player, "private func startQueue(")


def test_an_output_gone_pauses_as_the_phone_does_and_says_who_said_so():
    player = bare(app_sources()["Models/PlayerModel.swift"])
    assert "session.onOldDeviceGone = { [weak self] in self?.outputGone(.session) }" in player
    assert "Platform.watchOutputs { [weak self] in self?.outputGone(.coreAudio) }" in player
    gone = _body(player, "private func outputGone(_ by: MacPower.OutputGoneBy)")
    assert gone.index("EngineTrace.note(MacPower.outputGoneNote(by, playing: isPlaying || retrying))") < gone.index("pause()")
    # twice is harmless: the engine's pause is nothing while paused
    engine = bare((KIT / "DeadwaxAudio" / "PlaybackEngine.swift").read_text(encoding="utf-8"))
    assert re.search(r"private func pauseNow\(\) \{\s*guard wantsPlay else \{ return \}", engine)
    # CoreAudio's default output, listened to on a queue of its own and judged on the main actor by Core's rule
    mac, _ = _halves()
    outputs = _body(mac, "private enum MacOutputs")
    assert "AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, queue, listener())" in outputs
    assert "mSelector: kAudioHardwarePropertyDefaultOutputDevice" in outputs and "kAudioHardwarePropertyDevices" in outputs
    assert "nonisolated static let queue = DispatchQueue(label: " in outputs
    assert "DispatchQueue.main.async {" in outputs
    assert "if MacPower.outputGone(previous: previous, now: now.output, devices: devices) { gone?() }" in outputs
    assert "guard let devices = now.devices else { return }" in outputs, "no answer is never a device gone"


def test_only_while_charging_reads_iokit_on_a_mac_and_the_battery_on_the_phone():
    mac, phone = _halves()
    read = _body(mac, "private enum MacPowerSource")
    assert "IOPSCopyPowerSourcesInfo()?.takeRetainedValue()" in read
    assert "IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue()" in read
    assert "return MacPower.power(source: type.map { $0 as String })" in read
    assert "guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return MacPower.power(source: nil) }" in read
    assert "IOPSNotificationCreateRunLoopSource(" in read and "CFRunLoopAddSource(CFRunLoopGetMain(), made, .defaultMode)" in read
    # the phone's reading, moved here from DownloadModel word for word
    power = _body(phone, "@MainActor static func power() -> PowerState")
    assert power.split("{", 1)[1].split() == (
        "switch UIDevice.current.batteryState { case .charging: return .charging case .full: return .full "
        "case .unplugged: return .unplugged case .unknown: return .unknown @unknown default: return .unknown } }").split()
    assert re.search(r"static func watchPower\(_ changed: @escaping @MainActor \(\) -> Void\) \{\}", phone)
    downloads = bare(app_sources()["Downloads/DownloadModel.swift"])
    assert downloads.count("Platform.power()") == 2 and "Platform.watchPower { [weak self] in self?.readPower() }" in downloads
    #? (T0) asked through Platform, as tvOS has no battery: the lines that stood in DownloadModel, on the phone and the Mac
    both = _body(bare(app_sources()[PLATFORM]).split("#if targetEnvironment(macCatalyst)")[0], "enum Platform")
    assert "UIDevice.current.isBatteryMonitoringEnabled = true" in _body(both, "@MainActor static func followBattery()")
    assert "static var batteryChanges: Notification.Name? { UIDevice.batteryStateDidChangeNotification }" in both
    assert "Platform.followBattery()" in downloads and "isBatteryMonitoringEnabled" not in downloads
    assert "if let changes = Platform.batteryChanges {" in downloads, "the phone's changes as before"
    assert "forName: changes, object: nil, queue: .main) { [weak self] _ in" in downloads
    # UIDevice's battery read nowhere but there: not in DownloadModel, not in the Mac's half, not anywhere else
    battery = re.compile(r"\bbatteryState\b")
    for name, text in app_sources().items():
        code = bare(text) if name != PLATFORM else bare(text).replace(phone, "")
        assert not battery.search(code), name
    assert len(battery.findall(phone)) == 1
    # unknown means plugged in: only the battery and a UPS are unplugged
    core = bare((CORE / "MacPower.swift").read_text(encoding="utf-8"))
    rule = _body(core, "public static func power(source: String?) -> PowerState")
    assert "case batteryPower?, upsPower?: return .unplugged" in rule and "default: return .pluggedIn" in rule


def test_a_care_run_holds_the_display_on_and_work_keeps_app_nap_off():
    mac, phone = _halves()
    display = _body(mac, "@MainActor static func keepDisplayOn(_ on: Bool)")
    assert "options: [.idleDisplaySleepDisabled, .userInitiated]," in display
    assert "if on, MacActivities.display == nil {" in display and "ProcessInfo.processInfo.endActivity(held)" in display
    working = _body(mac, "@MainActor static func keepWorking(_ work: Work, _ on: Bool)")
    runs = working[working.index("case .runs:"):working.index("case .downloads:")]
    downloads = working[working.index("case .downloads:"):]
    assert "options = [.userInitiated]" in runs
    # downloads: out of App Nap, the Mac's idle sleep still allowed (a whole library on battery isn't held awake)
    assert "options = [.userInitiatedAllowingIdleSystemSleep]" in downloads
    assert "if on, MacActivities.work[work] == nil {" in working
    assert "else if !on, let held = MacActivities.work.removeValue(forKey: work) {" in working
    # the phone: the idle timer as ScreenAwake set it, and nothing for App Nap
    assert re.search(r"static func keepDisplayOn\(_ on: Bool\) \{\s*UIApplication\.shared\.isIdleTimerDisabled = on\s*\}", phone)
    assert re.search(r"static func keepWorking\(_ work: Work, _ on: Bool\) \{\}", phone)
    assert re.search(r"static func watchSleep\([^{]*\{\}", phone) and re.search(r"static func watchOutputs\([^{]*\{\}", phone)
    # who wants each: one place each, and ScreenAwake, WorkAwake the only callers
    app = {name: bare(text) for name, text in app_sources().items()}
    awake = app["Manage/ScreenAwake.swift"]
    assert "Platform.keepDisplayOn(!wanted.isEmpty)" in awake
    assert "Platform.keepWorking(.runs, holds > 0 || wanted.contains(.libraryCare) || wanted.contains(.retime))" in awake
    assert "Platform.keepWorking(.downloads, wanted.contains(.downloads))" in awake
    for name, code in app.items():
        if name not in (PLATFORM, "Manage/ScreenAwake.swift"):
            assert "keepDisplayOn" not in code and "keepWorking" not in code, name
    # (F3a) a run of any of the four: the fake FLAC check's too
    assert "WorkAwake.keep(runs.running, for: .libraryCare)" in _body(app["Manage/CareRunModel.swift"], "private func screen()")
    assert "WorkAwake.keep(retime.running, for: .retime)" in _body(app["Manage/ServerSettingsModel.swift"], "private func screen()")
    assert re.search(r"private var live: \[String: Int\] = \[:\] \{\s*didSet \{ WorkAwake\.keep\(!live\.isEmpty, for: \.downloads\) \}",
                     app["Downloads/DownloadModel.swift"])
    hold = _body(app["Shared/BackgroundHold.swift"], "final class BackgroundHold")
    init = _body(hold, "init(named name: String)")
    assert init.index("WorkAwake.hold(true)") < init.index("UIApplication.shared.beginBackgroundTask(withName: name)")
    end = _body(hold, "func end()")
    assert "WorkAwake.hold(false)" in end and "working = false" in end
    # iOS running out ends the background task alone - the hold's App Nap activity is the apply's to end
    assert "MainActor.assumeIsolated { self?.endTask() }" in init
    # beginBackgroundTask stays as it is everywhere
    began = {name: code.count("beginBackgroundTask(") for name, code in app.items() if "beginBackgroundTask(" in code}
    assert began == {"Shared/BackgroundHold.swift": 1, "Downloads/DownloadModel.swift": 1, "Models/PlayerModel+Resume.swift": 1}, began


# ----------------------------------------------------------------------------- EQ files (slice 6)

# (notes/ios.md "The Mac app, slice 6: EQ files") File > Import EQ File… (⌘O)'s Open panel, Finder's Open With, a file
# dropped on the Dock's icon or on the window, all one way in - a shared file's (EQImportReading.file, then
# AppNavigation's share); Export…'s Save panel beside its share; read and write for the files chosen; one window.

def _raw_halves() -> tuple[str, str]:
    """Platform.swift's two halves with their string literals as written (`bare` blanks them: "*" would read "")."""
    text = app_sources()[PLATFORM]
    mac = text.split("\n#if targetEnvironment(macCatalyst)\n", 1)[1].split("\n#else\n")[0]
    return mac, text.split("\n#else\n", 1)[1].split("\n#endif\n")[0]


#? the App's file panels and drops, by file: the EQ page's own Import… (Files on the phone, the Open panel on a Mac), and
#? Platform's Mac half's three - nothing else asks the system for a file, writes one out, or takes a drop
FILE_PANELS = {
    #? (P3a) Choose File… / Choose a Picture…, a picture of your own: Files on the phone, the Open panel on the Mac, as
    #? EQ's Import… is - and the Mac's drop on Artwork's cover, Platform's pictureDrop
    "fileImporter": {"EQ/EQImport.swift": 1, PLATFORM: 1, "Edit/OwnPictureSheet.swift": 1},
    "fileExporter": {PLATFORM: 1},
    "dropDestination": {PLATFORM: 2},
    "onDrop": {},
    "onPasteCommand": {},
    "pasteDestination": {},
}


def test_file_import_eq_file_opens_the_panel_and_takes_a_shared_files_way():
    app = app_sources()
    commands = bare(app["Shared/MacCommands.swift"])
    assert "CommandGroup(after: .newItem) {\n            item(.importEQFile, state)\n            Divider()" in commands
    perform = _body(commands, "private func perform(_ command: MacMenu.Command)")
    assert "case .importEQFile:\n            navigation.openEQFile()" in perform
    routes = bare(app["Shared/Routes.swift"])
    opener = _body(routes, "func openEQFile()")
    assert "guard eqFileChoosing else {\n            eqFileChoosing = true\n            return\n        }" in opener
    # (the review) asked again while it still reads as up (a panel that never came): down, then up a moment later -
    # never left dead until a sign-out
    assert "eqFileChoosing = false" in opener
    assert re.search(r"Task \{ @MainActor \[weak self\] \(\) async -> Void in\s*"
                     r"try\? await Task\.sleep\(for: \.milliseconds\(100\)\)\s*self\?\.openEQFile\(\)\s*\}", opener)
    assert "var eqFileChoosing = false" in routes
    assert "eqFileChoosing = false" in _body(routes, "func reset()"), "a new person: no Open panel left asking"
    assert routes.count("eqFileChoosing = true") == 1, "only the menu asks for it"
    # RootView: the panel's file goes the way a shared file does - read as one, then the preview over what's up
    root = bare(app["Root/RootView.swift"])
    assert root.count(".onOpenURL { (url: URL) -> Void in shared(url) }") == 1
    assert re.search(r"\.eqOpenPanel\(Binding<Bool>\(get: \{ navigation\.eqFileChoosing \}, set: \{ \(up: Bool\) -> Void in\s*"
                     r"navigation\.eqFileChoosing = up\s*\}\)\) \{ \(url: URL\) -> Void in shared\(url\) \}", root)
    shared = _body(root, "private func shared(_ url: URL)")
    assert "guard url.isFileURL else { return }" in shared
    assert shared.index("EQImportReading.file(url, forKey: nil)") < shared.index("navigation.share(item)")
    assert "Task.detached(priority: .userInitiated)" in shared, "read off the main thread"
    # the Mac's Open panel: plain text, one file - the phone has none
    mac, phone = _halves()
    panel = _body(mac, "func eqOpenPanel(_ shown: Binding<Bool>, chosen: @escaping (URL) -> Void) -> some View")
    assert "fileImporter(isPresented: shown, allowedContentTypes: [.plainText], allowsMultipleSelection: false)" in panel
    assert "guard case .success(let urls) = result, let url = urls.first else { return }\n            chosen(url)" in panel
    assert re.search(r"func eqOpenPanel\(_ shown: Binding<Bool>, chosen: @escaping \(URL\) -> Void\) -> some View \{\s*self\s*\}",
                     phone)
    assert "import UniformTypeIdentifiers" in mac and "UniformTypeIdentifiers" not in phone
    # (the menus' state) its words, key and dimming are MacMenu's - drawn by `item`, as Settings… and Find are
    assert commands.count("item(.importEQFile, state)") == 1


def test_export_saves_through_the_save_panel_and_shares_as_before():
    app = app_sources()
    export = bare(app["EQ/EQExport.swift"])
    menu = _body(export, "struct EQExportMenu: View")
    assert '"' not in re.sub(r'systemImage: "\s*"', "", menu), "no words of its own: Core's, by device"
    assert 'Label(EQWords.Export.menu.titled, systemImage: "square.and.arrow.up")' in app["EQ/EQExport.swift"]
    assert "let sections = EQWords.Export.items(Platform.device)" in menu
    assert "if index > 0 { Divider() }" in menu
    assert ".disabled(!item.enabled(hasCorrection: setting.correction != nil))" in menu
    assert "Label(EQWords.Export.menu.titled, systemImage:" in menu
    assert re.search(r"\}\s*\.eqSavePanel\(\$saving\)\s*\}", menu), "the Save panel on the menu itself, not inside it"
    entry = _body(menu, "@ViewBuilder private func entry(_ item: EQWords.Export.Item, name: String) -> some View")
    assert re.search(r"case \.share:\s*ShareLink\(item: file\(item\.whole\), preview: SharePreview\(name\)\) \{\s*"
                     r"Text\(item\.words\.titled\)\s*\}", entry)
    assert re.search(r"case \.save:\s*Button\(item\.words\.titled\) \{ saving = file\(item\.whole\) \}", entry)
    assert menu.count("saving = ") == 1, "only a Save item sets it"
    assert re.search(r"private func file\(_ whole: Bool\) -> EQExportFile \{\s*"
                     r"EQExportFile\(setting: setting, settings: settings, whole: whole, rate: rate\)\s*\}", menu)
    # one file for both ways: the share's Transferable, plain text
    assert "struct EQExportFile: Transferable, Sendable {" in export
    assert "FileRepresentation(exportedContentType: .plainText)" in export
    # the Mac's Save panel: that file, named as the share names it; the phone's Export… shares, as before
    mac, phone = _halves()
    save = _body(mac, "func eqSavePanel(_ file: Binding<EQExportFile?>) -> some View")
    assert "fileExporter(isPresented: Binding<Bool>(get: { file.wrappedValue != nil }" in save
    assert "item: file.wrappedValue, contentTypes: [.plainText]," in save
    assert "EQWords.Export.fileName(each.setting.shownName)" in save
    assert save.count("file.wrappedValue = nil") == 3, "let go however it ends - saved, cancelled, put away"
    assert re.search(r"func eqSavePanel\(_ file: Binding<EQExportFile\?>\) -> some View \{\s*self\s*\}", phone)


def test_a_file_dropped_on_the_window_comes_the_way_a_shared_one_does():
    app = app_sources()
    mac, phone = _halves()
    drop = _body(mac, "func eqFileDrop(_ dropped: @escaping (EQImportItem) -> Void) -> some View")
    assert "dropDestination(for: EQDroppedFile.self) { (files: [EQDroppedFile], _: CGPoint) -> Bool in" in drop
    assert "guard let file = files.first else { return false }\n            dropped(file.item)\n            return true" in drop
    assert re.search(r"func eqFileDrop\(_ dropped: @escaping \(EQImportItem\) -> Void\) -> some View \{\s*self\s*\}", phone)
    # read inside the import, the way a file opened with deadwax is - asked for where it is, only read
    imported = bare(app["EQ/EQImport.swift"])
    dropped = _body(imported, "struct EQDroppedFile: Transferable, Sendable")
    assert "FileRepresentation(importedContentType: .plainText, shouldAttemptToOpenInPlace: true)" in dropped
    assert "EQDroppedFile(item: EQImportReading.file(received.file, forKey: nil))" in dropped
    assert "import CoreTransferable" in imported
    # on the window and on the EQ sheet (on the Mac a window of its own), each to AppNavigation's share
    uses = {name: bare(text).count(".eqFileDrop {") for name, text in app.items() if name != PLATFORM}
    assert {name: n for name, n in uses.items() if n} == {"Root/RootView.swift": 1, "EQ/EQRoute.swift": 1}
    for name in ("Root/RootView.swift", "EQ/EQRoute.swift"):
        assert ".eqFileDrop { (item: EQImportItem) -> Void in navigation.share(item) }" in bare(app[name]), name
    sheet = _body(bare(app["EQ/EQRoute.swift"]), "struct EQSheet: View")
    assert sheet.index(".eqFileDrop {") < sheet.index(".appSheet(isPresented:"), "on the sheet's own page, under its preview"


def test_every_file_panel_and_drop_is_one_of_the_apps_own():
    found = {kind: {} for kind in FILE_PANELS}
    for name, text in app_sources().items():
        code = bare(text)
        for kind in FILE_PANELS:
            n = len(re.findall(rf"\b{kind}\s*\(", code))
            if n:
                found[kind][name] = n
    assert found == FILE_PANELS, found
    # Platform's three are in its Mac half, none outside the switch
    mac, phone = _halves()
    for kind in ("fileImporter", "fileExporter", "dropDestination"):
        assert re.search(rf"\b{kind}\s*\(", mac) and not re.search(rf"\b{kind}\s*\(", phone), kind
    # Paste stays the EQ page's PasteButton - drawn on the Mac too (Catalyst has it from 16): one, beside Import…
    rows = bare(app_sources()["EQ/EQImport.swift"])
    rows = _body(rows, "struct EQImportRows: View")
    assert "PasteButton(payloadType: String.self) { (strings: [String]) -> Void in" in rows
    assert "read { EQImportReading.pasted(text, forKey: key) }" in rows
    assert sum(bare(text).count("PasteButton(") for text in app_sources().values()) == 1


def test_a_file_opened_with_deadwax_comes_to_the_one_window_and_stays_where_it_was():
    mac, phone = _raw_halves()
    # the open window takes every file or link opened with deadwax; with none open, this one window opens for it
    assert re.search(r"func oneWindow\(\) -> some View \{\s*handlesExternalEvents\(preferring: \[\"\*\"\], allowing: \[\"\*\"\]\)\s*\}", mac)
    window = _body(bare(mac), "func macWindow(_ menus: MacCommands) -> some Scene")
    assert re.search(r"\.commands \{.*?\}\s*\.handlesExternalEvents\(matching: \[\"\s*\"\]\)\s*\}$", window, re.S)
    assert '.handlesExternalEvents(matching: ["*"])' in mac
    assert "handlesExternalEvents" not in phone and re.search(r"func macWindow\(_ menus: MacCommands\) -> some Scene \{\s*self\s*\}", phone)
    for name, text in app_sources().items():
        if name != PLATFORM:
            assert "handlesExternalEvents" not in bare(text), name
    assert bare(app_sources()["DeadwaxApp.swift"]).count(".oneWindow()") == 1
    # offered for a .txt, never the Mac's default for one - and opened where it is (no Inbox copy on a Mac)
    import plistlib
    plist = plistlib.loads((IOS / "Config" / "Info-Mac.plist").read_bytes())
    assert plist["CFBundleDocumentTypes"] == [{"CFBundleTypeName": "Equalizer APO file", "CFBundleTypeRole": "Viewer",
                                               "LSHandlerRank": "Alternate", "LSItemContentTypes": ["public.plain-text"]}]
    assert "LSSupportsOpeningDocumentsInPlace" not in plist
    # the file is only read: the one delete is the phone's own Inbox copy, and nothing in an import writes or moves
    imported = bare(app_sources()["EQ/EQImport.swift"])
    inbox = _body(imported, "private static func deleteIfInbox(_ url: URL)")
    assert re.search(r'let inbox = documents\.appendingPathComponent\("\s*", isDirectory: true\)\.resolvingSymlinksInPath\(\)\.path',
                     inbox)
    assert "let folder = url.deletingLastPathComponent().resolvingSymlinksInPath().path" in inbox
    assert "if folder == inbox { try? FileManager.default.removeItem(at: url) }" in inbox
    assert 'appendingPathComponent("Inbox", isDirectory: true)' in app_sources()["EQ/EQImport.swift"]
    assert len(re.findall(r"\bremoveItem\(", imported)) == 1
    for call in (r"\bmoveItem\(", r"\breplaceItem", r"\bcopyItem\(", r"\.write\(to:", r"\bcreateFile\(",
                 r"FileHandle\(forWritingTo", r"FileHandle\(forUpdating", r"\btrashItem\("):
        assert not re.search(call, imported), call
    reading = _body(imported, "static func file(_ url: URL, forKey: String?) -> EQImportItem")
    assert "let scoped = url.startAccessingSecurityScopedResource()" in reading
    assert "if scoped { url.stopAccessingSecurityScopedResource() }\n            deleteIfInbox(url)" in reading
    assert "FileHandle(forReadingFrom: url)" in reading


def test_the_files_chosen_are_read_and_written_and_nothing_else():
    """Read and write for the file the person chooses (the Open panel and the Save panel), from a build setting - no
    entitlements file, no profile; install-mac.sh refuses a build signed read-only."""
    base = (IOS / "Config" / "Base.xcconfig").read_text(encoding="utf-8")
    assert re.findall(r"^ENABLE_USER_SELECTED_FILES\S*\s*=\s*(\S+)$", base, re.M) == ["readwrite"]
    assert "ENABLE_USER_SELECTED_FILES[sdk=macosx*] = readwrite" in base
    project = _load_script("check_project")
    assert project.MAC_SETTINGS["ENABLE_USER_SELECTED_FILES[sdk=macosx*]"] == "readwrite"
    helper = _load_script("install_helper")
    assert "com.apple.security.files.user-selected.read-write" in helper.MAC_ENTITLEMENTS
    assert not any("read-only" in key for key in helper.MAC_ENTITLEMENTS)
    #? (T8) the one there is is the Apple TV's, which no setting of the Mac's or the iPhone's names (check_project.py)
    assert [path.relative_to(IOS).as_posix() for path in IOS.rglob("*.entitlements")] == ["Config/TV.entitlements"], "the Mac's are build settings"

# ----------------------------------------------------------------------------- managing on a big screen (slice 7)

#? (slice 7) Manage's pages, each at the readable width - and Change password, You's, the phone's page as it was
MANAGE_PAGES = {
    "chooseFolder": "ChooseFolderScreen()", "needsALook": "NeedsLookScreen()", "libraryCare": "LibraryCareScreen()",
    "heldByNobody": "HeldByNobodyScreen()", "serverSettings": "ServerSettingsScreen()",
    "serverSettingsGroup(let id)": "ServerSettingsGroupScreen(id: id)", "eventLog": "EventLogScreen()",
    "people": "PeopleScreen()", "person(let id)": "PersonScreen(id: id)",
    #? (F3a) Library care's Fake FLACs
    "fakeFlacs": "FakeFlacsScreen()",
}


def test_file_save_changes_is_server_settings_own_button_from_its_page():
    """⌘S (the Mac app's plan, slice 7): Server settings' Save changes - its words, its rule and its very call - from a
    page of it in front, as deep as it is drawn; never a second way round the save bar."""
    app = app_sources()
    commands = bare(app["Shared/MacCommands.swift"])
    # drawn by `item`, as every other item: MacMenu's words, key and dimming - in File, under Import EQ File…
    assert commands.count("item(.saveChanges, state)") == 1
    perform = _body(commands, "private func perform(_ command: MacMenu.Command)")
    # (U4b) Server settings' while one of its pages is in front - else the album editor's in front, its foot's Apply
    assert ("case .saveChanges:\n            if MacRefresh.shared.settingsInFront {\n                serverSettings.save()\n"
            "            } else {\n                MacRefresh.shared.editorInFront?.apply(server.access.permissions)\n"
            "            }\n") in perform
    assert perform.count("serverSettings.save()") == 1 and perform.count(".apply(") == 1
    # the save bar's button calls the same, under the same rule
    screen = bare(app["Manage/ServerSettingsScreen.swift"])
    bar = _body(screen, "@ViewBuilder private func buttons(_ flow: SettingsFlow, across: Bool) -> some View")
    assert "settings.save()\n            }" in bar and ".disabled(!settings.saveOpen(online: reachability.online))" in bar
    model = bare(app["Manage/ServerSettingsModel.swift"])
    assert model.count("func save() {") == 1 and "flow.save(online: reachability.online, allowed: parts.page)" in model
    assert "flow.saveOpen(online: online, allowed: parts.page)" in _body(model, "func saveOpen(online: Bool) -> Bool")
    # every page of Server settings known to the menus, through its one frame - the root and each group, and so the
    # Connections page in Set up Navidrome's sheet
    frame = _body(screen, "private struct ServerSettingsPageFrame: ViewModifier")
    assert frame.count(".macSettingsPage()") == 1
    assert sum(bare(text).count(".macSettingsPage()") for name, text in app.items() if name != PLATFORM) == 1
    group = bare(app["Manage/ServerSettingsGroupScreen.swift"])
    assert screen.count(".serverSettingsPage(") == 1 and group.count(".serverSettingsPage(") == 1
    assert "ServerSettingsGroupScreen(id: ServerSettings.connectionsGroup)" in group
    mac, phone = _halves()
    assert re.search(r"func macSettingsPage\(\) -> some View \{\s*modifier\(MacSettingsPage\(\)\)\s*\}", mac)
    # the page in front: the latest page as deep as the deepest thing showing, one of Server settings' own
    refresh = commands[commands.index("final class MacRefresh"):commands.index("private struct MacSheetLevel")]
    settings = _body(refresh, "var settingsInFront: Bool {")
    # (U5a) a list that offers hiding isn't a page: Downloaded's lists on Server settings' pages leave ⌘S its own -
    # (U6a) nor a page's Find: Downloaded's and Library care's leave it too
    assert ("return pages.last { (page: Page) -> Bool in !page.sheet && !page.list && page.find == nil && "
            "page.level == deepest }?.settings == true") in " ".join(settings.split())
    page = _body(commands, "struct MacSettingsPage: ViewModifier {")
    for line in ("@Environment(\\.macSheetLevel) private var level", "page.settings = true", "page.level = level\n"):
        assert line in page, line
    assert "page.sheet" not in page and ".environment(\\.macSheetLevel" not in page, "a page, never a sheet's root"
    # (U4b) the album editor's page the same way, the one editor on both of its pages (MacAlbumEditor): its own kind,
    # never ⌘R's page, and in front only as deep as the deepest thing showing - under a sheet, none
    editor = _body(refresh, "var editorInFront: (any MacEditorMenu)? {")
    assert ("return pages.last { (page: Page) -> Bool in !page.sheet && page.editor != nil && page.level == deepest }"
            "?.editor") in editor
    front = _body(refresh, "private var front: Page? {")
    #? (U6a) nor a page's Find (⌘F's, never ⌘R's)
    assert ("!page.sheet && !page.settings && page.editor == nil && !page.list && page.find == nil && page.level == "
            "deepest") in front
    page = _body(commands, "struct MacEditorPage: ViewModifier {")
    for line in ("@Environment(\\.macSheetLevel) private var level", "page.editor = keys", "page.level = level\n"):
        assert line in page, line
    assert "page.sheet" not in page and ".environment(\\.macSheetLevel" not in page, "a page, never a sheet's root"
    assert re.search(r"func macEditorPage\(_ keys: any MacEditorMenu\) -> some View \{\s*"
                     r"modifier\(MacEditorPage\(keys: keys\)\)\s*\}", mac)
    assert {name: bare(text).count(".macEditorPage(") for name, text in app.items()
            if name != PLATFORM and ".macEditorPage(" in bare(text)} == {"Mac/Edit/MacAlbumEditor.swift": 1}


#? The keys UIKit's own Catalyst menu was seen to carry (UIKitMacHelper's MainMenu.nib, read on macOS 27.2.1, and
#? UIKitCore's MACMENUITEM strings - no Save among them): deadwax adds none of them, so UIKit never meets one key twice
SYSTEM_KEYS = {"q", "h", "w", "m", "z", "x", "c", "v", "a", "t", "b", "i", "u", ";", ":"}
#? (Slice 7's review) the system's keys with more than ⌘, read from the same MainMenu.nib (macOS 27.2): ⇧⌘Z Redo,
#? ⌥⌘H Hide Others, ⌃⌘F Full Screen, ⌥⇧⌘V Paste and Match Style, ⇧⌘C and ⌥⌘C, ⌥⌘V
SYSTEM_MODIFIED_KEYS = {("z", frozenset({"shift"})), ("h", frozenset({"option"})), ("f", frozenset({"control"})),
                        ("v", frozenset({"option", "shift"})), ("c", frozenset({"shift"})), ("c", frozenset({"option"})),
                        ("v", frozenset({"option"}))}


def test_no_key_of_deadwaxs_is_one_the_systems_menus_have():
    core = bare((CORE / "MacMenu.swift").read_text(encoding="utf-8"))
    keys = _body(core, "public static func key(_ command: Command) -> Shortcut? {")
    found = re.findall(r'case \.(\w+): return Shortcut\(\.character\("\s*"\), (\.command|\[[^\]]*\])\)', keys)
    raw = (CORE / "MacMenu.swift").read_text(encoding="utf-8")
    chars = dict(re.findall(r'case \.(\w+): return Shortcut\(\.character\("(.)"\), \.command\)', raw))
    assert chars["saveChanges"] == "s" and chars["importEQFile"] == "o"
    # (U4b) the album editor's: its tabs by number, queue mode's steps on the brackets - plain ⌘, never the Window
    # menu's ⇧⌘[ and ⇧⌘] (drawn ⌘{ ⌘}); no ⌘[ or ⌘] was in the system's menus
    assert [chars[tab] for tab in ("releaseTab", "tagsTab", "artworkTab", "lyricsTab", "deleteTab")] == list("12345")
    assert chars["previousAlbum"] == "[" and chars["nextAlbum"] == "]"
    for command, char in chars.items():
        if command == "info":
            #? ⌘I is Format's Italic in the base menu - Format is emptied (CommandGroup(replacing: .textFormatting))
            continue
        assert char not in SYSTEM_KEYS, (command, char)
    assert found, "the keys are read"
    # and every key of deadwax's with more than ⌘ against the system's with more than ⌘
    modified = re.findall(r'case \.(\w+): return Shortcut\(\.character\("(.)"\), \[([^\]]*)\]\)', raw)
    assert len(modified) >= 3, modified
    commands = bare(app_sources()["Shared/MacCommands.swift"])
    for command, char, mods in modified:
        others = frozenset(m.strip().lstrip(".") for m in mods.split(",")) - {"command"}
        if (command, char, others) == ("visualizer", "v", frozenset({"option"})):
            #? (V4a, App Design's ruling 1 of 17 Dec) ⌥⌘V is Format's Paste Style in the base MainMenu.nib, as ⌘I is
            #? Italic: Format is emptied (below), and a scratch Catalyst app built on macOS 27.2.1 (ios17.0-macabi and
            #? ios18.0-macabi) showed no Format menu at all, with or without that CommandGroup, its own ⌥⌘V item in
            #? View launching and listed as "View > Visualizer". The one exemption, by name: ("v", option) stays among
            #? the system's for every other item
            assert "CommandGroup(replacing: .textFormatting) {}" in commands
            continue
        assert others and (char, others) not in SYSTEM_MODIFIED_KEYS, (command, char, others)
    assert "CommandGroup(replacing: .textFormatting) {}" in commands
    assert ("v", frozenset({"option"})) in SYSTEM_MODIFIED_KEYS, "never taken out of the system's"
    # Copy and Select All are the system's own items: deadwax draws no ⌘C or ⌘A of its own anywhere
    for name, text in app_sources().items():
        assert not re.search(r'KeyEquivalent\("[ca]"\)|keyboardShortcut\("[ca]"', text), name


def test_the_event_logs_lines_are_selected_and_copied_with_the_systems_copy():
    app = app_sources()
    # (R13) the Mac's own page (MacEventLogPage): the lines the level and Find show, selected as a Mac list's rows are
    screen = bare(app["Mac/Manage/MacEventLogPage.swift"])
    lines = _body(screen, "@ViewBuilder private func lines(_ feed: EventStream.Feed, shown: [EventLog.Line]) -> some View")
    assert lines.count("SelectingList(selection: $selected) {") == 1 and "List {" not in lines
    assert "@State private var selected: Set<EventLog.Line.ID> = []" in screen
    assert "let shown = EventLog.shown(feed.log.lines, level, find: typed)" in screen
    # (R13's review) by the line's own identity - its stripe too (EventLog.striped), never its place
    assert "ForEach(shown) { (line: EventLog.Line) in" in lines and "enumerated()" not in lines
    assert ".listRowBackground(EventLog.striped(line) ? MacPalette.rowStripe : DWPalette.bg)" in lines
    assert ".tag(line.id)" in lines, "rows tagged by their own identities"
    # (R13's review) a line the level or Find hides is let go of
    assert ("onChange(of: shown.map(\\.id)) { _, ids in\n"
            "            selected = EventLog.keptSelection(selected, shown: ids)") in screen
    # Edit > Copy: the lines selected, as Core says them; Select All every line shown
    assert re.search(r"\.copiesSelection\(\$selected, of: shown\.map\(\\\.id\)\) \{ \(chosen: Set<EventLog\.Line\.ID>\) "
                     r"-> String\? in\s*EventLog\.copyText\(chosen, of: shown\)\s*\}", lines)
    # (R13) no right-click of its own on the Mac (the page has no •••): Copy is the toolbar's and Edit's; the phone's
    # long press stays as it was
    assert "contextMenu" not in screen
    row = bare(app["Manage/EventLogScreen.swift"])
    row = row[row.index("private struct LogRow"):]
    assert ".contextMenu {" in row and "UIPasteboard.general.string = EventLog.copyText(line)" in row
    mac, phone = _halves()
    # the Mac's list: selection, no Edit button; the iPhone's: List(content:), its selection never read
    listing = _body(mac, "struct SelectingList<ID: Hashable, Content: View>: View {")
    assert "List(selection: selection, content: content)" in listing
    phone_list = _body(phone, "struct SelectingList<ID: Hashable, Content: View>: View {")
    assert "List(content: content)" in phone_list and "selection:" not in phone_list.split("var body")[1]
    # the system's Copy and Select All, through the responder chain - never a key of deadwax's
    copier = _body(mac, "private struct SelectionCopier: UIViewRepresentable {")
    #? (V4a's review) neither the focus, Copy nor Select All while the list is disabled (tests/test_ios_visualizer_button.py)
    assert "override var canBecomeFirstResponder: Bool { enabled }" in copier
    # asked cheaply - a selected row still listed - the text made only for the copy itself (slice 7's review)
    assert "if action == #selector(UIResponderStandardEditActions.copy(_:)) { return copies() }" in copier
    assert "if action == #selector(UIResponderStandardEditActions.selectAll(_:)) { return selectingAll != nil }" in copier
    assert "return super.canPerformAction(action, withSender: sender)" in copier, "every other action up the chain"
    copy = _body(copier, "override func copy(_ sender: Any?) {")
    assert "guard let text = copied() else { return }\n            UIPasteboard.general.string = text" in copy
    assert "selectingAll?()" in _body(copier, "override func selectAll(_ sender: Any?) {")
    # the focus taken as a selection is made - after the update, never from a field with the cursor
    update = _body(copier, "func updateUIView(_ copier: Copier, context: Context) {")
    assert "guard copier.asked != asked else { return }" in update
    assert "guard copier.window != nil, !copier.isFirstResponder, !TextEditing.shared.typing else { return }" in update
    assert update.index("Task { @MainActor in") < update.index("copier.becomeFirstResponder()")
    copying = _body(mac, "private struct SelectionCopying<ID: Hashable>: ViewModifier {")
    assert "if !now.isEmpty { asked += 1 }" in copying
    assert "copies: { () -> Bool in !selection.wrappedValue.isDisjoint(with: ids) }" in copying
    # asked again as a field lets the cursor go with rows selected: a click that landed while the search had it
    # changes no selection when repeated (slice 7's review)
    assert re.search(r"\.onChange\(of: TextEditing\.shared\.typing\) \{ \(_: Bool, typing: Bool\) -> Void in\s*"
                     r"if !typing, !selection\.wrappedValue\.isEmpty \{ asked \+= 1 \}\s*\}", copying)
    assert "selectAll: ids.isEmpty ? nil : { selection.wrappedValue = Set(ids) }" in copying
    assert "keyboardShortcut" not in copier + copying and "UIKeyCommand" not in mac
    for name, text in app.items():
        if name != PLATFORM:
            assert "canPerformAction" not in bare(text) and "UIResponderStandardEditActions" not in bare(text), name


def test_edit_albums_sheet_is_sized_by_the_window_and_managings_pages_are_readable():
    app = app_sources()
    frame = bare(app["Root/DesktopFrame.swift"])
    edit = frame[frame.index(".appSheet(item: $navigation.albumEdit"):]
    edit = edit[:edit.index("\n        }\n")]
    assert re.search(r"EditAlbumSheet\(request: request\)\s*\.macSheet\(\)\s*\.sizedSheet\(MacFrame\.sheetSize\(width: width, "
                     r"height: height\)\)$", edit.strip())
    assert "@State private var height: Double = MacFrame.openingHeight" in frame
    #? (the redesign, R10) and never presented on the Mac: every Edit album opens Settings' Edit an album page there
    #? (MacEditWindow) - `albumEdit`, what presents the sheet, is set in one place, the phone's half of editAlbum
    routes = bare(app["Shared/Routes.swift"])
    opening = _body(routes, "func editAlbum(_ request: AlbumEditRequest) {")
    assert re.match(r"func editAlbum\(_ request: AlbumEditRequest\) \{\s*if MacFrame\.drawsDesktop\(Platform\.device\) \{"
                    r"\s*macEditPage\(request\)\s*return\s*\}", opening)
    assert opening.index("return") < opening.index("albumEdit = request")
    sets = [(name, found) for name, text in app.items() for found in re.findall(r"\balbumEdit = (?!nil\b)\w+", bare(text))]
    assert sets == [("Shared/Routes.swift", "albumEdit = request")], sets
    page = _body(routes, "private func macEditPage(_ request: AlbumEditRequest) {")
    assert "albumEdit" not in page.replace("macEdit", "") and "macEdit = request" in page
    edit = bare(app["Mac/Edit/MacEdit.swift"])
    assert "case .chooseFolder: MacEditWindow()" in edit
    #? (the Mac redesign, R1) the frame is laid under the title bar: the height under it is the frame's less the strip's
    assert re.search(r"\.onGeometryChange\(for: Double\.self\) \{ \(frame: GeometryProxy\) -> Double in\s*"
                     r"Double\(frame\.size\.height - max\(CGFloat\(MacLook\.titleHeight\), frame\.safeAreaInsets\.top\)\)"
                     r"\s*\} action: \{ \(now: Double\) -> Void in\s*height = now\s*\}", frame)
    # only Edit album's: the other sheets keep the system's own size - and (R17's review) the EQ's name sheet, a small
    # sheet of its own size (EQMacPage.nameSheet), never the window's height
    assert {name: bare(text).count(".sizedSheet(") for name, text in app.items()
            if name != PLATFORM and ".sizedSheet(" in bare(text)} == {"Root/DesktopFrame.swift": 1,
                                                                      "EQ/EQNameAlert.swift": 1,
                                                                      "Edit/OwnPictureSheet.swift": 1,
                                                                      "Playlists/PlaylistView.swift": 1}
    assert ".sizedSheet(EQMacPage.nameSheet)" in bare(app["EQ/EQNameAlert.swift"])
    # (P3a) and a picture of your own's question, a sheet of its own size over the editor's
    assert ".sizedSheet(MacFrame.Size(width: 520, height: 470))" in bare(app["Edit/OwnPictureSheet.swift"])
    # (P3b) and Your Password, a playlist's picture's, a small sheet of its own size over the page
    assert ".sizedSheet(MacFrame.Size(width: 420, height: 320))" in bare(app["Playlists/PlaylistView.swift"])
    mac, phone = _halves()
    sized = _body(mac, "@ViewBuilder func sizedSheet(_ size: MacFrame.Size) -> some View {")
    assert re.search(r"if #available\(iOS 18\.0, \*\) \{\s*presentationSizing\(WindowSheetSizing\(size: size\)\)\s*\} else \{\s*"
                     r"self\s*\}", sized), "macOS 14: the system's size, as it was"
    sizing = _body(mac, "private struct WindowSheetSizing: PresentationSizing {")
    assert "ProposedViewSize(width: CGFloat(size.width), height: CGFloat(size.height))" in sizing
    assert "@available(iOS 18.0, *)\nprivate struct WindowSheetSizing" in mac
    # Manage's pages at the readable width - by the rule the album's page has; Change password as it was
    routes = bare(app["Shared/Routes.swift"])
    destinations = _body(routes, "func appRoutes() -> some View {")
    for case, page in MANAGE_PAGES.items():
        assert f"case .{case}: {page}.readableOnMac()\n" in destinations, case
    assert "case .changePassword: ChangePasswordScreen()\n" in destinations


def test_tab_moves_between_the_fields_and_return_in_one_never_applies():
    app = app_sources()
    #? every page or sheet of the editor and Manage whose fields have an order: Tab follows it, through Platform's one
    #? helper (MacMenu.tab), each field's own
    #? (U8c) Search Soulseek's form, whose Artist and Album had Tab, is gone: the boxes on Requests are the phone's alone
    #? (RequestsScreen, never drawn on the Mac), whose Requests has its own toolbar fields
    TABS = {"Edit/ReleasePage.swift": 1, "Edit/TagsPages.swift": 1, "Manage/PeopleSheets.swift": 6,
            #? (R8's review) the Mac's Requests' toolbar: Artist, then Album
            "Mac/Requests/MacRequestsPage.swift": 1,
            #? (the redesign, R10) the Mac's Release tab: the search, then the fields
            "Mac/Edit/MacReleaseTab.swift": 1,
            #? (R11) the Mac's Tags tab: the eleven fields in the drawing's order, TagEdit.fields'
            "Mac/Edit/MacTagsTab.swift": 1}
    found = {}
    for name, text in app.items():
        if name == PLATFORM:
            continue
        code = bare(text)
        assert "onKeyPress" not in code, f"{name}: a key only through Platform's helpers"
        count = code.count(".tabs($focused, in: Self.order)")
        if count:
            found[name] = count
            # each right after its field's own focus
            assert count == len(re.findall(r"\.focused\(\$focused, equals: [\w.]+\)\n\s*\.tabs\(\$focused, in: Self\.order\)",
                                            code)), name
    assert found == TABS
    release = bare(app["Edit/ReleasePage.swift"])
    assert "private static let order: [Field] = [.artist, .album, .year, .originalYear, .edition]" in release
    fields = _body(release, "private var fieldsSection: some View {")
    assert re.findall(r"field\(EditWords\.\w+, \\\.\w+, \.(\w+)", fields) == ["artist", "album", "year", "originalYear", "edition"]
    # (the redesign, R10) the Mac's Release tab: the search first, then the fields in the order drawn
    release_tab = bare(app["Mac/Edit/MacReleaseTab.swift"])
    assert "private static let order: [Field] = [.search, .artist, .album, .year, .originalYear, .edition]" in release_tab
    assert re.findall(r"field\(EditWords\.\w+, \\\.\w+, \.(\w+)",
                      _body(release_tab, "private var fieldsBox: some View {")) == [
        "artist", "album", "year", "originalYear", "edition"]
    assert release_tab.index("well(TextField(EditAlbumPage.Words.musicBrainzSearch") < release_tab.index(
        "private var fieldsBox")
    tags = bare(app["Edit/TagsPages.swift"])
    assert "private static let order = TagEdit.sections.flatMap" in tags
    assert "ForEach(TagEdit.sections, id: \\.title)" in tags, "drawn in the sections' order, Tab's order"
    # (R11) the Mac's Tags tab: drawn in TagEdit.fields' order, Tab's - Track beside Disc, Year beside Original
    mac_tags = bare(app["Mac/Edit/MacTagsTab.swift"])
    assert "private static let order = TagEdit.fields.map { (field: TagEdit.Field) -> String in field.key }" in mac_tags
    fields = _body(app["Mac/Edit/MacTagsTab.swift"], "private var fields: some View {")
    drawn = re.findall(r'(?:single|pair)\(([^)]*)\)', fields)
    # each key once, in the order drawn (a pair's second label is Core's for its key)
    keys = list(dict.fromkeys(key for call in drawn for key in re.findall(r'"(\w+)"', call)))
    from_core = re.findall(r'Field\(key: "(\w+)"', (CORE / "TagEdit.swift").read_text(encoding="utf-8"))
    assert keys == from_core and len(keys) == 11, (keys, from_core)
    people = bare(app["Manage/PeopleSheets.swift"])
    assert "private static let order: [Field] = [.user, .name, .password, .again]" in people
    assert "private static let order: [Field] = [.password, .again]" in people
    mac, phone = _halves()
    tab = _body(mac, "func tabs<Field: Hashable>(_ focused: FocusState<Field?>.Binding, in order: [Field]) -> some View {")
    assert "onKeyPress(keys: [.tab, Platform.backTab])" in tab
    assert "let back = press.key == Platform.backTab || press.modifiers.contains(.shift)" in tab
    assert "guard let next = MacMenu.tab(order, from: focused.wrappedValue, back: back) else { return .ignored }" in tab
    assert tab.index("focused.wrappedValue = next") < tab.index("return .handled")
    assert "static let backTab = KeyEquivalent(Character(Unicode.Scalar(UInt8(0x19))))" in mac
    # Return in a field never applies, deletes or saves: in the editor and Manage's pages a field's Return moves to the
    # next field, puts the keyboard away, searches or unlocks People (a password checked, nothing written) - nothing else
    allowed = re.compile(r"\.onSubmit(?: \{ focused = (?:\.\w+|nil|false) \}| \{ people\.unlock\(\) \}|\(of: \.search\) \{"
                         r"| \{ findReleases\(\) \})")
    for name, text in app.items():
        # (the redesign, R10) and the Mac's Edit album: Return in its search finds releases, in a field nothing
        if not (name.startswith("Edit/") or name.startswith("Manage/") or name.startswith("Mac/Edit/")):
            continue
        code = bare(text)
        for submit in re.finditer(r"\.onSubmit\b[^\n]*", code):
            assert allowed.match(submit.group(0)), f"{name}: {submit.group(0)}"
        assert "defaultAction" not in code and "keyboardShortcut" not in code, name
    search = _body(bare(app["Edit/ReleasePage.swift"]), ".onSubmit(of: .search) {")
    assert "apply" not in search.lower() and "write" not in search.lower(), "Choose a release's Return searches"
    find = _body(release_tab, "private func findReleases() {")
    assert "await retag.search()" in find and "apply()" not in find and "save" not in find.lower(), "Return searches"
    assert re.findall(r"\.onSubmit\b[^\n]*", release_tab) == [".onSubmit { findReleases() }"]
    # (manual search, slice A1) Search Soulseek: Return in Artist moves to Album, Return in Album searches - never a Get.
    # (U8c) The phone's boxes on Requests: tests/test_ios_manual_search.py holds their Return; no key of the Mac's here
    manual = bare(app["Requests/RequestsScreen.swift"])
    assert re.findall(r"\.onSubmit\b[^\n]*", manual) == [".onSubmit { focused = .album }", ".onSubmit { searched() }"]
    assert "defaultAction" not in manual and "keyboardShortcut" not in manual
    searched = _body(manual, "private func search() {")
    assert searched.split("\n", 1)[1].lstrip().startswith("guard words.searchable, reachability.online, results == nil "
                                                          "else { return }")
    assert "download" not in searched and "onQueued" not in searched, "Search opens the results; only a card's Get gets"


def test_a_run_under_way_says_what_quitting_does_on_the_mac():
    app = app_sources()
    # (R13) the Mac's own Library care (MacLibraryCarePage): under the runs, one album at a time and the screen kept on
    # (runsNote), then - while a run goes - what quitting does to it
    care = bare(app["Mac/Manage/MacLibraryCarePage.swift"])
    runs = _body(care, "private struct MacRunsBox: View {")
    assert 'runsNote: String { "\\(oneAtATime) \\(screenOnNote)" }' in (CORE / "CarePages.swift").read_text(encoding="utf-8")
    #? (F3a's fix round) a Get's or the check's, by MacRunsBox's `quitNote`
    assert runs.index("Text(LibraryCare.runsNote)") < runs.index("if let quit = quitNote {\n                    Text(quit)")
    assert "if let under = care.runs.under { return LibraryCare.quitNote(Platform.device, kind: under.kind) }" in runs
    # the phone's says nothing of quitting: its words are none there, and its page isn't the Mac's
    assert "quitNote" not in bare(app["Manage/LibraryCareScreen.swift"])
    group = bare(app["Manage/ServerSettingsGroupScreen.swift"])
    retime = group[group.index("if run.running {"):]
    retime = retime[:retime.index("} else {")]
    assert retime.index("Text(RetimeRun.screenOnNote)") < retime.index(
        "if let quit = RetimeRun.quitNote(Platform.device) {\n                    Text(quit)")
    #? no veto of a quit: Catalyst has no applicationShouldTerminate, and a run is the app's own - so it says, never asks
    for name, text in app.items():
        code = bare(text)
        assert "applicationShouldTerminate" not in code and "terminate(" not in code, name
    # the words are Core's, by the device: nothing on the iPhone
    words = (CORE / "LibraryCare.swift").read_text(encoding="utf-8")
    #? (F3a's fix round) by the run's button's name, the kind's form calling it - the check's too
    assert 'device == .mac ? "Quitting deadwax stops the run - open deadwax again, and \\(label) carries on." : nil' in words
    assert "quitNote(device, label: label(kind))" in words
    retimed = (CORE / "ServerSettings.swift").read_text(encoding="utf-8")
    assert 'device == .mac ? "Quitting deadwax stops it - open deadwax again, and running it again carries on." : nil' in retimed


def _load_script(name: str):
    spec = importlib.util.spec_from_file_location(f"_mac_script_{name}", IOS / "scripts" / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module
