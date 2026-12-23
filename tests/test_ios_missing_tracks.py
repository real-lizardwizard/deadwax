"""
Every missing track (2 Dec - notes/ios.md "Every missing track (2 Dec)"; the spec deadwax-plans/missing-tracks.md, the
drawing iSourcesMissing.dc.html). James, 1 Dec: "when a source is missing a bunch of tracks, it just says "and x more"
but I would like to be able to click or tap on that to see exactly what's missing" - and of the web: "apps only".

What a source card's amber line opens to is Core's (Sources.missingList - MissingTracksTests); this holds how
SourceCardView - the phone's alone since the Mac's album page drew a table in its place (Mac Sources on the page, S2) -
draws it, its Swift read as text as the other look tests read it:

- The line is a button only where it opens to something (Sources.missingList): one to three missing, or a count with no
  names, is the plain words it was.
- Its open state is its own (`missingOpen`), apart from the score's "why" (`open`): both can be open at once.
- A tap toggles it and does nothing else - never a Get: the card's Get button is the only thing on it that gets.
- The whole line is the target, 44 tall at least on the phone; for VoiceOver one button, the line as it reads,
  collapsed or expanded, and the hint.
- Open: a heading per disc only where the list has them, each a header; each row its number in the readout face, grey,
  right-aligned in its column, on the title's first baseline, read as "Track 3, ..."; what an older server counted but
  didn't name a plain grey "and N more" - never a button, never a name.
- (After review) Each row numbered on its own disc, a second disc's from 1: the sheet builds Sources.DiscNumbers once
  per answer from the release searched for and hands it to every card. And the hint only while the list is closed.
- No scroll, sheet or popover of its own: the card grows in the list of cards.
- Not kept across a new search: the cards are drawn only from an answer, and a search under way stands in their place.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_missing_tracks_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")


def kept(text: str) -> str:
    """The source with its comments blanked, its literals kept."""
    return reader.views(text)[0]


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def body(code: str, start: str) -> str:
    """The text from `start` to the end of the declaration it opens, by its braces."""
    at = code.index(start)
    opened = code.index("{", at)
    depth = 0
    for i in range(opened, len(code)):
        depth += {"{": 1, "}": -1}.get(code[i], 0)
        if depth == 0:
            return code[at:i + 1]
    raise AssertionError(f"unclosed: {start}")


def card() -> str:
    return flat(kept((APP / "Get" / "SourceCardView.swift").read_text(encoding="utf-8")))


def missing_block(code: str) -> str:
    """The card's missing line, from `if let line = Sources.missingList...` to the "why" after it."""
    the_card = body(code, "private var card: some View {")
    return the_card[the_card.index("if let line = Sources.missingLine(candidate) {"):the_card.index("if open {")]


def test_the_line_is_a_button_only_where_it_opens_to_something():
    code = card()
    block = missing_block(code)
    # a list to open: the button, and the list under it while open
    assert block.startswith("if let line = Sources.missingLine(candidate) { if let list = Sources.missingList(candidate, "
                            "numbers: numbers) "
                            "{ VStack(alignment: .leading, spacing: 0) { missingButton(line, list) if missingOpen { "
                            "missingTracks(list) } } } else { Text(line) .font(SourceCardLook.small) "
                            ".foregroundStyle(DWPalette.amberText) .fixedSize(horizontal: false, vertical: true) } }"), block
    # the plain line is words alone: nothing to tap
    plain = block[block.index("} else {"):]
    for tappable in ("Button", "onTapGesture", "missingOpen", "contentShape"):
        assert tappable not in plain, tappable
    # the button is made in one place, from a list
    assert code.count("missingButton(") == 2 and code.count("Sources.missingList(") == 1


def test_its_open_state_is_its_own_apart_from_the_why():
    code = card()
    assert "@State private var open = false" in code and "@State private var missingOpen = false" in code
    # the score toggles the why; the line toggles the list - each its own
    score = body(code, "private func score(_ percent: Double) -> some View {")
    assert "Button { open.toggle() } label: {" in score and "missingOpen" not in score
    button = body(code, "private func missingButton(")
    assert "return Button { missingOpen.toggle() } label: {" in button
    assert not re.search(r"(?<![\w.])open\b", button), "the line reads or sets the why's state"
    assert "if missingOpen { missingTracks(list) }" in code and "if open { reasons(percent) }" in code
    # nothing else sets either
    assert re.findall(r"(?<!var )missingOpen(?:\.toggle\(\)| = )", code) == ["missingOpen.toggle()"]
    assert re.findall(r"(?<!var )(?<![\w.])open(?:\.toggle\(\)| = )", code) == ["open.toggle()"]


def test_a_tap_on_the_line_never_gets():
    code = card()
    button = body(code, "private func missingButton(")
    action = button[button.index("return Button {") + len("return Button {"):button.index("} label: {")]
    assert action.strip() == "missingOpen.toggle()", action
    # the card's Get is the only thing that gets
    assert code.count("onGet") == 2 and "Button(SourcesWords.get.titled, action: onGet)" in code
    for part in ("private func missingButton(", "private func missingTracks(", "private func missingRow("):
        assert "onGet" not in body(code, part) and "Get" not in re.sub(r"SourcesWords\.\w+", "", body(code, part)), part


def test_the_whole_line_is_the_target_and_one_button_for_voiceover():
    button = body(card(), "private func missingButton(")
    # the line's words (closed as before, open "Missing 10 tracks") and the caret turned while open, on their first line
    assert "let said = missingOpen ? list.line : line" in button
    assert ("HStack(alignment: .firstTextBaseline, spacing: SourceCardLook.lineGap) { Text(said) "
            ".font(SourceCardLook.small) .foregroundStyle(DWPalette.amberText)") in button
    #? (V3c's removal) the caret on the phone's scaled words alone: the Mac's 12 went with the Mac's card, which no Mac
    #? path has drawn since S2
    assert ("DWCaret(colour: DWPalette.amberText) .rotationEffect(.degrees(missingOpen ? 180 : 0)) "
            ".centredOnWords(scaledLineWords)") in button
    # 44 at least on the phone (the look's target, 0 on the Mac), the whole of it a target
    assert ".frame(minHeight: CGFloat(DWLook.here.target)) .contentShape(Rectangle())" in button
    # one button: the line as it reads, collapsed or expanded, and what a tap does - only while it shows the list (open,
    # a tap hides it: no hint then)
    assert (".accessibilityElement(children: .ignore) .accessibilityLabel(said) "
            ".accessibilityValue(missingOpen ? SourcesWords.expanded : SourcesWords.collapsed) "
            '.accessibilityHint(missingOpen ? "" : SourcesWords.missingHint) .accessibilityAddTraits(.isButton)') in button
    assert card().count("SourcesWords.missingHint") == 1
    words = kept((CORE / "Sources.swift").read_text(encoding="utf-8"))
    assert 'public static let missingHint = "Shows every missing track"' in words


def test_the_open_list_draws_what_core_gives_it():
    code = card()
    tracks = body(code, "private func missingTracks(")
    # a heading per disc only where the list has them, each a header, none above the first
    assert ("ForEach(list.discs) { (disc: Sources.MissingDisc) in if list.headings { Text(SourcesWords.disc(disc.number).titled) "
            ".font(SourceCardLook.extraSmall) .foregroundStyle(DWPalette.t3)") in tracks
    assert ".padding(.top, disc.id == 0 ? 0 : SourceCardLook.discAbove)" in tracks
    assert tracks.count("SourcesWords.disc(") == 1 and ".accessibilityAddTraits(.isHeader)" in tracks
    assert "ForEach(disc.rows) { (row: Sources.MissingRow) in missingRow(row) }" in tracks
    # an older server's remainder: plain grey words, last - never a button, never a name of its own
    more = tracks[tracks.index("if list.unnamed > 0 {"):]
    assert more.startswith("if list.unnamed > 0 { Text(SourcesWords.andMore(list.unnamed)) .font(SourceCardLook.small) "
                           ".foregroundStyle(DWPalette.t3)")
    assert "Button" not in tracks and "MissingRow(" not in tracks
    # a row: its number in the readout face, grey, right-aligned in its column, on the title's first baseline; the
    # title in the card's words and colour, one line cut at its end; read as one
    row = body(code, "private func missingRow(")
    #? (V3c's removal) the number in the phone's readout face alone, the Mac's card gone
    assert ("HStack(alignment: .firstTextBaseline, spacing: SourceCardLook.numberGap) { Text(row.shownNumber) "
            ".font(Typeface.Phone.mono(.extraSmall)) "
            ".foregroundStyle(DWPalette.t3) .fixedSize() .frame(minWidth: numberColumn, alignment: .trailing) "
            "Text(row.title) .font(SourceCardLook.small) .foregroundStyle(DWPalette.text) "
            ".lineLimit(typeSize.isAccessibilitySize ? 3 : 1) .truncationMode(.tail)") in row
    assert (".lookHeight(SourceCardLook.missingRow) .accessibilityElement(children: .ignore) "
            ".accessibilityLabel(SourcesWords.missingRow(row))") in row
    # the drawing's numbers, each said where it is drawn
    for constant, value in (("lineGap", "8"), ("missingRow", "26"), ("numberColumn", "18"), ("numberGap", "10"),
                            ("discAbove", "8"), ("discBelow", "2")):
        assert re.search(rf"static let {constant}: (?:CGFloat|Double) = {value} ", code), constant


def test_each_row_is_numbered_on_its_disc_from_the_release_searched_for():
    # (after review) the sheet builds the numbers once per answer, from the release the answer was searched for, and
    # hands them to every card; the card opens its list by them - Core's DiscNumbers, a second disc's from 1
    sheet = flat(kept((APP / "Get" / "SourcesSheet.swift").read_text(encoding="utf-8")))
    found = body(sheet, "@ViewBuilder private func answered(")
    assert ("let numbers = Sources.DiscNumbers(release.tracks) ForEach(shown) { (candidate: Candidate) in "
            "SourceCardView(candidate: candidate, numbers: numbers, ") in found
    # ((Mac Sources on the page, S2) and the Mac's album page's table, built where its rows are - from the same search's
    # release, once a draw as the cards' are: the cards' or the table's, never both, `list` choosing)
    assert sheet.count("Sources.DiscNumbers(") == 2
    table = body(sheet, "private var pageTable: SourcesTable? {")
    assert "let release = search.release" in table and "numbers: Sources.DiscNumbers(release.tracks)," in table
    code = card()
    assert "let numbers: Sources.DiscNumbers" in code
    assert code.count("numbers: numbers") == 1 and "Sources.missingList(candidate, numbers: numbers)" in code
    # the release is the answer's own: one search holds both
    #? (F4c) in one value, the answer beside what was searched for (Core's SourcesFound)
    assert "answered(found)" in sheet and "let release = found.release" in found


def test_the_card_grows_with_no_scroll_sheet_or_popover_of_its_own():
    code = card()
    for own in (r"\bScrollView\b", r"\.sheet\(", r"\.popover\(", r"\.fullScreenCover\(", r"(?<![\w.])List\b",
                r"\bDisclosureGroup\b"):
        assert not re.search(own, code), own


def test_a_new_search_starts_every_card_closed():
    # the cards are drawn only from an answer; a search under way ("Looking for…") stands in their place, so each
    # answer's cards are new, their open states (the why's and the list's) closed
    sheet = flat(kept((APP / "Get" / "SourcesSheet.swift").read_text(encoding="utf-8")))
    content = body(sheet, "@ViewBuilder private var content: some View {")
    assert content.index("if search.pending {") < content.index("} else if let found = search.found { answered(found)")
    assert sheet.count("SourceCardView(") == 1
    found = body(sheet, "@ViewBuilder private func answered(")
    assert "ForEach(shown) { (candidate: Candidate) in SourceCardView(" in found
    # and nothing of a card's open states is kept outside it
    code = card()
    assert "@Binding" not in code and "@Environment(SourcesSearch" not in code
