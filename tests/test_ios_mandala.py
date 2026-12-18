"""
The Mac visualizers' Mandala, V3c (notes/ios.md "Mac visualizers, V3c: the Mandala (16 Dec)"). What no Swift test can
reach - the App's feedback host and the cover's Beat Offset - read here as the sources hold them:

  - the shaders are Core's string, compiled at run time off the main thread, as the Spectrograph's (way A);
  - the host is the cover's, made as it opens: two pictures, each remade from the other, the show every frame; three
    frames in flight; the sound's rows handed as bytes;
  - a new size keeps the picture: a new pair, the one shown kept until a remake reads it in - black only the first time;
  - the Mandala is the cover's key 4;
  - Beat Offset: one number added where the cover's loop sets `feeds.latency`, at once on a press, 0 at each start; its
    stepper on the bars of keys 4 and 5 alone (V3d: the Burst's too), the latency and the hold beside it, refreshed on
    the 0.25 s loop; V4's condition written in the notes;
  - the cover's reader starts again with each song, as Debug's;
  - Debug says the Mandala's GPU time a frame; its shader tests say when they skip;
  - the prototype's Mandala is in the fixture.
"""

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


def _draw() -> str:
    host = _words(HOST)
    return host[host.index("func draw(in view: MTKView) {"):]


def test_the_shaders_are_cores_compiled_at_run_time_off_the_main_thread():
    host = _words(HOST)
    assert host.count(".makeLibrary(") == 1
    assert "library = try? device.makeLibrary(source: VisualShaders.feedback, options: nil)" in host
    #? (V3d) the host compiles either drawing's two (FeedbackHost, by `kind`); its GPU times its own
    assert ("nonisolated static func compile(_ device: MTLDevice, burst: Bool, _ times: GPUFrameTimes) -> "
            "(MTLRenderPipelineState?, MTLRenderPipelineState?) {") in host
    assert ("Task.detached(priority: .userInitiated) { [times] in let made = Self.compile(device, burst: kind == .burst, times) "
            "await MainActor.run { (self.feed, self.show) = made } }") in host
    assert 'pipeline(burst ? "burstFeed" : "mandalaFeed", .rgba8Unorm), show = pipeline(burst ? "burstShow" : "mandalaShow", .bgra8Unorm)' in host
    assert "public static let feedback = \"\"\"" in (CORE / "VisualShaders.swift").read_text(encoding="utf-8")
    # (the review round) a row's two reads from one clamped index; the angle 0 at exactly (0, 0), atan2 nowhere else
    shaders = _words(CORE / "VisualShaders.swift")
    # (V3d) the row any length `n` - the Mandala's 256, the Burst's 512 - both texels clamped to n - 1
    assert ("float x = clamp(u * float(n) - 0.5, 0.0, float(n - 1)), i = floor(x); int j = clamp(int(i), 0, n - 1); "
            "return mix(float(sound[at + j]), float(sound[at + min(j + 1, n - 1)]), x - i) / 255.0;") in shaders
    assert "row(sound, 0, 0.02 + x * 0.36, 256) * 2.0 - 1.0, sp = row(sound, 256, x, 256);" in shaders
    assert "float angle(float2 p) { return p.x == 0.0 && p.y == 0.0 ? 0.0 : atan2(p.y, p.x); }" in shaders
    assert shaders.count("atan2(") == 1 and shaders.count("angle(p)") == 3


def test_each_remake_reads_the_last_picture_and_the_show_draws_every_frame():
    draw = _draw()
    #? (V3d) the frame read for the host's own drawing, the Mandala or the Burst, and its remakes counted
    assert draw.count("drawn.frame(at: Date(), tap: tap(), shown: kind)") == 1 and "let remakes = burst ? b.remakes : m.remakes" in draw
    assert "for i in 0..<remakes where pair.count == 2 { // each read from the last into the other of the pair" in draw
    assert "let into = pair[shown === pair[0] ? 1 : 0]" in draw
    assert "encoder.setFragmentTexture(shown, index: 0)" in draw and draw.count("shown = into") == 1
    # the uniforms and the sound's rows handed as bytes (ruled: setFragmentBytes, the rows read in the shader)
    #? (V3d) either drawing's uniforms through one helper, all their bytes (each struct its shader's size, padding made
    #? real - MandalaTests and BurstTests hold the sizes); the rows to the show too (ruled: the Burst's line drawn there)
    assert "if burst { uniforms(encoder, b.feeds[i], \\.res, res) } else { uniforms(encoder, m.feeds[i], \\.res, res) }" in draw
    assert "if burst { uniforms(encoder, b.show, \\.res, res) } else { uniforms(encoder, m.show, \\.res, res) }" in draw
    assert ("var u = made u[keyPath: res] = at withUnsafeBytes(of: u) { (bytes: UnsafeRawBufferPointer) -> Void in "
            "encoder.setFragmentBytes(bytes.baseAddress!, length: bytes.count, index: 0) }") in draw
    assert draw.count("encoder.setFragmentBytes(rows.bytes.baseAddress!, length: rows.bytes.count, index: 1)") == 2
    # three frames in flight, waited before anything is encoded, every frame committed
    assert "inFlight = DispatchSemaphore(value: 3)" in _words(HOST)
    assert draw.count("inFlight.wait()") == 1 and draw.count("commands.commit()") == 1 and "return" not in draw[draw.index("inFlight.wait()"):]
    #? (V3d) the drawing's own times: GPUFrameTimes.mandala or .burst, chosen at init
    assert "if drew { times.add(done.gpuEndTime - done.gpuStartTime) } inFlight.signal() }" in draw
    assert "times = kind == .burst ? GPUFrameTimes.burst : GPUFrameTimes.mandala" in _words(HOST)


def test_a_new_size_keeps_the_picture():
    """(Ruled) index makes both pictures afresh and black at any new size. Here (App Design's rules for the resize):
    1. the new pair is made in a REMAKE after the size changed, never in the show pass - and (V3d, ruled) no sooner than
       `pairEvery` after the last, the first at once: a window's drag makes about 20 pairs a second, not one a frame
       (the Mandala's 1/20 s clock gave that free; the Burst's 1/60 s would make one a frame, each another resample of
       the picture), and a resize during a pause makes none. (The review, ruled) `pairEvery` is 0.046 s, 0.05 less 4 ms:
       frames land just either side of 0.05 s by uptime, so about half of 60 Hz's 3-frame gaps were refused (83 pairs in
       5 s of drag where 100 were meant); at 144 Hz seven frames are 48.6 ms, so "about", never "at most";
    2. that remake reads the old picture, whatever its size, into the new pair, and the old pair is let go;
    3. until then the show draws the old picture at the window's new size, stretched if the shape changed;
    4. at the same size no texture is made: the one place a pair is made, behind its size test, pinned.
    And (the review round) none under 16 a side; the two made into a local and kept only when both exist - `pair` and
    `size` set together, else the old pair stays whole at its own size and the next remake tries again; and a remake's
    `res` the pair's own size, never this frame's (which can differ while the old pair is kept).
    Black only the first time, before there is any picture - the clear stored (a pass's default is to drop it)."""
    host, draw = _words(HOST), _draw()
    assert host.count("makeTexture(") == 2 and host.count("texture2DDescriptor(") == 1
    #? (V3d) the remakes either drawing's, and the pair bound (ruled): 0.05 s since the last made, the first at once
    resize = draw[draw.index("if remakes > 0, size != (bw, bh), min(bw, bh) >= 16, now - madeAt >= Self.pairEvery {"):
                  draw.index("for i in 0..<remakes where pair.count == 2 {")]
    #? (the review, ruled) 0.046 s, 0.05 less the 4 ms frames land either side of it by; the test as it was
    assert "static let pairEvery = 0.046 //" in host and "madeAt = -Double.infinity" in host
    assert "let now = ProcessInfo.processInfo.systemUptime, burst = kind == .burst" in draw
    assert "let two = [device.makeTexture(descriptor: made), device.makeTexture(descriptor: made)].compactMap { $0 }" in resize
    assert "if two.count == 2 { (pair, size, madeAt) = (two, (bw, bh), now) }" in resize
    assert host.count("(pair, size, madeAt) =") == 1 and "pair = " not in host and host.count("size = (") == 1   # the last, its declaration
    assert host.count("madeAt") == 4   # declared, tested, set, and named in pairEvery's comment
    assert "res = SIMD2(Float(size.0), Float(size.1)) // the pair's own size" in draw and "Float(bw)" not in draw
    #? (the review, ruled) and the show's `res` the drawable's own size, never the pair's: a switch to `size` fails here
    show = draw[draw.index("if let shown, let pass = view.currentRenderPassDescriptor"):draw.index("commands.present(drawable)")]
    assert "let res = SIMD2(Float(w), Float(h))" in show and "size." not in show and "Float(size" not in show
    assert "loadAction) = (pair[0], .clear)" in resize and "alpha: 1), .store)" in resize
    assert draw.index("let (m, b) = (drawn.feeds.mandala, drawn.feeds.burst)") < draw.index("if remakes > 0, size != (bw, bh)")
    # the first remake reads whatever is shown - the old size's picture too - into the pair; the show reads only `shown`
    assert "let into = pair[shown === pair[0] ? 1 : 0]" in draw and draw.count("pair[") == 4
    assert resize.count(", .clear)") == 1 and resize.index("if shown == nil, pair.count == 2 {") < resize.index(", .clear)")
    assert "shown = nil" not in host and "(remake.colorAttachments[0].loadAction, remake.colorAttachments[0].storeAction) = (.dontCare, .store)" in host
    #? (V3d, ruled) capped at each drawing's own size, as index's: the Mandala's 2,048 a side, the Burst's 1,024
    assert "k = min(1, (burst ? 1_024 : 2_048) / max(w, h, 1))" in draw
    assert "let (bw, bh) = (max(2, Int((w * k).rounded())), max(2, Int((h * k).rounded())))" in draw


def test_the_shows_drawable_is_capped_at_2880_in_one_place():
    """(Ruled) A scaled display mode's backing (3,840 x 2,486 on this Mac's 2,880 x 1,864 panel) made the show draw 9.5
    Mpx for 5.4 on the screen, and the GPU passed 8 ms. The feedback drawings' views alone - the Mandala's and (V3d) the
    Burst's, keys 4 and 5 - are capped at 2,880 pixels on their longer side - both sides by the one factor, a smaller
    drawable untouched - set where the view's size or the display's scale changes, never a frame. The other drawings'
    views keep MTKView's own sizing, so a switch of keys leaves each its own."""
    page = _words(APP / "You" / "SpectrographPage.swift")
    assert "static let longest: CGFloat = 2_880" in _words(HOST) and "drawableSize =" not in _words(HOST)
    capped = page[page.index("final class CappedMetalView: MTKView {"):]
    assert "autoResizeDrawable = longest == nil guard longest != nil else { return }" in capped
    assert "registerForTraitChanges([UITraitDisplayScale.self]) { (view: CappedMetalView, _: UITraitCollection) in view.setNeedsLayout() }" in capped
    assert "override func layoutSubviews() { super.layoutSubviews() guard let longest else { return }" in capped
    assert "let (w, h) = (bounds.width * traitCollection.displayScale, bounds.height * traitCollection.displayScale)" in capped
    assert "k = min(1, longest / max(w, h, 1))" in capped and "if size != drawableSize { drawableSize = size }" in capped
    assert "let size = CGSize(width: max(1, (w * k).rounded()), height: max(1, (h * k).rounded()))" in capped
    assert "let view = CappedMetalView(frame: .zero, device: context.coordinator.device) view.longest = longest" in page
    sources = {path.relative_to(APP).as_posix(): _words(path) for path in APP.rglob("*.swift")}
    assert [name for name, text in sources.items() if "drawableSize =" in text or "autoResizeDrawable" in text] == ["You/SpectrographPage.swift"]
    #? (V3d) the Burst's view capped the same, in the same file
    assert [name for name, text in sources.items() if "longest: FeedbackHost.longest" in text] == ["You/VisualizerCover.swift"]
    assert _words(COVER).count("longest: FeedbackHost.longest") == 2
    assert "VisualMetal(host: host, tap: tap) //" in page   # the Spectrograph's: uncapped
    # the made worst frame is timed at the cap's own size, as the app draws it
    tests = _words(IOS / "DeadwaxKit" / "Tests" / "DeadwaxAudioTests" / "MandalaShaderTests.swift")
    assert "let target = try Self.picture(device, 2_880, 1_864)" in tests


def test_the_mandala_is_the_covers_key_4_and_its_host_the_covers():
    cover = _words(COVER)
    #? (V3d) the Burst's key 5 after it, and each host made for its own drawing (tests/test_ios_burst.py)
    assert 'ForEach(Array(["Spectrum", "Wave", "Spectrograph", "Mandala", "Burst"].enumerated()), id: \\.offset)' in cover
    assert "} else if tab == 3, let mandala { VisualMetal(host: mandala, tap: { player.visualTap }, longest: FeedbackHost.longest)" in cover
    made = "if mandala == nil { mandala = FeedbackHost(drawn: drawn, tap: { player.visualTap }, kind: .mandala) }"
    assert cover.count("FeedbackHost(") == 2 and cover.index(made) > cover.index(".onAppear {")
    shown = [path.relative_to(APP).as_posix() for path in APP.rglob("*.swift") if "FeedbackHost(" in path.read_text(encoding="utf-8")]
    assert shown == ["You/VisualizerCover.swift"]


def test_beat_offset_is_one_number_added_in_one_place():
    """(Ruled) Added to the latency HeardPlace is given - every drawing's - where the cover's loop sets it, and again at
    once on a press, which refreshes the readout too (`place()`, whole); 0 at each start (VisualAsks lives as long as the
    app)."""
    cover = _words(COVER)
    assert "var offset = 0" in cover and cover.count("drawn.feeds.latency =") == 1
    place = cover[cover.index("private func place() {"):cover.index("/// The song's cover drawn at 64 x 64")]
    assert ("let out = AudioSessionController.latency() - AudioSessionController.ioBuffer() "
            "drawn.feeds.latency = out + Double(asks.offset) / 1_000") in place
    assert cover.count("place()") == 3   # its own, the 0.25 s loop's and the press's
    #? (V4c) the loop's look() after place(): the words and the bars, on the same 0.25 s
    assert "asks.apply(player.visualTap, active: phase == .active) place() look() try? await Task.sleep(for: .seconds(0.25))" in cover
    assert ".onChange(of: asks.offset) { place() }" in cover


def test_the_stepper_and_the_readout_are_on_key_4s_bar():
    cover = _words(COVER)
    # (the review round) the whole block, to its closing brace and Done after it
    #? (V3d) on keys 4 and 5, the stepper its own `beat`, the readout first to go where the bar is short (ruled; its
    #? fit pinned in tests/test_ios_burst.py)
    #? (V4a) and in Debug's alone: the frame's has none (tests/test_ios_visualizer_button.py) - (V4b) nor Options, the
    #? frame's alone, between the block and Done (tests/test_ios_visual_options.py)
    assert ("Spacer() if debug && tab >= 3 { // (V3c) on the beat's tabs alone (V3d: 4 and 5) - (V4a) and in Debug's alone "
            "ViewThatFits(in: .horizontal) { // (V3d, ruled) where the bar is short the readout goes first, "
            "never Done or a name HStack(alignment: .firstTextBaseline) { // the readout on the stepper's words' baseline beat "
            'Text(heard).font(Typeface.readout(.caption)) } beat } } if !debug { // (V4b) no key, no menu item '
            'Button("Options")') in cover
    assert ('private var beat: some View { Stepper("Beat offset \\(asks.offset) ms", value: $asks.offset, in: -120...120, step: 10)'
            ".fixedSize() }") in cover
    assert cover.count('heard = "Latency') == 1 and cover.count("heard = ") == 2   # and its ""
    place = cover[cover.index("private func place() {"):]
    assert ('heard = "Latency \\(Int((out * 1_000).rounded())) ms \\u{00B7} Held \\(Int((drawn.feeds.held * 1_000).rounded())) ms"'
            in place)
    assert "public private(set) var held = 0.0" in _words(CORE / "VisualFrame.swift")
    assert "Double(place.hold) / w.rate" in _words(CORE / "VisualFrame.swift")
    notes = _words(REPO / "notes" / "ios.md")
    assert "V4 takes Beat Offset's stepper off the bar before the cover opens anywhere but Debug" in notes


def test_the_covers_reader_starts_again_with_each_song():
    cover = _words(COVER)
    assert ".onChange(of: player.engineState.key) { drawn.feeds.reader.reset() }" in cover
    #? (V3d) the Burst's colours too, the cover's three (Cover, index's default)
    assert "colours = CoverColours.purple { didSet { (feeds.mandala.colours, feeds.burst.colours) = (colours, colours) } }" in cover


def test_debug_says_the_mandalas_gpu_time():
    section = _words(APP / "You" / "VisualizerDebugSection.swift")
    assert "HoldoutFact(\"Mandala's GPU a frame\", mandalaGPU)" in section
    #? (V3d) read with the Burst's, its own row (tests/test_ios_burst.py)
    assert "if tick % 10 == 0 { (mandalaGPU, burstGPU) = (GPUFrameTimes.mandala.words, GPUFrameTimes.burst.words) }" in section
    assert "static let shared = GPUFrameTimes(), mandala = GPUFrameTimes(), burst = GPUFrameTimes()" in _words(APP / "You" / "SpectrographPage.swift")


def test_the_mandalas_shader_tests_say_when_they_skip():
    tests = _words(IOS / "DeadwaxKit" / "Tests" / "DeadwaxAudioTests" / "MandalaShaderTests.swift")
    assert tests.count("guard let device else { return SpectrographShaderTests.skipped(") == 4   # (the review round) the middle's too
    assert tests.count("guard let device, let queue else { return SpectrographShaderTests.skipped(") == 1
    assert tests.count("guard let device") == 5


def test_the_mandalas_vectors_are_in_the_fixture():
    made = json.loads(FIXTURE.read_text(encoding="utf-8"))
    frames = made["mandala"]["frames"]
    assert len(frames) > 1_500 and all(frame[-1][0] == 1 for frame in frames)
    assert max(len(frame) for frame in frames) == 4 and made["mandala"]["cover"] == [[192, 132, 252], [244, 114, 182], [125, 211, 252]]
    for piece in ("FORMS", "drawMand", "mandAudio", "mandBuffers", "palRGB", "coverMix", "the Mandala's state"):
        assert piece in made["made_from"]["pieces"]
