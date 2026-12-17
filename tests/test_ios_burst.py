"""The Mac visualizers' Burst, V3d (notes/ios.md "Mac visualizers, V3d: the Burst (16 Dec)"): the approved prototype's
Burst (index.html:755-866) on the Mandala's host. Its Core: the motion (BurstMotion), its own line (VisualFrame's `line`,
WaveRows as index's burstAudio), the shaders in Core's one string, and the prototype's vectors in the fixture."""

import json
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"
FIXTURE = IOS / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "visualizer" / "visualizer-vectors.json"


def _words(path: Path) -> str:
    return " ".join(path.read_text(encoding="utf-8").split())


def test_the_bursts_shaders_are_in_cores_one_string():
    """The Burst's feed and show beside the Mandala's, compiled from the same string: each reads the line from the rows at
    index 1 (the show too, ruled: the line drawn sharp at the screen's size over its trail), a row 512 long, its span
    from each pass's own `res` (ruled: index's from the screen's, the same within 0.2%), no atan2 and no smoothstep."""
    shaders = _words(CORE / "VisualShaders.swift")
    burst = shaders[shaders.index("struct Go {"):]
    for name in ("burstFeed", "burstShow"):
        head = burst[burst.index(f"fragment float4 {name}("):]
        assert head.index("constant uchar *sound [[buffer(1)]]) {") < head.index("}")
    assert "return row(sound, 0, 0.02 + 0.96 * clamp(x / span * 0.5 + 0.5, 0.0, 1.0), 512) * 2.0 - 1.0;" in burst
    assert burst.count("length(u.res) / m") == 2 and "span" not in burst[burst.index("struct BurstFeed"):burst.index("float waveAt(")]
    assert "atan2(" not in burst and "smoothstep(" not in shaders and shaders.count("atan2(") == 1
    assert "struct BurstFeed { float2 res; Go g; float decay, band; };" in burst
    assert "struct BurstShow { float4 p0, p1, p2; float2 res; Go g; float thin; };" in burst


def test_the_burst_keeps_its_own_line():
    """(Ruled) Its own rows, apart from the Mandala's, so a switch between keys 4 and 5 while paused draws each from its
    own sound: index's burstAudio, 512 points of 2 frames over the peak + 0.05, no rings; made at a new rate and taken
    with each new sound only while the Burst is shown; its motion stepped with `moving`, so a pause holds it."""
    frame = _words(CORE / "VisualFrame.swift")
    assert "rows: WaveRows?, line: WaveRows?" in frame and "burst = BurstMotion()" in frame
    assert ("} else if shown == .burst, fresh, lineRate != w.rate { // (V3d) its own: index's burstAudio, 512 of 2 frames, over "
            "the peak + 0.05 (line, lineRate) = (WaveRows(rate: w.rate, points: 512, per: 2, floor: 0.05, rings: false), w.rate) }") in frame
    assert ("} else if shown == .burst { // (V3d) the same, its line alone if fresh, let heard { line?.take(heard) } "
            "burst.step(reader.last, dt: moving) }") in frame
    assert frame.count("line?.take(") == 1 and frame.count("rows?.take(") == 1


def test_the_bursts_motion_is_draw_bursts():
    """Index's clock: a remake every 1/60 s, four a frame at most and the rest dropped; a frame of 0 s moves nothing, so
    the show stands; the cover's colour three ways (index's p0, p1, p2)."""
    motion = _words(CORE / "BurstMotion.swift")
    assert "public static let step = 1.0 / 60" in motion
    assert "remakes = 0 guard dt > 0 else { return }" in motion
    assert "while acc >= Self.step { acc -= Self.step if remakes == 4 { acc = 0; break }" in motion
    assert "let base = CoverColours.mix(hue, colours) / 255" in motion
    assert "SIMD4(SIMD3<Float>(base * 0.10), 1), SIMD4(SIMD3<Float>(base), 1)" in motion and "base + (1 - base) * 0.85" in motion


def test_the_bursts_vectors_are_in_the_fixture():
    made = json.loads(FIXTURE.read_text(encoding="utf-8"))
    frames = made["burst"]["frames"]
    assert len(frames) == len(made["mandala"]["frames"]) and all(frame[-1][0] == 1 for frame in frames)
    assert max(len(frame) for frame in frames) == 5 and sum(len(frame) == 1 for frame in frames) >= 30   # four remakes; a pause
    for piece in ("drawBurst", "burstAudio", "burstBuffers", "the Burst's state", "palRGB", "coverMix"):
        assert piece in made["made_from"]["pieces"]
    exporter = _words(IOS / "scripts" / "export-visualizer-vectors.cjs")
    assert "if (input.dt) Object.assign(F, input.F)" in exporter
