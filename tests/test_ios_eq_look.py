"""
The panel review's R17 - the EQ on both devices (notes/ios.md "The panel review, R17: the EQ on both devices
(2026-11-26)"; panel-review.md's checks 625-630). James asked for "a full review of the design on every pannel", chose
to have the Mac's EQ redrawn (R3b had kept it an iOS list on purpose) and every page with no drawing built from the
canvas's pieces. The EQ was the last dock tab drawn the old way, and its pushed pages the last "Not flat yet" pages on
the phone. This holds what R17 drew:

  - The phone's EQ page as R3b drew it: its phone-only parts pinned by digest, as at b51a90a5.
  - The Mac's EQ page as Downloaded.dc.html's panel draws it: no bar - a DockHeader (Output, EQ on, the •••) - the curve
    in its well, Correction, Tone, the filters and Preamp as the dock's groups, the filters' rows at View ▸ Row Size.
  - The pushed pages (Preset, Correction, a profile, a filter's editor, an import's preview, the name sheet) on both
    devices from the EQ's pages' pieces (EQPagePieces.swift): flat on the phone, the dock's groups on the Mac, `‹ EQ` in
    the dock - no Form, no List, no system Picker, no `.searchable`, no alert, no old look.
  - Every place you type on the look's well; a choice made only by a tap; the header and the rows fit the dock's 400.
  - Every control makes the EQModel call it made (test_ios_nowplaying_pages_look.py compares the Mac's page's calls
    with the phone's groups'): nothing the EQ does changed.

R17's review (notes/ios.md "R17, after review"): the Mac's sliders and the curve's capsule and handles drawn from the
look (the phone's halves folded back to R3b's digests here); the name sheet's refusal said, Escape its own, Save once,
a small sheet on the Mac; the Mac filter row's left-out line, and its ear before its width; your presets swiping on
the phone again (a plain List drawn flat); the preset button fitted; the header's crossfade and its header trait; the
way back named after the page under it (`‹ Correction`); a Type chosen again changing nothing; the search field's
trait and its ✕; the page's side the header's; "Advanced" said once.
"""

import hashlib
import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
SCREEN = "EQ/EQScreen.swift"
PIECES = "EQ/EQPagePieces.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_eq_look_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


dock = _load("test_ios_dock_look")
phone_look = _load("test_ios_phone_look")
fonts = _load("ios_fonts")
code, flat, member, block, old_look = dock.code, dock.flat, dock.member, dock.block, dock.old_look


def source(name: str) -> str:
    return (APP / name).read_text(encoding="utf-8")


def phone_half(text: str) -> str:
    """What `text` draws on the phone: the `else` of its `if Platform.mac {`, or all of it where it has none."""
    if "if Platform.mac {" not in text:
        return text
    opening = text.index("if Platform.mac {") + len("if Platform.mac ")
    mac = block(text, opening)
    after = text[opening + len(mac) + 2:]
    #? none: nothing on the phone (a pushed page's title, whose bar says it there)
    return block(after, after.index("{")) if after.lstrip().startswith("else {") else ""


def after_call(text: str, at: int) -> str:
    """What follows the call whose name starts at `at`, past its closing parenthesis."""
    depth = 0
    for index in range(text.index("(", at), len(text)):
        depth += {"(": 1, ")": -1}.get(text[index], 0)
        if depth == 0:
            return text[index + 1:]
    raise AssertionError("unbalanced parentheses")


def mac_half(text: str) -> str:
    opening = text.index("if Platform.mac {") + len("if Platform.mac ")
    return block(text, opening)


# ----------------------------------------------------------------------------- the phone's EQ page, R3b's

#? the phone's EQ page's own parts at b51a90a5 (R3b's, through R1c and the 25 Nov fonts): sha256 of each one's code -
#? comments blanked, white space folded - its first 16 digits. A change to any is a change to the phone's page.
PHONE_PARTS = {
    "EQ/EQScreen.swift": {
        "private func cardsPage": "3c3f76ee6ac9f006",
        "private func outputCard": "0382213b9a03cdff",
        "private func curveWell": "6f227604471ec959",
        "private func correctionCard": "b5a76902924107e5",
        "private func suggestionRow": "6a7b0d6b6551d0c9",
        "private func cardAdvancedRows": "596ef03636d7ff6a",
        "private func toneCard": "8b9a11b56089b112",
        #? (One typeface, the rest - 2 Dec) re-pinned: deadwax's own preamp asks PhoneKV for the readout face as
        #? `ticks: true` (a number standing alone that ticks), not `mono: true` - the same face; PHONE_FOLDS folds it
        #? back to R3b's 8fa031624fd4c5e0
        "private func preampCard": "a02c732f9d917e6e",
        #? (R17's review) re-pinned: EQOtherOutputRow's constant `phone: true` dropped (the Mac's list, its other
        #? caller, went in R17) - PHONE_FOLDS folds it back to R3b's 6ed158d7b3a708bf
        "private func othersCard": "310e5c771c362822",
        "private func cardNote": "8114c86d0a26883c",
        "private static func cardColour": "15cdbcc9c7283d84",
        "private func onSwitch": "1add60ebcbe831e7",
        "static func folds": "6a7869e6bf99cb01",
        "struct EQPhoneFilterRow: View": "f3888a0e3e53248b",
        "struct EQCardRowStyle: ButtonStyle": "ffa8fabe09aa03a5",
        "struct EQCardRowBody: View": "21acd78a0400a874",
        "struct EQButtonWords: View": "a0ae58849803a72a",
        "struct EQMoreLook: ViewModifier": "29af9dcf928496fe",
    },
    "EQ/EQOutputViews.swift": {"struct EQOutputButton: View": "db1747af7b2b691b"},
}
#? the sliders and the curve, whole - (R17's review) re-pinned: their Mac halves drawn from the look (the review's fix
#? 1 - Downloaded.dc.html's 4 by 84 wells, 16 by 8 caps, the scale in mono; the capsule and the handles in the look's
#? colours), the phone's halves as they were. PHONE_FOLDS proves it: each file with those Mac halves taken back out
#? is R3b's, to the digit (PHONE_FILES_AT_R3B).
PHONE_FILES = {"EQ/EQSliders.swift": "5595c591f1f82590", "EQ/EQCurveView.swift": "62f2d3301187e5a6"}
PHONE_FILES_AT_R3B = {"EQ/EQSliders.swift": "cd915485d139744a", "EQ/EQCurveView.swift": "e125335b100e33dd"}
#? (R17's review) what changed in each since b51a90a5, as (now, then) - comments blanked, white space folded. Each is a
#? Mac half alone (a ternary's or a branch's), or a phone value kept where the Mac's now matches it (the zero line, the
#? fill, the scale's colour), or a name (the knob, wide and tall since the Mac's is no circle) at the phone's numbers.
PHONE_FOLDS = {
    "EQ/EQSliders.swift": [
        ("static var track: CGFloat { phone ? 200 : 84 } static var knobWide: CGFloat { phone ? 24 : 16 } "
         "static var knobTall: CGFloat { phone ? 24 : 8 }",
         "static let track: CGFloat = 200 static let knob: CGFloat = 24"),
        (".fill(DWPalette.buttonEdge)", ".fill(Self.phone ? DWPalette.buttonEdge : Palette.textTertiary)"),
        ("Typeface.Look.mono(.count) }", "Typeface.caption2 }"),
        ("static var labelColour: Color { DWPalette.t3 }",
         "static var labelColour: Color { phone ? DWPalette.t3 : Palette.quiet }"),
        (".fill(DWPalette.acc)", ".fill(EQSliders.phone ? DWPalette.acc : Palette.accent)"),
        (".frame(width: EQSliders.knobWide, height: EQSliders.knobTall)",
         ".frame(width: EQSliders.knob, height: EQSliders.knob)"),
        ("EQSliders.knobTall / 2", "EQSliders.knob / 2"),
        (": DockType.readout.weight(.semibold))", ": Typeface.readout(.caption).weight(.semibold))"),
        ("DWWell() } }", "Corners.trackShape .fill(Palette.barTrack) .overlay(Corners.trackShape.strokeBorder("
                         "Palette.barEdge, lineWidth: 1 / max(displayScale, 1))) } }"),
        ("DWCorners.meterShape .fill(DWPalette.meterFill) .overlay(DWCorners.meterShape.strokeBorder(DWPalette.buttonEdge, "
         "lineWidth: 1))", "Circle() .fill(Color.white) .shadow(color: .black.opacity(0.3), radius: 3, y: 2)"),
        ("DWCorners.chipShape.fill(DWPalette.card)", "Corners.controlShape.fill(Palette.barTrack)"),
        (".font(Platform.mac ? DockType.readout : Typeface.readout(.body)) .foregroundStyle(Platform.mac ? DWPalette.t2 : "
         "Palette.quiet)", ".font(Typeface.readout(.body)) .foregroundStyle(Palette.quiet)"),
    ],
    "EQ/EQCurveView.swift": [
        (".font(Platform.mac ? DockType.readout : Typeface.readout(.caption))", ".font(Typeface.readout(.caption))"),
        (".background(Platform.mac ? DWPalette.card : Palette.barTrack, in: Platform.mac ? DWCorners.chipShape : "
         "Corners.controlShape)", ".background(Palette.barTrack, in: Corners.controlShape)"),
        ("private static var face: Color { Platform.mac ? DWPalette.acc : Palette.accent } private static var chosen: "
         "Color { Platform.mac ? DWPalette.text : Color.white } private static var edge: Color { Platform.mac ? "
         "DWPalette.well : Palette.barTrack } ", ""),
        (".fill(selected ? Self.chosen : Self.face)", ".fill(selected ? Color.white : Palette.accent)"),
        (".strokeBorder(Self.edge, lineWidth: 1.5)", ".strokeBorder(Palette.barTrack, lineWidth: 1.5)"),
    ],
    "private func othersCard": [
        ("short: EQWords.shortShown(other, in: eq.settings)) }",
         "short: EQWords.shortSetting(other, in: eq.settings), phone: true) }"),
    ],
    "private func preampCard": [("ticks: true)", "mono: true)")],
}
#? the page's top in Now Playing's sheet, and pushed on You's stack: as R3b left them
PHONE_TOPS = {"if let sheet {": "cdfd36b409040fdb", "} else {": "c330ba3c6e491bd2"}


def digest(text: str) -> str:
    return hashlib.sha256(flat(text).strip().encode()).hexdigest()[:16]


def fold(text: str, folds: list) -> str:
    """`text` (folded flat) with each (now, then) put back as it was - each found once, `EQSliders.knobTall / 2` its
    three."""
    for now, then in folds:
        assert text.count(now) == (3 if now == "EQSliders.knobTall / 2" else 1), now
        text = text.replace(now, then)
    return text


def test_the_phones_eq_page_is_as_r3b_drew_it():
    found = {name: {part: digest(member(code(source(name)), part)) for part in parts}
             for name, parts in PHONE_PARTS.items()}
    assert found == PHONE_PARTS
    assert {name: digest(code(source(name))) for name in PHONE_FILES} == PHONE_FILES
    #? (R17's review) and folded back, R3b's own: the sliders and the curve changed in their Mac halves alone
    for name, then in PHONE_FILES_AT_R3B.items():
        assert digest(fold(flat(code(source(name))), PHONE_FOLDS[name])) == then, name
    others = flat(member(code(source(SCREEN)), "private func othersCard"))
    assert digest(fold(others, PHONE_FOLDS["private func othersCard"])) == "a27be60560ca0bc7"
    preamp = flat(member(code(source(SCREEN)), "private func preampCard"))
    assert digest(fold(preamp, PHONE_FOLDS["private func preampCard"])) == "8fa031624fd4c5e0"
    #? each Mac half where it stands: the well, the cap and the chip's face in their `else`s; the phone's as they were
    sliders = code(source("EQ/EQSliders.swift"))
    for part, mac, phone in (("@ViewBuilder private var trackFace", "DWWell()", "DWCorners.boxShape"),
                             ("@ViewBuilder private var knob", "DWCorners.meterShape", "Circle()"),
                             ("@ViewBuilder private var chipFace", "DWCorners.chipShape.fill(DWPalette.card)",
                              "DWCorners.buttonShape.fill(DWPalette.card)")):
        drawn = member(sliders, part)
        assert flat(drawn).strip().startswith("if EQSliders.phone {"), part
        phone_side = block(drawn, drawn.index("{"))
        assert mac in drawn[drawn.index(phone_side) + len(phone_side):] and mac not in phone_side, part
        assert phone in phone_side, part
    #? the Mac's numbers (Downloaded.dc.html's): the track 84, the cap 16 by 8 - the phone's 200 and 24 kept
    assert "static var track: CGFloat { phone ? 200 : 84 }" in flat(sliders)
    assert "static var knobWide: CGFloat { phone ? 24 : 16 } static var knobTall: CGFloat { phone ? 24 : 8 }" in flat(sliders)
    top = member(code(source(SCREEN)), "private func top")
    tops = {}
    for branch in PHONE_TOPS:
        at = top.index(branch)
        tops[branch] = digest(block(top, top.index("{", at + len(branch) - 1)))
    assert tops == PHONE_TOPS
    #? the phone still draws its groups, and only the phone: the Mac its own page
    content = flat(member(code(source(SCREEN)), "private func content"))
    assert ("if cards { cardsPage(page, output: output, setting: setting, connected: connected, advanced: advanced) } "
            "else { dockPage(page, output: output, setting: setting, connected: connected, advanced: advanced) }") in content
    assert "private var cards: Bool { !Platform.mac }" in code(source(SCREEN))


# ----------------------------------------------------------------------------- the Mac's EQ page, Downloaded's panel

def test_the_macs_eq_page_is_downloadeds_panel():
    screen = code(source(SCREEN))
    #? the header: Output and the output (a pop-up of Other outputs where there are any, each to its own page), EQ on as
    #? a checkbox, the ••• - Rename…, Back to AutoEq's
    header = flat(member(screen, "private func dockHeader"))
    order = [header.index(part) for part in ("return DockHeader {", "Text(EQWords.Screen.output)",
                                             "push(.output(other.key))", "} trailing: {",
                                             "DWCheckbox(words: EQWords.Screen.on,", "eq.setOn(now, for: output)",
                                             "more(output, setting: setting, advanced: advanced)")]
    assert order == sorted(order), order
    assert ".buttonStyle(DWButtonStyle(size: .small, fills: true))" in header and ".help(shown)" in header
    #? (R17's review) as EQOutputHeader's: the name crossfades as the page follows the route (none with Reduce Motion),
    #? a header to VoiceOver
    assert (".help(shown) .contentTransition(.opacity) .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), "
            "value: output.key) .accessibilityLabel(EQWords.Screen.outputSaid(output.name, connected: connected)) "
            ".accessibilityAddTraits(.isHeader)") in header
    assert "@Environment(\\.accessibilityReduceMotion) private var reduceMotion" in screen
    assert "EQScreenRules.showsOthers(page) ? EQScreenRules.others(eq.settings, shown: output.key, device: Platform.device)" in header
    #? the page: the curve in its well, then the groups - Advanced's its checkbox, or the group it heads - Preamp in
    #? Advanced, and Forget This Output
    page = flat(member(screen, "private func dockPage"))
    order = [page.index(part) for part in ("return EQPageScroll {", "dockCurve(", "dockCorrection(", "dockTone(",
                                           "dockAdvanced(output, setting: setting, advanced: advanced)",
                                           "if advanced { dockPreamp(", "askForget(key, isPage: true)",
                                           "DWButtonStyle(kind: .danger, size: .small)")]
    assert order == sorted(order), order
    #? (R17's review) "Advanced" said once, as the drawing has it: off, its checkbox; on, the checkbox the legend of the
    #? group holding the filters (EQCheckedGroup) - its note under it either way
    advanced = flat(member(screen, "private func dockAdvanced"))
    assert "let turned = Binding<Bool>(get: { advanced }, set: { (now: Bool) -> Void in eq.advanced = now })" in advanced
    order = [advanced.index(part) for part in (
        "if advanced { EQCheckedGroup(legend: EQWords.Advanced.title, on: turned) { dockFilters(output, setting: setting) }",
        "if !EQAdvancedRules.canAdd(setting.correction) { EQPageNote(EQWords.Advanced.mostFilters) }",
        "} else { DWCheckbox(words: EQWords.Advanced.title, on: turned) }", "EQPageNote(EQWords.Advanced.footer)")]
    assert order == sorted(order), order
    assert advanced.count("EQWords.Advanced.title") == 2 and "EQPageGroup(" not in advanced
    checked = flat(member(code(source(PIECES)), "struct EQCheckedGroup<Content: View>: View"))
    for part in ("Button { on.toggle() } label: { HStack(spacing: DockLook.headerGap) { DWCheckMark(on: on) Text(legend.titled) "
                 ".font(DockType.heading) .foregroundStyle(DWPalette.label) .lineLimit(1) }",
                 ".background(DWPalette.panel)", ".offset(x: 10, y: -8) .accessibilityElement(children: .ignore) "
                 ".accessibilityLabel(legend) .accessibilityAddTraits(on ? [.isToggle, .isSelected] : .isToggle)",
                 ".overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))"):
        assert part in checked, part
    curve = flat(member(screen, "private func dockCurve"))
    assert "handles: advanced ? handles(output, correction: setting.correction) : nil, well: true) .eqCurveWell()" in curve
    for part, legend in (("private func dockCorrection", "EQWords.Correction.header"),
                         ("private func dockTone", "EQWords.Tone.header"),
                         ("private func dockPreamp", "EQWords.Preamp.header")):
        assert f"EQPageGroup(legend: {legend}," in flat(member(screen, part)), part
    #? Correction's row: the correction, where it's from, the drawing's button to the picker; one element
    correction = flat(member(screen, "private func dockCorrection"))
    assert "let find = EQWords.Correction.find(output)" in correction and "Button(find.titled) { push(.correction(key)) }" in correction
    assert ".accessibilityElement(children: .ignore) .accessibilityLabel(EQWords.Correction.header)" in correction
    assert ".accessibilityAction { push(.correction(key)) }" in correction
    #? the suggestion: Not now beside it, one element with Not now its action
    suggestion = flat(member(screen, "private func dockSuggestion"))
    assert "Button(EQWords.Correction.notNow.titled) { eq.mark(.notNow, for: output) }" in suggestion
    assert ".accessibilityAction(named: EQWords.Correction.notNow) { eq.mark(.notNow, for: output) }" in suggestion
    assert ".onAppear { eq.mark(.shown, for: output) }" in suggestion
    #? the filters: a box of rows at Row Size, Add Filter, Import…, Paste and Export… as `.btn.sm`s
    filters = flat(member(screen, "private func dockFilters"))
    assert ".clipShape(DWCorners.boxShape) .overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))" in filters
    order = [filters.index(part) for part in ("EQDockFilterRow(row: row,", "Button(EQWords.Advanced.addFilter.titled)",
                                              "EQImportRows(page: pageID, key: key)", "EQExportMenu(",
                                              ".buttonStyle(DWButtonStyle(size: .small))")]
    assert order == sorted(order), order
    row = flat(member(screen, "struct EQDockFilterRow: View"))
    for part in ("DWCheckbox(words: EQWords.Advanced.switchSaid(row.number),", "showsWords: false)", ".dockRowHeight()",
                 ".lineLimit(1)", ".help(", ".accessibilityElement(children: .ignore)", ".accessibilityAction { open() }",
                 ".accessibilityAction(named: EQWords.Advanced.delete, delete)"):
        assert part in row, part
    #? (R17's review) its numbers the ear before the width (Core's macDetail; EQMacPageTests), and a filter left out
    #? says so under its row, as the phone's does - in its amber, past the checkbox, wrapping
    assert "let detail = EQWords.Advanced.macDetail(f)" in row and "Text(detail)" in row
    assert (".dockRowHeight() if row.leftOut { Text(EQWords.Advanced.above) .font(DockType.label) "
            ".foregroundStyle(DWPalette.amberText) .fixedSize(horizontal: false, vertical: true) "
            ".padding(.leading, EQPageLook.macCheckbox + DockLook.factGap)") in row
    detail = flat(member((CORE / "EQMacPage.swift").read_text(encoding="utf-8"), "public static func macDetail"))
    order = [detail.index(part) for part in ('parts.append("Left")', 'parts.append("Right")',
                                             "if let w = width(f) { parts.append(w) }")]
    assert order == sorted(order), order
    #? the Mac's page in the look's pieces alone: no List, no system type or colours, no swipes
    raw = source(SCREEN)
    region = code(raw)[raw.index("// MARK: the Mac's page (R17"):raw.index("// MARK: the phone's groups")]
    region += member(screen, "struct EQDockFilterRow: View")
    assert not old_look(region), old_look(region)
    assert not SYSTEM.search(region), SYSTEM.search(region).group(0)
    #? EQDoneButton is the sheet's Done alone; (R17's review) DockDone, used nowhere since, gone
    route = code(source("EQ/EQRoute.swift"))
    assert "DockDone(" not in route and "inSidePanel" not in route[route.index("private struct EQDoneButton"):]
    assert "DockDone" not in code(source("Player/MacPanels.swift"))


# ----------------------------------------------------------------------------- the pushed pages, both devices

#? the old look's and the system's holders: none on the EQ's pages now - (R17's review) but the plain List your presets
#? swipe on, on the phone (EQPageList, and YourPresetActions' swipe: LISTED)
SYSTEM = re.compile(r"\bList\s*\{|\bForm\s*\{|\bSection\s*\{|\bPicker\(|\.pickerStyle\(|PrimaryFace|\.searchable\(|"
                    r"\.listStyle\(|\.swipeActions|\.alert\(|LabeledContent|\.bordered|\.borderless")
R17_FILES = ["EQ/EQPagePieces.swift", "EQ/EQPresetsScreen.swift", "EQ/EQCorrectionScreen.swift",
             "EQ/EQProfileScreen.swift", "EQ/EQFilterEditor.swift", "EQ/EQImport.swift", "EQ/EQNameAlert.swift",
             "EQ/EQOutputViews.swift"]
#? each pushed page: its own page's name on the Mac (the bar that said it hidden there), `‹` and the page under it in
#? the dock (R17's review: `.eqDockBack`, its own route)
PUSHED = {"EQ/EQPresetsScreen.swift": ("EQWords.Presets.title.titled", ".presets(key)"),
          "EQ/EQCorrectionScreen.swift": ("EQWords.Picker.title.titled", ".correction(key)"),
          "EQ/EQProfileScreen.swift": ("page.name", ".profile(page)"),
          "EQ/EQFilterEditor.swift": ("title.titled", ".filter(page)")}
#? (R17's review) the system's pieces allowed, each in its one place: the List, plain, on the phone alone
LISTED = {PIECES: "struct EQPageList<Content: View>: View",
          "EQ/EQPresetsScreen.swift": "private struct YourPresetActions: ViewModifier"}


def unlisted(name: str, text: str) -> str:
    """`text` with its LISTED member taken out."""
    if name not in LISTED:
        return text
    found = re.search(r"(?<![\w.])" + re.escape(LISTED[name]) + r"\b[^{]*\{", text)
    inside = block(text, found.end() - 1)
    return text[:found.start()] + text[found.end() + len(inside) + 1:]


def test_the_pushed_pages_are_drawn_from_the_eqs_pieces():
    for name in R17_FILES:
        text = code(source(name))
        assert not old_look(text), (name, old_look(text))
        assert not SYSTEM.search(unlisted(name, text)), (name, SYSTEM.search(unlisted(name, text)).group(0))
    #? (R17's review) the phone's List: plain, no cell, no line, the page's ground; your presets' swipe the phone's
    #? alone - Delete red at the trailing edge, never a full swipe, and Rename - a right-click on the Mac (VoiceOver's
    #? actions there; a swipe's buttons are VoiceOver's on the phone), the long press on both
    listed = flat(member(code(source(PIECES)), LISTED[PIECES]))
    assert listed.strip().startswith("@ViewBuilder let content: Content var body: some View { List { content } "
                                     ".listStyle(.plain) .scrollContentBackground(.hidden)"), listed
    row = flat(member(code(source(PIECES)), "func eqListRow"))
    assert row.strip().startswith("if Platform.mac { self } else {") and (
        ".listRowSeparator(.hidden)" in row and ".listRowBackground(Color.clear)" in row)
    actions = member(code(source("EQ/EQPresetsScreen.swift")), LISTED["EQ/EQPresetsScreen.swift"])
    assert ".contextMenu {" in flat(actions).split("if Platform.mac")[0]
    assert ".accessibilityActions {" in mac_half(actions) and ".swipeActions" not in mac_half(actions)
    assert (".swipeActions(edge: .trailing, allowsFullSwipe: false) { Button(EQWords.Presets.delete.titled, role: .destructive, "
            "action: delete) Button(EQWords.Presets.rename.titled, action: rename) }") in flat(phone_half(actions))
    presets = flat(member(code(source("EQ/EQPresetsScreen.swift")), "var body: some View"))
    assert (".modifier(YourPresetActions(rename: { askRename(preset) }, delete: { eq.deletePreset(preset.id) })) "
            ".eqListRow(last: preset.id == yours.last?.id)") in presets
    page = member(code(source("EQ/EQPresetsScreen.swift")), "private func page")
    assert "EQPageScroll {" in mac_half(page) and "EQPageList {" in phone_half(page)
    for name, (title, route) in PUSHED.items():
        body = flat(member(code(source(name)), "var body: some View"))
        opening = "page {" if name == "EQ/EQPresetsScreen.swift" else "EQPageScroll {"
        assert body.index(opening) < body.index(f"EQPageTitle(words: {title})"), name
        assert f".eqDoneButton() .eqDockBack({route})" in body, name
        assert "inSidePanel" not in code(source(name)), name
    #? an output's own page, pushed on the dock's stack, `‹ EQ` too; the dock's root none
    top = flat(member(code(source(SCREEN)), "private func top"))
    assert ".eqDockBack(opened)" in top
    #? (R17's review) `‹` and the page under this one on the dock's stack (Core's EQMacPage.under, EQMacPageTests): a
    #? profile from the picker `‹ Correction`, from another measurement's page that one's name; the root's none
    route = code(source("EQ/EQRoute.swift"))
    assert flat(member(route, "var backWords: String")).strip() == (
        "switch self { case .now, .output, .filter: return EQWords.Screen.title.titled case .presets: return "
        "EQWords.Presets.title.titled case .correction: return EQWords.Picker.title.titled case .profile(let page): return page.name }")
    back = flat(member(route, "private struct EQDockBack: ViewModifier"))
    assert "@Environment(EQSheetStack.self) private var stack: EQSheetStack?" in back
    assert ("let under = EQMacPage.under(route, in: stack?.path ?? []) ?? .now return content.dockBack(inSidePanel && "
            "route != .now ? under.backWords : nil)") in back
    assert "EQWords.nowPlaying" not in flat(route)
    #? every curve on them drawn for a well - in it on the Mac, on the page on the phone
    #? (the phone's EQ page's own curve, R3b's, on the page: one of EQScreen's two, pinned above)
    for name, curves, in_wells in (("EQ/EQProfileScreen.swift", 1, 1), ("EQ/EQFilterEditor.swift", 1, 1),
                                   ("EQ/EQImport.swift", 1, 1), (SCREEN, 2, 1)):
        text = code(source(name))
        calls = [found.start() for found in re.finditer(r"\bEQCurveView\(", text)]
        assert len(calls) == curves, name
        wells = [at for at in calls if re.match(r"\s*\.eqCurveWell\(\)", after_call(text, at))]
        assert len(wells) == in_wells, name
        for at in calls:
            assert "well: true" in text[at:len(text) - len(after_call(text, at))], name
    #? Use for … the purple, across the page; Try again and Use Q instead the look's small buttons
    profile = flat(code(source("EQ/EQProfileScreen.swift")))
    assert ".buttonStyle(DWButtonStyle(kind: .pri, fills: true)) .disabled(used)" in profile
    assert profile.count("Button(EQWords.Picker.tryAgain.titled) { attempt += 1 } .buttonStyle(DWButtonStyle(size: .small))") == 1
    #? the filter's editor: Type the look's pop-up, Ear its segments, On the switch or the checkbox, Delete the red
    editor = flat(code(source("EQ/EQFilterEditor.swift")))
    for part in ("DWPopUp(words: EQWords.Advanced.type(f.kind).titled,", "DWSegmented(options: [EQChannel.all, .left, .right],",
                 "EQPageSwitch(words: EQWords.Editor.on,", "DWButtonStyle(kind: .danger,",
                 "edit(EQEditorRules.changingKind(f, to: kind), output)", "eq.setFilter(page.id, on: now, for: output)"):
        assert part in editor, part
    #? (R17's review) the type it is already, chosen again, changes nothing: what is typed stays, the filter isn't edited
    assert ("Button { guard kind != f.kind else { return } editedElsewhere() "
            "edit(EQEditorRules.changingKind(f, to: kind), output) }") in editor
    #? the import's For the look's pop-up, the choice the preview's own (nothing imported until Import)
    imported = flat(member(code(source("EQ/EQImport.swift")), "private func preview"))
    assert "DWPopUp(words: shown," in imported and "Button { chosen = o.key }" in imported
    assert "eq." not in imported.replace("eq.settings", "").replace("eq.route", "").replace("eq.output(", "").replace(
        "eq.setting(", "").replace("eq.rate(", ""), "the preview only reads"


def test_the_eqs_pieces_are_flat_on_the_phone_and_the_docks_on_the_mac():
    pieces = code(source(PIECES))
    for part in ("enum EQPageLook", "struct EQPageScroll<Content: View>: View", "struct EQPageGroup<Content: View>: View",
                 "struct EQPageNote: View", "struct EQPageTitle: View", "struct EQChoiceRow: View", "struct EQGoRow: View",
                 "struct EQPageSwitch: View", "func eqPageRow", "func eqCurveWell"):
        drawn = member(pieces, part)
        #? (R1c) the phone draws no face: no well, no box, no card - the page's own ground under its groups
        for face in ("DWWell(", "strokeBorder", "DWPalette.card", "boxShape", "DWRaised", "buttonShape", "DWPalette.well"):
            assert face not in phone_half(drawn), (part, face)
    #? the Mac's: the dock's group (a legend in a box's edge), the dock's type, the curve in its well
    group = member(pieces, "struct EQPageGroup<Content: View>: View")
    assert "DockGroup(legend: legend, asIs: asIs)" in mac_half(group) and "PhoneGroup(legend: legend, asIs: asIs)" in phone_half(group)
    well = member(pieces, "func eqCurveWell")
    assert "padding(EQPageLook.curveWell) .background { DWWell() }" in flat(mac_half(well))
    assert flat(phone_half(well)).strip() == "self"
    assert "DockType.title" in flat(member(pieces, "struct EQPageTitle: View"))
    row = member(pieces, "func eqPageRow")
    assert ".lookHeight(PhoneLook.goRow)" in phone_half(row) and "DWRule(colour: DWPalette.groupRule)" in phone_half(row)
    #? a shared file: the Mac's halves are the dock's pieces, never App/Mac's own
    for mac in ("Typeface.Mac", "DWCorners.Mac", "MacLook", "MacGroupBox", "macRowSize", "MacTable"):
        assert mac not in pieces, mac


# ----------------------------------------------------------------------------- typing, choosing

TYPED = {"EQ/EQCorrectionScreen.swift": 1, "EQ/EQFilterEditor.swift": 1, "EQ/EQNameAlert.swift": 1}


def test_every_place_you_type_on_the_eqs_pages_is_the_looks_well():
    files = phone_look.typing_files()
    for name, count in TYPED.items():
        places = phone_look.boxes(files, name)
        assert len(places) == count, name
        for line, dress, holders in places:
            #? the look's well on the phone (DWWellField, through HoldoutField), and HoldoutField's own on the Mac
            assert phone_look.box_of(dress, holders) == phone_look.WELL, (name, line, holders)
            assert ".modifier(HoldoutField(" in dress, (name, line)
    holdout = flat(member(code(source("You/DebugView.swift")), "struct HoldoutField<Field: Hashable>: ViewModifier"))
    assert ".textFieldStyle(.plain)" in mac_half(holdout) and "DWWell(focused: focus.wrappedValue == field)" in mac_half(holdout)
    #? the name is a sheet of the look's, with Cancel (Escape) and Save, the refusal shown in place - no alert
    sheet = flat(code(source("EQ/EQNameAlert.swift")))
    assert ".appSheet(item: $ask) {" in sheet and ".macSheet()" in sheet and ".alert(" not in sheet
    assert "Button(asked.cancel.titled, action: close) .escapeCloses()" in sheet
    #? (R17's review) the refusal said to VoiceOver too, as the alert's message was; Save once - Return in the field and
    #? Save's own key both press it; while the sheet is up the dock's Escape stands aside, so Escape is the sheet's
    #? Cancel alone; on the Mac a small sheet (EQMacPage.nameSheet), never the window's height
    assert ("private func save() { guard !saved.done else { return } if let refused = asked.done(text) { problem = refused "
            "EQModel.say(refused) } else { saved.done = true close() } }") in sheet
    assert ".onSubmit(save)" in sheet and "ToolbarItem(placement: .confirmationAction) { Button(action: save) {" in sheet
    assert "@State private var saved = SaveOnce()" in sheet and "private final class SaveOnce { var done = false }" in sheet
    assert ".dockHoldsEscape(ask != nil) .appSheet(item: $ask) {" in sheet
    assert ".macSheet() .sizedSheet(EQMacPage.nameSheet)" in sheet
    #? (R17's review) Correction's search: a search field to VoiceOver, its ✕ there once something is typed - a flat
    #? glyph, the field's end, "Clear" to VoiceOver - its well the field's and the ✕'s both (HoldoutField round them)
    search = flat(member(code(source("EQ/EQCorrectionScreen.swift")), "var body: some View"))
    assert ".accessibilityAddTraits(.isSearchField)" in search
    assert ('if !text.isEmpty { Button { text = "" } label: { Image(systemName: Platform.mac ? "xmark.circle.fill" : '
            '"xmark")') in search
    assert (".frame(minWidth: EQPageLook.clear) .contentShape(DWTarget(face: Rectangle())) } .buttonStyle(.plain) "
            ".accessibilityLabel(SearchWords.clear) } } .modifier(HoldoutField(focus: $typing, field: .search))") in search
    #? the field's red over the well's own colour, the problem's line under it
    editor = flat(code(source("EQ/EQFilterEditor.swift")))
    assert (".foregroundStyle(problem == nil ? DWPalette.fieldText : DWPalette.redChipText) .focused($focus, equals: field) "
            ".submitLabel(.done) .onSubmit { commit(field, output) } .modifier(HoldoutField(focus: $focus, field: field))") in editor


HOOKS = re.compile(r"\.(onAppear|task|onChange|onDisappear)\b")


def test_a_choice_is_made_only_by_a_tap():
    """A preset, None, a correction: chosen only when its row is tapped - never by opening the page, nor by anything that
    runs as it shows or changes."""
    for name in ("EQ/EQPresetsScreen.swift", "EQ/EQCorrectionScreen.swift"):
        text = code(source(name))
        calls = list(re.finditer(r"\beq\.(choose|use)\(", text))
        assert calls, name
        for call in calls:
            head = phone_look.blocks_around(text, call.start())[0][1]
            assert re.search(r"EQChoiceRow\((?:[^()]|\([^()]*(?:\([^()]*\))?[^()]*\))*\)\s*$", head), (name, head[-80:])
        for hook in HOOKS.finditer(text):
            opening = text.find("{", hook.end())
            if opening < 0:
                continue
            assert not re.search(r"\beq\.(choose|use)\(", block(text, opening)), (name, hook.group(0))
    row = member(code(source(PIECES)), "struct EQChoiceRow: View")
    assert "Button(action: choose)" in row and len(re.findall(r"\bchoose\b", row)) == 2, "chosen by its tap alone"
    assert not HOOKS.search(row)
    #? a profile is used by Use for … alone
    profile = code(source("EQ/EQProfileScreen.swift"))
    assert profile.count("eq.use(") == 1 and "eq.use(correction, for: output)" in member(profile, "private func use")
    use = member(profile, "private func useButton")
    assert flat(use).strip().startswith("Button { use(correction, for: output) } label: {")
    assert profile.count("use(correction, for: output)") == 2


# ----------------------------------------------------------------------------- the dock's 400

#? the Mac's sizes the rows are worked out at: Typeface.Mac's .small (12) for `.s` and `.btn.sm` (medium), .base (13) for
#? a checkbox's words, a checkbox 13 wide, a small button 8 either side, an SF Symbol taken at 1.3 of its words' size
SMALL, BASE, BOX, SIDE, SYMBOL = 12, 13, 13, 8, 1.3


def small_button(words: str, symbol: bool = False) -> float:
    return 2 * SIDE + fonts.words(words, SMALL, "medium") + (6 + SYMBOL * SMALL if symbol else 0)


def test_the_macs_header_and_rows_fit_the_dock():
    core = (CORE / "MacLook.swift").read_text(encoding="utf-8")
    assert float(re.search(r"public static let panelWidth: Double = (\d+)", core).group(1)) == 400
    words = (CORE / "EQWords.swift").read_text(encoding="utf-8")
    phone_words = (CORE / "EQPhonePage.swift").read_text(encoding="utf-8")
    page = (CORE / "EQMacPage.swift").read_text(encoding="utf-8")
    assert 'public static let output = "Output"' in phone_words and 'public static let on = "EQ on"' in phone_words
    assert 'public static let prompt = "Find your headphones"' in words
    assert 'public static let findHeadphones = EQWords.Picker.prompt + "…"' in page
    assert 'public static let chooseOne = "Choose a correction…"' in page
    #? the header: 12 in from each side, 6 between its five (Output, the output, the Spacer, EQ on, the •••) - the
    #? output's name has what's left, cut short past it: (R17's review) less the pop-up's own sides and its caret (8
    #? wide, 6 from the words) where there are other outputs
    header = 400 - 2 * 12
    fixed = (fonts.words("Output", SMALL) + 4 * 6 + BOX + 6 + fonts.words("EQ on", BASE)
             + 2 * SIDE + SYMBOL * SMALL)
    caret = float(re.search(r"\.frame\(width: (\d+), height: 4\)", source("Look/DWPopUp.swift")).group(1))
    assert header - fixed - (2 * SIDE + 6 + caret) >= 180, header - fixed - (2 * SIDE + 6 + caret)
    #? a group's row: (R17's review) the page's 12 - the dock header's, EQPageLook.macSide - and the group's 12 either side
    assert "static let macSide: CGFloat = DockLook.headerSide" in source(PIECES)
    assert "static let headerSide: CGFloat = 12" in source("Player/MacPanels.swift")
    row = 400 - 2 * 12 - 2 * 12
    for find in ("Find Your Headphones…", "Choose a Correction…"):  # (Title Case, 2 Dec) as drawn, titled
        #? Correction's: the button, and at least 140 for the correction's name beside it
        assert row - 8 - small_button(find) >= 140, (find, row - 8 - small_button(find))
    #? Tone's: Preset, its value's button (its words 140 at most - EQPageLook.macValueMost - its sides, the gap of 6
    #? and its chevron), the Spacer, Save as Preset… - 8 between each, the Spacer's two included
    most = float(re.search(r"static let macValueMost: CGFloat = (\d+)", source(PIECES)).group(1))
    assert most == 140
    button = 2 * SIDE + most + 6 + SYMBOL * SMALL
    tone = fonts.words("Preset", SMALL) + 3 * 8 + button + small_button("Save as Preset…")
    assert tone <= row, tone
    #? and EQPagePieces' words say the same: about 180 for the button (M PLUS 1, 1 Dec: 181 before), about 143 for its
    #? words
    room = row - fonts.words("Preset", SMALL) - 3 * 8 - small_button("Save as Preset…")
    assert (round(room), round(room - (button - most))) == (180, 143), room
    said = re.sub(r"\s*///\s*", " ", source(PIECES))
    assert "leave about 180 for the button" in said and "the words about 143" in said
    #? (R17's review) a filter's row: the box's sides (10 each), its checkbox, 8 to the type, 8 either side of the
    #? Spacer - and the ear always shown at the longest type, the width cut first ("High shelf", a 5-digit frequency
    #? with its decimal, a gain of two digits)
    filters = row - 2 * 10 - BOX - 8 - fonts.words("High shelf", BASE) - 2 * 8
    assert fonts.readout("19999.9 Hz · -24.0 dB · Right", 11.5) <= filters, filters
    #? Advanced's: Add Filter, Import…, Paste (iOS's own button, its glyph and words) and Export…, 6 apart
    buttons = (small_button("Add Filter") + small_button("Import…") + small_button("Paste", symbol=True)
               + small_button("Export…") + 3 * 6)
    assert buttons <= row, buttons


def test_the_docs_say_what_to_check():
    #? docs/ios.md's checks for R17 (625-630), between R16's and R18's, each not done yet, the last both phones; the EQ's
    #? guide says how the Mac draws it, and nothing says a swipe the pages no longer have
    docs = (REPO / "docs" / "ios.md").read_text(encoding="utf-8")
    order = [docs.index(heading) for heading in ("#### The Mac's dock tabs (617-624)", "#### The EQ on both devices (625-630)",
                                                 "#### Sheets, faces and banners (631-638)")]
    assert order == sorted(order)
    section = docs[order[1]:order[2]]
    for number in range(625, 631):
        assert re.search(rf"^- \*\*{number} [^*]+\.\*\* \*\*Not done yet\.\*\*", section, re.M), number
    assert "- **630 Both phones.** **Not done yet.**" in section
    guide = docs[docs.index("\n## EQ\n"):docs.index("\n## The lock screen and interruptions\n")]
    assert "**On the Mac** the EQ tab is drawn the Mac's way, with no bar." in guide
    for gone in ("swipe one for **Rename**", "on the Mac,\nswipe it", "swipe it for **Delete**"):
        assert gone not in guide, gone
    #? (R17's review) your presets swipe on the phone again; the way back names the page under it; the Mac's row's ear
    assert "swipe one left, or touch and hold it (on the Mac, right-click\nit), for **Rename** or **Delete**" in guide
    assert "(**‹ EQ**, or **‹ Correction** on\na correction's page opened from the picker)" in guide
    assert "**Left** or **Right** before the width there" in guide
    assert "Swipe a preset of yours left for\n    **Rename** and **Delete**, as before" in section
    assert "(it was a swipe)" not in section and "Return saves it once." in section
