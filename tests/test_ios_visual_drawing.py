"""
The Mac visualizers' first drawings, V3a (notes/ios.md "Mac visualizers, V3a: the first drawings (15 Dec)"). What no
Swift test can reach - the App's views - read here as the sources hold it:

  - Listen has one owner: Debug's switch and the cover each ask through VisualAsks, either keeps it on, and only
    VisualAsks writes the tap's `listening` (the coordinator's ruling: Debug wrote `listen` ten times a second, so with
    its switch off under the cover it turned the cover's listening off);
  - Debug's reads rest while the cover is up;
  - the cover is Debug's alone (so Mac only), its keys 1, 2 and Esc on its own buttons, one read a frame;
  - the ear's latency behind a window's renderHost is the output's own: renderHost is past the IO buffer already (the
    latency trace, notes/ios.md), so the IO buffer isn't counted twice;
  - the colours come from the song's cover, Purple with none.
"""

import json
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
COVER = APP / "You" / "VisualizerCover.swift"
SECTION = APP / "You" / "VisualizerDebugSection.swift"
FIXTURE = IOS / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "visualizer" / "visualizer-vectors.json"


def _words(path: Path) -> str:
    return " ".join(path.read_text(encoding="utf-8").split())


def test_listen_has_one_owner():
    writes = {path.relative_to(APP).as_posix(): len(re.findall(r"\.listening\s*=[^=]", path.read_text(encoding="utf-8")))
              for path in APP.rglob("*.swift")}
    assert {path: n for path, n in writes.items() if n} == {"You/VisualizerCover.swift": 1}
    cover = _words(COVER)
    assert "func apply(_ tap: VisualTap?, active: Bool) { tap?.listening = active && (debug || cover) }" in cover
    assert "static let shared = VisualAsks()" in cover


def test_debug_asks_through_the_owner_and_rests_while_the_cover_is_up():
    section = _words(SECTION)
    assert "guard phase == .active else { asks.apply(player.visualTap, active: false); return }" in section
    assert re.search(r"if let tap = player\.visualTap, !asks\.cover \{ .*? asks\.debug = listen asks\.apply\(tap, active: true\) "
                     r"var peak: Float\? let fresh = tap\.latest \{", section)
    assert ("guard !showing else { return } // its cover may take Debug off screen (a cover over a sheet): Listen stays "
            "(listen, asks.debug) = (false, false) asks.apply(player.visualTap, active: phase == .active) }") in section


def test_the_cover_asks_while_it_shows_and_is_debugs_alone():
    cover = _words(COVER)
    # (V3b's review) and the Spectrograph's host made as it opens (tests/test_ios_spectrograph.py)
    assert ".onAppear { asks.cover = true if metal == nil { metal = SpectrographHost(" in cover
    #? (V4c) and the bars, the pointer and the display let go as it goes
    assert (".onDisappear { asks.cover = false; asks.apply(player.visualTap, active: phase == .active) (asks.bare, "
            "asks.pointer) = (false, nil) ScreenAwake.keep(false, for: .visualizer) }") in cover
    assert ".task(id: phase) { while !Task.isCancelled { asks.apply(player.visualTap, active: phase == .active)" in cover
    # Mac only: presented from Debug's Visualizer section, which Debug shows on the Mac alone
    #? (V4a) as Debug's (`debug: true`); the frame's, DesktopFrame's, the Mac's alone too (tests/test_ios_visualizer_button.py)
    shown = sorted(path.relative_to(APP).as_posix() for path in APP.rglob("*.swift")
                   if "VisualizerCover(debug: " in path.read_text(encoding="utf-8"))
    assert shown == ["Root/DesktopFrame.swift", "You/VisualizerDebugSection.swift"]
    # a sheet's root, so ⌘R, Find and Settings… leave the page under it alone - Play/Pause (Controls) works over it
    assert '.appCover(isPresented: $showing) { VisualizerCover(debug: true).macSheet() }' in _words(SECTION)
    assert "if Platform.mac { VisualizerDebugSection() }" in _words(APP / "You" / "DebugView.swift")


def test_debugs_listen_is_kept_under_its_cover():
    """(Review) The cover is a full-screen cover over Debug's sheet, which may take Debug off screen and fire its
    onDisappear (notes/ios.md: Edit album's, under Compare covers): Listen and Debug's ask are let go only when Debug
    itself goes, never while its own cover is up."""
    section = _words(SECTION)
    assert (".onDisappear { guard !showing else { return } // its cover may take Debug off screen (a cover over a sheet): "
            "Listen stays (listen, asks.debug) = (false, false)") in section


def test_the_two_line_wave_says_l_and_r():
    """(Review) The prototype's drawWave (index.html:589): L at (10, 16) and R at (10, h/2 + 16), 11 px mono, #a8a8bc,
    in two-line mode only."""
    cover = _words(COVER)
    assert ('if trace.lines == 2 { g.draw(Self.mark(line == 0 ? "L" : "R"), at: CGPoint(x: 10, y: Double(line) * h / 2 + 16), '
            "anchor: .leading) }") in cover
    assert ("static func mark(_ words: String) -> Text { Text(words).font(Typeface.readout(.caption2))"
            ".foregroundStyle(Color(red: 168 / 255, green: 168 / 255, blue: 188 / 255)) }") in cover


def test_the_covers_keys_live_on_its_own_buttons():
    cover = _words(COVER)
    # (V3b) the Spectrograph's key 3, beside them
    #? (V3c) and the Mandala's key 4 (tests/test_ios_mandala.py)
    #? (V3d) and the Burst's key 5 (tests/test_ios_burst.py); each name and Done at their own width (the bar's fit, ruled)
    assert 'ForEach(Array(["Spectrum", "Wave", "Spectrograph", "Mandala", "Burst"].enumerated()), id: \\.offset)' in cover
    #? (V4a) the names a joined strip, the one shown lit; their keys and Done's Escape aside while typing or under a sheet
    #? over the frame's (tests/test_ios_visualizer_button.py)
    assert 'Button(name) { tab = i }.pressedBy(Character("\\(i + 1)"), keys).zIndex(tab == i ? 1 : 0)' in cover
    assert 'Button("Done") { if debug { dismiss() } else { navigation.macVisualizer = false } }' in cover
    platform = _words(APP / "Shared" / "Platform.swift")
    assert ("func pressedBy(_ key: Character, _ on: Bool = true) -> some View { keyboardShortcut(on ? KeyboardShortcut("
            "KeyEquivalent(key), modifiers: []) : nil) }") in platform
    assert "func pressedBy(_ key: Character, _ on: Bool = true) -> some View { self }" in platform


def test_one_read_a_frame_placed_at_the_ear():
    cover = _words(COVER)
    assert re.search(r"_ = tap\?\.latest \{ \(w: SoundWindow\) -> Void in read = true // shown about a frame after it is "
                     r"drawn \(Core Animation's next refresh\) "
                     r"feeds\.read\(w, shows: mach_absolute_time\(\) \+ UInt64\(min\(dt, 0\.034\) / feeds\.secondsPerTick\), dt: dt, "
                     r"shown: shown\) \} "
                     r"if !read \{ feeds\.read\(nil, shows: 0, dt: dt, shown: shown\) \}", cover)
    assert cover.count(".latest {") == 1
    # (Review) the feeds made at the first frame: Debug's redraws make VisualDrawns SwiftUI throws away
    assert "lazy var feeds: VisualFrame = { let made = VisualFrame(); made.secondsPerTick = Self.tick; return made }()" in cover


def test_the_ear_is_the_outputs_latency_behind_render_host():
    """The latency trace (notes/ios.md "Mac visualizers, V3a"): a window's renderHost - the render stamp's host time past
    its last frame - leads the copy by more than the IO buffer, so the IO buffer is in it already; `latency()` is
    outputLatency + ioBufferDuration, reckoned from the render's own count, so the cover takes the IO buffer back out."""
    #? (V3c) the cover's `place`, which adds Beat Offset to it (tests/test_ios_mandala.py): the output's latency is the same
    assert ("let out = AudioSessionController.latency() - AudioSessionController.ioBuffer() "
            "drawn.feeds.latency = out + Double(asks.offset) / 1_000") in _words(COVER)
    session = _words(APP / "AudioSessionController.swift")
    assert "nonisolated static func latency() -> TimeInterval { let session = AVAudioSession.sharedInstance() " \
           "return session.outputLatency + session.ioBufferDuration }" in session
    assert "nonisolated static func ioBuffer() -> TimeInterval { AVAudioSession.sharedInstance().ioBufferDuration }" in session


def test_the_colours_come_from_the_songs_cover():
    """(Review) Never the song before's: CoverCache's load waits on a task that doesn't cancel, so a song changed while
    a cover loaded would otherwise set the old song's colours after the new one's."""
    cover = _words(COVER)
    assert (".task(id: player.current?.track.coverArt) { let colours = await coverColours(); "
            "if !Task.isCancelled { drawn.colours = colours } }") in cover
    assert "CoverCache.shared.load(client: client, id: id, size: CoverSize.row)?.cgImage else { return CoverColours.purple }" in cover
    assert "return CoverColours.of(px)" in cover


def test_the_drawings_vectors_are_in_the_fixture():
    made = json.loads(FIXTURE.read_text(encoding="utf-8"))
    assert [(run["bars"], run["barDecay"], run["rate"]) for run in made["bars"]] == \
        [(n, d, 48000) for n in (8, 112, 256) for d in (0, 48, 100)] + [(112, 48, 192000)]
    assert [cover["cover"] for cover in made["covers"]] == [0, 1, 2, 3, 4]
    assert [len(cover["mix"]) for cover in made["covers"]] == [64] * 5
    assert [(row["which"], len(row["rgb"])) for row in made["palettes"]] == [(0, 64), (1, 64), (2, 64)]
    for piece in ("buildBars", "feedBars", "readCover", "coverMix", "pal", "DEMO_COVERS"):
        assert piece in made["made_from"]["pieces"]
