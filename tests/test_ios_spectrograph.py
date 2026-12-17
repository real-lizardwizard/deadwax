"""
The Mac visualizers' Spectrograph, V3b (notes/ios.md "Mac visualizers, V3b: the Metal host and the Spectrograph (16
Dec)"). What no Swift test can reach - the App's Metal host - read here as the sources hold it:

  - way A (ruled): the shader is Core's string, compiled at run time with `makeLibrary(source:options:)`, off the main
    thread - no .metal file, no default library, nothing installed;
  - the span's cap (ruled) rests on two limits held in code: 8 columns a frame (Core's feed, SpectrographTests) and
    three frames in flight (the host's semaphore, waited on before any column is written, signalled as a frame is done);
  - the cover's key 3, and the Spectrograph shown from the cover alone (so Mac only);
  - Debug says the GPU's time a frame;
  - the prototype's columns and ramps are in the fixture;
  - (the review round) the host lives as long as the cover, made as it opens, so a return to key 3 finds the picture as it
    was and the compile starts with the cover; a view taken off is stopped, its delegate dropped; the shader's tests say
    when they skip, on GitHub's runner alone.
"""

import json
import subprocess
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
PAGE = APP / "You" / "SpectrographPage.swift"
COVER = APP / "You" / "VisualizerCover.swift"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"
FIXTURE = IOS / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "visualizer" / "visualizer-vectors.json"


def _words(path: Path) -> str:
    return " ".join(path.read_text(encoding="utf-8").split())


def _tracked() -> list[str]:
    return subprocess.run(["git", "ls-files", "ios"], cwd=REPO, capture_output=True, text=True, check=True).stdout.split()


def test_the_shader_is_cores_compiled_at_run_time_off_the_main_thread():
    tracked = _tracked()
    assert tracked and not [name for name in tracked if name.endswith(".metal")]
    # the App's and Core's own sources: DeadwaxAudioTests compiles Core's string too, on purpose
    sources = {name: (REPO / name).read_text(encoding="utf-8") for name in tracked
               if name.endswith(".swift") and (REPO / name).is_file() and "/Tests/" not in name}
    #? (V3c) and the Mandala's host's (tests/test_ios_mandala.py): both compile Core's strings the same way
    assert [name for name, text in sources.items() if ".makeLibrary(" in text] == ["ios/App/You/FeedbackHost.swift",
                                                                                   "ios/App/You/SpectrographPage.swift"]
    assert not [name for name, text in sources.items() if "makeDefaultLibrary" in text]
    page = _words(PAGE)
    assert page.count(".makeLibrary(") == 1
    assert "nonisolated static func compile(_ device: MTLDevice) -> MTLRenderPipelineState? {" in page
    assert "library = try? device.makeLibrary(source: VisualShaders.spectrograph, options: nil)" in page
    assert page.count("compile(device)") == 1
    assert "Task.detached(priority: .userInitiated) { let made = Self.compile(device) await MainActor.run { self.pipeline = made } }" in page
    assert "public static let spectrograph = \"\"\"" in (CORE / "VisualShaders.swift").read_text(encoding="utf-8")


def test_three_frames_in_flight_and_eight_columns_a_frame():
    page = _words(PAGE)
    assert "inFlight = DispatchSemaphore(value: 3)" in page
    draw = page[page.index("func draw(in view: MTKView) {"):page.index("final class GPUFrameTimes")]
    # waited on before a column is written, signalled by each frame's completion (every frame is committed)
    assert draw.index("inFlight.wait()") < draw.index("picture.replace(")
    assert draw.count("inFlight.wait()") == 1 and draw.count("commands.commit()") == 1 and "return" not in draw[draw.index("inFlight.wait()"):]
    assert "commands.addCompletedHandler { [inFlight, drew] (done: MTLCommandBuffer) -> Void in" in draw
    assert "inFlight.signal() }" in draw
    # the frame's own columns, as Core's feed added them - 8 at most there
    assert "for k in 0..<c.added {" in draw
    core = _words(CORE / "SpectrographColumn.swift")
    assert "public static let width = 2_048, height = 512, most = 8, speed = 90.0" in core
    assert "(added, due) = (Int(Swift.min(Double(Self.most), whole)), due - whole)" in core
    assert "public static let widest = 2_016.0" in core
    assert "Swift.min(Self.widest, points) / Double(Self.width)" in core


def test_the_spectrograph_is_the_covers_key_3_and_the_macs_alone():
    cover = _words(COVER)
    #? (V3c) the Mandala's key 4 after it (tests/test_ios_mandala.py)
    #? (V3d) and the Burst's key 5 (tests/test_ios_burst.py)
    assert 'ForEach(Array(["Spectrum", "Wave", "Spectrograph", "Mandala", "Burst"].enumerated()), id: \\.offset)' in cover
    assert "if tab == 2, let metal { SpectrographPage(drawn: drawn, host: metal, tap: { player.visualTap })" in cover
    shown = [path.relative_to(APP).as_posix() for path in APP.rglob("*.swift") if "SpectrographPage(" in path.read_text(encoding="utf-8")]
    assert shown == ["You/VisualizerCover.swift"]
    # its frame is the host's, a display's refresh each: one read a frame there too, through the cover's frame()
    assert _words(PAGE).count("drawn.frame(at: Date(), tap: tap(), shown: .spectrograph)") == 1


def test_debug_says_the_gpus_time_a_frame():
    section = _words(APP / "You" / "VisualizerDebugSection.swift")
    assert "HoldoutFact(\"Spectrograph's GPU a frame\", gpu)" in section
    assert "if tick % 10 == 0 { (status, gpu) = (player.visualStatus(), GPUFrameTimes.shared.words) }" in section
    assert "if drew { GPUFrameTimes.shared.add(done.gpuEndTime - done.gpuStartTime) }" in _words(PAGE)


def test_the_spectrographs_vectors_are_in_the_fixture():
    made = json.loads(FIXTURE.read_text(encoding="utf-8"))
    assert [(run["rate"], run["long"], run["scale"], run["fps"]) for run in made["spectrograph"]] == [
        (48000, 8192, "log", 60), (48000, 8192, "linear", 60), (44100, 8192, "log", 144), (192000, 32768, "log", 60),
        (192000, 32768, "linear", 144)]
    assert all(len(run["frames"]) == 90 for run in made["spectrograph"])
    assert [row["name"] for row in made["ramps"]] == ["magma", "purple", "ice", "grey"] + ["cover"] * 6
    for piece in ("SP_W", "RAMPS", "ramp", "buildRows", "feedSpec", "fTop, freqAt and placeOf"):
        assert piece in made["made_from"]["pieces"]
    assert made["made_from"]["deadwax-plans/visualizers/index.html"] == "d482bd5cce96617d50c35dda0d6545064e91e2f6cbf01f6200188e7a3a1ce1e2"


def test_the_host_lives_as_long_as_the_cover_and_a_view_taken_off_stops():
    """(V3b's review, 3) The host is the cover's, made as it opens - outside `if tab == 2` - so a return to key 3 finds the
    picture as it was left and the shader compiles as the cover opens; each VisualMetal is handed it and makes
    none of its own; a view taken off on a tab switch is paused and its delegate dropped, so it never draws or reads the
    tap again."""
    cover = _words(COVER)
    assert "@State private var metal: SpectrographHost?" in cover
    made = "if metal == nil { metal = SpectrographHost(drawn: drawn, tap: { player.visualTap }) }"
    assert cover.count("SpectrographHost(") == 1 and made in cover
    assert cover.index(made) > cover.index(".onAppear {") and cover.index(made) > cover.index("if tab == 2")
    keys = cover[cover.index("if tab == 2"):cover.index(".background(VisualDrawn.ground)")]
    assert "SpectrographHost(" not in keys
    page = _words(PAGE)
    #? (V3c) the view is generic over its host - the Spectrograph's or the Mandala's - so it hands back and stops either
    assert "func makeCoordinator() -> Host { host }" in page and page.count("SpectrographHost(") == 0
    assert "static func dismantleUIView(_ view: MTKView, coordinator: Host) { view.isPaused = true view.delegate = nil }" in page
    assert "struct VisualMetal<Host: VisualMetalHost>: UIViewRepresentable { let host: Host" in page


def test_the_shaders_tests_say_when_they_skip():
    """(V3b's review, 5) Both shader tests skip only on GitHub's runner, and say so; anywhere else no device fails."""
    tests = _words(IOS / "DeadwaxKit" / "Tests" / "DeadwaxAudioTests" / "SpectrographShaderTests.swift")
    assert ('static func skipped(_ test: String) { #expect(ProcessInfo.processInfo.environment["GITHUB_ACTIONS"] == "true", '
            '"no Metal device on this Mac") print("\\(test): skipped, for want of a Metal device on GitHub\'s runner") }') in tests
    assert tests.count("guard let device else { return Self.skipped(") == 2 and tests.count("guard let device else") == 2
