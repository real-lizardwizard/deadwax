"""
Requests say what happened (U2c - notes/ios.md "Requests say what happened (U2c)"; the design damaged-downloads.md, the
spec App Design wrote on 2 Dec): what the iPhone and Mac apps' Requests draw of `/download/jobs`' `quality`,
`total_size`, `earlier_sources`, `notice` and `next_source`. There is no server change: these are the route's since
damaged downloads (27 Nov), read by the apps now.

Held here, the Swift read as text as the other look tests read it (DeadwaxKit's RequestsSaidTests hold Core's rules):

- Fixtures/requests/said.json - the rows RequestsSaidTests decode and draw - is what ios/scripts/requests_said_answers.py
  makes now from the real route over rows the poller wrote, byte for byte, and holds every case the apps draw apart.
- Every field is read as the route sends it, each optional; the nested ones' fields are each one the server sends.
- The phone's cards: the facts line in the readout face and the earlier line under the who line, the data line
  wrapping rather than cut, the notice across the card - never where it is the reason, which says it once - and the
  next source between the reason and the buttons, only where Another source is offered.
- The Mac's table: the row's note part of the row (one selection, one stripe, one element for VoiceOver), drawn only
  with something in it, so a row without is as tall as before; the Progress cell empty where the note holds the error;
  the time left in the Progress words; the selected download's line above the status bar; quality and size in the help
  and in what VoiceOver hears.
- The server's sentences and the app's own new words are never titled.
- After review (App Design's three rulings, 2 Dec): a damaged copy's notice is held only to the word slskd, its
  sources' names taken out first; a notice that begins with the error's words is the reason line, drawn once; and no
  time left once files have failed.
- Second review (App Design's ruling, 2 Dec): a damaged copy's notice kept off the row that begins with the error still
  says the damage - the red reason is the error as sent, never ErrorWords' words for it; a notice of any other kind
  kept off the row is no reason.
"""

import importlib.util
import json
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
HELPER = REPO / "ios" / "scripts" / "requests_said_answers.py"
FIXTURE = REPO / "ios" / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "requests" / "said.json"
CARDS = "Requests/RequestCards.swift"
MAC_PAGE = "Mac/Requests/MacRequestsPage.swift"
U2C_KEYS = ("quality", "total_size", "earlier_sources", "notice", "next_source")


def _load(name: str, path: Path | None = None):
    path = path or Path(__file__).resolve().parent / f"{name}.py"
    spec = importlib.util.spec_from_file_location(f"_requests_said_{name}", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


look = _load("test_ios_requests_look")
contract = _load("test_ios_contract")
bare, kept, flat, body, source, core = look.bare, look.kept, look.flat, look.body, look.source, look.core


def cases() -> dict[str, dict]:
    return {case["name"]: case["row"] for case in json.loads(FIXTURE.read_text(encoding="utf-8"))["cases"]}


# ----------------------------------------------------------------------------- what the server sends

def test_the_fixture_is_what_the_helper_makes_now():
    # the route's own rows, over what its poller wrote: a change to what /jobs sends fails here until the file is
    # written again (`.venv/bin/python ios/scripts/requests_said_answers.py`) and the apps' tests run on it
    helper = _load("requests_said_answers", HELPER)
    assert FIXTURE.read_text(encoding="utf-8") == helper.text()
    assert FIXTURE.read_bytes().isascii()
    assert tuple(helper.U2C_KEYS) == U2C_KEYS


def test_the_fixture_holds_every_case_the_apps_draw_apart():
    rows = cases()
    moved = rows["moved on, downloading"]
    assert moved["status"] == "downloading" and moved["bytes_transferred"] > 0 and moved["total_size"] > 0
    assert moved["notice"]["text"] != moved["error"] and moved["notice"]["from"] == "glassbeads"
    assert [s.get("damaged") is not None for s in moved["earlier_sources"]] == [False, True]
    assert "next_source" not in moved
    none = rows["no other source"]
    assert none["status"] == "failed" and none["notice"]["text"] == none["error"] and "next_source" not in none
    weaker = rows["a stop, and a weaker next source"]
    assert "notice" not in weaker and weaker["alternatives_left"] == 1
    assert weaker["next_source"]["verdict"] == "weaker" and weaker["next_source"]["lead"] and weaker["next_source"]["summary"]
    asking = rows["the next ones asked wouldn't send it"]
    assert asking["notice"]["text"] != asking["error"] and asking["notice"]["moving"] is True and "next_source" in asking
    # (after review) its notice begins with its error's words, the final full stop dropped
    assert asking["error"].endswith(").") and asking["notice"]["text"].startswith(asking["error"][:-1])
    down = rows["slskd couldn't be reached"]
    assert down["status"] == "failed" and down["notice"]["moving"] is True and down["alternatives_left"] == 1
    assert down["notice"]["text"].startswith(down["error"][:-1]) and "slskd" not in down["error"]
    named = rows["names that read as plumbing, moved on"]
    assert named["status"] == "queued" and named["notice"]["to"] == named["username"] == "SoundError"
    # (second review) FLAC_HUNTER's copy refused while slskd couldn't be reached: its error reads as plumbing
    hunter = rows["FLAC_HUNTER's copy damaged while slskd couldn't be reached"]
    assert hunter["status"] == "failed" and hunter["username"] == hunter["notice"]["from"] == "FLAC_HUNTER"
    assert hunter["error"] == "The copy from FLAC_HUNTER was damaged (extra data after the end of 2 of 11 songs)."
    assert hunter["notice"]["text"].startswith(hunter["error"][:-1])
    assert "slskd couldn't be reached to ask the next source" in hunter["notice"]["text"]
    assert hunter["alternatives_left"] == 1 and hunter["next_source"]["lead"]
    waiting = rows["moved by hand after a damaged copy, waiting"]
    assert waiting["status"] == "queued" and waiting["queue_position"] == 4 and "notice" not in waiting
    assert waiting["earlier_sources"][0]["damaged"]
    older = rows["an older server's row"]
    assert not set(U2C_KEYS) & set(older)
    # every field the apps read of what happened is in some row
    seen = set().union(*(set(row) for row in rows.values()))
    assert set(U2C_KEYS) <= seen


def test_every_field_is_read_as_the_route_sends_it_each_optional():
    reads = contract.fields("DownloadJob")
    assert {key: reads[key] for key in U2C_KEYS} == {key: True for key in U2C_KEYS}
    job = contract.swift_struct("DownloadJob")
    for line in ("quality = c.looseField(DownloadQuality.self, .quality)",
                 "totalSize = c.looseField(Double.self, .totalSize)",
                 "earlierSources = c.looseList(EarlierSource.self, .earlierSources)",
                 "notice = c.looseField(DownloadNotice.self, .notice)",
                 "nextSource = c.looseField(NextSource.self, .nextSource)"):
        assert line in job, line
    # what each nested one reads is what the server puts in it
    rows = cases()
    sent = {
        "DownloadQuality": set().union(*(set(row["quality"]) for row in rows.values() if "quality" in row)),
        "EarlierSource": set().union(*(set(s) for row in rows.values() for s in row.get("earlier_sources") or [])),
        "DownloadNotice": set().union(*(set(row["notice"]) for row in rows.values() if "notice" in row)),
        "NextSource": set().union(*(set(row["next_source"]) for row in rows.values() if "next_source" in row)),
    }
    #? (F4c) a copy refused as a replacement, which none of these rows is: test_ios_find_another_requests.py has one, off
    #? the route, with its source's `refused` and its notice's own first sentence (`said`)
    sent["EarlierSource"].add("refused")
    sent["DownloadNotice"].add("said")
    for struct, keys in sent.items():
        read = contract.fields(struct)
        assert set(read) <= keys, f"{struct} reads {sorted(set(read) - keys)}, never sent"
        # each read leniently: an odd shape is none, never the row lost
        decoded = contract.swift_struct(struct)
        assert "try c.decode(" not in decoded and decoded.count("c.looseField(") == len(read), struct


# ----------------------------------------------------------------------------- the phone's cards

def test_the_phones_cards_say_what_happened_where_the_spec_puts_it():
    cards = flat(bare(source(CARDS)))
    job = body(cards, "struct JobCardView: View {")
    # lines 1-4: the title, the who line, the facts, the earlier line - then who asked, the meter and the data line
    order = ["CardTitle(words: row.title)", "CardLine(words: row.line, colour: toneColour(row.lineTone))",
             "CardFacts(row: row)", "if let askedBy = row.askedBy", "DWMeter(fraction: row.progress / 100)",
             "Text(row.dataLine ?? \" \")"]
    at = [job.index(part) for part in order]
    assert at == sorted(at), order
    # the data line wraps, never cut - the time left last (RequestRow.dataLine)
    assert ('Text(row.dataLine ?? " ") .font(Typeface.Phone.mono(.extraSmall)) .foregroundStyle(DWPalette.t2) '
            ".fixedSize(horizontal: false, vertical: true) }") in job
    # the notice under the cover-and-words row, across the card, inside the card's one element
    assert job.index("CardNotice(row: row) }") < job.index(".accessibilityElement(children: .ignore)")
    assert job.index("CancelButton(row: row, action: onCancel) } }") < job.index("CardNotice(row: row)")
    facts = body(cards, "private struct CardFacts: View {")
    assert ("if let facts = row.facts { Text(facts) .font(Typeface.Phone.mono(.extraSmall)) .foregroundStyle(DWPalette.t2) "
            ".fixedSize(horizontal: false, vertical: true) } if let earlier = row.earlier { CardLine(words: earlier) }") \
        in facts
    notice = body(cards, "private struct CardNotice: View {")
    assert ("if let notice = row.notice, !row.noticeIsReason { CardLine(words: notice) "
            ".frame(maxWidth: .infinity, alignment: .leading) }") in notice
    # Needs attention: the who line, the facts and the earlier line, the red reason; then the notice and the next
    # source, between the reason and the buttons
    attention = body(cards, "struct AttentionCardView: View {")
    order = ["CardLine(words: row.line)", "CardFacts(row: row)", "if let reason = row.reason", "CardNotice(row: row)",
             "CardNext(row: row, gets: gets)", "if !ways.none && !asking { ButtonPair"]
    at = [attention.index(part) for part in order]
    assert at == sorted(at), order
    next_ = body(cards, "private struct CardNext: View {")
    assert "if let next = RequestWords.nextLine(row, gets: gets) {" in next_
    # the lead in the first text colour, the summary in the second (CardLine's) - no colour for better or worse
    assert "if let lead = next.lead { CardLine(words: lead, colour: DWPalette.text) }" in next_
    assert "if let summary = next.summary { CardLine(words: summary) }" in next_
    assert not re.search(r"amber|red|green|grn|verdict", next_, re.I)
    # (CardLine: the words' face at .s, wrapped whole)
    line = body(cards, "private struct CardLine: View {")
    assert ".font(Typeface.Phone.text(.small))" in line and ".fixedSize(horizontal: false, vertical: true)" in line
    assert "lineLimit" not in line


def test_a_notice_that_is_the_error_is_drawn_once():
    # the phone: the red reason line says it, the card draws no second copy
    assert "!row.noticeIsReason" in body(flat(bare(source(CARDS))), "private struct CardNotice: View {")
    # the Mac: the note holds it, in red, and the Progress cell says nothing of it
    page = flat(bare(source(MAC_PAGE)))
    progress = body(page, "@ViewBuilder private func progressCell(_ row: RequestRow) -> some View {")
    assert 'Text(row.problem ?? (row.noticeIsReason ? nil : reason) ?? "")' in progress
    #? (U6c-1) the note laid by the shared list (its `below`), so it takes no widths of its own
    note = body(page, "private func rowNote(_ note: RequestNote, on: Bool) -> some View {")
    assert ".foregroundStyle(note.red ? DWPalette.redChipText : on ? DWPalette.selt : DWPalette.t2)" in note
    # Core: red only for the error; what VoiceOver hears says it once
    filter_ = flat(bare(core("RequestFilter.swift")))
    assert "red: row.notice != nil && row.noticeIsReason," in filter_
    assert "if !row.noticeIsReason { said.append(row.notice) }" in filter_
    #? (F4c) between them what a replace says: what it is for (before the reason on a refused row), its waiting sentence
    assert ("said += [row.section == .attention ? nil : shown.purpose, shown.red ? nil : shown.notice] "
            "said += [shown.waiting, shown.counts, shown.detail, shown.lead, shown.summary, shown.asking]") in filter_
    # (after review - App Design's ruling 2) the notice is the reason on a refused row whose error it begins with - the
    # web's noticeIsError (2.1.67) exactly: the error trimmed, one final full stop dropped, a non-empty error, compared
    # with the notice (trimmed already) unit for unit, no case folded - and then the reason line IS the notice, with
    # nothing to tell or fold under it
    requests = flat(bare(core("Requests.swift")))
    assert ("guard section == .attention, noticeIsError(sent, text: text, shown: shown != nil, error: job.error) else "
            "{ return shown.map { (text: $0, reason: nil) } }") in requests
    assert "let text = JSText.trim(sent.text)" in requests
    begins = body(requests, "static func beginsWithError(_ text: String, error: String?) -> Bool {")
    assert ('var words = JSText.trim(error ?? "") if words.hasSuffix(" ") { words.removeLast() } '
            "guard !text.isEmpty, !words.isEmpty else { return false } "
            "return text.utf16.starts(with: words.utf16)") in begins
    assert not re.search(r"lowercased|caseInsensitive|==", begins)
    assert ("if let reason = notice.reason { row.noticeIsReason = notice.text != nil row.reason = reason "
            "row.reasonTell = false row.reasonDetail = nil }") in requests


def test_a_damaged_notice_kept_off_the_row_still_says_the_damage():
    # (second review - App Design's ruling, 2 Dec) the web's noticeIsError and noticeReason (2.1.68): a notice that
    # begins with the error is the error where it is drawn, or - kept off the row - where it is a damaged copy's; the
    # reason is then the notice where it is drawn, else the error as sent, trimmed, its full stop kept - never through
    # ErrorWords.jobErrorWords, which is untouched
    requests = flat(bare(core("Requests.swift")))
    notice = body(requests, "public static func notice(_ job: DownloadJob, section: RequestSection) -> (text: String?, "
                            "reason: String?)? {")
    assert 'return (shown, shown ?? JSText.trim(job.error ?? ""))' in notice
    assert "ErrorWords" not in notice
    is_error = body(requests, "static func noticeIsError(_ notice: DownloadNotice, text: String, shown: Bool, "
                              "error: String?) -> Bool {")
    assert is_error.endswith('{ guard beginsWithError(text, error: error) else { return false } '
                             'return madeForListeners(notice) || shown }')
    #? (F4c) a damaged copy's, and one refused as a replacement: the web's MADE_FOR_LISTENERS
    assert 'notice.kind == "damaged" || notice.kind == "refused"' in kept(core("Requests.swift"))
    assert kept(core("Requests.swift")).count("madeForListeners(notice)") == 2
    # a notice kept off the row is never drawn as the reason: no notice, so the phone's red line and the Mac's
    # Progress say the reason
    assert "row.noticeIsReason = notice.text != nil" in requests
    # jobErrorWords is as it was: the error a reason that isn't the notice's goes through it, unchanged
    assert "let why = ErrorWords.jobErrorWords(job.error)" in requests
    rows = cases()
    hunter = rows["FLAC_HUNTER's copy damaged while slskd couldn't be reached"]
    assert "FLAC_HUNTER" in hunter["error"] and "slskd" not in hunter["error"]


def test_a_damaged_copys_notice_is_held_only_to_the_word_slskd():
    # (after review - App Design's ruling 1) a damaged copy's notice is drawn as sent unless, its from and to names
    # taken out, it names slskd - the word, in any case; a notice of any other kind is held to ErrorWords.safeWords -
    # the web's noticeText (2.1.67) exactly
    requests = flat(bare(core("Requests.swift")))
    notice = body(requests, "public static func notice(_ job: DownloadJob, section: RequestSection) -> (text: String?, "
                            "reason: String?)? {")
    assert ("guard !text.isEmpty else { return nil } let shown: String? = noticeHidden(sent, text: text) ? nil : text"
            in notice)
    assert "plumbing" not in notice
    hidden = body(requests, "static func noticeHidden(_ notice: DownloadNotice, text: String) -> Bool {")
    assert 'guard madeForListeners(notice) else { return ErrorWords.safeWords(text, fallback: "").text.isEmpty }' in hidden
    # the names out in the web's order, from then to, each replaced by nothing (its split(name).join(''))
    assert "[notice.from, notice.to].compactMap { $0 }.filter { !$0.isEmpty }" in hidden and "sorted" not in hidden
    assert 'replacingOccurrences(of: name, with: "")' in kept(core("Requests.swift"))
    assert "return slskdWord.test(rest)" in hidden and hidden.count("ErrorWords.") == 1
    words = kept(core("Requests.swift"))
    assert ('static let slskdWord = JSRegex(#"(?<![A-Za-z0-9_])[Ss][Ll][Ss][Kk][Dd](?![A-Za-z0-9_])"#)'
            in words)
    # the next source's lead and summary stay unfiltered, as built
    attention = requests[requests.index("if row.nextPeer != nil, let upcoming = job.nextSource {"):]
    attention = attention[:attention.index("row.askAgain")]
    assert "plumbing" not in attention and "noticeHidden" not in attention
    # both wordings as the server's poller writes them are in the fixture: the slskd one, and one reading as plumbing
    rows = cases()
    down = rows["slskd couldn't be reached"]["notice"]
    assert "slskd couldn't be reached to ask the next source" in down["text"]
    named = rows["names that read as plumbing, moved on"]["notice"]
    assert {named["from"], named["to"]} == {"FLAC_HUNTER", "SoundError"} and "Trial and Error" in named["text"]


def test_the_next_source_is_drawn_only_where_another_source_is_offered():
    requests = flat(bare(core("Requests.swift")))
    # set only beside Another source, read only through nextLine (with Get albums)
    assert "if row.nextPeer != nil, let upcoming = job.nextSource {" in requests
    assert "guard gets, row.nextPeer != nil else { return nil }" in requests
    assert "let next = RequestWords.nextLine(row, gets: gets)" in flat(bare(core("RequestFilter.swift")))
    for name in (CARDS, MAC_PAGE):
        code = bare(source(name))
        assert not re.search(r"\brow\.next\b(?!Peer)", code), name
    #? (U6c-1) asked once for the table, as the row line asked it for each row
    table = flat(bare(source(MAC_PAGE)))
    assert "let gets = server.access.can(.request)" in table and "RequestNote.of(row, gets: gets, " in table


# ----------------------------------------------------------------------------- the Mac's table

def test_the_row_note_is_part_of_the_row_and_a_row_without_one_is_as_tall_as_before():
    #? (U6c-1, App Design's answer 7 - notes/ios.md "Requests on the shared list (U6c-1)") the row is the shared list's
    #? now (MacColumnList): its note the page's, given as the list's `below` - drawn under the cells inside the row
    page = flat(bare(source(MAC_PAGE)))
    table = body(page, "private func table(_ board: RequestsView) -> some View {")
    #? (F4c) with who may answer a replace, whoever runs deadwax, and the row asking before Replace Anyway
    assert ("below: { (row: RequestRow, on: Bool) -> AnyView? in RequestNote.of(row, gets: gets, looksAfter: looksAfter, "
            "runs: runs, asking: row.key == asked).map "
            "{ (note: RequestNote) -> AnyView in AnyView(rowNote(note, on: on)) } },") in table
    #? (U6c-2) the shared list and its header (MacColumnFit moved there with the header, line for line)
    shared = flat(bare(source("Mac/Components/MacColumnList.swift") + source("Mac/Components/MacColumnHeader.swift")))
    row = body(shared, "private func line(_ row: Row, striped: Bool, fit: MacColumnFit) -> some View {")
    # the cells' line as it was, at the row's height; the note under it only with something in it
    assert ".frame(height: CGFloat(rowHeight ?? rowSize.rowHeight)) .modifier(MacRowBelow(asked: below != nil, " \
           "view: below?(row, filled), width: fit.span)) .frame(maxWidth: .infinity, alignment: .leading) .background {" in row
    below = body(shared, "private struct MacRowBelow: ViewModifier {")
    assert ("if asked { VStack(alignment: .leading, spacing: 0) { content if let view { view "
            ".frame(width: CGFloat(width), alignment: .leading) } } } else { content }") in below
    # one selection, one stripe, one rule, one element: every one of them on the whole, after the note
    after = row[row.index(".modifier(MacRowBelow("):]
    for part in ("Rectangle() .fill(DWPalette.selbg)", "MacRowGround(key: row.id, striped: striped, hover: pointer)",
                 ".overlay(alignment: .bottom) { DWRule(colour: DWPalette.rowline) }",
                 ".modifier(MacRowDims(dims: dimmed?(row)))",
                 ".onTapGesture { click(MacTable.clicked(row.id, count: 1), row: row) }",
                 ".modifier(MacRowVoicing(voice: voice?(row), selected: on) {"):
        assert part in after, part
    assert ("return MacRowVoice(label: RequestSpoken.row(row, runs: server.access.seesDetail, gets: "
            "server.access.can(.request), looksAfter: server.access.can(.library), asking: asked != nil, note: openNote(row)), "
            "actions: actions, button: row.opens != nil)") in page
    # the note: from the album's words to a cell's 10 short of the buttons, the words' face at .s, wrapped whole - no
    # height of its own, nothing cut - (U6c-1) as wide as the columns before the buttons (MacColumnFit.span), so a
    # column hidden gives its room up; with every column shown its words' room is RequestColumns.noteWidth's, as before
    # (MacRequestsListTests.theNotesRoomIsAsBeforeWithEveryColumnShown)
    note = body(page, "private func rowNote(_ note: RequestNote, on: Bool) -> some View {")
    assert ".font(Typeface.Mac.text(.small)) .fixedSize(horizontal: false, vertical: true)" in note
    assert ".frame(maxWidth: .infinity, alignment: .leading)" in note
    assert ".padding(.leading, CGFloat(RequestColumns.noteLeading(rowSize)))" in note
    assert ".padding(.trailing, CGFloat(RequestColumns.noteTrailing))" in note
    assert ".padding(.bottom, CGFloat(RequestColumns.noteBelow))" in note
    assert "lineLimit" not in note and "height" not in note.lower()
    assert "widths.prefix(controls.min() ?? widths.count).reduce(0, +)" in body(shared, "var span: Double {")
    words = body(page, "private func nextWords(_ note: RequestNote, on: Bool) -> Text? {")
    assert "Text(words).foregroundStyle(on ? DWPalette.selt : DWPalette.text)" in words
    assert "Text(words).foregroundStyle(on ? DWPalette.selt : DWPalette.t2)" in words
    # Core says when there is one: never with neither (RequestsSaidTests' aRowWithNoNoticeAndNoNextSourceTakesNoNote)
    filter_ = flat(bare(core("RequestFilter.swift")))
    #? (F4c) - nor any of what a replace's row says
    assert "return note.isEmpty ? nil : note" in filter_
    assert ("let lines = [notice, lead, summary, purpose, waiting, counts, detail, asking, question] "
            "return off.isEmpty && lines.allSatisfy") in filter_


def test_the_progress_cell_says_the_time_left_and_is_whole_in_its_help():
    page = flat(bare(source(MAC_PAGE)))
    progress = body(page, "@ViewBuilder private func progressCell(_ row: RequestRow) -> some View {")
    assert ("Text(RequestColumns.progressText(row)) .font(Typeface.Mac.mono(.label)) .foregroundStyle(DWPalette.t2) "
            ".lineLimit(1) .layoutPriority(1) } .help(RequestColumns.progressHelp(row))") in progress
    # Core: the time left only while it downloads - never while filed or cancelled, nor (after review - App Design's
    # ruling 3) once files have failed
    requests = flat(bare(core("Requests.swift")))
    branch = requests[requests.index("} else if organizing {"):requests.index("row.brief = cancelling ? going")]
    assert ("row.timeLeft = (job.filesFailed ?? 0) > 0 ? nil : timeLeft(size: job.totalSize, "
            "bytes: job.bytesTransferred, speed: speed)") in branch
    assert requests.count("row.timeLeft =") == 1
    assert branch.index("} else {") < branch.index("row.timeLeft =")


def test_the_selected_downloads_line_is_above_the_status_bar_only_for_three_sections():
    page = flat(bare(source(MAC_PAGE)))
    content = body(page, "@ViewBuilder private func content(_ board: RequestsView) -> some View {")
    assert ("table(board) if let line = RequestSelected.of(selected.flatMap { (key: String) -> RequestRow? in "
            "Self.byKey(board)[key] }) { selectedLine(line) }") in content
    line = body(page, "private func selectedLine(_ line: RequestSelected) -> some View {")
    # the words' face at .s in the second colour, quality and size in the readout face, wrapped rather than cut
    assert "Text(facts).font(Typeface.Mac.mono(.small))" in line
    assert (".font(Typeface.Mac.text(.small)) .foregroundStyle(DWPalette.t2) .fixedSize(horizontal: false, vertical: true)"
            in line)
    assert ".overlay(alignment: .top) { DWRule(colour: DWPalette.frame) }" in line and "lineLimit" not in line
    # Core: nothing with no selection, or a done row's
    selected = flat(bare(core("RequestFilter.swift")))
    assert "guard let row, row.section != .done else { return nil }" in selected


def test_quality_and_size_are_in_the_help_and_what_voiceover_hears():
    filter_ = flat(bare(core("RequestFilter.swift")))
    assert "[row.title, row.facts, row.tries, row.askedBy].compactMap { $0 }.joined(separator: \"\\n\")" in flat(
        kept(core("RequestFilter.swift")))
    assert ('var said: [String?] = [row.title, row.artist, row.from.map { (peer: String) -> String in "from \\(peer)" }, '
            "row.facts]") in flat(kept(core("RequestFilter.swift")))
    assert "var said: [String?] = [row.title, row.line, row.facts, row.earlier, row.askedBy]" in filter_
    assert ".help(RequestSpoken.help(row))" in flat(bare(source(MAC_PAGE)))


# ----------------------------------------------------------------------------- the words

def test_the_servers_sentences_and_the_apps_new_words_are_never_titled():
    cards = kept(source(CARDS))
    page = kept(source(MAC_PAGE))
    drawn = [body(cards, "private struct CardFacts: View {"), body(cards, "private struct CardNotice: View {"),
             body(cards, "private struct CardNext: View {"), body(page, "private func rowNote("),
             body(page, "private func nextWords("), body(page, "private func selectedLine(")]
    for part in drawn:
        assert ".titled" not in part and "TitleCase" not in part, part[:60]
    job = body(cards, "struct JobCardView: View {")
    assert "row.dataLine ?? \" \")\n" in job and "dataLine ?? \" \").titled" not in job
    # Core makes none of them titled either: the U2c words, as written
    requests = kept(core("Requests.swift"))
    words = requests[requests.index("public static let earlierLead"):requests.index("public static func badgeText")]
    assert ".titled" not in words and "TitleCase" not in words
    assert 'public static let earlierLead = "Earlier:"' in words
    assert '"\\(name) (damaged: \\(reason))"' in words
    for said in ('"under a minute left"', '"\\(minutes) min left"', '"\\(hours) hr left"',
                 '"\\(hours) hr \\(rest) min left"'):
        assert said in words, said
    filter_ = kept(core("RequestFilter.swift"))
    for name in ("public struct RequestNote", "public struct RequestSelected"):
        part = body(filter_, name)
        assert ".titled" not in part and "TitleCase" not in part, name
