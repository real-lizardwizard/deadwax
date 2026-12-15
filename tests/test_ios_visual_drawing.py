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
    assert ".onDisappear { (listen, asks.debug) = (false, false) asks.apply(player.visualTap, active: phase == .active) }" in section


def test_the_cover_asks_while_it_shows_and_is_debugs_alone():
    cover = _words(COVER)
    assert ".onAppear { asks.cover = true }" in cover
    assert ".onDisappear { asks.cover = false; asks.apply(player.visualTap, active: phase == .active) }" in cover
    assert ".task(id: phase) { while !Task.isCancelled { asks.apply(player.visualTap, active: phase == .active)" in cover
    # Mac only: presented from Debug's Visualizer section, which Debug shows on the Mac alone
    shown = [path.relative_to(APP).as_posix() for path in APP.rglob("*.swift") if "VisualizerCover()" in path.read_text(encoding="utf-8")]
    assert shown == ["You/VisualizerDebugSection.swift"]
    # a sheet's root, so ⌘R, Find and Settings… leave the page under it alone - Play/Pause (Controls) works over it
    assert '.appCover(isPresented: $showing) { VisualizerCover().macSheet() }' in _words(SECTION)
    assert "if Platform.mac { VisualizerDebugSection() }" in _words(APP / "You" / "DebugView.swift")


def test_the_covers_keys_live_on_its_own_buttons():
    cover = _words(COVER)
    assert 'ForEach(Array(["Spectrum", "Wave"].enumerated()), id: \\.offset)' in cover
    assert 'Button(name) { tab = i }.pressedBy(Character("\\(i + 1)"))' in cover
    assert 'Button("Done") { dismiss() }.escapeCloses()' in cover
    platform = _words(APP / "Shared" / "Platform.swift")
    assert "func pressedBy(_ key: Character) -> some View { keyboardShortcut(KeyEquivalent(key), modifiers: []) }" in platform
    assert "func pressedBy(_ key: Character) -> some View { self }" in platform


def test_one_read_a_frame_placed_at_the_ear():
    cover = _words(COVER)
    assert re.search(r"_ = tap\?\.latest \{ \(w: SoundWindow\) -> Void in read = true // shown about a frame after it is "
                     r"drawn \(Core Animation's next refresh\) "
                     r"feeds\.read\(w, shows: mach_absolute_time\(\) \+ UInt64\(min\(dt, 0\.034\) / feeds\.secondsPerTick\), dt: dt, "
                     r"shown: shown\) \} "
                     r"if !read \{ feeds\.read\(nil, shows: 0, dt: dt, shown: shown\) \}", cover)
    assert cover.count(".latest {") == 1


def test_the_ear_is_the_outputs_latency_behind_render_host():
    """The latency trace (notes/ios.md "Mac visualizers, V3a"): a window's renderHost - the render stamp's host time past
    its last frame - leads the copy by more than the IO buffer, so the IO buffer is in it already; `latency()` is
    outputLatency + ioBufferDuration, reckoned from the render's own count, so the cover takes the IO buffer back out."""
    assert "drawn.feeds.latency = AudioSessionController.latency() - AudioSessionController.ioBuffer()" in _words(COVER)
    session = _words(APP / "AudioSessionController.swift")
    assert "nonisolated static func latency() -> TimeInterval { let session = AVAudioSession.sharedInstance() " \
           "return session.outputLatency + session.ioBufferDuration }" in session
    assert "nonisolated static func ioBuffer() -> TimeInterval { AVAudioSession.sharedInstance().ioBufferDuration }" in session


def test_the_colours_come_from_the_songs_cover():
    cover = _words(COVER)
    assert ".task(id: player.current?.track.coverArt) { drawn.colours = await coverColours() }" in cover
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
