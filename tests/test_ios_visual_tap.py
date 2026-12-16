"""
The Mac visualizers' listening, V1 (notes/ios.md "Mac visualizers, V1: the copy inside the EQ (15 Dec)"). James, asked
whether the 90 ms gap of Apple's tap could go: "Yeah let's tap the eq then" - a copy of what the EQ's render plays,
made inside that render, and nothing else of the engine changed. What the sources must hold for it, read as Swift
reads them (tests/test_ios_no_web_app.py's reading: comments and string literals blanked):

  - Apple's `installTap` ships nowhere: no source under ios/ calls it (step 1's measurements stay in the notes).
  - The App makes its engine in one place, and asks for the queue there with `Platform.mac` - the phones never have one.
  - The copy sits in the EQ's render after `process` is timed, behind one load of Listen, and nowhere else.
  - Debug's Visualizer is the Mac's alone, and Listen goes off as Debug closes.
  - Against the ios branch's tip before the visualizers (ea69b2d0), the engine files it touches gained lines and lost
    none, and the files it must not touch are as they were. A REVIEW-TIME CHECK, NOT A GUARD: it skips wherever that
    commit isn't in the clone - always on CI, whose checkout is one commit deep - and for good once a later commit
    touches those files.
"""

import importlib.util
import re
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
AUDIO = IOS / "DeadwaxKit" / "Sources" / "DeadwaxAudio"
BEFORE = "ea69b2d0"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_visual_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")


def bare(text: str) -> str:
    """The source as code alone: its comments and its literals' contents blanked."""
    return reader.views(text)[1]


def flat(text: str) -> str:
    return " ".join(text.split())


def code(path: Path) -> str:
    return bare(path.read_text(encoding="utf-8"))


def test_apples_tap_ships_nowhere():
    calls = {path.relative_to(IOS).as_posix() for path in sorted(IOS.rglob("*.swift"))
             if re.search(r"\b(installTap|removeTap)\b", code(path))}
    assert calls == set(), calls


def test_the_app_asks_for_the_queue_in_one_place_with_the_one_switch():
    app = {path.relative_to(IOS / "App").as_posix(): code(path) for path in sorted((IOS / "App").rglob("*.swift"))}
    made = {name for name, text in app.items() if re.search(r"\bPlaybackEngine\s*\(", text)}
    assert made == {"Models/PlayerModel.swift"}, made
    player = flat(app["Models/PlayerModel.swift"])
    assert player.count("PlaybackEngine(") == 1
    assert ("var settings = PlaybackEngine.Settings() settings.visual = Platform.mac "
            "let engine = try PlaybackEngine(settings: settings)") in player
    asked = {name for name, text in app.items() if re.search(r"\.visual\s*=", text)}
    assert asked == {"Models/PlayerModel.swift"}, asked
    # the setting is off unless asked: the phones' engine, every test's and the package's own
    engine = flat(code(AUDIO / "PlaybackEngine.swift"))
    assert "public var visual = false" in engine
    assert "if settings.visual { eq?.makeVisual() }" in engine


def test_the_copy_is_in_the_eqs_render_after_process_behind_one_load():
    unit = code(AUDIO / "EQUnit.swift")
    render = unit[unit.index("enum EQUnitRender"):]
    took = render.index("let took = mach_absolute_time() &- began")
    copy = render.index("if let v = h.pointee.visual,")
    assert render.index("EQRender.process(") < took < copy
    assert flat(render).count("VisualCounter.listening.rawValue") == 1
    assert flat(render[copy:]).startswith(
        "if let v = h.pointee.visual, audio_counters_load(v.pointee.counters, VisualCounter.listening.rawValue) != 0 {")
    # never a wait: reserve or count a drop; the EQ's own timing taken before it
    assert "audio_fifo_reserve(q.fifo, &slot)" in render and "q.add(.drops, 1)" in render
    # in all the package, only the render reserves a slot and only the reader drains
    sources = {path.name: code(path) for path in sorted(AUDIO.rglob("*.swift"))}
    assert {name for name, text in sources.items() if "audio_fifo_reserve(q.fifo" in text} == {"EQUnit.swift"}
    assert {name for name, text in sources.items() if "audio_fifo_peek(q.fifo" in text} == {"VisualTap.swift"}


def test_debugs_visualizer_is_the_macs_alone():
    debug = flat(code(IOS / "App" / "You" / "DebugView.swift"))
    assert debug.count("VisualizerDebugSection()") == 1
    assert "EQDebugSection() if Platform.mac { VisualizerDebugSection() }" in debug
    section = flat(code(IOS / "App" / "You" / "VisualizerDebugSection.swift"))
    # (V3a, ruled) Listen has one owner, VisualAsks: Debug's switch goes off as it closes, and the cover may keep it on
    assert (".onDisappear { guard !showing else { return } (listen, asks.debug) = (false, false) "
            "asks.apply(player.visualTap, active: phase == .active) }") in section


def _git(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run(["git", *args], cwd=REPO, capture_output=True, text=True)


AUDIO_PATH = "ios/DeadwaxKit/Sources/DeadwaxAudio/"
TOUCHED = [AUDIO_PATH + name for name in ("PlaybackEngine.swift", "EQUnit.swift", "EQHost.swift")]
UNTOUCHED = [AUDIO_PATH + name for name in ("PCMSource.swift", "StreamSource.swift", "GainedSource.swift", "FLACCut.swift")]
UNTOUCHED += ["ios/DeadwaxKit/Sources/CAudioRing", ":(glob)ios/DeadwaxKit/Sources/DeadwaxCore/EQ*.swift"]


def test_the_engine_files_gained_lines_and_lost_none():
    #? A review-time check, not a guard: it runs only on a full clone (CI's checkout is one commit deep, so it skips
    #? there every time), and only while the visualizers' own commits are the ones that touched these files since
    #? ea69b2d0 - a later change says what it changes itself, and this skips for good.
    if _git("cat-file", "-e", f"{BEFORE}^{{commit}}").returncode != 0:
        pytest.skip(f"{BEFORE} is not in this clone")
    since = _git("log", "--format=%s", f"{BEFORE}..HEAD", "--", *TOUCHED, *UNTOUCHED).stdout.splitlines()
    if any("Mac visualizers" not in subject for subject in since):
        pytest.skip("these files changed since in a change of their own")
    for path in TOUCHED:
        diff = _git("diff", "--numstat", BEFORE, "--", path).stdout.split()
        assert diff and diff[1] == "0", f"{path}: {diff}"
    assert _git("diff", "--stat", BEFORE, "--", *UNTOUCHED).stdout == ""
