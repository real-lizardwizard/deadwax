"""The Mac's Visualizer button, V4a (notes/ios.md "Mac visualizers, V4a: the button (17 Dec)"): the five drawings over
the desktop frame from the player bar's Visualizer, View > Visualizer or Option-Command-V. Held here: the one place it
is drawn and what it covers; Escape's order (typing, the visualizer, a selection, the panel, the page) in Core and in
each owner; the four tabs read off under it and each shown, never closed; the key and the View menu's tick; what goes
somewhere closing it; Beat offset and Spectrum-first Debug's alone, the drawing last shown the frame's alone; one
listening owner; no diff in the engine, DeadwaxAudio or the tap; and the docs' line rewritten. (V4a's review) And
what reaches a page out of reach: the four key helpers and the copier refuse while disabled, the sign-in puts it away,
the resize cursor is let go, and ⌘F from it waits for the page's field."""

import hashlib
import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"
AUDIO = IOS / "DeadwaxKit" / "Sources" / "DeadwaxAudio"
COVER = APP / "You" / "VisualizerCover.swift"
FRAME = APP / "Root" / "DesktopFrame.swift"
BAR = APP / "Player" / "PlayerBar.swift"
COMMANDS = APP / "Shared" / "MacCommands.swift"
ROUTES = APP / "Shared" / "Routes.swift"

#? DeadwaxAudio's sources as they were at 90da42c7, V4a's base: the engine, the tap (VisualTap.swift) and every other
#? file of the package's audio half - a change meant to touch them moves this and says so
AUDIO_DIGEST = "b799db4912c97cead723278685e9f59873bf6223c4ef5f12b0743bf724a2c8cb"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_v4a_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")


def _words(path: Path) -> str:
    return " ".join(path.read_text(encoding="utf-8").split())


def _code(path: Path) -> str:
    """Code alone, comments and literals' contents blanked, whitespace folded."""
    return " ".join(reader.views(path.read_text(encoding="utf-8"))[1].split())


def _app() -> dict[str, str]:
    return {path.relative_to(APP).as_posix(): path.read_text(encoding="utf-8") for path in APP.rglob("*.swift")}


def test_it_is_drawn_in_one_place_over_the_page_and_under_the_bar():
    """DesktopFrame alone draws it - never a cover or a sheet - over the sidebar, the page, the side panel and the status
    bar, which are disabled, take no hit and are hidden from VoiceOver while it is up (kept as they were: an overlay,
    never in place of them); the title strip above it, the player bar below it."""
    drawn = {name: text.count("VisualizerCover(debug: false)") for name, text in _app().items()
             if "VisualizerCover(debug: false)" in text}
    assert drawn == {"Root/DesktopFrame.swift": 1}
    frame = _words(FRAME)
    assert ("if let items = status.shown { MacStatusBar(items: items) } } } .disabled(navigation.macVisualizer) "
            ".allowsHitTesting(!navigation.macVisualizer) .accessibilityHidden(navigation.macVisualizer) .overlay { "
            "if navigation.macVisualizer { VisualizerCover(debug: false) } } .frame(maxHeight: .infinity) PlayerBar().bared(bare) }"
            ) in frame   # (V4c) the bar and the title strip gone from full screen's bare picture
    assert frame.index("MacTitleStrip(title: title, height: strip).bared(bare)") < frame.index("VisualizerCover(debug: false)")
    # the title strip and the window's name say Visualizer while it is up
    #? the word as Core has it, one word already titled (MacVisualizerMenuTests): VoiceOver's untitled, as the rule is
    assert "if navigation.macVisualizer { return MacMenu.Words.visualizer }" in frame
    assert "Platform.nameWindow(now)" in frame
    # a text field's cursor let go as it opens - (V4a's review) only while one has it, a list's keys gated instead (below);
    # and the resize cursor let go by whoever holds it, an edge or a column rule
    assert (".onChange(of: navigation.macVisualizer) { (_: Bool, up: Bool) -> Void in guard up else { return } "
            "MacResizeCursor.letGoAll() let letGo = #selector(UIResponder.resignFirstResponder) if TextEditing.shared.typing "
            "{ UIApplication.shared.sendAction(letGo, to: nil, from: nil, for: nil) } }") in _code(FRAME)
    platform = _code(APP / "Shared" / "Platform.swift")
    assert "static func letGo(_ key: AnyHashable) {} static func letGoAll() {} }" in platform   # the iPhone's, nothing
    # Debug's cover the only other, a cover over the window as before
    covers = {name for name, text in _app().items() if "VisualizerCover(" in text and name != "You/VisualizerCover.swift"}
    assert covers == {"Root/DesktopFrame.swift", "You/VisualizerDebugSection.swift"}
    assert ".appCover(isPresented: $showing) { VisualizerCover(debug: true).macSheet() }" in _words(
        APP / "You" / "VisualizerDebugSection.swift")


def test_escapes_order_is_typing_the_visualizer_a_selection_the_panel_the_page():
    dock = _words(CORE / "MacDock.swift")
    assert ("public static func escape(typing: Bool, visualizer: Bool = false, selected: Bool, shown: Tab?) -> "
            "MacFrame.Escape { if typing { return .field } if visualizer { return .visualizer } "
            "if selected { return .selection } return shown == nil ? .page : .panel }") in dock
    frame = _words(CORE / "MacFrame.swift")
    cases = re.findall(r"\bcase (\w+)\b", frame[frame.index("public enum Escape"):frame.index("case page") + 9])
    assert cases == ["field", "visualizer", "selection", "panel", "page"]
    # each of the three owners reads it, and the visualizer's Done owns it in its turn
    app = _app()
    owners = {"Root/DesktopFrame.swift": ".selection", "Player/MacPanels.swift": ".panel",
              "Playlists/PlaylistView.swift": ".page"}
    for name, owner in owners.items():
        text = " ".join(app[name].split())
        assert re.search(r"MacFrame\.escape\(typing: TextEditing\.shared\.typing, visualizer: navigation\.macVisualizer, "
                         r"selected: [\w.]+, panel: navigation\.macPanel\) == " + re.escape(owner), text), name
    cover = _words(COVER)
    assert ('.escapeCloses(keys && (debug || MacFrame.escape(typing: TextEditing.shared.typing, visualizer: true, '
            'selected: Platform.selectionLetsGo, panel: navigation.macPanel) == .visualizer))') in cover


def test_the_four_read_off_under_it_and_each_shows_its_tab():
    bar = _words(BAR)
    assert "let shown = navigation.macVisualizer ? nil : navigation.macPanel" in bar
    # the •••'s Info shows it, never toggles it shut (the EQ's did already)
    assert "onInfo: { navigation.showPanel(.info) }" in bar and "onEQ: { navigation.showPanel(.eq) }" in bar
    routes = _words(ROUTES)
    assert ("func togglePanel(_ tab: MacDock.Tab) { macPanel = MacDock.toggled(macPanel, tab, visualizer: macVisualizer) "
            "macVisualizer = false }") in routes
    assert "func showPanel(_ tab: MacDock.Tab) { macVisualizer = false macPanel = tab }" in routes
    dock = _words(CORE / "MacDock.swift")
    assert ("public static func toggled(_ shown: Tab?, _ asked: Tab, visualizer: Bool) -> Tab? { visualizer ? asked : "
            "toggled(shown, asked) }") in dock
    menu = _words(CORE / "MacMenu.swift")
    assert "case .upNext, .lyrics, .info, .eq: return state.panel == command.panel && !state.visualizer" in menu


def test_the_key_and_the_view_menus_tick():
    menu = _words(CORE / "MacMenu.swift")
    assert 'case .visualizer: return Shortcut(.character("v"), [.option, .command])' in menu
    assert "[[.sidebar], Command.panels + [.visualizer]].map { $0.map { item($0, state) } }" in menu
    assert "case .visualizer: return state.tabs && !state.sheet && (state.queued || state.visualizer)" in menu
    assert "case .visualizer: return state.visualizer" in menu
    assert 'public static let visualizer = "Visualizer"' in menu
    commands = _words(COMMANDS)
    assert "if each.command.panel != nil || each.command == .visualizer { tick(each) }" in commands
    assert "case .visualizer: navigation.macVisualizer.toggle()" in commands
    # the state's field its own, never `nowPlaying` set true
    assert "visualizer: navigation.macVisualizer)" in commands
    assert "nowPlaying: navigation.nowPlayingShown" in commands and "nowPlaying: navigation.macVisualizer" not in commands
    # no editor under it: ⌘1-⌘4 the sections
    assert ("editor: navigation.tab == .you && !navigation.macVisualizer ? MacRefresh.shared.editorInFront?.menu("
            "server.access.permissions) : nil") in commands
    assert "editorShown: navigation.tab == .you && !navigation.macVisualizer && MacRefresh.shared.editorInFront != nil" in commands
    # Row Size dimmed whole, its hidden ⌘= with it
    assert "Menu(MacMenu.Words.rowSize.titled) { rowSizes(state) } .disabled(state.visualizer)" in commands
    assert "let state = MacMenu.State(rowSize: MacRowSizeStore.shared.size, visualizer: visualizer)" in commands
    assert ".modifier(RowSizeAlternateKey(visualizer: navigation.macVisualizer))" in _words(FRAME)


def test_the_bars_button_after_the_eq():
    bar = _words(BAR)
    button = bar[bar.index("BarEQButton(on: shown == .eq) { navigation.togglePanel(.eq) }"):bar.index("MacOutput(named:")]
    assert ("Button { if !MacRefresh.shared.sheetUp { navigation.macVisualizer.toggle() } // as its key, nothing under a "
            "sheet } label: { if width == 0 || width >= Self.wordFrom { Text(MacMenu.Words.visualizer) } else { "
            'Image(systemName: "waveform") } } .buttonStyle(DWButtonStyle(kind: navigation.macVisualizer ? .on : .normal)) '
            ".disabled(!player.hasQueue && !navigation.macVisualizer) .accessibilityLabel(MacMenu.Words.visualizer) "
            ".accessibilityAddTraits(navigation.macVisualizer ? .isSelected : []) .help(MacMenu.Words.visualizer)"
            ) in button
    assert "private static let namedFrom: CGFloat = 1051" in bar and "private static let wordFrom: CGFloat = 1095" in bar
    assert "public static let smallestWidth: Double = 880" in _words(CORE / "MacFrame.swift")


def test_what_goes_somewhere_closes_it():
    routes = _words(ROUTES)
    for start in ("func openAlbum(_ album: AlbumRoute) { nowPlayingShown = false macVisualizer = false",
                  "func showSettings() { nowPlayingShown = false macVisualizer = false tab = .you",
                  "func find() { if MacFrame.drawsDesktop(Platform.device) { macVisualizer = false"):
        assert start in routes, start
    commands = _words(COMMANDS)
    # (V4a's review) ⌘F from it: the page's Find asked after FindFocus's 150 ms, read again then - its field is under
    # `.disabled` until the frame draws again; with it not up, at once as before
    assert ("case .find: let up = navigation.macVisualizer navigation.macVisualizer = false if let find = "
            "MacRefresh.shared.findInFront { if up { Task { @MainActor in try? await Task.sleep(for: .milliseconds(150)) "
            "MacRefresh.shared.findInFront?() } } else { find() } } else { navigation.find() }") in _code(COMMANDS)
    assert ("let tab = Self.tab(section) navigation.macVisualizer = false if navigation.tab != tab { navigation.select(tab) }"
            in commands)
    # Import EQ File… only once a file is chosen: the dock's EQ shown then, through showPanel
    assert "case .dock: showPanel(.eq)" in routes
    # a sign-out or another person puts it away with the rest
    reset = routes[routes.index("func reset() {"):]
    assert "nowPlayingShown = false macVisualizer = false" in reset[:reset.index("session += 1")]
    # (V4a's review) and the sign-in, a layer over everything (not a sheet the button and key stand aside under), as it
    # comes: Now Playing and the visualizer put away, never left listening and keyed under it
    assert ("if over != nil { navigation.nowPlayingShown = false navigation.macVisualizer = false }"
            in _code(APP / "Root" / "RootView.swift"))


def test_beat_offset_and_spectrum_first_are_debugs_alone():
    cover = _words(COVER)
    #? (V4a's review) counted in code alone: the two uses and the stepper's own `beat`
    assert "if debug && tab >= 3 {" in cover and len(re.findall(r"\bbeat\b", _code(COVER))) == 3
    #? (V4c) the kept drawing opened through Core's rule (Reduce Motion's, clamped there), and looked at on a change
    assert "let kept = UserDefaults.standard.integer(forKey: Self.kept)" in cover
    assert "_tab = State(initialValue: debug ? 0 : VisualCover.opening(kept, reduceMotion: UIAccessibility.isReduceMotionEnabled))" in cover
    assert ".onChange(of: tab) { if !debug { UserDefaults.standard.set(tab, forKey: Self.kept) }; look() }" in cover
    assert cover.count("Self.kept") == 2 and 'static let kept = "macVisualizerDrawing"' in cover
    # the frame's keys 1 to 5 and its Escape stand aside while typing and under a sheet; Debug's are its own sheet's
    assert "let keys = debug || !(TextEditing.shared.typing || MacRefresh.shared.sheetUp)" in cover
    assert 'Button(name) { tab = i }.pressedBy(Character("\\(i + 1)"), keys).zIndex(tab == i ? 1 : 0)' in cover
    # the names a joined strip, Done in the app's style
    assert ".buttonStyle(MacStripButtonStyle(place: i == 0 ? .first : i == 4 ? .last : .middle, on: tab == i))" in cover
    #? (V4a's review) the one drawn read as selected, as the bar's strip's
    assert ".accessibilityAddTraits(tab == i ? .isSelected : [])" in _code(COVER)
    assert ('Button("Done") { if debug { dismiss() } else { navigation.macVisualizer = false } }'
            ".buttonStyle(DWButtonStyle()).fixedSize()") in cover
    platform = _words(APP / "Shared" / "Platform.swift")
    assert ("func pressedBy(_ key: Character, _ on: Bool = true) -> some View { keyboardShortcut(on ? KeyboardShortcut("
            "KeyEquivalent(key), modifiers: []) : nil) }") in platform
    assert "func pressedBy(_ key: Character, _ on: Bool = true) -> some View { self }" in platform


def test_one_listening_owner_and_one_reader():
    """The frame's sets VisualAsks.cover as Debug's does, so Debug's reader rests (it reads only while no cover is up)
    and the tap listens through the one rule; never both up - Debug's cover is a sheet, under which the button and the
    key do nothing, and Settings, where Debug is, closes the frame's."""
    cover = _words(COVER)
    assert cover.count("asks.cover = true") == 1 and cover.count("asks.cover = false") == 1
    assert "tap?.listening = active && (debug || cover)" in cover
    assert "if let tap = player.visualTap, !asks.cover" in _words(APP / "You" / "VisualizerDebugSection.swift")
    # the hosts made once each, in the cover - reused, never copied
    hosts = {name for name, text in _app().items() if "FeedbackHost(" in text or "SpectrographHost(" in text}
    assert hosts <= {"You/VisualizerCover.swift", "You/FeedbackHost.swift", "You/SpectrographPage.swift"}, hosts


def test_the_engine_deadwaxaudio_and_the_tap_have_no_diff():
    digest = hashlib.sha256()
    for path in sorted(AUDIO.rglob("*.swift")):
        digest.update(path.relative_to(AUDIO).as_posix().encode() + b"\0" + path.read_bytes() + b"\0")
    assert digest.hexdigest() == AUDIO_DIGEST
    # and the App's own audio: nothing of V4a's reaches the engine but VisualAsks' rule
    for name in ("Root/DesktopFrame.swift", "Player/PlayerBar.swift", "Shared/MacCommands.swift"):
        assert "visualTap" not in _app()[name], name


def test_the_docs_line_is_rewritten():
    docs = _words(REPO / "docs" / "ios.md")
    assert "**The visualizer**: it stays the web app's, on a desktop." not in docs
    #? (V4b) the Mac's options built: the iPhone's visualizer alone stays the web app's (tests/test_ios_visual_options.py)
    assert ("**The visualizer on the iPhone**: the web app's, on a desktop. On the Mac the player bar's **Visualizer** "
            "shows the five drawings, with their options") in docs
    #? (V4a's review) and 1271, a list out of reach - not the visualizer's alone
    assert "#### The Mac's Visualizer button (1258-1271)" in docs
    for check in range(1258, 1272):
        assert f"- **{check} " in docs, check


def test_a_disabled_list_takes_no_key_and_no_copy():
    """(V4a's review, ruled 17 Dec) The four key helpers - listKeys, deleteKey, typeSelects, arrowKeys - answer through
    one modifier that ignores a press while the view is disabled, isEnabled read at the press, so it goes on to the
    window's keys (1 to 5, the menus) and a list enabled again answers at once; and the copier refuses the focus, Copy
    and Select All meanwhile. Under the visualizer, and at the six places a list or control was already drawn disabled:
    whether keys reached those before isn't known."""
    mac = _code(APP / "Shared" / "Platform.swift").split(" #else ")[0]
    for helper, keys in (("func arrowKeys(", "[.leftArrow, .rightArrow]"),
                         ("func listKeys(", "[.upArrow, .downArrow, .home, .end, .return]"),
                         ("func deleteKey(", "[.delete, .deleteForward]"), ("func typeSelects(", "nil")):
        after = mac[mac.index(helper):]
        assert after[after.index("-> some View {") + 15:].startswith(f"modifier(EnabledKeys(keys: {keys}) {{"), helper
    assert mac.count("EnabledKeys(keys:") == 4 and mac.count("onKeyPress(") == 4   # the two of EnabledKeys, Tab, ↓
    assert ("private struct EnabledKeys: ViewModifier { let keys: Set<KeyEquivalent>? let press: (KeyPress) -> "
            "KeyPress.Result @Environment(\\.isEnabled) private var isEnabled @ViewBuilder func body(content: Content) -> "
            "some View { let gated = { (key: KeyPress) -> KeyPress.Result in isEnabled ? press(key) : .ignored } if let keys "
            "{ content.onKeyPress(keys: keys, action: gated) } else { content.onKeyPress(phases: .down, action: gated) } } }"
            ) in mac
    # the copier: told before the `asked` check, so a change of isEnabled alone reaches it
    copier = mac[mac.index("private struct SelectionCopier"):]
    assert ("copier.selectingAll = selectAll copier.enabled = context.environment.isEnabled guard copier.asked != asked "
            "else { return }") in copier
    assert "override var canBecomeFirstResponder: Bool { enabled }" in copier
    assert ("override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool { guard enabled else "
            "{ return false }") in copier
    # the iPhone's halves as they were
    phone = _code(APP / "Shared" / "Platform.swift").split(" #else ")[1]
    assert "EnabledKeys" not in phone and "isEnabled" not in phone
    # the gate now rests on the three that disable a list or a tab's page themselves, kept as they are
    panels = _code(APP / "Player" / "MacPanels.swift")
    assert "content .opacity(shown ? 1 : 0) .allowsHitTesting(shown) .disabled(!shown)" in panels
    assert ".frame(maxHeight: .infinity) .disabled(model.ending != nil || !reachability.online || writing)" in _code(
        APP / "Mac" / "Manage" / "MacNeedsALook.swift")
    assert ".background(DWPalette.bg) .disabled(writing)" in _code(APP / "Mac" / "Edit" / "MacFolderList.swift")
    # no key of a list's anywhere but through them
    for name, text in _app().items():
        if name != "Shared/Platform.swift":
            assert "onKeyPress" not in reader.views(text)[1], name
