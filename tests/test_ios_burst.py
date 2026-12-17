"""The Mac visualizers' Burst, V3d (notes/ios.md "Mac visualizers, V3d: the Burst (16 Dec)"): the approved prototype's
Burst (index.html:755-866) on the Mandala's host, FeedbackHost. Its Core: the motion (BurstMotion), its own line
(VisualFrame's `line`, WaveRows as index's burstAudio), the shaders in Core's one string, and the prototype's vectors in
the fixture. Its App: key 5, the host's own picture cap and sound, the pair bound (tests/test_ios_mandala.py), the bar's
fit at the smallest window, and Debug's row."""

import json
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
HOST = APP / "You" / "FeedbackHost.swift"
COVER = APP / "You" / "VisualizerCover.swift"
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
    #? (the review, ruled) a row's frames a point at least 1 - under 22.05 kHz the scale is 0.25, and 3 or 2 of them made
    #? 0, every byte a 0/0 (BurstTests.theWindowHoldsEveryRow at 8 and 16 kHz)
    assert "Swift.max(1, Int(Double(per) * scale))" in _words(CORE / "WaveRows.swift")


def test_the_bursts_motion_is_draw_bursts():
    """Index's clock: a remake every 1/60 s, four a frame at most and the rest dropped; a frame of 0 s moves nothing but
    the colours (the review, ruled: index works out `base` every frame, index.html:860), so the flight stands; the
    cover's colour three ways (index's p0, p1, p2)."""
    motion = _words(CORE / "BurstMotion.swift")
    assert "public static let step = 1.0 / 60" in motion
    #? (the review, ruled) the colours in a `defer` before the guard, so a pause's frame takes them too
    assert "remakes = 0 defer { // (the review, ruled) every frame, a pause's too" in motion
    assert motion.index("defer {") < motion.index("guard dt > 0 else { return }") < motion.index("show.go = flight(acc, r)")
    assert "while acc >= Self.step { acc -= Self.step if remakes == 4 { acc = 0; break }" in motion
    #? (V4b) in its Colour: palRGB's, Cover's the cover's mix over 255 as before (tests/test_ios_visual_options.py)
    assert "let base = CoverColours.palRGB(hue, paint, colours)" in motion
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


def test_the_burst_is_the_covers_key_5_on_the_feedback_host():
    """Key 5: the Burst's own FeedbackHost, made once as the cover opens and kept while it is open (a return to 5 finds
    the picture as it was left), its view capped at 2,880 as the Mandala's."""
    cover = _words(COVER)
    assert "@State private var mandala: FeedbackHost? @State private var burst: FeedbackHost?" in cover
    assert "} else if tab == 4, let burst { VisualMetal(host: burst, tap: { player.visualTap }, longest: FeedbackHost.longest)" in cover
    made = "if burst == nil { burst = FeedbackHost(drawn: drawn, tap: { player.visualTap }, kind: .burst) }"
    assert cover.count(made) == 1 and cover.index(made) > cover.index(".onAppear {")


def test_the_host_draws_the_bursts_own():
    """The host by its `kind`: the frame read for it, its picture capped at its own size (ruled: the Burst's 1,024, the
    Mandala's 2,048), its own rows (the Burst's `line`), handed to the remakes and (ruled) to the show, where the Burst's
    line is drawn; `quiet`, the middle until a window brings sound, 512 bytes as either's rows."""
    host = _words(HOST)
    draw = host[host.index("func draw(in view: MTKView) {"):]
    assert "drawn.frame(at: Date(), tap: tap(), shown: kind)" in draw
    assert "k = min(1, (burst ? 1_024 : 2_048) / max(w, h, 1))" in draw
    assert "rows = burst ? drawn.feeds.line : drawn.feeds.rows" in draw
    sound = "if let rows { encoder.setFragmentBytes(rows.bytes.baseAddress!, length: rows.bytes.count, index: 1) } else { encoder.setFragmentBytes(quiet, length: quiet.count, index: 1) }"
    show = draw[draw.index("if let shown, let pass = view.currentRenderPassDescriptor"):draw.index("commands.present(drawable)")]
    assert draw.count(sound) == 2 and show.count(sound) == 1
    assert "private let quiet = [UInt8](repeating: 128, count: 512)" in host
    assert "let drawn: VisualDrawn, device: MTLDevice?, kind: VisualFrame.Shown" in host


def test_the_bar_fits_the_smallest_window():
    """(Ruled) Five names, Beat offset's stepper, its readout and Done on one line at Window.smallest (880 wide), Done in
    reach: the names and Done at their own width (never cut), the beat's controls in a ViewThatFits - the stepper and
    the readout first, the stepper alone where they don't fit - so where the bar is short the readout goes, never Done
    or a name. Measured in a macOS SwiftUI probe with the app's faces (notes): at 880 with the body at 17 pt the readout
    goes, at 1,000 it is back; at 13 pt all of it fits at 880. (V4a) The names a joined strip, fixed at its own width as
    a whole, Done in the app's style at its own; the beat's controls Debug's alone (tests/test_ios_visualizer_button.py)."""
    cover = _words(COVER)
    bar = cover[cover.index("ForEach(Array([\"Spectrum\""):cover.index('Button("Done") {')]
    assert 'Button(name) { tab = i }.pressedBy(Character("\\(i + 1)"), keys).zIndex(tab == i ? 1 : 0)' in bar
    assert "} }.fixedSize() Spacer() if debug && tab >= 3 {" in bar
    assert ".buttonStyle(DWButtonStyle()).fixedSize()" in cover[cover.index('Button("Done") {'):]
    fits = bar[bar.index("ViewThatFits(in: .horizontal) {"):]
    both, alone = fits.index("HStack(alignment: .firstTextBaseline) { // the readout on the stepper's words' baseline beat Text(heard)"), fits.index("} beat }")
    assert both < alone and fits.count("Text(heard)") == 1 and "layoutPriority" not in bar
    assert "public static let smallestWidth: Double = 880" in _words(CORE / "MacFrame.swift")


def test_debug_says_the_bursts_gpu_time():
    section = _words(APP / "You" / "VisualizerDebugSection.swift")
    assert "HoldoutFact(\"Burst's GPU a frame\", burstGPU)" in section
    assert "@State private var burstGPU = GPUFrameTimes.burst.words" in section
