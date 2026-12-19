"""The Mac visualizer when it can't draw, and in full screen, V4c (notes/ios.md "Mac visualizers, V4c: when it can't
draw, and full screen (17 Dec)"). Held here: the words over the picture, looked at on the 0.25 s loop and never a frame,
centred in the picture's own room, the picture not drawn while the output can't be heard; the opening a break in the
window, not only a gate; the Spectrum and the Wave settled from the last sound in a pause; the bars gone in full screen
by Core's rule, the 3 s counted once nothing else keeps them (the fix round), kept in the hierarchy for their keys and
(App Design's ruling) the accessibility tree left as it was, Switch Control keeping them as VoiceOver does - the
pointer told by both hovers and hidden by setHiddenUntilMouseMoves: alone; VoiceOver mirrored out of the environment;
the display kept on through ScreenAwake's one activity; Reduce Motion's opening; no diff in DeadwaxAudio; nothing new
on the iPhone; and the docs' checks. Core's VisualCoverTests hold the rules and the drawings against made sound."""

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
PAGE = APP / "You" / "SpectrographPage.swift"
FRAME = APP / "Root" / "DesktopFrame.swift"
PLATFORM = APP / "Shared" / "Platform.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_v4c_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")


def _words(path: Path) -> str:
    return " ".join(path.read_text(encoding="utf-8").split())


def _code(path: Path) -> str:
    """Code alone, comments and literals' contents blanked, whitespace folded."""
    return " ".join(reader.views(path.read_text(encoding="utf-8"))[1].split())


def _hides_the_bars(path: Path) -> list[str]:
    """Every `accessibilityHidden(...)` in a file's code (comments and strings blanked) whose argument names `bare` -
    the bars' flag, `bare` or `asks.bare` - as written."""
    found = re.findall(r"accessibilityHidden\s*\(([^()]*(?:\([^()]*\)[^()]*)*)\)", _code(path))
    return [arg for arg in found if re.search(r"\bbare\b", arg)]


def _app() -> dict[str, str]:
    return {path.relative_to(APP).as_posix(): path.read_text(encoding="utf-8") for path in APP.rglob("*.swift")}


def test_the_words_and_where_they_are_looked_at():
    """Core's two sentences, the can't-hear words for any source but the EQ's unit; looked at by `look()`, on the
    0.25 s loop and a change of drawing, play or VoiceOver - never in a frame's drawing - and only for the frame's
    cover. With the output unheard the picture isn't drawn: the ground and the words."""
    words = _words(CORE / "SoundWindow.swift")
    assert 'public static let waits = "It draws when the music plays."' in words
    assert ("s == nil || s?.source == .unit ? nil : \"The visualizer can't hear this output. Choose another output to "
            "see it draw.\"") in words
    cover = _words(COVER)
    assert ("while !Task.isCancelled { asks.apply(player.visualTap, active: phase == .active) place() look() "
            "try? await Task.sleep(for: .seconds(0.25)) }") in cover
    look = cover[cover.index("private func look() {"):cover.index("/// The song's cover drawn at 64 x 64")]
    assert look.startswith("private func look() { guard !debug else { return }")
    assert "let cant = VisualTapWords.cantHear(player.visualStatus())" in look
    assert "let waits = drawn.feeds.blank(shown[tab]) && !player.isPlaying ? VisualTapWords.waits : nil" in look
    assert "if words != cant ?? waits || deaf != (cant != nil) { (deaf, words) = (cant != nil, cant ?? waits) }" in look
    # never a frame's: the drawing class and the Metal hosts don't look
    drawn = cover[cover.index("final class VisualDrawn"):]
    assert "look()" not in drawn and "cantHear" not in drawn and "visualStatus" not in drawn
    for name in ("SpectrographPage.swift", "FeedbackHost.swift"):
        assert "visualStatus" not in (APP / "You" / name).read_text(encoding="utf-8"), name
    assert cover.count("look()") == 5   # the loop, play, VoiceOver, the drawing - and its own declaration
    assert ".onChange(of: player.isPlaying) { look() }" in cover
    assert "if !debug { UserDefaults.standard.set(tab, forKey: Self.kept) }; look() }" in cover
    # the picture's room: the words centred in the ZStack the picture fills, under the Options row
    assert ("ZStack { if deaf { VisualDrawn.ground // (V4c) no picture under the words: readable over anything } else if "
            "tab == 2, let metal {") in cover
    assert ("if let words { // (V4c) in the middle of the picture's own room, the Options row's taken Text(words)"
            ".font(Typeface.Look.text(.field)).foregroundStyle(DWPalette.t2).multilineTextAlignment(.center).padding(24) }"
            ) in cover
    assert cover.index("VisualizerOptionsRow(tab: tab") < cover.index("ZStack { if deaf")


def test_the_opening_is_a_break_and_a_pause_takes_the_last_sound():
    """VisualFrame's own heard rule (`!=`, a new tap whole), the opening a break in the window, and the Spectrum and
    the Wave settled once from the last sound when pressed in a pause - the Wave with V4b's held peak."""
    frame = _words(CORE / "VisualFrame.swift")
    assert ("if let w { // a new tap's end starting again (under the end it opened at): all of it new let at = opened ?? "
            "w.end (opened, begun) = (w.end < at ? 0 : at, begun || w.end != at) }") in frame
    assert "if let w = w.map({ $0.broken(at: opened ?? 0) }), begun, w.rate >= 1, w.rate.isFinite {" in frame
    assert ("public func broken(at frame: Int64) -> SoundWindow { SoundWindow(rate: rate, left: left, right: right, end: "
            "end, since: Int(Swift.max(0, Swift.min(Int64(since), end - frame))),") in _words(CORE / "SoundWindow.swift")
    assert "if traceFor?.1 != w.rate { old = nil } // (V4b) made again by Lines: the old one's held peak below" in frame
    assert "} else if shown == .spectrum, fresh || shown != showing, barsRate != w.rate {" in frame
    assert ("if !fresh, let heard, shown != showing || trace !== old { if case .wave = shown, let t = trace { "
            "t.settle(heard, after: old ?? t) } else if shown == .spectrum, let s = reader.spectrum(of: heard) { "
            "bars?.settle(short: s.short, long: s.long, fall: o.fall) } } showing = shown") in frame
    assert ("public func blank(_ shown: Shown) -> Bool { !begun || shown == .spectrograph && columns == nil || shown == "
            ".mandala && rows == nil || shown == .burst && line == nil }") in frame
    # the reader's FFTs in one place, each read's and a press's in a pause
    read = _words(CORE / "VisualReader.swift")
    assert "if wants.contains(.spectrum) { _ = spectrum(of: w) }" in read
    assert read.count("newest(w, ") == 2
    bars = _words(CORE / "SpectrumBars.swift")
    assert ("feed(short: short, long: long, dt: 0, fall: fall) // measured; no time passes, so only the reference moves "
            "for b in now.indices { (now[b], held[b]) = (Float(level(b)), Float(2.8 * fall)); cap[b] = now[b] }") in bars


def test_the_bars_go_by_cores_rule_and_keep_their_keys():
    """Core's rule decides, read on the loop with deadwax in front; the strip, the title strip and the player bar take
    `.gone` - no height, transparent, in the hierarchy so 1 to 5 and Esc answer - and (the fix round, App Design's
    ruling) nothing for VoiceOver: no `.accessibilityHidden` on any of the three, `.bared` gone, so while the bars show
    the tree is as it was before V4c (the title strip hides itself always). The frame's alone; the bars and the pointer
    reset as the cover goes."""
    rule = _words(CORE / "VisualCover.swift")
    assert "public static let rest = 3.0" in rule
    assert ("fullScreen && inFront && playing && (rested ?? 0) >= rest && !(options || holding || sheet || voiceOver)"
            ) in rule
    cover = _words(COVER)
    assert "asks.show(bare: free && (rested ?? 0) >= VisualCover.rest)" in cover
    assert cover.count("asks.show(bare:") == 1 and cover.count("VisualCover.bare(") == 1
    gone = ("func gone(_ bare: Bool) -> some View { frame(height: bare ? 0 : nil, alignment: .top).opacity(bare ? 0 : 1) "
            "}")
    assert gone in cover
    assert _hides_the_bars(COVER) == []   # nothing for VoiceOver that takes the bars' flag, anywhere in the cover's code
    assert ".padding(12) .gone(!debug && asks.bare)" in cover
    frame = _words(FRAME)
    assert "let bare = navigation.macVisualizer && VisualAsks.shared.bare // (V4c) full screen's bare picture" in frame
    for use in ("MacTitleStrip(title: title, height: strip).gone(bare)", "PlayerBar().gone(bare)"):
        assert frame.count(use) == 1, use
    # nothing for VoiceOver that takes the bars' flag, anywhere in DesktopFrame's code - not only the token after a use
    assert "accessibilityHidden(bare" not in _code(FRAME)
    assert _hides_the_bars(FRAME) == []
    rows = [line.strip() for line in FRAME.read_text(encoding="utf-8").splitlines() if ".gone(bare)" in line]
    assert rows == ["MacTitleStrip(title: title, height: strip).gone(bare)", "PlayerBar().gone(bare)"], rows
    # V4a's, left as it was: the pages under the visualizer hidden while it's up
    assert frame.count(".accessibilityHidden(navigation.macVisualizer)") == 1
    title = _words(APP / "Mac" / "Components" / "MacTitleStrip.swift")
    assert ".allowsHitTesting(false) .accessibilityHidden(true) }" in title   # its own, always: the window's title is read
    for name, text in _app().items():
        assert "bared" not in reader.views(text)[1], name   # `.bared` gone from the tree, in code
    users = sorted(name for name, text in _app().items() if ".gone(bare)" in text or ".gone(!debug && asks.bare)" in text)
    assert users == ["Root/DesktopFrame.swift", "You/VisualizerCover.swift"], users
    # still the keys' own buttons, in the strip that goes
    assert 'Button(name) { tab = i }.pressedBy(Character("\\(i + 1)"), keys)' in cover
    assert "(asks.bare, asks.pointer) = (false, nil)" in cover
    # the move and the show: one place, no fade under Reduce Motion, the pointer hidden as they go
    assert ("func hovered(_ phase: HoverPhase) { guard case .active(let at) = phase else { pointer = nil; return } if let "
            "was = pointer?.at, abs(was.x - at.x) < 0.5, abs(was.y - at.y) < 0.5 { return } pointer = (at, Date()) "
            "show(bare: false) }") in cover
    assert ("func show(bare now: Bool) { guard now != bare else { return } if now { Platform.hidePointerUntilMoved() } "
            "withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .easeInOut(duration: 0.25)) { bare = now } }"
            ) in cover


def test_the_rest_counts_only_while_nothing_else_keeps_the_bars():
    """(The fix round, App Design's change 1) Core's rule asked with the rest given as met - all but the rest - and
    while anything else keeps the bars (not full screen, not in front, not playing, the row, a held slider, a sheet,
    VoiceOver, or the can't-hear words, as the row) the pointer's time is now: the 3 s start once the last of them
    ends. Behind another app the pointer is forgotten, so back in front the bars wait for a move over the picture.
    Only `hovered` and `look` write the pointer; a press of 1 to 5 keeps nothing."""
    cover = _words(COVER)
    look = cover[cover.index("private func look() {"):cover.index("/// The song's cover drawn at 64 x 64")]
    assert ("let free = VisualCover.bare(fullScreen: Platform.fullScreen, inFront: phase == .active, playing: "
            "player.isPlaying, rested: VisualCover.rest, options: asks.options.open || cant != nil, // all but the rest; "
            "the words as the row holding: asks.holding, sheet: MacRefresh.shared.sheetUp, voiceOver: reading || "
            "UIAccessibility.isSwitchControlRunning)") in look
    # (App Design's ruling) Switch Control keeps the bars too, read live on the loop: its pointer is always at rest
    assert cover.count("UIAccessibility.isSwitchControlRunning") == 1
    assert "if phase != .active { asks.pointer = nil }" in look
    assert "if !free, let p = asks.pointer { asks.pointer = (p.at, Date()) }" in look
    assert ("let rested: Double? = asks.pointer.map { (p: (at: CGPoint, when: Date)) -> Double in "
            "Date().timeIntervalSince(p.when) } asks.show(bare: free && (rested ?? 0) >= VisualCover.rest) }") in look
    # in that order: the words first (cant), then all but the rest, then the pointer, then the rest
    order = [look.index(part) for part in ("let cant =", "let free =", "asks.pointer = nil", "asks.pointer = (p.at",
                                           "let rested:", "asks.show(bare:")]
    assert order == sorted(order), order
    code = _code(COVER)
    assert code.count("pointer = (") == 2 and code.count("pointer = nil") == 2   # hovered's and look's; the reset's nil
    assert "(asks.bare, asks.pointer) = (false, nil)" in code
    assert code.count("pointer = (at, Date())") == 1   # hovered: a move
    assert ".onChange(of: tab) { if !debug { UserDefaults.standard.set(tab, forKey: Self.kept) }; look() }" in cover


def test_both_hovers_tell_the_move_and_the_tip_goes_with_the_bars():
    """The cover's hover and the Spectrograph's own each tell VisualAsks, in the window's space, so a move counts
    whichever fires; the Spectrograph's frequency box isn't drawn while the bars are gone."""
    cover = _words(COVER)
    assert ".onContinuousHover(coordinateSpace: .global) { (phase: HoverPhase) -> Void in asks.hovered(phase) }" in cover
    page = _words(PAGE)
    assert ".contentShape(Rectangle()).onContinuousHover(coordinateSpace: .global) { (phase: HoverPhase) -> Void in VisualAsks.shared.hovered(phase)" in page
    assert "let at = CGPoint(x: seen.x - place.minX, y: seen.y - place.minY)" in page
    assert "if let tip, !VisualAsks.shared.bare {" in page
    users = sorted(name for name, text in _app().items() if ".hovered(" in text)
    assert users == ["You/SpectrographPage.swift", "You/VisualizerCover.swift"], users


def test_voiceover_is_mirrored_out_of_the_environment():
    """The loop's task holds the view as it began: VoiceOver reaches it through a State set from the environment."""
    cover = _words(COVER)
    assert "@Environment(\\.accessibilityVoiceOverEnabled) private var voiceOver" in cover
    assert ".onChange(of: voiceOver, initial: true) { (_: Bool, on: Bool) -> Void in reading = on; look() }" in cover
    assert "voiceOver: reading || UIAccessibility.isSwitchControlRunning)" in cover and "voiceOver: voiceOver" not in cover


def test_full_screen_and_the_pointer_through_catalysts_and_the_runtime():
    """isFullScreen for the app's own scenes; the pointer hidden by setHiddenUntilMouseMoves: alone, through the
    runtime - never NSCursor's hide or unhide, never UIPointerStyle; on the iPhone both nothing."""
    text = PLATFORM.read_text(encoding="utf-8")
    mac, phone = " ".join(text.split("\n#else\n")[0].split()), " ".join(text.split("\n#else\n")[1].split())
    assert ("@MainActor static var fullScreen: Bool { mainScenes.allObjects.contains { (scene: UIWindowScene) -> Bool in "
            "scene.isFullScreen } }") in mac
    assert ('let name = NSSelectorFromString("setHiddenUntilMouseMoves:") guard let cursor = NSClassFromString("NSCursor"), '
            "let method = class_getClassMethod(cursor, name) else { return } typealias Hide = @convention(c) (AnyClass, "
            "Selector, ObjCBool) -> Void unsafeBitCast(method_getImplementation(method), to: Hide.self)(cursor, name, true)"
            ) in mac
    assert "@MainActor static var fullScreen: Bool { false } @MainActor static func hidePointerUntilMoved() {}" in phone
    for name, source in _app().items():
        code = " ".join(reader.views(source)[1].split())
        assert '"hide"' not in source and '"unhide"' not in source, name   # NSCursor's, by name: never
        for banned in ("UIPointerStyle", "pointerVisibility"):
            assert banned not in code, (name, banned)
        if name != "Shared/Platform.swift":
            assert "isFullScreen" not in code and "setHiddenUntilMouseMoves" not in source, name
    assert "hidePointerUntilMoved()" in _code(COVER)


def test_the_display_kept_on_through_the_one_activity():
    awake = _words(APP / "Manage" / "ScreenAwake.swift")
    assert "enum Reason: Hashable { case libraryCare case retime case visualizer }" in awake
    assert ('reason: "A Library care or Re-time saved lyrics run, its page in front, or the visualizer playing in front")'
            ) in _words(PLATFORM)
    cover = _words(COVER)
    # (the fix round) not under the can't-hear words: the display sleeps over them
    assert (".onChange(of: !debug && phase == .active && player.isPlaying && !deaf, initial: true) { (_: Bool, on: Bool) "
            "-> Void in ScreenAwake.keep(on, for: .visualizer) }") in cover
    assert "ScreenAwake.keep(false, for: .visualizer)" in cover
    users = sorted(name for name, text in _app().items() if ".visualizer)" in text and "ScreenAwake" in text)
    assert users == ["You/VisualizerCover.swift"], users


def test_reduce_motion_opens_on_the_spectrum_and_writes_nothing():
    rule = _words(CORE / "VisualCover.swift")
    assert "let k = Swift.min(Swift.max(kept, 0), 4) return reduceMotion && k >= 3 ? 0 : k" in rule
    cover = _words(COVER)
    assert ("_tab = State(initialValue: debug ? 0 : VisualCover.opening(kept, reduceMotion: "
            "UIAccessibility.isReduceMotionEnabled))") in cover
    # only a press writes the kept drawing
    assert cover.count("UserDefaults.standard.set(tab, forKey: Self.kept)") == 1


def test_no_diff_in_deadwaxaudio():
    button = _load("test_ios_visualizer_button")
    digest = hashlib.sha256()
    for path in sorted(AUDIO.rglob("*.swift")):
        digest.update(path.relative_to(AUDIO).as_posix().encode() + b"\0" + path.read_bytes() + b"\0")
    assert digest.hexdigest() == button.AUDIO_DIGEST


def test_nothing_new_on_the_iphone():
    """The bars, the hovers and the words are the visualizer's files and DesktopFrame's, which the iPhone never draws;
    Platform's iPhone half answers nothing to both new calls."""
    users = sorted(name for name, text in _app().items()
                   if "VisualAsks.shared.bare" in text or "asks.bare" in text or "VisualCover." in text)
    assert users == ["Root/DesktopFrame.swift", "You/SpectrographPage.swift", "You/VisualizerCover.swift"], users
    assert "if Platform.mac { VisualizerDebugSection() }" in _words(APP / "You" / "DebugView.swift")


def test_the_docs_and_the_checks():
    docs = _words(REPO / "docs" / "ios.md")
    bullet = docs[docs.index("- **The visualizer**: the player bar's"):docs.index("- **The side panel**:")]
    assert "**It draws when the music plays.**" in bullet
    assert "**The visualizer can't hear this output. Choose another output to see it draw.**" in bullet
    assert "Pressed in a pause, the Spectrum and the Wave show the last sound heard" in bullet
    assert "In macOS full screen, playing, with the pointer resting over the picture for 3 seconds" in bullet
    assert "With **Reduce Motion** on it never opens on the Mandala or the Burst by itself" in bullet
    assert "#### The Mac visualizer when it can't draw, and in full screen (1285-1298)" in docs
    for check in range(1285, 1299):
        assert f"- **{check} " in docs, check
    #? (F3a) the next set follows: these fourteen counted in their own section
    assert "#### Fake FLACs in Library care (1299-1324)" in docs
    own = docs[docs.index("#### The Mac visualizer when it can't draw"):docs.index("#### Fake FLACs in Library care")]
    assert own.count("**Not done yet - nobody has seen this.**") == 14
    # 1280 reworded: the last sound, not as left
    assert "Press 1: the curve of the last sound heard, at once - not the curve as you left it" in docs
    assert "each drawing holds what it showed when you left it" not in docs
    assert "click where the player bar was" not in docs                                                    # 1290
    assert ("With them gone and the pointer still, watch for 15 seconds: they stay gone, with no flicker. Then click "
            "without moving the pointer: nothing pauses or skips - say whether the bars stay gone or come back (a click "
            "may end the pointer's hover over the picture, which brings them back). Then move the pointer down to where "
            "the player bar was: the bars come back as it moves") in docs
    assert "If they never go on 4 or 5 while they do on 1 and 2, say so." in docs                          # 1292
    assert ("⌘-Tab back to deadwax: they stay, the pointer still, until you move it over the picture - then they go 3 "
            "seconds after it rests") in docs                                                                # 1293
    assert "close it or let go, then leave the pointer still over the picture: the bars go 3 seconds later" in docs
    assert "plays again - the bars go 3 seconds later, the pointer still over the middle of the picture" in docs  # 1295
    assert "(VoiceOver or Switch Control on keeps them too - VoiceOver is 1294's.)" in docs                # 1293
    assert "If they stay after a sheet or the Colour menu closes, say whether a move then sends them 3 seconds later." in docs
    assert "then they go 3 seconds after it rests. Say if they go without a move." in docs
    assert ("turn VoiceOver on (⌘F5): the bars come back within a moment if they were gone, and stay with the pointer "
            "still; VoiceOver reads the names, Options and Done. Turn it off: they go again after 3 seconds still."
            ) in docs                                                                                        # 1294, as V4c's
    assert "the window's title once" not in docs and "Switch Control" not in docs[docs.index("- **1294 "):docs.index("- **1295 ")]
    assert ("In full screen with those words up and playing, the pointer still over them for 10 seconds: the bars "
            "stay") in docs                                                                                  # 1289
    assert "sized to its own loudest moment, but a quiet passage drawn smaller than it would be playing" in docs
    assert "the size it would have been playing" not in docs                                               # 1287
    assert "VoiceOver or Switch Control is on, or the words that it can't hear show" in bullet
    assert "the display doesn't sleep (unless it can't hear the output)" in bullet
    assert "back from another app, they stay until the pointer moves over the picture and rests" in bullet
    assert "what is in the strip either side of the camera at the top" in docs                            # 1296
    assert "1,920 by 1,243 points, with a strip 37.5 points tall either side of the camera" in docs
    cant = docs[docs.index("## What it can't do yet"):docs.index("## When something goes wrong")]
    assert "each opening starts afresh" in cant and "no setting of its own for sensitivity to flashing light" in cant
    notes = _words(REPO / "notes" / "ios.md")
    assert "## Mac visualizers, V4c: when it can't draw, and full screen (17 Dec)" in notes
    assert "because App Design's pin failed on the gate alone" in notes
    assert "The reader starts at the opening's break and takes no tempo from before it" in notes
    assert "the tempo takes longer than that to lock" not in notes
    assert "### The fix round (App Design's ruling on the review, 17 Dec)" in notes
    assert "settled at full ease (VisualFrame.swift:74 keys on `!fresh`)" in notes
    assert "Whether SwiftUI's hover reaches through it on Catalyst is not known, and left to check 1292" in notes
    assert "Whether Catalyst reports macOS's Switch Control there is not known" in notes
    assert "CoverViewer.swift:93 (`.accessibilityHidden(track.coverArt?.isEmpty ?? true)`" in notes
    assert "the bars go 2.75 to 3.0 s after it - against 3.0 to 3.25 s after a move" in notes
    assert "**`hovered(.ended)` forgets the pointer** (VisualizerCover.swift:31)" in notes
    assert "with either on and the bars gone, the hidden controls may still be named or take focus" in notes
    assert "A new VisualFrame at each opening rests on SwiftUI's identity rule, read and not seen" in notes
    assert "Nobody saw full screen before him." in notes
