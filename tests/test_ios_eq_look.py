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
        "private func correctionCard": "fc7ba56cff42e003",
        "private func suggestionRow": "6a7b0d6b6551d0c9",
        "private func cardAdvancedRows": "cae81bac2031b45e",
        "private func toneCard": "14fb36cad8a6fe31",
        "private func preampCard": "8fa031624fd4c5e0",
        "private func othersCard": "6ed158d7b3a708bf",
        "private func cardNote": "8114c86d0a26883c",
        "private static func cardColour": "15cdbcc9c7283d84",
        "private func onSwitch": "1add60ebcbe831e7",
        "static func folds": "6a7869e6bf99cb01",
        "struct EQPhoneFilterRow: View": "b19f1970e72bbad3",
        "struct EQCardRowStyle: ButtonStyle": "ffa8fabe09aa03a5",
        "struct EQCardRowBody: View": "21acd78a0400a874",
        "struct EQButtonWords: View": "209cdc0e9314cbb8",
        "struct EQMoreLook: ViewModifier": "29af9dcf928496fe",
    },
    "EQ/EQOutputViews.swift": {"struct EQOutputButton: View": "db1747af7b2b691b"},
}
#? the sliders and the curve, whole: R17 frames them, and changes neither
PHONE_FILES = {"EQ/EQSliders.swift": "cd915485d139744a", "EQ/EQCurveView.swift": "e125335b100e33dd"}
#? the page's top in Now Playing's sheet, and pushed on You's stack: as R3b left them
PHONE_TOPS = {"if let sheet {": "cdfd36b409040fdb", "} else {": "092f15cfad895e0b"}


def digest(text: str) -> str:
    return hashlib.sha256(flat(text).strip().encode()).hexdigest()[:16]


def test_the_phones_eq_page_is_as_r3b_drew_it():
    found = {name: {part: digest(member(code(source(name)), part)) for part in parts}
             for name, parts in PHONE_PARTS.items()}
    assert found == PHONE_PARTS
    assert {name: digest(code(source(name))) for name in PHONE_FILES} == PHONE_FILES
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
    assert "EQScreenRules.showsOthers(page) ? EQScreenRules.others(eq.settings, shown: output.key, device: Platform.device)" in header
    #? the page: the curve in its well, then the groups, the Advanced checkbox and Forget This Output
    page = flat(member(screen, "private func dockPage"))
    order = [page.index(part) for part in ("return EQPageScroll {", "dockCurve(", "dockCorrection(", "dockTone(",
                                           "if advanced { dockFilters(", "dockPreamp(",
                                           "DWCheckbox(words: EQWords.Advanced.title,", "eq.advanced = now",
                                           "EQPageNote(EQWords.Advanced.footer)", "askForget(key, isPage: true)",
                                           "DWButtonStyle(kind: .danger, size: .small)")]
    assert order == sorted(order), order
    curve = flat(member(screen, "private func dockCurve"))
    assert "handles: advanced ? handles(output, correction: setting.correction) : nil, well: true) .eqCurveWell()" in curve
    for part, legend in (("private func dockCorrection", "EQWords.Correction.header"),
                         ("private func dockTone", "EQWords.Tone.header"),
                         ("private func dockFilters", "EQWords.Advanced.title"),
                         ("private func dockPreamp", "EQWords.Preamp.header")):
        assert f"EQPageGroup(legend: {legend}," in flat(member(screen, part)), part
    #? Correction's row: the correction, where it's from, the drawing's button to the picker; one element
    correction = flat(member(screen, "private func dockCorrection"))
    assert "let find = EQWords.Correction.find(output)" in correction and "Button(find) { push(.correction(key)) }" in correction
    assert ".accessibilityElement(children: .ignore) .accessibilityLabel(EQWords.Correction.header)" in correction
    assert ".accessibilityAction { push(.correction(key)) }" in correction
    #? the suggestion: Not now beside it, one element with Not now its action
    suggestion = flat(member(screen, "private func dockSuggestion"))
    assert "Button(EQWords.Correction.notNow) { eq.mark(.notNow, for: output) }" in suggestion
    assert ".accessibilityAction(named: EQWords.Correction.notNow) { eq.mark(.notNow, for: output) }" in suggestion
    assert ".onAppear { eq.mark(.shown, for: output) }" in suggestion
    #? the filters: a box of rows at Row Size, Add Filter, Import…, Paste and Export… as `.btn.sm`s
    filters = flat(member(screen, "private func dockFilters"))
    assert ".clipShape(DWCorners.boxShape) .overlay(DWCorners.boxShape.strokeBorder(DWPalette.line, lineWidth: 1))" in filters
    order = [filters.index(part) for part in ("EQDockFilterRow(row: row,", "Button(EQWords.Advanced.addFilter)",
                                              "EQImportRows(page: pageID, key: key)", "EQExportMenu(",
                                              ".buttonStyle(DWButtonStyle(size: .small))")]
    assert order == sorted(order), order
    row = flat(member(screen, "struct EQDockFilterRow: View"))
    for part in ("DWCheckbox(words: EQWords.Advanced.switchSaid(row.number),", "showsWords: false)", ".dockRowHeight()",
                 ".lineLimit(1)", ".help(", ".accessibilityElement(children: .ignore)", ".accessibilityAction { open() }",
                 ".accessibilityAction(named: EQWords.Advanced.delete, delete)"):
        assert part in row, part
    #? the Mac's page in the look's pieces alone: no List, no system type or colours, no swipes
    raw = source(SCREEN)
    region = code(raw)[raw.index("// MARK: the Mac's page (R17"):raw.index("// MARK: the phone's groups")]
    region += member(screen, "struct EQDockFilterRow: View")
    assert not old_look(region), old_look(region)
    assert not SYSTEM.search(region), SYSTEM.search(region).group(0)
    #? EQDoneButton is the sheet's Done alone; DockDone's definition is left, used nowhere now
    route = code(source("EQ/EQRoute.swift"))
    assert "DockDone(" not in route and "inSidePanel" not in route[route.index("private struct EQDoneButton"):]
    assert "struct DockDone: View {" in code(source("Player/MacPanels.swift"))


# ----------------------------------------------------------------------------- the pushed pages, both devices

#? the old look's and the system's holders: none on the EQ's pages now
SYSTEM = re.compile(r"\bList\s*\{|\bForm\s*\{|\bSection\s*\{|\bPicker\(|\.pickerStyle\(|PrimaryFace|\.searchable\(|"
                    r"\.listStyle\(|\.swipeActions|\.alert\(|LabeledContent|\.bordered|\.borderless")
R17_FILES = ["EQ/EQPagePieces.swift", "EQ/EQPresetsScreen.swift", "EQ/EQCorrectionScreen.swift",
             "EQ/EQProfileScreen.swift", "EQ/EQFilterEditor.swift", "EQ/EQImport.swift", "EQ/EQNameAlert.swift",
             "EQ/EQOutputViews.swift"]
#? each pushed page: its own page's name on the Mac (the bar that said it hidden there), `‹ EQ` in the dock
PUSHED = {"EQ/EQPresetsScreen.swift": "EQWords.Presets.title", "EQ/EQCorrectionScreen.swift": "EQWords.Picker.title",
          "EQ/EQProfileScreen.swift": "page.name", "EQ/EQFilterEditor.swift": "title"}


def test_the_pushed_pages_are_drawn_from_the_eqs_pieces():
    for name in R17_FILES:
        text = code(source(name))
        assert not old_look(text), (name, old_look(text))
        assert not SYSTEM.search(text), (name, SYSTEM.search(text).group(0))
    for name, title in PUSHED.items():
        body = flat(member(code(source(name)), "var body: some View"))
        assert body.index("EQPageScroll {") < body.index(f"EQPageTitle(words: {title})"), name
        assert ".eqDoneButton() .dockBack(inSidePanel ? EQWords.nowPlaying : nil)" in body, name
        assert "@Environment(\\.inSidePanel) private var inSidePanel" in code(source(name)), name
    #? an output's own page, pushed on the dock's stack, `‹ EQ` too; the dock's root none
    top = flat(member(code(source(SCREEN)), "private func top"))
    assert ".dockBack(opened == .now ? nil : EQWords.nowPlaying)" in top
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
    assert profile.count("Button(EQWords.Picker.tryAgain) { attempt += 1 } .buttonStyle(DWButtonStyle(size: .small))") == 1
    #? the filter's editor: Type the look's pop-up, Ear its segments, On the switch or the checkbox, Delete the red
    editor = flat(code(source("EQ/EQFilterEditor.swift")))
    for part in ("DWPopUp(words: EQWords.Advanced.type(f.kind),", "DWSegmented(options: [EQChannel.all, .left, .right],",
                 "EQPageSwitch(words: EQWords.Editor.on,", "DWButtonStyle(kind: .danger,",
                 "edit(EQEditorRules.changingKind(f, to: kind), output)", "eq.setFilter(page.id, on: now, for: output)"):
        assert part in editor, part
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
    assert "DockGroup(legend: legend)" in mac_half(group) and "PhoneGroup(legend: legend)" in phone_half(group)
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
    assert "Button(asked.cancel, action: close) .escapeCloses()" in sheet
    assert "if let refused = asked.done(text) { problem = refused } else { close() }" in sheet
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
    #? output's name has what's left, cut short past it
    header = 400 - 2 * 12
    fixed = (fonts.words("Output", SMALL) + 4 * 6 + BOX + 6 + fonts.words("EQ on", BASE)
             + 2 * SIDE + SYMBOL * SMALL)
    assert header - fixed >= 200, header - fixed
    #? a group's row: the page's 14 and the group's 12 either side
    row = 400 - 2 * 14 - 2 * 12
    for find in ("Find your headphones…", "Choose a correction…"):
        #? Correction's: the button, and at least 140 for the correction's name beside it
        assert row - 8 - small_button(find) >= 140, (find, row - 8 - small_button(find))
    #? Tone's: Preset, its value's button (its words 160 at most - EQPageLook.macValueMost), Save as Preset…
    most = float(re.search(r"static let macValueMost: CGFloat = (\d+)", source(PIECES)).group(1))
    tone = fonts.words("Preset", SMALL) + 8 + 2 * SIDE + most + 6 + SYMBOL * SMALL + 8 + small_button("Save as Preset…")
    assert tone <= row, tone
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
