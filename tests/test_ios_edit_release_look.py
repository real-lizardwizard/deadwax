"""
The Mac editor's foot and Release tab after App Design's answers of 3 Dec (slice U4a - notes/ios.md "The Mac editor's
foot (U4a)"; the board MacEditorRelease.dc.html, the answers in u4-build.md winning wherever they differ):

- The foot says the most pressing thing (EditFoot - Core's order, EditReleaseTests): the apply's error, the preview's
  failure, the last apply's own problems, the result, the plan's problems as a count with Show, "Working out what
  Apply would do…", else the tab's line. Show brings the tab's What Apply does into view. Its fit at the narrowest is
  test_ios_needs_look_look's test_the_queue_foot_fits_every_editor.
- The pressings five, then Show N more releases (EditRelease.pressings): a new search or another album folds them,
  nothing else - there is no Show fewer.
- A pressing row its cover, three lines and one height; its whole words, with what is never drawn, on the pointer and
  to VoiceOver.
- Tracks: the chosen pressing's tracks beside your files, as the server paired them, short to what needs a look; the
  files read as Release opens. (U4a's review) Never a verdict on a read that no longer describes the files: a failed
  read says Tags' own words with Look again, one being made or to be made "Reading your files…"; and the first read
  never holds a step in queue mode. (Its second look) A later read that fails holds the steps, and is said over every
  tab - the page's one Look again then, the box's words alone.
- What Apply does open, a line per tag; Show every change adds each file's. (U4a's review) Its problems one list, the
  one the foot counts - (its second look) each sentence once.
- It's fine on each outstanding issue while two or more are left, in both modes; that issue alone sent.
- The phone as it was.

The app's Swift read as text, as the other look tests read it; Core's rules are EditReleaseTests'.
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"
CORE_TESTS = IOS / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_edit_release_look_{name}",
                                                  Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")
fonts = _load("ios_fonts")


def bare(text: str) -> str:
    """The source as code alone: its comments and its literals' contents blanked."""
    return reader.views(text)[1]


def kept(text: str) -> str:
    """The source with its comments blanked, its literals kept."""
    return reader.views(text)[0]


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def body(code: str, start: str) -> str:
    """The text from `start` to the end of the declaration it opens, by its braces."""
    at = code.index(start)
    opened = code.index("{", at)
    return code[at:reader.closing(code, opened) + 1]


def source(name: str) -> str:
    return (APP / name).read_text(encoding="utf-8")


def core(name: str) -> str:
    return (CORE / name).read_text(encoding="utf-8")


def said(name: str, key: str) -> str:
    """A word of Core's, as the app says it: `static let key = "..."` in `name`."""
    found = re.search(rf'static let {key} = "((?:[^"\\]|\\.)*)"', core(name))
    assert found, (name, key)
    return found.group(1)


FOOTER = "Mac/Edit/MacEditFooter.swift"
TAB = "Mac/Edit/MacReleaseTab.swift"
EDITOR = "Mac/Edit/MacAlbumEditor.swift"
MODEL = "Edit/EditAlbumModel.swift"


def look() -> dict:
    """MacReleaseLook's sizes, by name."""
    code = body(bare(source(TAB)), "enum MacReleaseLook {")
    return {name: float(value) for name, value in re.findall(r"static let (\w+): CGFloat = ([\d.]+)", code)}


def track_columns() -> list:
    """The Tracks box's columns, as (title, fixed width or None) - its `tracks(note:)`."""
    code = flat(body(bare(source(TAB)), "private static func tracks(note: MacTable.Width) -> [MacListColumn] {"))
    return [(title, float(width) if width else None) for title, width in re.findall(
        r"MacListColumn\(title: ([\w.\"]+), width: (?:\.fixed\(([\d.]+)\)|\.flexible|note), key: \"[^\"]*\"\)", code)]


# ---- the foot (answer 2)

def test_the_foot_says_the_most_pressing_thing_first():
    footer = bare(source(FOOTER))
    line = flat(body(footer, "private var said: EditFoot.Line {"))
    assert ("case .release: guard let retag = model.retag else { return EditFoot.Line(words: note, tone: .plain) } "
            "return EditFoot.releaseLine(applyError: retag.applyError, previewError: retag.previewError, "
            "appliedProblems: retag.appliedProblems, applied: retag.applied, plan: retag.currentPlan, "
            "planning: retag.flow.planning, line: note)") in line
    # Tags' working out only with something typed to work out and nothing refusing it, as its own preview says it
    assert ("return EditFoot.tagsLine(applyError: tags.applyError, previewError: tags.previewError, applied: "
            "tags.applied, plan: tags.currentPlan, planning: tags.flow.planning && !tags.body.edits.isEmpty && "
            "tags.problems.isEmpty, line: note)") in line
    assert "case .artwork, .lyrics, .delete: return EditFoot.Line(words: note, tone: .plain)" in line
    # the order itself is Core's, and held there
    assert "@Test func theFootSaysTheMostPressingThingFirst()" in (CORE_TESTS / "EditReleaseTests.swift").read_text(
        encoding="utf-8")
    # red, amber, green - the look's own - else the foot's grey
    assert flat(body(footer, "private static func colour(_ tone: EditFoot.Tone) -> Color {")) == (
        "private static func colour(_ tone: EditFoot.Tone) -> Color { switch tone { case .plain: return DWPalette.t3 "
        "case .error: return DWPalette.redChipText case .warning: return DWPalette.amberText "
        "case .done: return DWPalette.greenText } }")
    # both of the foot's lines say it - outside queue mode one row of 48, its words two lines at most
    assert ("HStack(spacing: 8) { let said = self.said Text(said.words) .font(Typeface.Mac.text(.small)) "
            ".foregroundStyle(Self.colour(said.tone)) .lineLimit(2) .fixedSize(horizontal: false, vertical: true) "
            ".help(said.words) showing(said) Spacer(minLength: 8) actions } .frame(height: 48)") in flat(footer)
    # the plan's problems are counted here, never said: What Apply does says them in the server's own words
    assert "problems.first" not in flat(footer) and "problems.joined" not in flat(footer)


def test_show_brings_what_apply_does_into_view():
    footer = flat(bare(source(FOOTER)))
    assert "var show: () -> Void = {}" in footer
    assert flat(body(bare(source(FOOTER)), "@ViewBuilder private func showing(_ said: EditFoot.Line) -> some View {")) == (
        "@ViewBuilder private func showing(_ said: EditFoot.Line) -> some View { if said.shows { "
        "Button(EditRelease.Words.show.titled, action: show) .buttonStyle(DWButtonStyle(size: .small)) "
        ".accessibilityLabel(EditRelease.Words.showSpoken) .fixedSize() } }")
    # the editor's reader holds the tab's scroll and hands the foot the scroll to What Apply does
    editor = flat(bare(source(EDITOR)))
    reading = editor.index("ScrollViewReader { (proxy: ScrollViewProxy) in VStack(alignment: .leading, spacing: 0) {")
    assert editor.index("ScrollView {", reading) < editor.index("MacEditFooter(", reading)
    assert ("MacEditFooter(model: model, album: album, part: showing, queue: queue) { "
            "proxy.scrollTo(MacReleaseTab.whatApplyDoes, anchor: .top) }") in editor
    assert 'static let whatApplyDoes = "whatApplyDoes"' in kept(source(TAB))
    assert "applyBox(plan) .id(Self.whatApplyDoes)" in flat(bare(source(TAB)))
    # Show's words, and its name to VoiceOver
    assert said("EditRelease.swift", "show") == "Show"
    assert said("EditRelease.swift", "showSpoken") == "Show the problems in What Apply does"


# ---- the pressings (answers 3 and 10)

def test_the_pressings_are_five_then_the_rest_on_asking():
    tab = flat(bare(source(TAB)))
    assert ("let list = EditRelease.pressings(retag.candidates, albumRelease: retag.album.releaseMbid, "
            "chosen: retag.selectedId, open: allPressings)") in tab
    assert "ForEach(list.shown) { (candidate: RetagCandidate) in pressingRow(candidate) }" in tab
    assert "ForEach(retag.candidates)" not in tab
    assert ("if list.hidden > 0 { Button { allPressings = true } label: { "
            "Text(EditRelease.Words.showMore(list.hidden).titled) .foregroundStyle(DWPalette.t2) "
            ".frame(maxWidth: .infinity) .frame(height: MacReleaseLook.moreRow)") in tab
    assert "public static let pressingCap = 5" in core("EditRelease.swift")
    # no Show fewer: folded again by a new search, or another album (with Tracks short and each file's changes shut -
    # nothing remembered)
    assert "@State private var allPressings = false" in tab
    assert tab.count("allPressings = false") - 1 == 2 and tab.count("allPressings = true") == 1
    assert (".onChange(of: ObjectIdentifier(retag)) { (_: ObjectIdentifier, _: ObjectIdentifier) -> Void in "
            "allPressings = false allTracks = false showingChanges = false }") in tab
    assert ".onChange(of: retag.flow.searching) { (_: Bool, now: Bool) -> Void in if now { allPressings = false } }" in tab


def test_a_pressing_row_is_its_cover_three_lines_and_one_height():
    row = flat(body(kept(source(TAB)), "private func pressingRow(_ candidate: RetagCandidate) -> some View {"))
    # the 40 square cover, through the Archive's relay, as every square cover is drawn - (U7a-2) its addresses the row's
    # one list, which its click opens full size too (test_ios_cover_full_size.py)
    assert 'let addresses = ArchiveCoverID.addresses(release: release.id, group: candidate.groupMbid ?? "")' in row
    assert ("ArchiveCover(addresses: addresses, size: ArchiveCoverSize.row) "
            ".frame(width: MacReleaseLook.pressingCover, height: MacReleaseLook.pressingCover) "
            ".clipShape(DWCorners.coverShape) "
            ".overlay(DWCorners.coverShape.strokeBorder(MacPalette.coverEdge, lineWidth: 1)) .accessibilityHidden(true)"
            ) in row
    # three lines - an empty one kept, so every row is one height
    assert ('Text(detail.isEmpty ? " " : detail) .font(Typeface.Mac.mono(.label)) .foregroundStyle(DWPalette.t2) '
            ".lineLimit(1)") in row
    assert ('Text(third.isEmpty ? " " : third) .font(Typeface.Mac.text(.label)) .foregroundStyle(DWPalette.t3) '
            ".lineLimit(1)") in row
    assert "let third = EditRelease.thirdLine(release)" in row
    assert (".padding(.leading, MacReleaseLook.pressingInset) .padding(.trailing, 10) "
            ".frame(height: MacReleaseLook.pressingRow)") in row
    assert look()["pressingInset"] == 8
    # the whole words, with its status, full date, packaging and disc titles, on the pointer and to VoiceOver
    assert "let words = EditRelease.pressingRow(release, current: current)" in row
    assert ".help(words) .accessibilityElement(children: .ignore) .accessibilityLabel(words)" in row
    # the three lines fit the one height: the title's line (or the Current chip's 19), the readout's and the label's,
    # 1 between - each line M PLUS 1's hhea line (CoreText's) at its size
    sizes = flat(bare(source("Shared/Typeface.swift")))
    assert "case base = 13" in sizes and "case label = 11.5" in sizes
    assert "public static let chipHeight: Double = 19" in core("MacLook.swift")

    def line(face: str, points: float) -> float:
        ascender, descender, gap = fonts.vertical(face)
        return (ascender - descender + gap) * points

    lines = max(line("MPLUS1-SemiBold", 13), 19) + line("MPLUS1Code-Regular", 11.5) + line("MPLUS1-Regular", 11.5) + 2
    sizes = look()
    assert lines <= sizes["pressingRow"] and sizes["pressingCover"] <= sizes["pressingRow"], lines


# ---- Tracks (answer 11)

def test_tracks_sit_beside_your_files():
    tab = bare(source(TAB))
    whole = flat(tab)
    # under Pressing: under both columns, or between Pressing and the fields
    assert "} tracksBox } else { pressingBox tracksBox fieldsBox coverBox }" in whole
    # the files read as Release opens, for their lengths - TagsModel's own read
    assert (".task(id: model.tags.map { (tags: TagsModel) -> ObjectIdentifier in ObjectIdentifier(tags) }) { "
            "model.tags?.start() }") in whole
    box = flat(body(tab, "@ViewBuilder private var tracksBox: some View {"))
    assert "if let release = retag.selected?.release, !release.media.flatMap(\\.tracks).isEmpty {" in box
    assert "MacGroupBox(legend: EditAlbumPage.Words.tracks)" in box
    # the server's pairing (track_position), never one of the app's
    assert "tracksBeside(EditRelease.tracks(release, plan: plan, lengths: Self.lengths(files)))" in box
    assert 'case trackPosition = "track_position"' in kept(core("Retag.swift"))
    assert "@Test func eachTrackBesideTheFileTheServerPairedItWith()" in (
        CORE_TESTS / "EditReleaseTests.swift").read_text(encoding="utf-8")
    # "Reading your files…" until the lengths are in, a failed read said as Tags says it -
    # test_tracks_never_judge_a_read_that_no_longer_describes_the_files
    assert ("Text(reading ? EditRelease.Words.readingYourFiles : "
            "RetagWords.planningLabel(loadingRelease: retag.flow.loadingRelease))") in box
    assert said("EditRelease.swift", "readingYourFiles") == "Reading your files…"
    # short: the verdict and the lines that need a look; Show all tracks opens the whole table, one way
    beside = flat(body(tab, "@ViewBuilder private func tracksBeside(_ tracks: EditRelease.Tracks) -> some View {"))
    assert "let rows = allTracks ? tracks.rows : tracks.lookAt" in beside
    assert "Text(EditRelease.Words.verdict(tracks))" in beside
    assert "if !allTracks { Button(EditRelease.Words.showAllTracks.titled) { allTracks = true }" in beside
    assert "@State private var allTracks = false" in whole
    assert whole.count("allTracks = true") == 1 and whole.count("allTracks = false") - 1 == 1
    # the box's table is the look's list, used as Tags' is: nothing selected or opened, as tall as its lines
    assert ("selected: .constant(nil), open: { (_: EditRelease.TrackRow) -> Void in }, "
            "menu: { (_: EditRelease.TrackRow) -> EmptyModifier in EmptyModifier() })") in beside
    assert "voice:" not in beside and "controls:" not in beside
    assert (".frame(height: CGFloat(rowSize.boxHeight(rows: rows.count, headings: 0))) "
            ".scrollBounceBehavior(.basedOnSize)") in beside


def _swift(condition: str, state: dict) -> bool:
    """A Swift condition of `||`, `&&`, `!`, `== nil` and `!= nil` over names, evaluated against `state`."""
    python = condition.replace("!= nil", " is not None").replace("== nil", " is None")
    python = python.replace("||", " or ").replace("&&", " and ")
    python = re.sub(r"!(?=[\w(])", " not ", python)
    python = re.sub(r"[A-Za-z_][\w.]*", lambda name: name.group(0) if name.group(0) in ("or", "and", "not", "is", "None")
                    else f"state[{name.group(0)!r}]", python)
    return bool(eval(python, {"state": state}))  # noqa: S307 - the test's own reading of the app's source


def _over_tabs() -> str:
    """EditAlbumModel.readFailedOverTabs's condition, its optional chains and `== true` read as plain names."""
    over = flat(body(bare(source(MODEL)), "var readFailedOverTabs: Bool {"))
    found = re.fullmatch(r"var readFailedOverTabs: Bool \{ (.*) \}", over)
    assert found, over
    return found.group(1).replace("?.", ".").replace(" == true", "")


def test_tracks_never_judge_a_read_that_no_longer_describes_the_files():
    # (U4a's review) the files' read failed - the first or a later one, or the scan's a write or a gap waits for: Tags'
    # own failure words with Look again, never a verdict on the files as they were; the files being read, or to be read
    # again (after Apply, a Get, a gap) while the new preview lands first: "Reading your files…", never a verdict
    box = flat(body(bare(source(TAB)), "@ViewBuilder private var tracksBox: some View {"))
    tags_tab = flat(body(bare(source("Mac/Edit/MacTagsTab.swift")), "@ViewBuilder private var readState: some View {"))
    # the failure is Tags' own, and so is Look again
    own = re.search(r"let failure = (tags\.readFailure \?\? \(.*?\)) if", tags_tab).group(1)
    assert own == "tags.readFailure ?? (tags.flow.readFailed ? model.scan.failure ?? EditWords.readFailed : nil)"
    assert f"let failure = tags.flatMap {{ (tags: TagsModel) -> String? in {own} }}" in box
    look_again = ("Button(EditWords.lookAgain.titled) { Task { await model.lookUp() await tags.readFiles() } } "
                  ".buttonStyle(DWButtonStyle(size: .small)) .disabled(!model.online || tags.reading || "
                  "model.scan.reading)")
    assert look_again in tags_tab
    assert (f"if let failure, let tags {{ ErrorNote(text: failure) if !model.readFailedOverTabs {{ {look_again} }} }} "
            "else if !reading,") in box
    reading = re.search(r"let reading = tags\.map \{ \(tags: TagsModel\) -> Bool in (.*?) \} \?\? true", box).group(1)
    shown = re.search(r"if (failure != nil .*?) \{ MacGroupBox", box).group(1)
    judged = re.search(r"\} else if (!reading), let files = tags\?\.files, let plan \{ tracksBeside\(", box).group(1)
    assert box.count("tracksBeside(") == 1

    def drawn(**given) -> str:
        state = {"tags.files": None, "tags.reading": False, "tags.readFailure": None, "tags.flow.needsRead": False,
                 "tags.flow.readFailed": False, "scan.failure": None, "plan": None, "retag.flow.planning": False}
        state.update({key.replace("_", "."): value for key, value in given.items()})
        # Tags' expression, as read above
        failure = state["tags.readFailure"]
        if failure is None and state["tags.flow.readFailed"]:
            failure = state["scan.failure"] if state["scan.failure"] is not None else "Couldn't read the library."
        state["failure"] = failure
        state["reading"] = _swift(reading, state)
        if not _swift(shown, state):
            return "nothing"
        if failure is not None:
            return "failure"
        if _swift(judged, state) and state["tags.files"] is not None and state["plan"] is not None:
            return "verdict"
        return "reading" if state["reading"] else "planning"

    files, plan = ["01.flac"], "a preview"
    # the first read: out, its preview in first, failed
    assert drawn(tags_reading=True, retag_flow_planning=True) == "reading"
    assert drawn(tags_reading=True, plan=plan) == "reading"
    assert drawn(tags_readFailure="Couldn't read the files.") == "failure"
    # after Apply (the files as they were still held): a later read failed - the files' own, or the scan's
    assert drawn(tags_files=files, tags_readFailure="x", tags_flow_needsRead=True, tags_flow_readFailed=True,
                 plan=plan) == "failure"
    assert drawn(tags_files=files, tags_flow_needsRead=True, tags_flow_readFailed=True, plan=plan) == "failure"
    assert drawn(tags_files=files, tags_flow_readFailed=True, scan_failure="deadwax answered 500.",
                 plan=plan) == "failure"
    # ...the new preview in before the read: out, or still to be made
    assert drawn(tags_files=files, tags_reading=True, plan=plan) == "reading"
    assert drawn(tags_files=files, tags_flow_needsRead=True, plan=plan) == "reading"
    # read: the verdict with the preview, its working out without one, nothing with neither
    assert drawn(tags_files=files, plan=plan) == "verdict"
    assert drawn(tags_files=files, retag_flow_planning=True) == "planning"
    assert drawn(tags_files=files) == "nothing"


def test_the_files_first_read_never_holds_a_step():
    # (U4a's review) Release opening reads the files (TagsModel.start): a first read never closes ‹, Skip or Next album.
    # The step gate reads the flows' wait for a read and the scan's own reading - never the files' read itself - and a
    # first read only lands (flow.read) or fails (flow.couldNotRead, which ends only a wait there is). Core's
    # theFilesFirstReadNeverHoldsAStep holds the flow's part
    gate = flat(body(bare(source(MODEL)), "var stepGate: NeedsLook.StepGate {"))
    assert gate == ("var stepGate: NeedsLook.StepGate { NeedsLook.StepGate(online: online, busy: writing || marking || "
                    "following > 0, reading: scan.reading, needsRead: retag?.flow.needsRead == true || "
                    "tags?.flow.needsRead == true, deletePending: unansweredDelete != nil) }")
    tags = bare(source("Edit/TagsModel.swift"))
    assert flat(body(tags, "func start() {")) == (
        "func start() { guard !started else { return } started = true Task { await readFiles() } }")
    assert re.findall(r"flow\.\w+\(", flat(body(tags, "func readFiles() async {"))) == ["flow.read(",
                                                                                         "flow.couldNotRead("]
    assert ("public mutating func couldNotRead() { guard needsRead else { return } readFailed = true }"
            in flat(bare(core("RetagFlow.swift"))))
    assert "@Test func theFilesFirstReadNeverHoldsAStep()" in (CORE_TESTS / "EditReleaseTests.swift").read_text(
        encoding="utf-8")


def test_a_failed_read_that_holds_the_steps_is_said_on_every_tab():
    # (U4a's second look) a read the step gate waits for that fails keeps the wait (RetagFlow.couldNotRead), so ‹, Skip
    # and Next album stay dimmed: the editor's waits, over every tab, say why - Tags' read as well as the Release's (a
    # Get on Artwork or Lyrics has the files read again; Release's Tracks box is there only with a pressing chosen), in
    # Tags' words where its read failed (EditAlbumModel.readBlocking)
    model = flat(bare(source(MODEL)))
    gate = flat(body(bare(source(MODEL)), "var stepGate: NeedsLook.StepGate {"))
    held = re.search(r"needsRead: (.*?), deletePending:", gate).group(1)
    parts = re.findall(r"(\w+)\?\.flow\.needsRead == true", held)
    assert parts == ["retag", "tags"] and held == " || ".join(f"{part}?.flow.needsRead == true" for part in parts)
    assert ("public mutating func couldNotRead() { guard needsRead else { return } readFailed = true }"
            in flat(bare(core("RetagFlow.swift"))))
    editor = flat(bare(source(EDITOR)))
    waits = flat(body(bare(source(EDITOR)), "@ViewBuilder private var waits: some View {"))
    assert "let failed = model.readFailedOverTabs let unanswered" in waits
    assert "if unanswered || failed {" in waits
    assert "if failed { HStack(spacing: 8) { ReadAgainFailed(model: model) }" in waits
    failed = _over_tabs()

    def shown(**given) -> bool:
        state = {"scan.failure": None, "retag.flow.readFailed": False, "tags.flow.readFailed": False}
        state.update({key.replace("_", "."): value for key, value in given.items()})
        return _swift(failed, state)

    assert not shown()
    for part in parts:
        assert shown(**{f"{part}_flow_readFailed": True}), part
    assert shown(scan_failure="deadwax answered 500.")
    # over the tabs, whichever is open
    assert "MacEditHeader(model: model, album: album, beside: layout.headerBeside) { bar } waits" in editor
    # ...in Tags' words where its read failed, else the scan's
    assert "if tags?.flow.readFailed == true, let said = tags?.readFailure { return said }" in model
    assert "failure = model.readBlocking ?? model.scan.failure" in flat(bare(source("Edit/EditAlbumSheet.swift")))


def test_one_look_again_on_the_page_for_a_failed_files_read():
    # (U4a's second look, App Design) a failed read of the files has one Look again on the page, never two: while the
    # editor's waits say it over the tabs, Release's Tracks box says its words alone; while they don't, the box keeps
    # its own. The files' FIRST read (Release opening, no write or gap before it: needsRead false) failing is the
    # second case - RetagFlow.couldNotRead ends only a wait there is, so readFailed stays false and the waits don't
    # raise it (unless the scan's read failed too, when they say the scan's and theirs reads the files again)
    box = flat(body(bare(source(TAB)), "@ViewBuilder private var tracksBox: some View {"))
    assert box.count("Button(EditWords.lookAgain.titled)") == 1
    assert "if let failure, let tags { ErrorNote(text: failure) if !model.readFailedOverTabs { Button(" in box
    assert ("public mutating func couldNotRead() { guard needsRead else { return } readFailed = true }"
            in flat(bare(core("RetagFlow.swift"))))
    # the waits' Look again reads the scan again, and with it the files (settle -> follow -> TagsModel.albumRead)
    sheet = flat(bare(source("Edit/EditAlbumSheet.swift")))
    assert "lookAgain = { Task { await model.lookUp() } }" in sheet
    model = flat(bare(source(MODEL)))
    assert "retag?.albumRead(fresh) tags?.albumRead(fresh)" in model
    assert ("func albumRead(_ fresh: ScanAlbum) { album = fresh guard started else { flow.read() return } "
            "Task { await readFiles() } }") in flat(bare(source("Edit/TagsModel.swift")))
    over = _over_tabs()
    # the waits' Look again, and the box's, each under its own condition as the source has it
    waits = flat(body(bare(source(EDITOR)), "@ViewBuilder private var waits: some View {"))
    said_over = re.search(r"let failed = (.*?) let unanswered", waits).group(1)
    said_in_box = re.search(r"ErrorNote\(text: failure\) if (.*?) \{ Button\(", box).group(1)

    def buttons(**given) -> int:
        """Look again on the page, Release open with a pressing chosen and the box saying a failure."""
        state = {"scan.failure": None, "retag.flow.readFailed": False, "tags.flow.readFailed": False}
        state.update({key.replace("_", "."): value for key, value in given.items()})
        state["model.readFailedOverTabs"] = _swift(over, state)
        return int(_swift(said_over, state)) + int(_swift(said_in_box, state))

    def raised(**given) -> bool:
        state = {"scan.failure": None, "retag.flow.readFailed": False, "tags.flow.readFailed": False}
        state.update({key.replace("_", "."): value for key, value in given.items()})
        return _swift(over, state)

    # the first read's failure (tags.readFailure said, the flow not waiting): the waits don't raise it - the box's own
    assert not raised()
    # a later read's (after Apply, a Get, a gap - the flow waits, readFailed): the waits' alone
    assert raised(tags_flow_readFailed=True)
    # the scan's a write or a gap waits for, said by the box as Tags' words: the waits'
    assert raised(scan_failure="deadwax answered 500.", tags_flow_readFailed=True)
    # the first read's failure with the scan's failed too: the waits' (the scan's words; their Look again reads both)
    assert raised(scan_failure="deadwax answered 500.")
    for state in ({}, {"tags_flow_readFailed": True}, {"retag_flow_readFailed": True},
                  {"scan_failure": "x"}, {"scan_failure": "x", "tags_flow_readFailed": True}):
        assert buttons(**state) == 1, state


def test_the_tracks_columns_hold_their_words():
    columns = track_columns()
    assert [title for title, _ in columns] == [
        "EditAlbumPage.Words.number", "EditAlbumPage.Words.title", "EditAlbumPage.Words.length",
        "EditRelease.Words.yourFile", "EditRelease.Words.itsLength", '""']
    number, title, length, file, its, note = (width for _, width in columns)
    assert title is None and file is None and note is None
    assert "static let wideTracks = tracks(note: .fixed(160))" in flat(bare(source(TAB)))
    assert "static let narrowTracks = tracks(note: .flexible)" in flat(bare(source(TAB)))
    cell = flat(body(bare(source(TAB)), "@ViewBuilder private func trackCell(_ row: EditRelease.TrackRow, _ column: "
                                        "Int) -> some View {"))
    assert "case 0: Text(row.number).font(Typeface.Mac.mono(.small))" in cell
    assert "case 2: Text(row.length).font(Typeface.Mac.mono(.small))" in cell
    assert "case 4: Text(row.fileLength).font(Typeface.Mac.mono(.small))" in cell
    assert "default: Text(EditRelease.Words.note(row)) .font(Typeface.Mac.text(.small))" in cell
    assert "case small = 12" in source("Shared/Typeface.swift")
    pad = 2 * 10    # MacColumnList's cells, 10 a side
    header = 11.5   # its header's words, semibold
    # a set's "1-01" (TagEdit.trackLabel), an hour's "1:08:00" (Format.trackTime) in the readout face at 12
    assert number >= fonts.readout("1-01", 12) + pad and number >= fonts.words("#", header, "semibold") + pad
    for width in (length, its):
        assert width >= fonts.readout("1:08:00", 12) + pad
    assert its >= fonts.words("Its Length", header, "semibold") + pad
    assert length >= fonts.words("Length", header, "semibold") + pad
    # what to look at, its widest: the signed seconds and "another version?"
    widest = "+31 s · " + said("EditRelease.swift", "anotherVersion")
    assert 160 >= fonts.words(widest, 12) + pad, fonts.words(widest, 12)
    # Title and Your file share the rest: at the window's opening (661, two columns) each well over the board's 55
    table = 661 - 2 * 16 - 2 * 12
    fixed = number + length + its + 160
    assert (table - fixed) / 2 >= 120
    assert table - (38 + 62 + 230 + 70 + 150) == 55


# ---- What Apply does (answer 4)

def test_what_apply_does_is_open_a_line_per_tag():
    tab = bare(source(TAB))
    apply = flat(tab)
    assert ("if plan.changedFileCount > 0 { tagLines(plan) } if showingChanges, plan.changedFileCount > 0 { "
            "changes(plan) }") in apply
    lines = flat(body(tab, "private func tagLines(_ plan: RetagPlan) -> some View {"))
    assert "ForEach(EditRelease.tagLines(plan)) { (line: EditRelease.TagLine) in" in lines
    assert "case .files(let count): Text(EditRelease.Words.onFiles(count)) case .name: EmptyView()" in lines
    # (U4a's review) the same change on only some of the album's files: on how many, after what it will be
    assert "case .change(let from, let to, let on):" in lines
    assert ('Text(on.map { (count: Int) -> String in "\\(to) \\(EditRelease.Words.onFiles(count))" } ?? to)'
            in flat(body(kept(source(TAB)), "private func tagLines(_ plan: RetagPlan) -> some View {")))
    assert ".accessibilityElement(children: .ignore) .accessibilityLabel(EditRelease.Words.tagLine(line))" in lines
    # in two columns the board's columns; in one each file's list's own 150 - the longest tag a retag writes fits it
    assert ("frame(width: twoColumns ? MacReleaseLook.tagColumn : MacReleaseLook.narrowTagColumn, alignment: "
            ".leading)") in lines
    sizes = look()
    assert (sizes["tagColumn"], sizes["fromColumn"], sizes["arrowColumn"], sizes["narrowTagColumn"]) == (190, 110, 28,
                                                                                                         150)
    assert ".frame(width: 150, alignment: .leading)" in flat(body(tab, "private func changes(_ plan: RetagPlan) ->"))
    written = re.search(r'for key in \(([^)]*)\)', (REPO / "src" / "retag.py").read_text(encoding="utf-8")).group(1)
    tags = re.findall(r'"(\w+)"', written)
    assert "musicbrainz_releasegroupid" in tags
    assert max(fonts.readout(tag, 11.5) for tag in tags) <= sizes["narrowTagColumn"]
    # the board's three columns leave what it will be nothing at the narrowest editor (378, one column) - in two
    # columns (620 up) room to spare
    well = 2 * 16 + 2 * 10
    assert 378 - well < sizes["tagColumn"] + sizes["fromColumn"] + sizes["arrowColumn"] + 20
    assert "public static let twoColumnsFrom: Double = 620" in core("EditAlbumPage.swift")
    assert 620 - well - (sizes["tagColumn"] + sizes["fromColumn"] + sizes["arrowColumn"]) >= 200


def test_what_apply_does_lists_the_problems_the_foot_counts():
    # (U4a's review) one list: What Apply does draws EditRelease.problemLines - the last apply's own, then the
    # preview's - and the foot's count is that list's (EditFoot.releaseLine counts it; EditReleaseTests'
    # theFootCountsTheLinesWhatApplyDoesShows)
    tab = bare(source(TAB))
    box = flat(body(tab, "private func applyBox(_ plan: RetagPlan?) -> some View {"))
    assert ("let problems = EditRelease.problemLines(appliedProblems: retag.appliedProblems, plan: plan, "
            "planning: retag.flow.planning) ForEach(problems, id: \\.self) { "
            "(problem: String) in Text(RetagWords.problem(problem)).foregroundStyle(DWPalette.amberText) }") in box
    # (U4a's second look, App Design) a sentence both say - the apply's problem the new preview finds again - one line
    # and counted once: Core's rule, so the list can be keyed by it (EditReleaseTests'
    # aProblemSaidTwiceIsOneLineCountedOnce)
    assert "@Test func aProblemSaidTwiceIsOneLineCountedOnce()" in (CORE_TESTS / "EditReleaseTests.swift").read_text(
        encoding="utf-8")
    assert ("var listed = Set<String>() return (appliedProblems + (planning ? [] : plan?.problems ?? [])).filter { "
            "(problem: String) -> Bool in listed.insert(problem).inserted }") in flat(
        body(bare(core("EditRelease.swift")), "public static func problemLines("))
    whole = flat(tab)
    assert "ForEach(plan.problems" not in whole and "ForEach(retag.appliedProblems" not in whole
    assert "applyBox(plan)" in whole and "let plan = retag.currentPlan" in whole
    # the foot hands Core the same three facts
    assert ("appliedProblems: retag.appliedProblems, applied: retag.applied, plan: retag.currentPlan, "
            "planning: retag.flow.planning") in flat(bare(source(FOOTER)))
    release_line = flat(body(bare(core("EditRelease.swift")), "public static func releaseLine("))
    assert ("let problems = EditRelease.problemLines(appliedProblems: appliedProblems, plan: plan, planning: planning)"
            ".count") in release_line
    assert release_line.count("EditRelease.Words.problems(problems)") == 2
    assert "problems.count" not in release_line.replace("planning: planning).count", "")


# ---- It's fine per issue (answer 12)

def test_each_issue_has_its_own_fine_while_two_or_more_are_left():
    box = flat(body(bare(source(TAB)), "@ViewBuilder private var needsALook: some View {"))
    # in both modes - nothing here asks for queue mode - and only with two or more left
    assert ("if marks && outstanding.count >= 2 { Button(EditRelease.Words.itsFine.titled) { Task { await "
            "model.markFine(issue: code) } } .buttonStyle(DWButtonStyle(size: .small)) .disabled(!model.online || "
            "model.marking || model.writing) .accessibilityLabel(EditRelease.Words.markFine(label)) .fixedSize() }"
            ) in box
    # the whole album's It's fine as it is and Ask about it again as they were
    assert "if !outstanding.isEmpty && model.queue == nil { Button((model.marking ? RetagWords.markingFine : " in box
    assert "Button(RetagWords.askAgain.titled) { Task { await model.askAgain() } }" in box
    model = bare(source(MODEL))
    assert flat(body(model, "func markFine(issue: String) async {")) == (
        "func markFine(issue: String) async { guard let album else { return } await mark(failed: "
        "EditWords.markFineFailed) { client in _ = try await client.markFine(path: album.path, issues: [issue]) } }")
    assert flat(body(model, "func markFine() async {")) == (
        "func markFine() async { guard let album else { return } await mark(failed: EditWords.markFineFailed) { "
        "client in _ = try await client.markFine(path: album.path, issues: MetadataQueue.outstanding(album)) } }")
    assert said("EditRelease.swift", "itsFine") == "It's fine"
    assert re.search(r'func markFine\(_ issue: String\) -> String \{ "Mark \\\(issue\) fine" \}', core("EditRelease.swift"))
    # no union on the app's side: the server keeps what was marked before (deadwax 2.1.70)
    assert "union" not in flat(bare(core("EditRelease.swift")))


# ---- the phone (answer 15)

def test_the_phone_is_as_it_was():
    for path in sorted(APP.rglob("*.swift")):
        name = str(path.relative_to(APP))
        if name.startswith("Mac/"):
            continue
        code = bare(path.read_text(encoding="utf-8"))
        for word in ("EditRelease.", "EditFoot.", "MacReleaseLook", "trackPosition"):
            assert word not in code, (name, word)
    # the one shared change is the model's markFine(issue:), which only the Mac's Release tab calls
    assert "func markFine(issue: String) async {" in source(MODEL)
    callers = sorted(str(path.relative_to(APP)) for path in APP.rglob("*.swift")
                     if re.search(r"(?<!func )markFine\(issue:", bare(path.read_text(encoding="utf-8"))))
    assert callers == [TAB], callers
    # (U4a's review) the phone reads a folder's files as its Tags pages open, as it did - the list's and a track's -
    # and nowhere else off the Mac: a phone path starting the read earlier fails here
    starts = {}
    for path in sorted(APP.rglob("*.swift")):
        name = str(path.relative_to(APP))
        if name.startswith("Mac/"):
            continue
        found = re.findall(r"[^\n]*\btags\??\.start\(\)[^\n]*", bare(path.read_text(encoding="utf-8")))
        if found:
            starts[name] = [line.strip() for line in found]
    assert starts == {"Edit/TagsPages.swift": [".task(id: ObjectIdentifier(tags)) { tags.start() }"] * 2}, starts
    pages = bare(source("Edit/TagsPages.swift"))
    for view in ("struct TagsListView: View {", "struct TrackPageView: View {"):
        assert ".task(id: ObjectIdentifier(tags)) { tags.start() }" in body(pages, view), view
