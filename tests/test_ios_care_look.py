"""
The redesign's slice R13 (notes/ios.md "The redesign, slice R13: Library care and the Event log"): Library care, In
nobody's library and the event log drawn as iLibraryCare and iEventLog draw them on the phone - flat - and as
LibraryCare.dc.html and EventLog.dc.html on the Mac, in its toolbar and boxes (MacLibraryCarePage, MacEventLogPage).

Read from the Swift source, as the other ios tests read theirs. Core's rules - a run's row and line, Get · N, the Mac's
lit button and its Stop, the status bars, Warnings taking errors too, Find, Copy, the chip's words, cleared lines never
coming back under any level, Stop waiting for the album under way - are held by CarePagesTests (and LibraryCareTests,
EventStreamTests before it).
"""

import importlib.util
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
CARE = APP / "Manage" / "LibraryCareScreen.swift"
HELD = APP / "Manage" / "HeldByNobodyScreen.swift"
LOG = APP / "Manage" / "EventLogScreen.swift"
MAC_CARE = APP / "Mac" / "Manage" / "MacLibraryCarePage.swift"
MAC_LOG = APP / "Mac" / "Manage" / "MacEventLogPage.swift"
MANAGE = APP / "Mac" / "Manage" / "MacManage.swift"
#? (F3a) Library care > Fake FLACs, the phone's page of what the fake FLAC check found
FAKE = APP / "Manage" / "FakeFlacsScreen.swift"
PHONE_FILES = [CARE, HELD, LOG]
MAC_FILES = [MAC_CARE, MAC_LOG]


def _load(name: str):
    path = Path(__file__).resolve().parent / f"{name}.py"
    spec = importlib.util.spec_from_file_location(f"_care_look_{name}", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


look = _load("test_ios_phone_look")
fonts = _load("ios_fonts")


def code(path: Path) -> str:
    """A Swift file with its // comments blanked (none of these files' strings hold a //)."""
    return re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8"))


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text)


def partner(text: str, opening: int) -> int:
    depth = 0
    for index in range(opening, len(text)):
        if text[index] in "({":
            depth += 1
        elif text[index] in ")}":
            depth -= 1
            if depth == 0:
                return index
    raise AssertionError("unbalanced")


def struct(text: str, name: str) -> str:
    found = list(re.finditer(r"\bstruct\s+" + name + r"\b[^{]*\{", text))
    assert len(found) == 1, f"struct {name} is declared {len(found)} times"
    opening = found[0].end() - 1
    return text[opening + 1:partner(text, opening)]


def body(text: str, start: str) -> str:
    """From `start` to the close of the brace it opens."""
    at = text.index(start)
    opening = text.index("{", at)
    return text[at:partner(text, opening) + 1]


def core_word(name: str, source: str = "CarePages.swift") -> str:
    found = re.search(rf'static let {name} = "([^"]+)"', (CORE / source).read_text(encoding="utf-8"))
    assert found, name
    return found.group(1).replace("\\u{2026}", "…")


# ----------------------------------------------------------------------------- the phone: flat

def test_library_care_and_the_log_are_flat_on_the_phone():
    # no inset-grouped grey cells: no Form, no List, no Section - SettingsPage's groups and notes on the page's black
    # (iLibraryCare), the log a scroll view of its strip and its lines (iEventLog) - and none of the iPhone's old palette
    # or type left in them
    for path in PHONE_FILES + [FAKE]:
        source = code(path)
        for grey in ("Form {", "List {", "Section {", ".insetGrouped", "listRowBackground(", "LabeledContent(",
                     "SelectingList(", "Palette.", "Typeface.footnote", "Typeface.body", "Typeface.caption",
                     "Typeface.mono(", "Typeface.readout(", "PrimaryFace(", ".buttonStyle(.borderless)"):
            if grey == "Palette.":
                assert not re.search(r"(?<!DW)Palette\.", source), f"{path.name}: {grey}"
            else:
                assert grey not in source, f"{path.name}: {grey}"
        # the large title, as drawn - never the inline one
        assert ".navigationBarTitleDisplayMode(.inline)" not in source, path.name
    for path, view in ((CARE, "LibraryCareScreen"), (HELD, "HeldByNobodyScreen"), (FAKE, "FakeFlacsScreen")):
        assert "SettingsPage {" in struct(code(path), view), view
    log = flat(struct(code(LOG), "EventLogScreen"))
    # the page's one scroll, the strip first - after (R13's review) the chip, when it is under the bar
    assert "ScrollView { LazyVStack(alignment: .leading, spacing: 0) { if !LiveChip.inBar(typeSize) {" in log
    assert log.index("if !LiveChip.inBar(typeSize) {") < log.index("PhoneStrip(")


#? everything R13's phone files draw on the phone's path that has a fill, a face, an edge or a rule (R1c's DRAWS): the
#? hairlines alone - under Narrow to's note and each run's row (F3a: the check's too), under In nobody's library's line,
#? each album and each flag, under the log's problem and each line. Narrow to's well is DWField's own (FLAT_DRAWS), the meter DWMeter's,
#? Add for them the purple's, the strip PhoneStrip's
R13_DRAWS = {
    "Manage/EventLogScreen.swift": ["DWRule: DWPalette.rowRule"] * 2,
    "Manage/HeldByNobodyScreen.swift": ["DWRule: DWPalette.groupRule"] * 3,
    "Manage/LibraryCareScreen.swift": ["DWRule: DWPalette.groupRule"] * 3,
}


def test_the_phones_pages_draw_no_grey_box():
    assert {f"Manage/{path.name}" for path in PHONE_FILES} == look.R13_PAGES
    found = {}
    for name in sorted(look.R13_PAGES):
        draws = look.drawn(look.phone_path(look.bare((APP / name).read_text(encoding="utf-8"))))
        if draws:
            found[name] = draws
    assert found == R13_DRAWS, found
    # (F3a) Fake FLACs: its albums' hairlines alone (Deleted is a chip's words, flat on the phone) - (F4c) under Find
    # Another Copy where a row has it, else under the row: one or the other
    fake = look.phone_path(look.bare(FAKE.read_text(encoding="utf-8")))
    assert look.drawn(fake) == ["DWRule: DWPalette.groupRule"] * 2
    assert "opens(ruled: album == nil) if let album { FindAnotherButton(" in flat(fake)
    assert "if ruled { DWRule(colour: DWPalette.groupRule) }" in flat(fake)
    # the matcher sees a face planted on one of the groups
    planted = look.bare("PhoneGroup(legend: x) { Text(y) }.background(DWPalette.panel)")
    assert look.drawn(look.phone_path(planted)) == ["background: DWPalette.panel"]
    # only the purple keeps a face: Add for them; every other button is the flat accent's
    buttons = {path.name: re.findall(r"DWButtonStyle\(([^)]*)\)", code(path)) for path in PHONE_FILES}
    faced = [(name, style) for name, styles in buttons.items() for style in styles if "kind:" in style]
    assert faced == [("HeldByNobodyScreen.swift", "kind: .pri, size: .small, fills: across")], faced
    # Narrow to: the look's well (DWField) in a field's row - anywhere you type is a box
    care = flat(code(CARE))
    assert "DWFieldRow(label: LibraryCare.narrowTo) { DWField(prompt: LibraryCare.narrowPrompt, text: Binding(" in care
    assert "TextField(" not in care


def test_the_phones_rows_are_the_drawings():
    care = code(CARE)
    # Rescan: the flat button and the scan's facts beside it on its first baseline, in the readout face's third colour -
    # (R13's review) the drawing's short ones ("140 albums · 2 min ago"), the whole line VoiceOver's
    rescan = flat(struct(care, "RescanRow"))
    assert "HStack(alignment: .firstTextBaseline, spacing: CareLook.gap) { button facts }" in rescan
    assert ("let now = context.date.timeIntervalSince1970 * 1000 Text(LibraryCare.shortFacts(care.scan.albums, "
            "loaded: care.scan.loaded, scannedAt: care.scan.answer?.scannedAt, rescanning: care.runs.rescanning, "
            "now: now)) .font(Typeface.Phone.mono(.extraSmall)) .foregroundStyle(DWPalette.t3) "
            ".fixedSize(horizontal: false, vertical: true) .frame(maxWidth: .infinity, alignment: .leading) "
            ".accessibilityLabel(care.facts(now: now))") in rescan
    assert "LibraryCare.rescanLibrary" in rescan
    # a run's row (iLibraryCare's `.go`): its name 62 wide at least, what Get would take or the meter and the album out,
    # and Get · N or Stop - on the group's hairline, a `.go` row's height at least
    row = flat(struct(care, "KindRow"))
    assert ".frame(minWidth: typeSize.isAccessibilitySize ? nil : CareLook.nameWidth, alignment: .leading)" in row
    assert "DWMeter(fraction: LibraryCare.runFraction(under.run)) Text(line) .font(Typeface.Phone.mono(.extraSmall))" in row
    assert "let line = under.map(LibraryCare.runLine) ?? LibraryCare.rowLine(kind, count: targets?.count)" in row
    assert "CareButtonWords(words: LibraryCare.getShort(count: targets.count))" in row
    assert "CareButtonWords(words: LibraryCare.stopShort(stopping: runs.stopping(kind)))" in row
    assert ".lookHeight(PhoneLook.goRow) .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }" in row
    # under the three: one album at a time, then the screen kept on
    assert "SettingsNote(words: LibraryCare.runsNote, colour: DWPalette.t3)" in care
    words = (CORE / "CarePages.swift").read_text(encoding="utf-8")
    assert 'public static var runsNote: String { "\\(oneAtATime) \\(screenOnNote)" }' in words
    # the collection: In nobody's library and Flagged downloads, each with its count, both to In nobody's library's page
    collection = flat(body(care, "private var collection: some View {"))
    assert collection.count("NavigationLink(value: AppRoute.heldByNobody) {") == 2
    assert "CollectionRow(title: Held.title, count: answer?.count)" in collection
    assert "CollectionRow(title: Held.flagged, count: answer?.flags.count)" in collection
    assert 'DWCount(count: "' in code(CARE).replace("\\(count)", "")
    # the log's line: its time, level and part in mono on one first baseline, its words under them, on the row's
    # hairline (iEventLog's `padding: 9px 16px 10px`)
    line = flat(struct(code(LOG), "LogRow"))
    assert "HStack(alignment: .firstTextBaseline, spacing: CareLook.gap) { time level(tone) part }" in line
    assert (".padding(.horizontal, CGFloat(PhoneLook.bigSide)) .padding(.top, CareLook.logPad) "
            ".padding(.bottom, CareLook.logPad + 1)") in line
    sizes = flat(body(care, "enum CareLook {"))
    assert "static let logPad: CGFloat = 9" in sizes and "static let logGap: CGFloat = 3" in sizes
    assert "static let nameWidth: CGFloat = 62" in sizes


def test_the_level_strip_counts_what_it_shows():
    log = flat(code(LOG))
    # the strip's levels, each with the count of the very lines it would show (Core's count, its shows)
    assert ("PhoneStrip(options: EventLog.Shown.allCases, words: { (part: EventLog.Shown) -> String in "
            "EventLog.stripWords(part, count: EventLog.count(feed.log.lines, part)) }, shown: $level, "
            "spoken: EventLog.levels, said: { (part: EventLog.Shown) -> String in "
            "EventLog.stripSaid(part, count: EventLog.count(feed.log.lines, part)) })") in log
    words = flat((CORE / "CarePages.swift").read_text(encoding="utf-8"))
    count = words[words.index("public static func count("):]
    assert "shows(shown, line) ? sum + 1 : sum" in count[:300]
    shown = words[words.index("public static func shown("):]
    assert "shows(shown, line) && finds(line, typed: typed)" in shown[:300]
    # and the bar's Copy takes the lines shown - never the ones a level hides
    assert "Button(EventLog.copy.titled) { copy(shown) } .disabled(shown.isEmpty)" in log
    assert "guard let text = EventLog.copyShown([], of: shown) else { return }" in log


# ----------------------------------------------------------------------------- gates, on both

def test_every_part_is_gated_as_the_phones_page_was_on_both():
    for path in (CARE, MAC_CARE):
        source = flat(code(path))
        # without the part, nothing asked; out of reach before a read, needs deadwax
        assert "if !parts.shown {" in source and "EditWords.noPermission" in source, path.name
        assert "EditWords.needsDeadwax" in source, path.name
        assert ".editOutOfReach(!online && care.scan.loaded)" in source, path.name
        assert "if reduceMotion { transaction.animation = nil }" in source, path.name
        # Rescan with Look after the library, the runs with Edit albums, the collection with logins on too
        assert "if parts.rescan {" in source and "if parts.bulk {" in source and "care.heldShown" in source, path.name
        # nothing pressed before a read to trust or out of reach
        assert ".disabled(!care.rescanOpen(online: online))" in source, path.name
        # the page's hooks: shown, hidden, a part given, signed in again
        for hook in (".onAppear { care.shows()", ".onDisappear { care.hides()",
                     ".onChange(of: parts.shown) { _, shown in if shown { care.shows() } }",
                     ".onChange(of: server.signInOver == nil) { _, clear in if clear { care.sessionBack() }",
                     ".task(id: care.heldShown) { held.attach(server: server, navigation: navigation, "
                     "reachability: reachability) guard care.heldShown else { return } await held.read() }"):
            assert hook in source, (path.name, hook)
    mac = flat(code(MAC_CARE))
    tools = flat(struct(code(MAC_CARE), "MacCareTools"))
    assert tools.count("if parts.rescan { rescan }") == 2 and tools.count("if parts.bulk {") == 3
    # the toolbar's Get and the pop-up's: each dimmed with nothing to take or while it may not start - (R13's review)
    # from the page's one snapshot of the scan
    assert tools.count("let targets = snapshot.targets(kind)") == 2
    assert tools.count(".disabled(targets?.isEmpty != false || !snapshot.startOpen(kind))") == 2
    assert "if parts.shown { MacCareTools(online: reachability.online, snapshot: snapshot) }" in mac
    # a run's row's Get, on both: never pressed before a read to trust or out of reach - as its action too
    phone = flat(struct(code(CARE), "KindRow"))
    assert phone.count("care.startOpen(kind, online: online)") == 2
    assert ".disabled(!care.startOpen(kind, online: online))" in phone
    row = flat(struct(code(MAC_CARE), "MacKindRow"))
    assert row.count("snapshot.startOpen(kind)") == 2 and ".disabled(!snapshot.startOpen(kind))" in row
    assert "let targets = snapshot.targets(kind)" in row
    # the collection's writes: one at a time, never while it is read (Held.Flow), on both - (R13's review) the phone's
    # each button on its own, whichever way they are laid out; the Mac's row has one layout, its two buttons in one
    for path, view in ((HELD, "HeldFlagRow"), (MAC_CARE, "MacFlagRow")):
        row = flat(struct(code(path), view))
        assert "let open = model.flow.open(online: online, reading: model.reading)" in row, view
        assert ".accessibilityActions { if open {" in row, view
    held = flat(struct(code(HELD), "HeldFlagRow"))
    assert held.count("buttons(open: open)") == 2 and held.count(".disabled(!open)") == 2
    assert ("CareButtonWords(words: Held.addForThem) } .buttonStyle(DWButtonStyle(kind: .pri, size: .small, "
            "fills: across)) .disabled(!open)") in held
    assert "CareButtonWords(words: Held.dismiss) } .buttonStyle(DWButtonStyle(size: .small, fills: across)) .disabled(!open)" in held
    flags = flat(struct(code(MAC_CARE), "MacFlagRow"))
    assert flags.count(".disabled(!open)") == 1
    assert (".buttonStyle(DWButtonStyle(size: .small)) } .disabled(!open) } } .macCareRow(rowSize, striped: striped, "
            "least: MacCareLook.flagRow)") in flags
    # the log: Settings and the log's
    for path in (LOG, MAC_LOG):
        source = flat(code(path))
        assert "if !log.allowed {" in source and "EditWords.noPermission" in source, path.name
        assert "if log.allowed {" in source, path.name
        for hook in (".onAppear { log.shows() }", ".onDisappear { log.hides() }",
                     ".onChange(of: log.allowed) { _, _ in log.recheck() }",
                     ".onChange(of: navigation.nowPlayingShown) { _, _ in log.recheck() }"):
            assert hook in source, (path.name, hook)


def test_stop_waits_for_the_album_under_way_everywhere():
    # every Stop - the phone's row, the Mac's row, its toolbar, its pop-up - is CareRunModel.stop, which only asks Core
    # to end the run after the album out (CareRuns.stop; its `next` holds while one is out - CarePagesTests,
    # LibraryCareTests): nothing cancels the album under way
    model = flat(code(APP / "Manage" / "CareRunModel.swift"))
    assert "func stop(_ kind: BulkTargets.Kind) { runs.stop(kind) }" in model
    for path, stops in ((CARE, 2), (MAC_CARE, 4)):
        source = code(path)
        calls = re.findall(r"care\.stop\(([^)]*)\)", source)
        assert len(calls) == stops, (path.name, calls)
        assert ".cancel()" not in source and "Task.cancel" not in source, path.name
    # Stopping… once pressed: the button off, as the album finishes - (R13's review) each Stop's own chain
    assert flat(code(CARE)).count(".disabled(runs.stopping(kind))") == 1
    phone = flat(struct(code(CARE), "KindRow"))
    assert ("Button { care.stop(kind) } label: { CareButtonWords(words: LibraryCare.stopShort(stopping: "
            "runs.stopping(kind))) } .buttonStyle(DWButtonStyle(size: .small, fills: across)) "
            ".disabled(runs.stopping(kind))") in phone
    row = flat(struct(code(MAC_CARE), "MacKindRow"))
    assert ("Button(LibraryCare.toolbarStop(under.run, stopping: runs.stopping(kind)).titled) { care.stop(kind) } "
            ".buttonStyle(DWButtonStyle(size: .small)) .disabled(runs.stopping(kind))") in row
    tools = flat(struct(code(MAC_CARE), "MacCareTools"))
    assert tools.count(".disabled(care.runs.stopping(under.kind))") == 2
    assert ("Button(LibraryCare.toolbarStop(under.run, stopping: care.runs.stopping(under.kind)).titled) { care.stop(under.kind) "
            "} .buttonStyle(DWButtonStyle()) .disabled(care.runs.stopping(under.kind))") in tools
    assert ("Button(LibraryCare.toolbarStop(under.run, stopping: care.runs.stopping(under.kind)).titled) { care.stop(under.kind) "
            "} .disabled(care.runs.stopping(under.kind))") in tools


def test_each_stop_and_get_acts_on_its_own_kind():
    # (R13's review) CareRuns.stop and start check the kind: a Stop or Get wired to a kind of its own choosing - Stop on
    # a CD art run asking covers to stop - does nothing. Every call's argument is its row's kind, or the run under way's
    for path, view, stop, start, stops, starts in (
            (CARE, "KindRow", "kind", "kind", 2, 2),
            (MAC_CARE, "MacKindRow", "kind", "kind", 2, 2),
            (MAC_CARE, "MacCareTools", "under.kind", "kind", 2, 2)):
        drawn = struct(code(path), view)
        stopped = re.findall(r"care\.stop\(([^)]*)\)", drawn)
        started = re.findall(r"care\.start\(([^)]*)\)", drawn)
        assert stopped == [stop] * stops, (view, stopped)
        assert started == [start] * starts, (view, started)
    # and no other Stop or Get anywhere on the pages
    assert len(re.findall(r"care\.stop\(", code(CARE))) == 2 and len(re.findall(r"care\.start\(", code(CARE))) == 2
    assert len(re.findall(r"care\.stop\(", code(MAC_CARE))) == 4 and len(re.findall(r"care\.start\(", code(MAC_CARE))) == 4


def test_clear_empties_this_view_only_on_both():
    # Clear is EventLogModel.clear on both - the view emptied, deadwax's lines kept, nothing cleared coming back under
    # any level (EventStream's emptied/joining, CarePagesTests' clearedLinesNeverComeBackUnderAnyLevel)
    phone, mac = flat(code(LOG)), flat(code(MAC_LOG))
    assert "Button(EventLog.clear.titled) { log.clear() }" in phone
    assert "Button(EventLog.clearView.titled) { log.clear() selected = [] }" in mac
    for source in (phone, mac):
        assert ".accessibilityHint(EventLog.clearHint)" in source
        assert source.count("log.clear()") == 1
    assert core_word("clearView") == "Clear this view"
    # the Mac's levels and Find narrow what is shown, the status bar counting what is kept
    assert "let shown = EventLog.shown(feed.log.lines, level, find: typed)" in mac
    assert "let said = EventLog.status(feed.log.lines, stream: feed.stream)" in mac
    assert ("DWSegmented(options: EventLog.Shown.allCases, words: { (part: EventLog.Shown) -> String in "
            "EventLog.label(part) }, chosen: $level, spoken: EventLog.levels, large: true)") in mac
    # (U6a) the page's Find: ⌘F's, and Return and ↓ hand the lines the keyboard (tests/test_ios_mac_keys.py)
    assert "DWField(prompt: EventLog.findPrompt, text: $typed, find: FindHooks {" in mac
    # Copy: the lines selected still shown, else every line shown
    assert "guard let text = EventLog.copyShown(selected, of: shown) else { return }" in mac
    # (R13's review) the narrower toolbars' levels pop-up chooses the level - bound, never a copy of it
    menu = flat(body(code(MAC_LOG), "private var levelsMenu: some View {"))
    assert ("DWPopUp(words: EventLog.label(level).titled) { Picker(EventLog.levels, selection: $level) { "
            "ForEach(EventLog.Shown.allCases, id: \\.self) { (part: EventLog.Shown) in "
            "Text(EventLog.label(part).titled).tag(part) } } .pickerStyle(.inline) }") in menu
    assert flat(body(code(MAC_LOG), "@ViewBuilder private func tools(")).count("levelsMenu") == 2


def test_a_selection_the_level_or_find_hides_is_let_go_of():
    # (R13's review) an INFO line selected, Errors picked: it was kept, so Edit > Copy was dimmed while the toolbar's
    # Copy took every error, and with Everything again Copy took the stale line alone. Now every change to the lines
    # shown - a level, Find, a line in or out, Clear - lets go of what they hide (Core's keptSelection:
    # CarePagesTests' aSelectionTheLevelOrFindHidesIsLetGo)
    mac = flat(code(MAC_LOG))
    assert ".onChange(of: shown.map(\\.id)) { _, ids in selected = EventLog.keptSelection(selected, shown: ids) }" in mac
    # - (U6a) and Find's Return, which lights the newest line found only while no line selected is still shown
    assert mac.count("selected = ") == 3, "the change above, Clear's and Find's Return"
    assert "if selected.isDisjoint(with: ids) { selected = [first] }" in mac
    words = flat((CORE / "CarePages.swift").read_text(encoding="utf-8"))
    kept = words[words.index("public static func keptSelection("):]
    assert "return selected.intersection(ids)" in kept[:300]


def test_the_live_logs_stripes_stay_with_their_lines():
    # (R13's review) striped by its place, every row flipped as a line came in at the top: by the line's own number now
    lines = flat(body(code(MAC_LOG), "@ViewBuilder private func lines("))
    assert ".listRowBackground(EventLog.striped(line) ? MacPalette.rowStripe : DWPalette.bg)" in lines
    assert "enumerated()" not in lines and "% 2" not in lines
    words = flat((CORE / "CarePages.swift").read_text(encoding="utf-8"))
    assert "public static func striped(_ line: Line) -> Bool { (line.seq ?? line.id.taken) % 2 == 0 }" in words


def test_every_cut_mac_cell_has_its_whole_words_as_help():
    # (R13's review) a cell cut to its column (a truncation mode) says the whole as its help, before the next Text
    for path in MAC_FILES:
        source = flat(code(path))
        for found in re.finditer(r"\.truncationMode\(", source):
            rest = source[found.end():]
            nxt = min((at for at in (rest.find("Text("), rest.find("} "), rest.find("MacCareCell(")) if at >= 0),
                      default=len(rest))
            assert ".help(" in rest[:nxt], (path.name, source[max(0, found.start() - 120):found.start()])
    care = flat(code(MAC_CARE))
    for help_ in (".help(album)", ".help(Held.flagName(flag))", ".help(Held.askedBy(flag))",
                  ".help(Held.albumHelp(album))", ".help(album.artist)", ".help(Held.flagWords(flag))"):
        assert help_ in care, help_
    assert ".help(line.src ?? \"\")" in flat(code(MAC_LOG))
    # (R13's review) the Album cell names the album alone - its artist is the next column's
    album = flat(struct(code(MAC_CARE), "MacHeldAlbumRow"))
    assert "Text(Held.albumCell(album))" in album and "Held.albumName(album) :" not in album
    words = flat((CORE / "CarePages.swift").read_text(encoding="utf-8"))
    assert "album.album.isEmpty ? name(album: nil, artist: nil) : album.album" in words


def test_show_all_is_lazy_on_both():
    # (R13's review) Show all can be hundreds of albums: lazy rows, as the List was, inside the page's one scroll
    held = flat(body(code(HELD), "private var page: some View {"))
    assert ("LazyVStack(alignment: .leading, spacing: 0) { ForEach(Held.listedAlbums(answer.albums, all: model.all)) "
            "{ (album: Held.UnheldAlbum) in HeldAlbumRow(album: album) } }") in held
    table = flat(struct(code(MAC_CARE), "MacCareTable"))
    assert "LazyVStack(spacing: 0) { rows }" in table
    assert "MacCareTable(columns: [Held.columnAlbum, Held.columnArtist]" in flat(code(MAC_CARE))


def test_the_mac_narrows_the_scan_once_a_render():
    # (R13's review) the status bar, the toolbar's three ways and the rows each narrowed the scan again - some 40 times
    # a render: one LibraryCare.Snapshot now, passed down (CarePagesTests holds its answers CareRuns')
    mac = code(MAC_CARE)
    assert mac.count("LibraryCare.Snapshot(") == 1
    # (F3a) the check's targets, its Check and its count from the same snapshot
    assert ("let snapshot = LibraryCare.Snapshot(care.runs, care.scan.albums, allowed: parts.bulk, "
            "online: reachability.online, checkAllowed: parts.audio, cannot: care.cannotCheck)") in flat(mac)
    for again in ("care.targets(", "care.startOpen(", "care.scopeNote", "LibraryCare.narrow(", "runs.targets(",
                  "runs.startOpen("):
        assert again not in mac, again
    for view in ("MacCareTools", "MacRunsBox", "MacKindRow", "MacCheckRow"):
        assert "let snapshot: LibraryCare.Snapshot" in struct(mac, view), view
    # (F3a) the check's never narrowed again: the snapshot's targets, Check and folders with FLACs
    for again in ("care.checkTargets", "care.checkOpen(", "care.checkLine ", "care.checkNote)", "runs.checkTargets("):
        assert again not in mac, again


def test_getting_never_applies_a_release():
    # a run is CareRunModel.start - client-driven, one album at a time; the pages apply, retag or choose nothing
    for path in (CARE, MAC_CARE):
        source = code(path)
        assert re.findall(r"care\.start\(([^)]*)\)", source), path.name
        for writer in ("retag", "apply(", "RetagFlow", "releaseMbid"):
            assert writer not in source, (path.name, writer)


# ----------------------------------------------------------------------------- the Mac's pages

def test_the_mac_routes_to_its_own_pages():
    manage = code(MANAGE)
    assert "case .libraryCare: MacLibraryCarePage()\n" in manage
    assert "case .heldByNobody: MacLibraryCarePage()\n" in manage
    assert "case .eventLog: MacEventLogPage()\n" in manage
    # the Mac's pages draw no phone piece (a phone row's 46, a strip, a group) - its own boxes and toolbars
    for path in MAC_FILES:
        source = code(path)
        for phone in ("PhoneGroup", "PhoneStrip", "PhoneGo", "SettingsPage", "SettingsGo", "SettingsNote", "PhoneLook",
                      "Typeface.Phone", ".settingsRow("):
            assert phone not in source, (path.name, phone)
        assert not re.search(r"(?<!Mac)CareLook\.", source), path.name
        assert "MacPage {" in source and ".macStatus(" in source, path.name
        # one scroll each - never a list in a scroll view
        assert source.count("ScrollView(") + source.count("SelectingList(") == 1, path.name
        # no right-click of its own: the pages have no •••
        assert "contextMenu" not in source and "macContextMenu" not in source, path.name


def test_the_macs_rows_take_the_row_size():
    for path, rows in ((MAC_CARE, ("MacHeldAlbumRow", "MacFlagRow", "MacFoundRow")), (MAC_LOG, ("MacLogRow",))):
        source = code(path)
        for row in rows:
            drawn = flat(struct(source, row))
            assert "@Environment(\\.macRowSize) private var rowSize" in drawn, row
    care = flat(code(MAC_CARE))
    assert "frame(maxWidth: .infinity, minHeight: max(CGFloat(rowSize.rowHeight), least), alignment: .leading)" in care
    assert ".macCareRow(rowSize, striped: striped)" in care
    assert ".macCareRow(rowSize, striped: striped, least: MacCareLook.flagRow)" in care
    log = flat(struct(code(MAC_LOG), "MacLogRow"))
    assert ".frame(maxWidth: .infinity, minHeight: CGFloat(rowSize.rowHeight), alignment: .leading)" in log
    # every cell of a log line on one first baseline, in the readout face
    assert "HStack(alignment: .firstTextBaseline, spacing: 0) {" in log and ".font(Typeface.Mac.mono(.small))" in log


def test_voiceover_reads_each_row_once_with_its_buttons_as_actions():
    for path, view, actions in (
            (CARE, "KindRow", ("Button(stop) { care.stop(kind) }",
                               "Button(LibraryCare.startLabel(kind, count: targets.count)) { care.start(kind) }")),
            (MAC_CARE, "MacKindRow", ("Button(stop) { care.stop(kind) }",
                                      "Button(LibraryCare.startLabel(kind, count: targets.count)) { care.start(kind) }")),
            (HELD, "HeldFlagRow", ("Button(Held.addForThem) { model.act(flag, .add, online: online) }",
                                   "Button(Held.dismiss) { model.act(flag, .dismiss, online: online) }")),
            (MAC_CARE, "MacFlagRow", ("Button(Held.addForThem) { model.act(flag, .add, online: online) }",
                                      "Button(Held.dismiss) { model.act(flag, .dismiss, online: online) }"))):
        row = flat(struct(code(path), view))
        assert ".accessibilityElement(children: .ignore)" in row, view
        assert ".accessibilityActions {" in row, view
        for action in actions:
            assert action in row, (view, action)
    # a run's row: its name and line spoken once, the long words its hint; Stop offered only before it is pressed
    for path, view in ((CARE, "KindRow"), (MAC_CARE, "MacKindRow")):
        row = flat(struct(code(path), view))
        assert ".accessibilityLabel([LibraryCare.spokenRow(kind, line: line), waiting, result.isEmpty ? nil : result]" in row
        assert ".accessibilityHint(LibraryCare.note(kind, targets: targets, typed: runs.narrow))" in row
        assert "if !runs.stopping(kind) { Button(stop)" in row
    # the collection's rows: their counts said, the badges hidden
    assert ".accessibilityLabel(Held.spokenRow(title, count: count))" in flat(struct(code(CARE), "CollectionRow"))
    # a log line: once, words first, Copy its action - on both
    for path, view in ((LOG, "LogRow"), (MAC_LOG, "MacLogRow")):
        row = flat(struct(code(path), view))
        assert ".accessibilityElement(children: .ignore) .accessibilityLabel(EventLog.spoken(line))" in row, view
        assert ".accessibilityAction(named: Text(EventLog.copy))" in row, view
    # the chip: one element, the line's whole words - (R13's review) its whole chain, so no part of it goes alone
    assert ("DWChip(words: EventLog.chipWords(state), tone: Self.tone(state)) "
            ".dynamicTypeSize(...DynamicTypeSize.xxxLarge) .accessibilityElement(children: .ignore) "
            ".accessibilityLabel(EventLog.words(state)) .accessibilityShowsLargeContentViewer { "
            "Text(EventLog.chipWords(state)) }") in flat(struct(code(LOG), "LiveChip"))


#? Dynamic Type's footnote (Apple's table) - the chip's words are footnote-relative: 13 at Large
FOOTNOTE = {"large": 13, "xLarge": 15, "xxLarge": 17, "xxxLarge": 19, "AX3": 33, "AX5": 44}


def test_the_chip_in_the_bar_stops_growing_at_xxxlarge():
    # (R13's review) a bar caps at xxxLarge (plan 3.3, the tab bar's): uncapped, "Reconnecting…" grew with the
    # accessibility sizes to some 360 points and from AX3 pushed Copy, Clear or Back out of reach. Capped at xxxLarge
    # it is still some 164 points, more than a 375 phone's bar leaves beside Back, Copy and Clear (the bar's own buttons
    # at 17, which don't grow; an estimate of the bar: its 16 either side, Back's 44, 8 between items) - so it is in the
    # bar up to xLarge, where it fits, and under the bar larger, where the old line was, across the page
    log = code(LOG)
    chip = flat(struct(log, "LiveChip"))
    assert chip.count(".dynamicTypeSize(...DynamicTypeSize.xxxLarge)") == 1
    assert "static let barsLargest = DynamicTypeSize.xLarge" in chip
    assert "static func inBar(_ size: DynamicTypeSize) -> Bool { size <= barsLargest }" in chip
    toolbar = flat(body(log, ".toolbar {"))
    assert toolbar.count("LiveChip(state: feed.stream)") == 1
    assert "if live(feed) && LiveChip.inBar(typeSize) { LiveChip(state: feed.stream) }" in toolbar
    lines = flat(log[log.index("@ViewBuilder private func lines"):log.index("struct LiveChip")])
    assert lines.count("LiveChip(state: feed.stream)") == 1
    assert ("if !LiveChip.inBar(typeSize) { LiveChip(state: feed.stream) .frame(maxWidth: .infinity, alignment: .leading)"
            " .padding(.horizontal, CGFloat(PhoneLook.bigSide))") in lines
    assert lines.index("LiveChip(state: feed.stream)") < lines.index("PhoneStrip(")
    assert "@Environment(\\.dynamicTypeSize) private var typeSize" in flat(struct(log, "EventLogScreen"))

    def width(points: float) -> float:
        scale = points / FOOTNOTE["large"]
        words = max(_width(said, points, "medium") for said in ("Connecting…", "Live", "Reconnecting…", "Not live"))
        return words + 6 * scale + 5 + 2 * 5   # the dot (6, growing), its gap, 5 either side

    room = 375 - 2 * 16 - 44 - (_width("Copy", 17) + 2 * 12) - (_width("Clear", 17) + 2 * 12) - 3 * 8
    assert width(FOOTNOTE["xLarge"]) <= room, (width(FOOTNOTE["xLarge"]), room)
    assert width(FOOTNOTE["xxLarge"]) > room, "the first size under the bar is one the bar has no room for"
    # under the bar it has the page's width, and capped it fits that at every size
    assert width(FOOTNOTE["xxxLarge"]) <= 375 - 2 * 16
    assert width(FOOTNOTE["AX3"]) > room and width(FOOTNOTE["AX5"]) > 300, "what the cap stops"


def test_at_the_accessibility_sizes_rows_stack_and_buttons_take_three_lines():
    words = flat(struct(code(CARE), "CareButtonWords"))
    assert "Text(words.titled) .lineLimit(typeSize.isAccessibilitySize ? CareLook.buttonLines : 1) .multilineTextAlignment(.center)" in words
    assert "static let buttonLines = 3" in flat(code(CARE))
    for path, view in ((CARE, "RescanRow"), (CARE, "KindRow"), (HELD, "HeldFlagRow"), (LOG, "LogRow"),
                       (CARE, "RereadFailure"), (LOG, "Problem"), (CARE, "CheckRow")):
        row = flat(struct(code(path), view))
        assert "if typeSize.isAccessibilitySize { VStack(alignment: .leading," in row, view
    # (R13's review) Try again under its words, across the row, its words on up to three lines - the read again that
    # failed, and the log's problem
    for path, view, words in ((CARE, "RereadFailure", "LibraryCare.tryAgain"), (LOG, "Problem", "EventLog.tryAgain")):
        row = flat(struct(code(path), view))
        assert ("if typeSize.isAccessibilitySize { VStack(alignment: .leading, spacing: CareLook.lines) { said tryAgain } "
                "} else { HStack(alignment: .firstTextBaseline, spacing: CareLook.gap) { said tryAgain } }") in row, view
        assert (f"CareButtonWords(words: {words}) }} .buttonStyle(DWButtonStyle(size: .small, "
                "fills: typeSize.isAccessibilitySize))") in row, view
    # stacked, every button across the row, its words wrapping
    care, held = flat(code(CARE)), flat(code(HELD))
    assert ".buttonStyle(DWButtonStyle(fills: typeSize.isAccessibilitySize))" in care
    # (F3a) a Get's two and the check's two
    assert care.count(".buttonStyle(DWButtonStyle(size: .small, fills: across))") == 4
    assert held.count("fills: across))") == 2 and held.count("CareButtonWords(words:") == 2


# ----------------------------------------------------------------------------- the fake FLAC check (F3a), the phone

def test_the_phones_check_is_a_fourth_row_its_name_at_its_own_width():
    care = flat(code(CARE))
    # the runs' group drawn for the Gets or the check, headed by what it holds (careLine stays undrawn - ruling 12);
    # the Gets' rows Edit albums' alone, the check's Look after the library's on a server that has it
    assert "if parts.bulk || care.checkShown { runsSection(parts, online: online) }" in care
    assert "PhoneGroup(legend: LibraryCare.runsTitle(bulk: parts.bulk, audio: care.checkShown)) {" in care
    assert ("if parts.bulk { ForEach(BulkTargets.kinds, id: \\.self) { (kind: BulkTargets.Kind) in KindRow(kind: kind, "
            "online: online) } } if care.checkShown { CheckRow(online: online)") in care
    assert "careLine" not in care
    model = flat(code(APP / "Manage" / "CareRunModel.swift"))
    assert "var checkShown: Bool { CareRuns.checkShown(audio: parts.audio, scan: scan.answer?.audioCheck) }" in model
    # (ruling 1, B) its name at its own width, on one line - the Gets' column stays 62
    row = flat(struct(code(CARE), "CheckRow"))
    assert ("Text(AudioCheck.title) .font(Typeface.Phone.text(.row)) .foregroundStyle(DWPalette.text) "
            ".fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)") in row
    assert "CareLook.nameWidth" not in row
    # (ruling 2) Check · N - VoiceOver's the whole words, what it will do the hint; never pressed before a read to
    # trust, out of reach or while a run goes (Core's checkOpen) - as its action too
    assert "CareButtonWords(words: AudioCheck.short(count: targets.count))" in row
    assert row.count("care.checkOpen(online: online)") == 2 and ".disabled(!care.checkOpen(online: online))" in row
    assert "Button(AudioCheck.startLabel(count: targets.count)) { care.startCheck() }" in row
    assert ".accessibilityElement(children: .ignore)" in row and ".accessibilityHint(care.checkNote)" in row
    assert '.accessibilityLabel(["\\(AudioCheck.title), \\(line)", note, waiting, result.isEmpty ? nil : result]' in row
    # Stop: after the album under way, once - Stopping… once pressed
    assert "if !runs.checkStopping { Button(stop) { care.stopCheck() } }" in row
    assert ("Button { care.stopCheck() } label: { CareButtonWords(words: LibraryCare.stopShort(stopping: "
            "runs.checkStopping)) } .buttonStyle(DWButtonStyle(size: .small, fills: across)) "
            ".disabled(runs.checkStopping)") in row
    assert "func stopCheck() { runs.stopCheck() }" in model
    # its meter and where it is while it runs, on a run's row's height and hairline
    assert "DWMeter(fraction: LibraryCare.runFraction(done: checking.run.done, total: checking.run.total))" in row
    assert ".lookHeight(PhoneLook.goRow) .overlay(alignment: .bottom) { DWRule(colour: DWPalette.groupRule) }" in row
    assert "if typeSize.isAccessibilitySize { VStack(alignment: .leading," in row
    # (ruling 4) a server that can't check: no button (it has no targets), the first sentence of why its line, the rest
    # a note under it - the libraries only for whoever runs deadwax
    assert ("func checkLine(targets: [ScanAlbum]?, withFlacs: Int) -> String { cannotCheck ? AudioCheck.cannotLead : "
            "AudioCheck.rowLine(count: targets?.count, withFlacs: withFlacs) }") in model
    assert "let rest = AudioCheck.cannotRest(missing: scan.answer?.audioCheck?.missing, detail: admin)" in model
    assert "if let note { CareLine(words: note, colour: DWPalette.t3) }" in row
    # one run at a time, both ways: a Get's row says it waits behind the check, the check's row behind a Get
    kind = flat(struct(code(CARE), "KindRow"))
    #? (the fix round, L3) spelled out for Xcode 26.6's type-checker, the fallback a typed let of its own
    assert ("let behindCheck: String? = runs.checking != nil && targets?.isEmpty == false ? "
            "LibraryCare.waiting(behind: AudioCheck.title) : nil let waiting: String? = runs.under.map {") in kind
    assert "} ?? behindCheck" in kind
    assert "targets?.isEmpty == false ? LibraryCare.waiting(for: other.kind) : nil" in row
    # (addition 2) the row to Fake FLACs: "12 albums listed", drawn only when the last run listed any
    assert ("if let found = care.runs.checkFound, AudioCheck.listed(found) > 0 { NavigationLink(value: "
            "AppRoute.fakeFlacs) { SettingsGo { Text(AudioCheck.listedLine(AudioCheck.listed(found))) } }") in care


def _number_of(path: Path, name: str) -> float:
    found = re.search(rf"static let {name}: Double = (\d+)", path.read_text(encoding="utf-8"))
    assert found, name
    return float(found.group(1))


def test_deadwax_out_of_reach_lets_the_album_out_go_and_a_heartbeat_hears_it_go():
    # (care-fixes, App Design's ruling 1) every run's album out held in one place: the call let go as deadwax goes out
    # of reach - Reachability's word, read where the runs are told it - and nowhere else (Stop, the background, the
    # session and the permission still land after it)
    model = code(APP / "Manage" / "CareRunModel.swift")
    held = flat(body(model, "private func held<Step: Sendable>(_ call: Task<Step, Never>, client: DeadwaxClient, mine: Int) "
                            "async -> Step {"))
    assert ("asked += 1 let ticket = asked albumOut = (ticket, { call.cancel() }) if !reachability.online { "
            "call.cancel() }") in held
    reach = flat(body(model, "func reachChanged() {"))
    assert "lastOnline = now runs.reach(now) if !now { albumOut?.letGo() } if now { readIfNeeded(again: false) }" in reach
    assert flat(model).count("albumOut?.letGo()") == 1
    for name in ("func stop(", "func stopCheck(", "func scene(", "func reset("):
        assert "letGo" not in flat(body(model, name)), name
    # and while it is out, deadwax asked how it is through the ordinary client every CareRuns.heartbeat seconds - the
    # answer unread (an unanswered one sets off Reachability's probe, the transport's word) - ended with the call
    # (the fix round, L1 and App Design's addition) never past another person: reset() cancels no call, so an old album
    # out can wait on for minutes - its heartbeat ends at its next turn once the person changed (asking the old server
    # through the shared transport would tell Reachability of it), and holds the model only weakly, never past its album
    assert ("let beat = Task { [weak self] in while !Task.isCancelled { try? await Task.sleep(for: "
            ".seconds(CareRuns.heartbeat)) guard !Task.isCancelled, self?.generation == mine else { return } "
            "_ = try? await client.health() } } let step = await call.value beat.cancel() if albumOut?.ticket == ticket "
            "{ albumOut = nil } return step") in held
    assert held.count("self") == 2 and "guard let self" not in held and "[weak self]" in held
    for name in ("drive", "driveCheck"):
        drive = flat(body(model, f"private func {name}(_ mine: Int) async {{"))
        assert drive.count("await held(Task {") == 1 and drive.count("}, client: client, mine: mine)") == 1, name
    # a silent deadwax is let go within about 20 + 8 + 3 s: the heartbeat, its wait (health has none of its own, so the
    # transport's), and OfflineRule's probe - the numbers the guide's sentence gives (test_the_guide_says_it_and_asks_
    # checks_1335_to_1341)
    heartbeat = _number_of(CORE / "LibraryCare.swift", "heartbeat")
    wait = _number_of(APP / "URLSessionTransport.swift", "standardTimeout")
    probe = _number_of(CORE / "Offline.swift", "probeTimeout")
    assert (heartbeat, wait, probe) == (20, 8, 3)
    timeouts = re.search(r"public static let timeouts: \[Endpoint: Double\] = \[([^\]]+)\]",
                         (CORE / "Routes.swift").read_text(encoding="utf-8")).group(1)
    assert not re.search(r"\bhealth:", timeouts), "health waits the transport's own"
    health = flat(body((CORE / "DeadwaxClient.swift").read_text(encoding="utf-8"), "public func health() async throws"))
    assert "let sent = request(Routes.health) let response = try await send(sent)" in health
    # the transport hears nothing of a call called off: Reachability isn't told the let-go is deadwax silent
    transport = flat((APP / "URLSessionTransport.swift").read_text(encoding="utf-8"))
    # (live queue pick-up) and the stream nobody asked for says nothing of deadwax being silent (HTTPRequest.quiet)
    assert "} catch let error as URLError where error.code != .cancelled { if !request.quiet { heard(false) } throw error }" in transport
    # (the fix round, L6) and nothing else in send tells it anything: three words - deadwax silent (any URLError but a
    # call called off), deadwax answered with too much, deadwax answered - and no catch-all that could hear a cancel
    send = flat(body(code(APP / "URLSessionTransport.swift"),
                     "func send(_ request: HTTPRequest) async throws -> HTTPResponse {"))
    assert send.count("heard(") == 3 and not re.search(r"catch\s*\{", send)
    assert ("} catch let error as URLError where error.code != .cancelled { heard(false) throw URLError(APIFailure.thrown("
            "error.code, method: request.method, starts: begun.dates), userInfo: error.userInfo) } catch let error "
            "as HTTPTooLarge { heard(true) throw error } if answered { heard(true) }") in send
    # Core's steps for a cancellation: a Get's may have written (unanswered), the check's let go - not counted, and the
    # run ends (out of reach, or the stop already waiting)
    audio = flat(code(CORE / "AudioCheck.swift"))
    assert ("public static func step(failure error: any Error, admin: Bool) -> Step { "
            "if APIFailure.isCancellation(error) { return .letGo }") in audio
    finished = flat(body(code(CORE / "LibraryCare.swift"), "public mutating func finishedCheck(_ step: AudioCheck.Step) {"))
    assert "case .letGo: if now.stop == nil { now.stop = .outOfReach } }" in finished


def test_the_check_is_driven_as_a_run_is():
    model = code(APP / "Manage" / "CareRunModel.swift")
    drive = flat(body(model, "private func driveCheck(_ mine: Int) async {"))
    # one album at a time, as Core says; the session ended, none to ask with: it stops after the album out
    assert "while mine == generation {" in drive and drive.count("guard mine == generation else { return }") == 1
    assert "if server.signInOver != nil || client == nil { runs.sessionEnded() }" in drive
    assert "switch runs.nextCheck(allowed: parts.audio, online: reachability.online) {" in drive
    # (ruling 12) a 403 stops it as it stops a Get, with /me asked again - before the step is counted
    assert drive.index("if case .forbidden = step { Task { await server.refreshMe() } }") < drive.index(
        "runs.finishedCheck(step)")
    #? (the fix round, Medium 2 ii) an album that never answered: the next is asked for only once Reachability's own
    #? probe (the transport's silence set it off) has settled - out of reach, nextCheck ends the run there
    assert ("runs.finishedCheck(step) if case .failed(_, away: true) = step { await reachability.settled() } "
            "case .ended(let measured):") in drive
    reach = flat(code(APP / "Models" / "Reachability.swift"))
    assert ("func settled() async { await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in "
            "DispatchQueue.main.async { c.resume() } } guard probing else { return } await withCheckedContinuation { "
            "(done: CheckedContinuation<Void, Never>) in settling.append(done) } }") in reach
    assert ("if probing != rule.probing { probing = rule.probing } if !probing { while let waiter = settling.popLast() "
            "{ waiter.resume() } }") in reach
    # no probe of its own, and no sleep: the one probe is act()'s
    assert reach.count("probeSession.data(for:") == 1 and "Task.sleep" not in reach
    #? (the re-read's Low 3) no settled() waiter stranded: every change to rule.probing is followed by publish(), which
    #? resumes them - the probe's end in act()'s Task, and act()'s branch with no address to probe
    act = flat(body(code(APP / "Models" / "Reachability.swift"), "private func act(_ action: OfflineRule.Action) {"))
    assert "if answered { rule.probeAnswered(now: now) } else { rule.probeFailed(now: now) } publish()" in act
    assert "rule.probeFailed(now: Monotonic.seconds()) publish() return" in act
    # the Gets' drive untouched
    assert "settled()" not in flat(body(model, "private func drive(_ mine: Int) async {"))
    # once over: Needs a look's count told if it measured anything, the result said, the screen let sleep, read again
    assert ("case .ended(let measured): if measured { navigation?.managed() } "
            "AccessibilityNotification.Announcement(runs.checkResult).post() screen() readIfNeeded(again: false) "
            "return") in drive
    # (care-fixes) the album's call held, as a Get's is: let go as deadwax goes out of reach
    assert "let step = await held(Task { await check(album, with: client) }, client: client, mine: mine)" in drive
    # each album through the route, held through the background (cut short there: away - Core's step(failure:))
    check = flat(body(model, "private func check(_ album: ScanAlbum, with client: DeadwaxClient) async"))
    assert "BackgroundHold(named:" in check and "defer { hold.end() }" in check
    assert "return AudioCheck.step(try await client.checkAudio(album))" in check
    assert "return AudioCheck.step(failure: error, admin: admin)" in check
    assert "server.client" not in check
    # begun only as Core allows, the screen kept on and the app kept working while any run goes
    start = flat(body(model, "func startCheck() {"))
    assert ("guard runs.startCheck(scan.albums, allowed: parts.audio, online: reachability.online, cannot: cannotCheck) "
            "else { return }") in start
    assert "WorkAwake.keep(runs.running, for: .libraryCare)" in flat(body(model, "private func screen() {"))


def test_the_fake_flacs_page_opens_each_album_and_hears_back():
    page = flat(code(FAKE))
    assert ".navigationTitle(AudioCheck.title.titled)" in page
    # a group for each thing found, the web's order, with how many; nothing listed while a new run makes its lists
    assert ("ForEach(AudioCheck.Group.allCases, id: \\.self) { (group: AudioCheck.Group) in let listed: "
            "[AudioCheck.FoundRow] = found.rows(group) if !listed.isEmpty {") in page
    assert 'PhoneGroup(legend: "\\(group.title) \\u{b7} \\(listed.count)") {' in page
    assert "if let found = care.runs.checkFound, AudioCheck.listed(found) > 0 {" in page
    #? (the fix round, L7) with none listed: the title alone, Checking… while a run goes - no "0 albums listed"
    assert ("} description: { if let now = care.runs.checking { Text(AudioCheck.checking(now.run)) } }") in page
    assert "listedLine" not in page
    # a row: Edit album on its folder, carrying Library care - a deleted one marked, opening nothing
    #? (F4c) the row's own press; Find Another Copy under it is a button of its own (tests/test_ios_find_another_ask.py)
    row = flat(struct(code(FAKE), "FoundRowView"))
    assert ("guard !row.deleted else { return } navigation.editAlbum(AlbumEditRequest(target: .folder(row.path), "
            "care: care))") in row
    assert ".disabled(row.deleted)" in row and "DWChip(words: NeedsLook.RowMark.deleted.words)" in row
    assert ".accessibilityElement(children: .ignore)" in row
    # (ruling 10) the editor tells Library care what became of the folder, as it tells Needs a look's queue
    edit = code(APP / "Edit" / "EditAlbumModel.swift")
    assert "@ObservationIgnored private weak var care: CareRunModel?" in edit and "care = request.care" in edit
    told = flat(body(edit, "private func told(from: String, deleted: Bool = false, filesChanged: Bool = true) {"))
    assert ("let change = NeedsLook.FolderChange(from: from, album: deleted ? nil : album, deleted: deleted) "
            "queue?.heard(change) care?.heard(change)") in told
    assert "func heard(_ change: NeedsLook.FolderChange) { runs.checkedMoved(change) }" in flat(
        code(APP / "Manage" / "CareRunModel.swift"))
    # on the Mac it is pushed over Library care, Back its box again (Core's editMove, pinned in AudioCheckTests)
    request = flat(struct(edit, "AlbumEditRequest"))
    assert "var returns: Bool { queue != nil || care != nil }" in request
    routes = flat(code(APP / "Shared" / "Routes.swift"))
    assert "let how = MacSidebar.editMove(stack.map(Self.sidebarPage), returns: request.returns)" in routes
    assert "case .fakeFlacs: return .under(.care)" in routes


# ----------------------------------------------------------------------------- fits

def _width(words: str, points: float, weight: str = "medium") -> float:
    return fonts.words(words, points, weight)


def _mac_widths():
    look = (CORE / "MacLook.swift").read_text(encoding="utf-8")
    frame = (CORE / "MacFrame.swift").read_text(encoding="utf-8")
    sidebar = float(re.search(r"public static let sidebarWidth: Double = (\d+)", look).group(1))
    opening = float(re.search(r"public static let openingWidth: Double = (\d+)", frame).group(1))
    smallest = float(re.search(r"public static let smallestWidth: Double = (\d+)", frame).group(1))
    panel = float(re.search(r"public static let panelWidth: Double = (\d+)", frame).group(1))
    return opening - sidebar, smallest - sidebar, opening - sidebar - panel - 1


def _number(source: str, name: str) -> float:
    found = re.search(rf"static let {name}: CGFloat = (\d+)", source)
    assert found, name
    return float(found.group(1))


def test_the_macs_toolbars_fold_to_every_page():
    # a window as it opens (a page of 1060), the smallest window's (660) and beside a side panel (589): every control
    # in reach on each, the toolbar's 12 in either side and its buttons 6 apart - a button its words at 12.5 (medium,
    # semibold for the lit one) and 11 either side, the groove 12, a pop-up its words, the caret's 6 and 8, and 22
    page, smallest, beside = _mac_widths()
    assert (page, smallest, beside) == (1060, 660, 589)
    care = (CORE / "LibraryCare.swift").read_text(encoding="utf-8")
    button = lambda words, weight="medium": _width(words, 12.5, weight) + 2 * 11  # noqa: E731
    popup = lambda words: _width(words, 12.5) + 6 + 8 + 2 * 11  # noqa: E731
    rescan = button(core_word("rescanLibrary"))
    groove = 12
    gets = [button(f"{label} · 140") for label in re.findall(r'case \.\w+: return "(Get [^"]+)"', care)]
    assert len(gets) == 3
    lit = button("Getting CD art · 140 of 140", "semibold")
    stop = max(button("Stop after this album"), button("Stopping after 141 of 140"))

    def bar(*parts: float) -> float:
        return sum(parts) + 6 * (len(parts) - 1) + 2 * 12

    idle = bar(rescan, groove, *gets, 8)
    running = bar(rescan, groove, lit, *gets[1:], 8, stop)
    folded = bar(rescan, groove, lit, 8, stop)
    assert idle <= beside, idle
    assert running <= page, running
    assert folded <= beside, folded
    # the event log: the levels' segments (11.5's large ones: 12.5 semibold, 10 either side), Find, the chip at its
    # widest (Reconnecting…, 11.5 semibold and 7 either side), Copy and Clear this view
    log = (CORE / "CarePages.swift").read_text(encoding="utf-8")
    levels = re.findall(r'case \.\w+: return "(Everything|Warnings|Errors)"', log)
    assert levels == ["Everything", "Warnings", "Errors"]
    segments = sum(_width(level, 12.5, "semibold") + 2 * 10 for level in levels) + 2
    chip = max(_width(words, 11.5, "semibold") for words in ("Connecting…", "Live", "Reconnecting…", "Not live")) + 2 * 7
    copy, clear = button("Copy"), button(core_word("clearView"))
    mac = (APP / "Mac" / "Manage" / "MacEventLogPage.swift").read_text(encoding="utf-8")
    find, narrow, least = (_number(mac, name) for name in ("findWidth", "narrowFindWidth", "leastFindWidth"))
    assert find == 260, "the drawing's Find"
    full = bar(segments, find, 8, chip, copy, clear)
    narrower = bar(popup("Everything"), narrow, 8, _width("Live", 11.5, "semibold") + 14, copy, clear)
    narrowest = bar(popup("Everything"), least, 8, copy, clear)
    assert full <= page and full > smallest, full
    assert narrower <= smallest, narrower
    assert narrowest <= beside, narrowest


def test_the_macs_check_folds_into_the_toolbar_on_every_page():
    # (F3a, ruling 6) L1 every button and Check for Fake FLACs · N; L2 the Gets' pop-up and Check beside it (hidden while
    # a Get runs), the check lit in their place while it runs; L3 the same, its lit words short; L4 the one pop-up
    page, smallest, beside = _mac_widths()
    care = (CORE / "LibraryCare.swift").read_text(encoding="utf-8")
    button = lambda words, weight="medium": _width(words, 12.5, weight) + 2 * 11  # noqa: E731
    popup = lambda words: _width(words, 12.5) + 6 + 8 + 2 * 11  # noqa: E731
    rescan, groove = button(core_word("rescanLibrary")), 12
    gets = [button(f"{label} · 140") for label in re.findall(r'case \.\w+: return "(Get [^"]+)"', care)]
    check = button("Check for Fake FLACs · 1400")
    stop = max(button("Stop after this album"), button("Stopping after 1401 of 1400"))
    lit_long = button("Checking for Fake FLACs · 1400 of 1400", "semibold")
    lit_short = button("Checking · 1400 of 1400", "semibold")

    def bar(*parts: float) -> float:
        return sum(parts) + 6 * (len(parts) - 1) + 2 * 12

    assert bar(rescan, groove, *gets, check, 8) <= page
    assert bar(rescan, groove, popup(core_word("getMenu")), check, 8) <= beside
    #? (the fix round, L4) at the smallest window the LONG lit words show for a library of hundreds; the short ones
    #? only beside the side panel, or at the smallest window with a thousand or more
    lit_at = lambda done, total: button(f"Checking for Fake FLACs · {done} of {total}", "semibold")  # noqa: E731
    stop_at = lambda done, total: max(button("Stop After This Album"), button(f"Stopping After {done} of {total}"))  # noqa: E731
    assert beside < bar(rescan, groove, lit_at(3, 212), 8, stop_at(3, 212)) <= smallest
    assert bar(rescan, groove, lit_at(1400, 1400), 8, stop_at(1401, 1400)) > smallest
    assert bar(rescan, groove, lit_long, 8, stop) > smallest, "the long words need L3 at the smallest window"
    assert bar(rescan, groove, lit_short, 8, stop) <= beside
    assert popup(core_word("menuLabel")) + 2 * 12 <= beside
    tools = flat(struct(code(MAC_CARE), "MacCareTools"))
    assert tools.count("if parts.rescan && (parts.bulk || check) { MacGroove() }") == 2
    #? (the fix round, L5) hidden in L1 too while a Get runs, bending ruling 6's "every button": L1 running measures
    #? what it did before F3a, so a Get late in a big run doesn't push the bar to L2 mid-run
    assert ("if check && care.runs.under == nil { checkButton(short: false) } Spacer(minLength: 8) stop } "
            "folded(short: false) folded(short: true)") in tools
    titled_gets = [button(f"{label} · 1400") for label in ("Get Covers", "Get Lyrics")]
    running = bar(rescan, groove, titled_gets[0], button("Getting CD Art · 1400 of 1400", "semibold"), titled_gets[1], 8,
                  max(button("Stop After This Album"), button("Stopping After 1401 of 1400")))
    assert running <= page < running + 6 + check, running
    assert "if check && care.runs.under == nil { checkButton(short: short) }" in tools
    assert ("if let under = care.runs.under { lit(under.kind, under.run) } else if care.runs.checking == nil { "
            "DWPopUp(words: LibraryCare.getMenu.titled) {") in tools
    # lit while it runs, pressing nothing - VoiceOver hears the whole words when they are short, untitled as every
    # spoken label is (test_ios_title_case)
    assert ("Button((short ? AudioCheck.checkingShort(checking.run) : AudioCheck.checking(checking.run)).titled) {} "
            ".buttonStyle(DWButtonStyle(kind: .on)) .allowsHitTesting(false) .accessibilityRemoveTraits(.isButton) "
            ".accessibilityLabel(AudioCheck.checking(checking.run))") in tools
    # Check never before it may start (Core's snapshot), none on a server that can't; Stop after the album out, once
    assert tools.count(".disabled(!snapshot.checkOpen)") == 2 and tools.count("care.startCheck()") == 2
    assert "} else if !care.cannotCheck {" in tools and "if check && !care.cannotCheck {" in tools
    assert tools.count("care.stopCheck()") == 2 and tools.count(".disabled(care.runs.checkStopping)") == 2
    assert ("return LibraryCare.toolbarStop(BulkTargets.Run(total: now.run.total, done: now.run.done), stopping: "
            "runs.checkStopping)") in tools


def test_the_macs_check_row_status_bar_and_found_box():
    mac = flat(code(MAC_CARE))
    # the runs' box for the Gets or the check, headed by what it holds; what the last run found in a box under it
    assert ("if parts.bulk || care.checkShown { MacRunsBox(online: online, rescanShown: parts.rescan, bulk: parts.bulk, "
            "snapshot: snapshot) }") in mac
    assert ("if care.checkShown, let found = care.runs.checkFound, AudioCheck.listed(found) > 0 { "
            "MacFoundBox(found: found) }") in mac
    runs = flat(struct(code(MAC_CARE), "MacRunsBox"))
    assert "MacGroupBox(legend: LibraryCare.runsTitle(bulk: bulk, audio: care.checkShown), ground: DWPalette.bg) {" in runs
    assert "if bulk { ForEach(BulkTargets.kinds" in runs
    assert "if care.checkShown { MacCheckRow(online: online, snapshot: snapshot) }" in runs
    #? (the fix round, ruling B) under the runs while the check runs, what ⌘Q does - as a Get's
    assert "if let quit = quitNote { Text(quit)" in runs
    assert ("if let under = care.runs.under { return LibraryCare.quitNote(Platform.device, kind: under.kind) } return "
            "care.runs.checking == nil ? nil : LibraryCare.quitNote(Platform.device, label: AudioCheck.label)") in runs
    # (ruling 5) the names' column 76: Fake FLACs on one line at 13 semibold, every kind's name in the same column
    assert _number(code(MAC_CARE), "nameWidth") == 76 and _width("Fake FLACs", 13, "semibold") <= 76
    row = flat(struct(code(MAC_CARE), "MacCheckRow"))
    assert ("Text(AudioCheck.title.titled) .font(Typeface.Mac.text(.base).weight(.semibold)) "
            ".foregroundStyle(DWPalette.text) .frame(width: MacCareLook.nameWidth, alignment: .leading)") in row
    assert "Button(AudioCheck.startLabel(count: targets.count).titled) { care.startCheck() }" in row
    assert row.count("snapshot.checkOpen") == 2 and ".disabled(!snapshot.checkOpen)" in row
    assert ".accessibilityElement(children: .ignore)" in row
    assert ".accessibilityHint(care.checkNote(targets: targets, withFlacs: snapshot.withFlacs))" in row
    # why it can't check and why it waits: one Text each, drawn by one ForEach
    assert "let under: [String] = [note, waiting].compactMap { $0 }" in row
    assert "ForEach(under, id: \\.self) { (words: String) in Text(words) .font(Typeface.Mac.text(.label))" in row
    assert "Button(AudioCheck.startLabel(count: targets.count)) { care.startCheck() }" in row
    assert "if !runs.checkStopping { Button(stop) { care.stopCheck() } }" in row
    kind = flat(struct(code(MAC_CARE), "MacKindRow"))
    assert ("let behindCheck: String? = runs.checking != nil && targets?.isEmpty == false ? "
            "LibraryCare.waiting(behind: AudioCheck.title) : nil let waiting: String? = runs.under.map {") in kind
    assert "} ?? behindCheck" in kind
    # (ruling 7) the status bar: the check's count only where it can check, while no Get runs (Core's status)
    assert ("check: (shown: care.checkShown && !care.cannotCheck, count: snapshot.checkTargets?.count), "
            "checkRun: care.runs.checking?.run)") in mac
    # 11.5 regular, each fact 10 either side, a rule between, 4 at each end: a library of 140 fits the smallest window
    # idle, a Get running and the check running (4-digit counts are cut there, as a Get's run already was)
    page, smallest, beside = _mac_widths()
    fact = lambda words: _width(words, 11.5, "regular") + 2 * 10  # noqa: E731

    def status(*facts: str) -> float:
        return sum(fact(words) for words in facts) + len(facts) - 1 + 2 * 4

    shown = ("140 album folders", "140 without a cover", "140 without CD art", "140 without lyrics")
    for last in ("140 to check", "Run: 140 of 140"):
        assert status(*shown, last) <= smallest, last
    #? (the fix round, Medium 1) idle at four digits fits too: the check's fact "N to check", and left out while Narrow
    #? to is typed (a RUN at four digits was cut, 666-667 - care-fixes' status bar below drops whole facts instead)
    for n in (1400, 9999):
        assert status(f"{n} album folders", f"{n} without a cover", f"{n} without CD art", f"{n} without lyrics",
                      f"{n} to check") <= smallest, n
    narrowed = ("140 of 1400 album folders", "140 without a cover", "140 without CD art", "140 without lyrics")
    assert status(*narrowed) <= smallest
    status_code = flat(body(code(CORE / "CarePages.swift"), "public static func status(folders all: Int,"))
    assert ("if let check, check.shown, under == nil, checkRun == nil, JSText.trim(typed).isEmpty, let count = "
            "check.count { leading.append(AudioCheck.statusFact(count: count)) }") in status_code
    # the box: a table for each thing found, its rows opening Edit album pushed over this page, a deleted one inert
    found = flat(struct(code(MAC_CARE), "MacFoundBox"))
    assert "MacGroupBox(legend: AudioCheck.title, ground: DWPalette.bg) {" in found
    assert 'MacCareTable(columns: ["\\(group.title.titled) \\u{b7} \\(listed.count)"], widths: [nil]) {' in found
    rows = flat(struct(code(MAC_CARE), "MacFoundRow"))
    assert ("guard !row.deleted else { return } navigation.editAlbum(AlbumEditRequest(target: .folder(row.path), "
            "care: care))") in rows
    assert ".disabled(row.deleted)" in rows and ".help(row.path)" in rows
    assert ".macCareRow(rowSize, striped: striped, least: MacCareLook.flagRow)" in rows


def test_library_cares_status_bar_drops_whole_facts_never_the_folders_nor_the_run():
    # (care-fixes, App Design's rulings 2 and 3) when the facts don't fit, whole ones go - the left's last first
    # (LibraryCare.statusSteps), the first that fits drawn by ViewThatFits - never the album folders' count, never the
    # run at the right; in the smallest window with the sidebar at its width (660) and dragged to its widest (600)
    look = (CORE / "MacLook.swift").read_text(encoding="utf-8")
    frame = (CORE / "MacFrame.swift").read_text(encoding="utf-8")
    smallest = float(re.search(r"public static let smallestWidth: Double = (\d+)", frame).group(1))
    sidebar = float(re.search(r"public static let sidebarWidth: Double = (\d+)", look).group(1))
    widest = float(re.search(r"public static let sidebarMost: Double = (\d+)", look).group(1))
    bars = (smallest - sidebar, smallest - widest)
    assert bars == (660, 600)
    fact = lambda words: _width(words, 11.5, "regular") + 2 * 10  # noqa: E731

    def drawn(leading, trailing):
        # 11.5 regular, 10 either side, a 1 rule between the facts of a side (none between the sides), 4 at each end
        return sum(fact(words) for words in leading + trailing) + max(0, len(leading) - 1) + max(0, len(trailing) - 1) + 8

    def steps(leading):
        return [leading[:count] for count in range(len(leading), 0, -1)]

    def gets(n):
        return [f"{n} without a cover", f"{n} without CD art", f"{n} without lyrics"]

    # the states, and how many facts go at 660 and at 600: idle with the check's fact, a run (a Get's or the check's -
    # the check's fact is never there while one runs), each whole and with Narrow to typed matching everything
    states = {
        "idle 1400": (["1400 album folders", *gets(1400), "1400 to check"], [], (0, 1)),
        "idle 12000": (["12000 album folders", *gets(12000), "12000 to check"], [], (1, 1)),
        "run 1400": (["1400 album folders", *gets(1400)], ["Run: 1400 of 1400"], (1, 1)),
        "run 1400 narrowed": (["1400 of 1400 album folders", *gets(1400)], ["Run: 1400 of 1400"], (1, 1)),
        "run 12000": (["12000 album folders", *gets(12000)], ["Run: 12000 of 12000"], (1, 1)),
        "run 12000 narrowed": (["12000 of 12000 album folders", *gets(12000)], ["Run: 12000 of 12000"], (1, 2)),
    }
    for name, (leading, trailing, drops) in states.items():
        widths = [drawn(step, trailing) for step in steps(leading)]
        for bar, dropped in zip(bars, drops):
            picked = next(index for index, width in enumerate(widths) if width <= bar)
            assert picked == dropped, (name, bar, widths)
            # each pinned state clear of a boundary: SwiftUI rounds each Text up to the pixel, at most half a point
            assert bar - widths[picked] >= 3 and (picked == 0 or widths[picked - 1] - bar >= 3), (name, bar, widths)
            assert steps(leading)[picked][0] == leading[0], "the album folders' count never goes"
    #? cut before care-fixes - a run at four digits (667.3 by the old sum, 666.3 drawn), the same narrowed (the F3a
    #? re-read's 714.8, 713.8 drawn), and idle at five digits with the check's fact (678.6 - nobody had written it down)
    assert drawn(states["run 1400"][0], states["run 1400"][1]) > bars[0]
    assert drawn(states["run 1400 narrowed"][0], states["run 1400 narrowed"][1]) > bars[0]
    assert drawn(states["idle 12000"][0], []) > bars[0]
    # Core's order (CarePagesTests holds it), the bar drawing it - ViewThatFits over the steps only when a page gives
    # them, VoiceOver hearing the whole row - and Library care the only page that gives them
    core = flat(body(code(CORE / "CarePages.swift"), "public static func statusSteps(_ leading: [String]) -> [[String]] {"))
    assert ("guard !leading.isEmpty else { return [leading] } return (1...leading.count).reversed().map { (count: Int) "
            "-> [String] in Array(leading.prefix(count)) }") in core
    bar = flat(code(APP / "Mac" / "Components" / "MacStatusBar.swift"))
    assert ("Group { if let steps = items.steps { ViewThatFits(in: .horizontal) { ForEach(Array(steps.enumerated()), "
            "id: \\.offset) { (_: Int, step: [String]) in row(step) } } .accessibilityRepresentation { "
            "row(items.leading).accessibilityElement(children: .combine) } } else { row(items.leading) } }") in bar
    assert ("HStack(alignment: .firstTextBaseline, spacing: 0) { facts(leading) Spacer(minLength: 0) "
            "facts(items.trailing) }") in bar
    givers = [path.relative_to(APP).as_posix() for path in APP.rglob("*.swift")
              if "steps: LibraryCare.statusSteps(" in path.read_text(encoding="utf-8")
              or re.search(r"Items\([^)]*\bsteps:", path.read_text(encoding="utf-8"))]
    assert givers == ["Mac/Manage/MacLibraryCarePage.swift"], givers
    assert ("return MacStatusItems.Items(leading: said.leading, trailing: said.trailing, steps: "
            "LibraryCare.statusSteps(said.leading))") in flat(code(MAC_CARE))


def test_the_macs_boxes_take_two_columns_only_where_they_fit():
    # Flagged downloads' row is the widest of a column: the Album's least, The flag, and Add for them and Dismiss (12's
    # small buttons, 8 either side, 6 apart) in their cell's 10 either side - in its box's 12 either side and edge
    mac = (APP / "Mac" / "Manage" / "MacLibraryCarePage.swift").read_text(encoding="utf-8")
    small = lambda words, weight="medium": _width(words, 12, weight) + 2 * 8  # noqa: E731
    add = re.search(r'public static let addForThem = "([^"]+)"', (CORE / "LibraryCare.swift").read_text()).group(1)
    dismiss = re.search(r'public static let dismiss = "([^"]+)"', (CORE / "LibraryCare.swift").read_text()).group(1)
    buttons = small(add, "semibold") + 6 + small(dismiss) + 2 * 10
    assert buttons <= _number(mac, "flagButtonsWidth"), buttons
    flags = _number(mac, "albumLeast") + _number(mac, "flagWidth") + _number(mac, "flagButtonsWidth")
    # a run's row: its name, Stop after this album (the widest button), and room for the meter's line between - (F3a)
    # and the check's, on one line: its name, its longest line and Check for Fake FLACs · 1400 - or, on a server that
    # can't check, no button and the first sentence of why
    runs = _number(mac, "nameWidth") + 10 + 150 + 10 + small("Stop after this album")
    lines = ("1400 albums to check", "Every album checked", "No FLACs to check", "Checking the library…")
    check = max(_number(mac, "nameWidth") + 10 + max(_width(line, 13, "regular") for line in lines) + 10
                + small("Check for Fake FLACs · 1400"),
                _number(mac, "nameWidth") + 10 + _width("This server can't check FLAC files.", 13, "regular"))
    assert check <= _number(mac, "albumLeast") + _number(mac, "flagWidth") + _number(mac, "flagButtonsWidth"), check
    column = max(flags, runs) + 2 * 12 + 2
    need = 2 * column + _number(mac, "columnGap") + 2 * _number(mac, "pageSide")
    threshold = _number(mac, "twoColumns")
    assert need <= threshold <= need + 12, (need, threshold)
    page, smallest, beside = _mac_widths()
    assert page >= threshold, "two columns in the window as it opens, as drawn"
    for narrow in (smallest, beside, threshold - 1):
        assert column <= narrow - 2 * _number(mac, "pageSide"), narrow
    # the log's columns: the faced chip's widest level in its cell's 10 either side; the rest grows
    log = (APP / "Mac" / "Manage" / "MacEventLogPage.swift").read_text(encoding="utf-8")
    widths = re.search(r"static let widths: \[CGFloat\?\] = \[(\d+), (\d+), (\d+), nil\]", log)
    time, level, part = (float(n) for n in widths.groups())
    assert (time, part) == (92, 124), "the drawing's Time and From"
    for name in ("WARNING", "CRITICAL", "ERROR", "INFO", "DEBUG"):
        assert _width(name, 11.5, "semibold") + 2 * 7 <= level - 2 * 10, name
    assert fonts.readout("00:00:00", 12) <= time - 2 * 10
    assert time + level + part + 120 <= beside


def test_the_phones_rows_fit_a_phone():
    # an iPhone's 375 less the page's 16 either side: a run's row - its name 62, Get · N (13.5's flat small button, 6
    # either side), 8 apart - leaves its line room; Rescan the library and its facts side by side
    room = 375 - 2 * 16
    get = max(_width("Get · 999", 13.5) + 12, 44)
    line = room - 62 - 8 - get - 8
    assert _width("14 albums without a cover", 13, "regular") <= line, line
    assert fonts.readout("4 of 14 · Post · Björk", 12) <= line, line
    # (R13's review) Rescan the library and its facts side by side: the real facts, in the 12-point readout - the whole
    # line (LibraryCare.facts) would take two lines there (three in the 25 Nov face; M PLUS 1 Code's half an em a
    # character, 1 Dec), so the drawing's short ones (shortFacts) are beside it
    rescan = _width(core_word("rescanLibrary"), 14) + 12
    beside = room - rescan - 8
    whole = "140 albums · 1412 tracks · 38.2 GB · Scanned 2 min ago in 0.8s"
    assert beside < fonts.readout(whole, 12) <= 2 * beside, (fonts.readout(whole, 12), beside)
    for short in ("140 albums · 2 min ago", "1412 albums · 23 days ago", "Reading every file again…",
                  "Reading the library…"):
        assert fonts.readout(short, 12) <= beside, (short, fonts.readout(short, 12), beside)
    words = (CORE / "CarePages.swift").read_text(encoding="utf-8")
    assert 'if rescanning { return "Reading every file again…" }' in words
    assert 'return age.isEmpty ? groups : "\\(groups) · \\(age)"' in words


def test_the_guide_says_it_and_asks_checks_1335_to_1341():
    # (care-fixes) the guide: out of reach lets the album out go and ends the run, the heartbeat's sentence giving the
    # three numbers the code has (App Design's ruling 1 - "pin the docs' sentence giving that sum to them"), the Mac's
    # status bar dropping whole facts, and the checks - 1310 and 1321 reworded, 1335-1341 (no docker pause: ruling 5)
    docs = re.sub(r"\s+", " ", (REPO / "docs" / "ios.md").read_text(encoding="utf-8"))
    said = re.search(r"While an album is out, the app asks deadwax every (\d+) seconds whether it's there, so a deadwax "
                     r"gone silent \(WireGuard turned off, say\) is noticed even with nothing else asking: that question "
                     r"waits (\d+) seconds for an answer and the app's own look (\d+) more, so the run ends within about "
                     r"half a minute \((\d+) \+ (\d+) \+ (\d+) seconds\) of deadwax going silent\.", docs)
    assert said, "the heartbeat's sentence"
    numbers = (_number_of(CORE / "LibraryCare.swift", "heartbeat"),
               _number_of(APP / "URLSessionTransport.swift", "standardTimeout"),
               _number_of(CORE / "Offline.swift", "probeTimeout"))
    assert tuple(float(n) for n in said.groups()[:3]) == numbers == tuple(float(n) for n in said.groups()[3:])
    assert sum(numbers) <= 35, "about half a minute"
    care = docs[docs.index("### Library care"):docs.index("### Server settings")]
    assert "when deadwax goes out of reach, when your session ends" not in care, "out of reach no longer waits"
    for words in ("**When deadwax goes out of reach**, the app lets go of the album it's on at once, and the run ends "
                  "there, saying so after its result:",
                  "A Get's album is counted as failed - deadwax may have saved it all the same, and the library is read "
                  "again before that run is offered again - and the check's isn't counted: deadwax keeps what it "
                  "measured, and the next check takes the album if any of it is left.",
                  # (the fix round, L4) not always "there": a Get's last album, or another stop already waiting
                  "- unless that album was a Get's last (the run is then complete, and doesn't say it stopped), or a "
                  "stop was already waiting (Stop pressed, or the app gone to the background), whose words are said "
                  "instead.",
                  "When the status bar's facts don't fit the window, the last of them go, whole - never the album "
                  "folders' count or the run - and VoiceOver still hears them all."):
        assert words in care, words
    assert "a run's status bar is cut short in the smallest window" not in care
    checks = docs[docs.index("#### Fake FLACs in Library care (1299-1324)"):docs.index("#### Fake FLACs in Needs a look")]
    # (the fix round, L5) the silent case: WireGuard off away from home - at home it may change nothing, and Wi-Fi off
    # on mobile data leaves the path up
    assert ("During a check, away from home on mobile data, turn WireGuard off: within about half a minute the banner "
            "shows and the run ends" in checks and "Say how long it took and whether the album was counted." in checks)
    assert "which may hold for its whole wait" not in checks and "(with four-digit counts a run's is, known)" not in checks
    assert "the bar drops whole facts from its left side's end - see 1338-1340." in checks
    # its own section, to the next heading: later slices' checks come after it
    at = docs.index("#### Letting go out of reach, and the Mac's status bar (1335-1341)")
    own = docs[at:re.compile(r" #{2,4} ").search(docs, at + 5).start()]
    assert docs.index("#### Fake FLACs in Needs a look (1325-1334)") < docs.index("#### Letting go out of reach")
    for check in range(1335, 1342):
        assert f"- **{check} " in own, check
    assert own.count("**Not done yet - nobody has seen this.**") == 7
    # (the fix round: L5, Q10 - the Mac's Wi-Fi off is the path going, heard at once; M1 - with the network really gone
    # deadwax never hears the cancel, measures the whole album and keeps it; L3 - a Get's own failure heard before the
    # path's word counts the next album too; L4 - Get lyrics' "albums")
    for words in ("Check; while an album is out, away from home on mobile data, turn WireGuard off: within about half a "
                  "minute the banner shows and the run ends. (On the Mac, turn Wi-Fi off with no cable instead: there "
                  "the banner shows and the run ends within seconds, as in 1335.) Say how long it took and whether the "
                  "album was counted",
                  "Back in reach, Check takes that album again only if deadwax hadn't finished it meanwhile (with the "
                  "network really gone it carries on and keeps what it measures), reading only its songs not checked "
                  "yet.",
                  "The album it was on is counted as failed (its tracks, in lyrics' result) - one album, or two if the "
                  "next had just begun.",
                  'ends "Stopped at N of M." (Get lyrics\': "Stopped at N of M albums.")',
                  "Hide the sidebar (View > Hide Sidebar, ⌃⌘S) or widen the window: a fact gone comes back."):
        assert words in own, words
    assert "turn WireGuard off (Wi-Fi off)" not in checks and "turn WireGuard off (on the Mac" not in own
    assert "docker" not in own and "pause" not in own
