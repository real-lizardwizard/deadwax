"""The Mac visualizer's options, V4b (notes/ios.md "Mac visualizers, V4b: the options (17 Dec)"): the prototype's own
options for each of the five drawings, in a row under the frame's strip from an Options button left of Done, Reset at its
right. Held here: one kept value under one key, written as each changes but never while a slider is held; each option
read in one place, never copied; the row and its button the frame's alone, with no key or menu item, Escape as it was;
its controls the look's and their widths as ruled; Debug's drawing with them and losing its Left and Right switch; the
Spectrograph's ramp a new texture at each change; the Wave's one colour; the exporter's options section beside the
vectors it already made, which are as they were; no diff in DeadwaxAudio; nothing on the iPhone; and the docs' checks.
Core's VisualOptionsTests hold the sums and the pictures against the prototype."""

import hashlib
import importlib.util
import json
import math
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"
AUDIO = IOS / "DeadwaxKit" / "Sources" / "DeadwaxAudio"
COVER = APP / "You" / "VisualizerCover.swift"
ROW = APP / "You" / "VisualizerOptionsRow.swift"
PAGE = APP / "You" / "SpectrographPage.swift"
OPTIONS = CORE / "VisualOptions.swift"
EXPORTER = IOS / "scripts" / "export-visualizer-vectors.cjs"
FIXTURE = IOS / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "visualizer" / "visualizer-vectors.json"
APPROVED = "d482bd5cce96617d50c35dda0d6545064e91e2f6cbf01f6200188e7a3a1ce1e2"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_v4b_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


fonts = _load("ios_fonts")


def _words(path: Path) -> str:
    return " ".join(path.read_text(encoding="utf-8").split())


def _sources() -> dict[str, str]:
    return {path.relative_to(IOS).as_posix(): path.read_text(encoding="utf-8")
            for root in (APP, CORE) for path in root.rglob("*.swift")}


def test_one_kept_value_under_one_key():
    """`VisualOptions` under "macVisualizerOptions", read and written by VisualAsks alone - the drawing last shown keeps
    its own key, as V4a left it - and nothing written while a slider is held: the slider's editing marks `holding`, and
    letting go writes once."""
    options = _words(OPTIONS)
    assert 'public static let key = "macVisualizerOptions", speeds = [40, 90, 180]' in options
    users = {name: text.count("VisualOptions.key") for name, text in _sources().items() if "VisualOptions.key" in text}
    assert users == {"App/You/VisualizerCover.swift": 2}, users
    assert not [name for name, text in _sources().items() if "macVisualizerOptions" in text and name != "DeadwaxKit/Sources/DeadwaxCore/VisualOptions.swift"]
    cover = _words(COVER)
    assert ("var options = VisualOptions.read(UserDefaults.standard.data(forKey: VisualOptions.key)) { didSet { keep() } } "
            "var holding = false { didSet { keep() } }") in cover
    assert "private func keep() { if !holding { UserDefaults.standard.set(options.data, forKey: VisualOptions.key) } }" in cover
    assert 'static let kept = "macVisualizerDrawing"' in cover and cover.count("Self.kept") == 2
    row = _words(ROW)
    assert "onEditingChanged: { (held: Bool) -> Void in asks.holding = held })" in row
    #? (the fix round, ruled) a slider gone mid-drag - 1 to 5, Esc, ⌥⌘V, the visualizer closed - never hears its
    #? onEditingChanged(false): its own onDisappear lets go, and `holding`'s didSet keeps the options (VisualAsks.shared
    #? outlives the cover, so a stuck hold would keep nothing until another drag, and a quit would lose them all)
    slider = row[row.index("private func slider("):row.index("/// Colour's pop-up")]
    assert (".accessibilityLabel(name) .accessibilityValue(spoken) .onDisappear { asks.holding = false } "
            "// (the fix round) gone mid-drag (1-5, Esc, ⌥⌘V): let go, and keep") in slider
    assert row.count("asks.holding") == 2
    # the stored value's fields, each tolerant on its own (Core's eachFieldIsTolerantOnItsOwn): a range where one holds
    for take in ("take(.detail, &detail) { (8...256).contains($0) }", "take(.spectrumDecay, &spectrumDecay) { (0...100).contains($0) }",
                 "take(.waveDecay, &waveDecay) { (0...100).contains($0) }", "take(.speed, &speed) { Self.speeds.contains($0) }"):
        assert take in options, take
    assert "if let v = try? c.decodeIfPresent(T.self, forKey: key), fits(v) { field = v }" in options
    # the prototype's starting values (index.html:129)
    assert ("public var bars = false, detail = 112, spectrumDecay = 48, spectrumColour = Colour.cover, peaks = true "
            "public var waveDecay = 42, twoLines = false, waveColour = WaveColour.cover "
            "public var linear = false, ramp = SpectrographColumn.Ramp.magma, speed = 90 "
            "public var mandalaColour = Colour.cover, burstColour = Colour.cover, open = false") in options


def test_each_option_is_read_in_one_place():
    """The drawings read the one value - VisualFrame's `options`, set from VisualAsks each frame, never kept apart - each
    option at one site (the row's own controls and Reset aside): Detail, Decay's two, the Wave's Colour, Speed and the
    Mandala's and the Burst's Colour by the frame; Shape, the Spectrum's Colour and Peaks by its drawing; Lines by
    VisualAsks' `wave`; the Spectrograph's Colour by its host; Scale by the frame for the picture and by the axis, both
    from VisualAsks' value so they never disagree; the row's open by the cover's bar."""
    fields = ("bars detail spectrumDecay spectrumColour peaks waveDecay twoLines waveColour linear ramp speed mandalaColour "
              "burstColour open fall trail").split()
    reads = {}
    for name, text in _sources().items():
        if name in ("App/You/VisualizerOptionsRow.swift", "DeadwaxKit/Sources/DeadwaxCore/VisualOptions.swift"):
            continue
        for field in fields:
            if re.search(r"\b(?:o|options|feeds\.options|asks\.options|VisualAsks\.shared\.options)\." + field + r"\b", text):
                reads.setdefault(field, set()).add(name.rsplit("/", 1)[1])
    assert reads == {"bars": {"VisualizerCover.swift"}, "detail": {"VisualFrame.swift"}, "spectrumColour": {"VisualizerCover.swift"},
                     "peaks": {"VisualizerCover.swift"}, "twoLines": {"VisualizerCover.swift"}, "waveColour": {"VisualFrame.swift"},
                     "linear": {"VisualFrame.swift", "SpectrographPage.swift"}, "ramp": {"SpectrographPage.swift"},
                     "speed": {"VisualFrame.swift"}, "mandalaColour": {"VisualFrame.swift"}, "burstColour": {"VisualFrame.swift"},
                     "open": {"VisualizerCover.swift"}, "fall": {"VisualFrame.swift"}, "trail": {"VisualFrame.swift"}}, reads
    # Decay's two read as `fall` and `trail` alone, their sums in one place
    assert "public var fall: Double { 0.03 * pow(1 / 0.03, Double(spectrumDecay) / 100) }" in _words(OPTIONS)
    assert "public var trail: Double { let v = Double(waveDecay) / 100; return v * v * 1.5 }" in _words(OPTIONS)
    cover, page = _words(COVER), _words(PAGE)
    assert cover.count("VisualAsks.shared.options") == 1 and "(last, feeds.options) = (date, VisualAsks.shared.options)" in cover
    assert page.count("VisualAsks.shared.options") == 1 and "let log = !VisualAsks.shared.options.linear" in page
    assert "var wave: VisualFrame.Shown { .wave(prototypeSpan: prototypeSpan, twoLines: options.twoLines) }" in cover
    frame = _words(CORE / "VisualFrame.swift")
    assert "public var options = VisualOptions() // (V4b) the App's, set each frame" in frame
    assert "let (detail, log, o) = (options.detail, !options.linear, options)" in frame
    # the old constants stand for the defaults' pins (VisualOptionsTests' theDefaultsAreThePrototypesAndTodays), unread
    assert "Self.fall" not in frame and "Self.detail" not in frame


def test_the_row_and_its_button_are_the_frames_alone():
    """Options left of Done in the app's button, lit while the row shows, the frame's alone (Debug's bar as it was): no
    key and no menu item; Escape still Done's, closing the visualizer with the row open. The row under the strip only
    while open, the frame's alone - so drawn only on the Mac (DesktopFrame; tests/test_ios_visualizer_button.py)."""
    cover = _words(COVER)
    assert ('if !debug { // (V4b) no key, no menu item Button("Options") { asks.options.open.toggle() }'
            ".buttonStyle(DWButtonStyle(kind: asks.options.open ? .on : .normal)).fixedSize() "
            ".accessibilityAddTraits(asks.options.open ? .isSelected : []) // VoiceOver: lit while the row shows } "
            'Button("Done") { if debug { dismiss() } else { navigation.macVisualizer = false } }.buttonStyle(DWButtonStyle()).fixedSize() '
            ".escapeCloses(keys && (debug || MacFrame.escape(") in cover
    assert ("if !debug && asks.options.open { VisualizerOptionsRow(tab: tab, playing: player.isPlaying, "
            "morph: { drawn.feeds.mandala.morphNow() }, asks: asks) }") in cover
    drawn = {name: text.count("VisualizerOptionsRow(") for name, text in _sources().items() if "VisualizerOptionsRow(" in text}
    assert drawn == {"App/You/VisualizerCover.swift": 1}, drawn
    options_line = cover[cover.index('Button("Options")'):cover.index('Button("Done")')]
    assert "pressedBy" not in options_line and "keyboardShortcut" not in options_line
    for name, text in _sources().items():
        if name.startswith(("DeadwaxKit/Sources/DeadwaxCore/MacMenu", "App/Shared/MacCommands")):
            assert "Options" not in text and "VisualOptions" not in text, name
    # the row under the strip, over the picture: it takes the row's height
    #? (V4c) the strip `.bared` in full screen, the picture in its ZStack after the row
    assert cover.index(".padding(12) .bared(!debug && asks.bare) if !debug && asks.options.open {") < cover.index("if tab == 2, let metal {")


def test_the_rows_controls():
    """The app's controls (ruled): the Spectrum's Shape segmented, two sliders 100 wide with their values beside them in
    the readout face held to their widest, Colour a pop-up, Peaks a checkbox; the Wave's Decay, Lines and Colour; the
    Spectrograph's Scale, Colour and Speed; the Mandala's Colour and Morph Now (dimmed while nothing plays); the Burst's
    Colour - 12 between, Spacer(minLength: 12) before Reset (824 of 856 at 880, measured), dimmed at the defaults.
    VoiceOver: each control its name, each slider its value in words; the written names aren't read twice."""
    row = _words(ROW)
    assert "HStack(spacing: 12) { switch tab {" in row
    case = {k: row[row.index(f"case {k}:"):row.index("case 1:" if k == 0 else f"case {k + 1}:" if k < 3 else "default:")]
            for k in range(4)}
    case[4] = row[row.index("default:"):row.index("Spacer(minLength: 12)")]
    named = {k: re.findall(r'option\("([A-Za-z ]+)"\)', text) for k, text in case.items()}
    assert named == {0: ["Shape", "Detail", "Decay", "Colour"], 1: ["Decay", "Lines", "Colour"], 2: ["Scale", "Colour", "Speed"],
                     3: ["Colour"], 4: ["Colour"]}, named
    assert 'DWCheckbox(words: "Peaks", on: $asks.options.peaks)' in case[0]
    assert 'Button("Morph Now", action: morph).buttonStyle(DWButtonStyle()).fixedSize().disabled(!playing)' in case[3]
    assert 'words: { $0 ? "Bars" : "Smooth" }' in case[0] and 'words: { $0 ? "Left and Right" : "One" }' in case[1]
    assert 'words: { $0 ? "Linear" : "Log" }' in case[2] and '["Slow", "Normal", "Fast"]' in case[2]
    assert ('slider("Detail", $asks.options.detail, 8...256, "\\(o.detail)", widest: "256", spoken: "\\(o.detail) points")') in case[0]
    assert ('slider("Decay", $asks.options.spectrumDecay, 0...100, VisualOptions.words(o.fall), widest: "0.00 s", '
            "spoken: VisualOptions.words(o.fall, spoken: true))") in case[0]
    assert ('slider("Decay", $asks.options.waveDecay, 0...100, VisualOptions.words(o.trail), widest: "0.00 s", '
            "spoken: VisualOptions.words(o.trail, spoken: true))") in case[1]
    assert ('Spacer(minLength: 12) Button("Reset") { asks.options = o.reset(tab) }.buttonStyle(DWButtonStyle()).fixedSize()'
            ".disabled(o.reset(tab) == o)") in row
    assert ".frame(width: 100) .accessibilityLabel(name) .accessibilityValue(spoken)" in row and row.count(".frame(width:") == 1
    assert ("Text(widest).hidden().overlay(alignment: .trailing) { Text(words) }.font(Typeface.readout(.caption))"
            ".foregroundStyle(DWPalette.t2) .accessibilityHidden(true)") in row
    assert "Text(name).font(Typeface.Look.text(.fieldLabel)).foregroundStyle(DWPalette.t2).accessibilityHidden(true)" in row
    assert "DWPopUp(words: chosen.wrappedValue.rawValue, most: most) {" in row and ".accessibilityLabel(name) .accessibilityValue(chosen.wrappedValue.rawValue)" in row
    # each DWSegmented names itself to VoiceOver
    assert re.findall(r'spoken: "(\w+)"\)', row) == ["Shape", "Lines", "Scale", "Speed"]


def test_debug_draws_with_them_and_loses_its_switch():
    """Debug's Show Visualizer… draws with the options chosen - the drawings read only VisualAsks' value - and has no
    Options; its "The Wave in Left and Right" goes (Lines is the option), its "searches as the prototype does" stays."""
    debug = _words(APP / "You" / "VisualizerDebugSection.swift")
    assert "The Wave in Left and Right" not in debug and "twoLines" not in debug
    assert 'HoldoutSwitch(words: "The Wave searches as the prototype does", on: $asks.prototypeSpan)' in debug
    cover = _words(COVER)
    assert "var twoLines" not in cover and "var prototypeSpan = false" in cover


def test_the_spectrographs_colour_is_a_new_ramp_at_each_change():
    """A NEW texture each time the Colour (or Cover's colours) changes - never `replace` on one a frame in flight may
    read - made in the draw before the frame's encoder takes it; none made in the init."""
    page = _words(PAGE)
    draw = page[page.index("func draw(in view: MTKView) {"):]
    assert ("let r = drawn.feeds.options.ramp, of = r == .cover ? drawn.colours : [] if rampOf?.0 != r || rampOf?.1 != of { "
            "ramp = device?.makeTexture(descriptor: .texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 256, height: 1, mipmapped: false)) "
            "ramp?.replace(region: MTLRegionMake2D(0, 0, 256, 1), mipmapLevel: 0, withBytes: "
            "SpectrographColumn.ramp(SpectrographColumn.stops(r, cover: drawn.colours)), bytesPerRow: 1_024) rampOf = (r, of) }") in draw
    assert draw.index("rampOf = (r, of) }") < draw.index("guard let picture, let ramp, let commands = queue?.makeCommandBuffer()")
    assert page.count("ramp?.replace(") == 1 and "private var ramp: MTLTexture?, rampOf: (SpectrographColumn.Ramp, [CoverColours.RGB])?" in page
    assert ('public enum Ramp: String, Codable, CaseIterable, Sendable { case magma = "Magma", cover = "Cover", purple = "Purple", '
            'ice = "Ice", grey = "Grey" }') in _words(CORE / "SpectrographColumn.swift")


def test_the_waves_one_colour():
    """(Ruled) Purple and By Sound one colour across the line, the plain line's glows (index.html:583-585): 0.16 and 0.34
    of the colour, then 0.95 of it lightened, and no white core; Cover's four as before. Its trail the same colour."""
    cover = _words(COVER)
    #? (the fix round) a `let` and an `if let` each, the same values, for Xcode 26.6's type-checker
    assert ("let glows: [(Double, GraphicsContext.Shading)] if let one { glows = [(14.0, plain(one, 0.16)), (6, plain(one, 0.34)), "
            "(2.2, plain(pointwiseMin(one + [60, 70, 20], [255, 255, 255]), 0.95))] } else { glows = [(14.0, across(0, w, 0.16)), "
            "(6, across(0, w, 0.36)), (2.2, across(0, w, 1)), (0.9, .color(.white.opacity(0.35)))] }") in cover
    assert ("let shading: GraphicsContext.Shading if let one { shading = plain(one, alpha) } else { shading = across(0, w, alpha) } "
            "lit.stroke(path, with: shading, style: StrokeStyle(lineWidth: 2.6, lineJoin: .round))") in cover
    assert "one.map" not in cover and "?? across(" not in cover
    frame = _words(CORE / "VisualFrame.swift")
    assert "sound = o.waveColour == .cover ? nil : eased" in frame
    assert "VisualOptions.bySound(eased, reader.last.rings, dt: dt)" in frame   # each frame's time, paused too
    assert "guard decay > 0.004 else { return }" in _words(CORE / "WaveTrace.swift")   # Off: no trail (index.html:570)


def test_the_spectrums_bars_as_drawn():
    """(The fix round) The App's Bars as they stand (index.html:416-422, compared by App Design): each bar's left and
    width Core's (VisualOptions.bar, held to the prototype's pixels in VisualOptionsTests), one gradient across them all,
    its opacity 0.6 + 0.4 of its level, its height its level's but a point at least; its cap - with Peaks, over 0.012 -
    2 points tall at white 0.85, its top on a whole pixel 2 points over the cap's place."""
    cover = _words(COVER)
    assert ("if o.bars { // index.html:416-422: each as bright as it is loud, its cap 2 pt over it "
            "let full = across(padX, w - padX, 1, paint) for b in 0..<n { "
            "let (x, width) = VisualOptions.bar(b, of: n, across: w, scale: d), v = Double(bars.now[b]), high = max(1, v * tall) "
            "var bar = g bar.opacity = 0.6 + 0.4 * v "
            "bar.fill(Path(CGRect(x: x, y: base - high, width: width, height: high)), with: full) "
            "guard o.peaks && bars.cap[b] > 0.012 else { continue } "
            "g.fill(Path(CGRect(x: x, y: ((base - Double(bars.cap[b]) * tall) * d).rounded() / d - 2, width: width, height: 2)), "
            "with: .color(.white.opacity(0.85))) } } else { smooth(&g, size, bars, o.peaks, paint, padX: padX, room: room, tall: tall, slot: slot) }") in cover
    assert "let (o, d) = (feeds.options, g.environment.displayScale), paint = VisualOptions.across(o.spectrumColour, cover: colours)" in cover


def test_each_colour_pop_up_is_held_to_its_widest_name():
    """(The fix round) Each Colour pop-up's words are held to `most` (DWPopUp's own, cut past it), its widest name's
    width in the button's face - M PLUS 1 Medium at the Mac's .button size, 12.5 (Typeface.Look) - rounded up to a whole
    point, and (App Design's addition) one point more, spare should Catalyst lay a name out a little wider than the
    probe's SwiftUI did: so nothing after it moves as the name changes, and every name fits, measured from the bundled
    face (tests/ios_fonts.py) and at the half point SwiftUI lays a line out to on a 2x screen. The names are Core's own
    three enums', as each pop-up lists them."""
    row = _words(ROW)
    assert "private func popUp<Choice: RawRepresentable & CaseIterable & Hashable>(_ name: String, _ chosen: Binding<Choice>, most: CGFloat)" in row
    held = dict(re.findall(r"popUp\(\"Colour\", \$asks\.options\.(\w+), most: (\d+)\)", row))
    choices = {"spectrumColour": ["Cover", "Purple", "Rainbow", "Ember"], "waveColour": ["Cover", "Purple", "By Sound"],
               "ramp": ["Magma", "Cover", "Purple", "Ice", "Grey"], "mandalaColour": ["Cover", "Purple", "Rainbow", "Ember"],
               "burstColour": ["Cover", "Purple", "Rainbow", "Ember"]}
    assert set(held) == set(choices), held
    for field, names in choices.items():
        widths = {name: fonts.words(name, 12.5, "medium") for name in names}
        assert int(held[field]) == math.ceil(max(widths.values())) + 1, (field, widths)
        for name, width in widths.items():
            assert math.ceil(width * 2) / 2 <= int(held[field]), (field, name, width)
    # the choices are Core's names, as the pop-up lists them
    options = _words(OPTIONS)
    assert 'case cover = "Cover", purple = "Purple", rainbow = "Rainbow", ember = "Ember"' in options
    assert 'case cover = "Cover", purple = "Purple", bySound = "By Sound"' in options
    assert ('public enum Ramp: String, Codable, CaseIterable, Sendable { case magma = "Magma", cover = "Cover", '
            'purple = "Purple", ice = "Ice", grey = "Grey" }') in _words(CORE / "SpectrographColumn.swift")
    assert re.search(r"case \.button: return \.control\s", (APP / "Shared" / "Typeface.swift").read_text(encoding="utf-8"))
    assert "case control = 12.5" in (APP / "Shared" / "Typeface.swift").read_text(encoding="utf-8")


def test_the_wave_made_again_in_a_pause_keeps_its_peak():
    """(The fix round) Lines changed in a pause: the new trace settles on the last sound with the old trace's held peak
    (the prototype's one wPeak, never reset) - VisualOptionsTests' linesMadeAgainInAPauseKeepTheHeldPeak; while playing,
    a new trace starts as it did."""
    frame = _words(CORE / "VisualFrame.swift")
    #? (V4c) the settle moved below the chain, the Spectrum's beside it: the old trace kept unless the rate changed
    assert "if traceFor?.1 != w.rate { old = nil } // (V4b) made again by Lines: the old one's held peak below" in frame
    assert "if case .wave = shown, let t = trace { t.settle(heard, after: old ?? t) }" in frame
    assert "public func settle(_ w: SoundWindow, after old: WaveTrace) { guard take(w) else { return } peakHeld = Swift.max(peak, old.peakHeld)" in _words(CORE / "WaveTrace.swift")
    assert "public init() { _ = CoverColours.palettes.count }" in frame   # (the fix round) the palettes made before any frame


def test_the_exporters_options_beside_what_it_made():
    """The options' vectors in a section of their own, its pieces' digests apart, so the approved page's sha check and
    every section made before are as they were - the Mandala's and the Burst's runs made functions answering the same."""
    exporter = _words(EXPORTER)
    assert f"const APPROVED = '{APPROVED}'" in exporter and "if (sha256(bytes) !== APPROVED) {" in exporter
    assert "function piece(what, pattern, into = pieces) {" in exporter and "const optionPieces = {}" in exporter
    assert "const mandala = mandalaRun()" in exporter and "const burst = burstRun()" in exporter
    assert "const mandalaNow = mandalaRun(1, 24, [100, 505], PALETTES)" in exporter
    assert "const burstColours = burstRun(2, 24, 510, 1, PALETTES)" in exporter
    made = json.loads(FIXTURE.read_text(encoding="utf-8"))
    assert made["made_from"]["deadwax-plans/visualizers/index.html"] == APPROVED
    assert "waveDecaySeconds" not in made["made_from"]["pieces"] and "secondsWords" not in made["made_from"]["pieces"]
    options = made["options"]
    assert list(options) == ["made_from", "decay", "bars", "carried", "across", "palRGB", "bySound", "mandala", "burst"]
    assert set(options["made_from"]) >= {"barDecaySeconds", "waveDecaySeconds", "secondsWords", "acrossGradient", "drawBars",
                                         "buildBars", "barWas", "palRGB", "By Sound's ease"}
    assert len(options["decay"]) == 101 and options["decay"][48][2] == "0.16 s" and options["decay"][42][4] == "0.26 s"
    assert [row[4] for row in options["decay"][:7]] == ["Off"] * 6 + ["0.01 s"]
    assert [(run["bars"], run["scale"]) for run in options["bars"]] == [(8, 1), (8, 2), (256, 1), (256, 2)]
    assert [row["to"] for row in options["carried"]] == [8, 256, 112, 37, 37]
    assert [len(row["stops"]) for row in options["across"]] == [3, 3, 7, 3]
    assert [row["which"] for row in options["palRGB"]] == [0, 1, 2, 3]
    assert options["mandala"]["forms"] == [[100, 1], [394, 2], [530, 3]]   # Morph Now, the four bars on, Morph Now paused
    assert len(options["bySound"]["frames"]) == 60 and len(options["burst"]["frames"]) == len(options["mandala"]["frames"])
    # the ramps (V3b's), all five Colours of the Spectrograph's (SpectrographTests' theRampsAreRamp)
    assert {"magma", "purple", "ice", "grey"} <= {ramp["name"] for ramp in made["ramps"]}
    assert any(ramp["name"].startswith("cover") for ramp in made["ramps"])


def test_no_diff_in_deadwaxaudio():
    button = _load("test_ios_visualizer_button")
    digest = hashlib.sha256()
    for path in sorted(AUDIO.rglob("*.swift")):
        digest.update(path.relative_to(AUDIO).as_posix().encode() + b"\0" + path.read_bytes() + b"\0")
    assert digest.hexdigest() == button.AUDIO_DIGEST


def test_nothing_new_on_the_iphone():
    """The options are read only by the visualizers' files - the cover drawn from DesktopFrame and Debug's Mac section,
    its row and the Spectrograph's page under it - and by Core's drawings, which the iPhone never makes."""
    users = sorted(name for name, text in _sources().items()
                   if name.startswith("App/") and ("VisualOptions" in text or "asks.options" in text or ".options." in text))
    assert users == ["App/You/SpectrographPage.swift", "App/You/VisualizerCover.swift", "App/You/VisualizerOptionsRow.swift"], users
    assert "if Platform.mac { VisualizerDebugSection() }" in _words(APP / "You" / "DebugView.swift")
    drawn = {name for name, text in _sources().items() if "VisualizerCover(" in text and name != "App/You/VisualizerCover.swift"}
    assert drawn == {"App/Root/DesktopFrame.swift", "App/You/VisualizerDebugSection.swift"}, drawn


def test_the_docs_and_the_checks():
    docs = _words(REPO / "docs" / "ios.md")
    assert "aren't built yet" not in docs[docs.index("- **The visualizer**: the player bar's"):docs.index("- **The side panel**:")]
    assert "**Options**, left of Done, opens a row under the names" in docs
    assert "The options and whether the row is open are kept on this Mac; Debug's Show Visualizer… draws with them, and has no Options." in docs
    assert "**The Wave in Left and Right**" not in docs
    assert "#### The Mac visualizer's options (1272-1284)" in docs
    for check in range(1272, 1285):
        assert f"- **{check} " in docs, check
    assert "#### The Mac visualizer when it can't draw, and in full screen (1285-1298)" in docs   # (V4c) the next set
    assert "the next step is the sliders made narrower (90 points from 100)" in docs           # 1279, ruled
    assert "This is meant: the prototype keeps the old picture under the new marks" in docs    # 1281, Scale's restart
    assert "the Spectrum in Bars at Detail 256, then the Wave in Left and Right with Decay at the right (1.5 s)" in docs   # 1283
    notes = _words(REPO / "notes" / "ios.md")
    assert "## Mac visualizers, V4b: the options (17 Dec)" in notes
    assert "On a quiet machine" in notes and "With one busy thread beside it" in notes
    assert "Catalyst, 120 Hz, the GPU's own time and the window server were not measured" in notes
