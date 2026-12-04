"""
The queue's covers (2 Dec - notes/ios.md "The queue's covers (2 Dec)"; iphone-redesign.md "Changed 1 Dec: the queue's
rows have covers and more room", drawn as iQueueCovers.dc.html; mac-redesign.md "Decided 1 Dec: the Mac's queue has
covers too", drawn as Album.dc.html's panel). James, 1 Dec: "I would like it if the album art would show up in the
queue", then "maybe a little more space in queue as well, its just a lot of info on the screen at the same time".

This holds:

  - On the phone every row is one row - the older songs, History's, the song playing's, Playing Next's, the list's (an
    album's under its heading too, where it had its title alone) and Autoplay's, out of Edit and in it: its song's
    cover 44 at its left, 12 from its words, 64 tall at least, the song playing's too - each one named value, tied
    here to the drawing's number. Its title in white at the row's size over "Artist · Album" small in the second
    colour, then its length in the readout face.
  - On the Mac a Queue row is 40 tall with a 28 cover - Album.dc.html's - and View > Row Size's Large (52, 40) where
    that is larger; its title over its line, its length; no number column; the song playing's row as it was.
  - (After review - App Design's rule, both apps) A row's line is "Artist · Album", but its artist alone under the
    album's own "Next from …" heading: QueuePageWords.artistAlone (Core, QueueTimeLeftTests) knows where, once for
    both apps; the song playing's rows and what VoiceOver reads in Edit as they were.
  - Every cover is the app's one cover cache's (CoverCache, through CoverImage), as the song playing's always was:
    nothing of the queue's own fetches, keeps or decodes a picture; one fetch however many rows show the same cover;
    (after review) the phone's asked at a list row's 128 (LibraryCover, CoverSize.row), as the Library's and Songs'
    rows ask theirs - not the 400 a 44-point CoverImage asks on a 3x phone.
  - A cover is hidden from VoiceOver, and every row says what it said before.
"""

import hashlib
import importlib.util
import math
import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
IOS = REPO / "ios"
APP = IOS / "App"
CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"
QUEUE = APP / "UpNext" / "UpNextScreen.swift"
PANELS = APP / "Player" / "MacPanels.swift"
COVER = APP / "Shared" / "CoverImage.swift"
ROW_SIZE = CORE / "MacRowSize.swift"
MAC_LOOK = CORE / "MacLook.swift"
DWLOOK = CORE / "DWLook.swift"
PALETTE = APP / "Look" / "DWPalette.swift"
TIME_LEFT = CORE / "QueueTimeLeft.swift"
TIME_LEFT_TESTS = IOS / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "QueueTimeLeftTests.swift"
TILES = APP / "Library" / "LibraryTiles.swift"
ROUTES = CORE / "Routes.swift"


def _load(name: str):
    spec = importlib.util.spec_from_file_location(f"_queue_covers_{name}", Path(__file__).resolve().parent / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


reader = _load("test_ios_no_web_app")


def code(path: Path) -> str:
    """Swift as code: its comments blanked, its literals kept."""
    return reader.views(path.read_text(encoding="utf-8"))[0]


def bare(path: Path) -> str:
    """Swift as code alone: its comments and its literals' contents blanked."""
    return reader.views(path.read_text(encoding="utf-8"))[1]


def flat(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def block(text: str, opening: int) -> str:
    """What the brace at `opening` holds, up to its partner."""
    depth = 0
    for index in range(opening, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[opening + 1:index]
    raise AssertionError("unbalanced braces")


def member(text: str, declaration: str) -> str:
    """The body of the one member declared as `declaration`."""
    found = list(re.finditer(r"(?<![\w.])" + re.escape(declaration) + r"\b[^{]*\{", text))
    assert len(found) == 1, f"{declaration} is declared {len(found)} times"
    return block(text, found[0].end() - 1)


def phone_half(text: str, declaration: str) -> str:
    """The `if phone {` branch of a member both devices run."""
    body = member(text, declaration)
    opener = "if phone {"
    return flat(block(body, body.index(opener) + len(opener) - 1))


def drawn(path: Path, name: str) -> tuple[float, str]:
    """A named size and the drawing its line says it is from."""
    found = re.search(rf"static let {name}: (?:CGFloat|Double) = ([0-9.]+)\s*// drawn: (.+)", path.read_text(encoding="utf-8"))
    assert found, name
    return float(found.group(1)), found.group(2)


# ----------------------------------------------------------------------------- the phone

#? iQueueCovers.dc.html's own inline numbers: every row `height: 64px` (the song playing's `.row.tall.on` too), its
#? `.cover` 44 by 44, the words' `.grow` `padding-left: 12px` - where iQueue.dc.html's rows were dw.ph's `.row` (48) and
#? the song playing's `.row.tall` (60), with no cover but the song playing's
PHONE_DRAWN = {"row": 64, "rowCover": 44, "coverGap": 12}


def test_the_phones_rows_are_iqueuecovers_numbers():
    for name, value in PHONE_DRAWN.items():
        number, where = drawn(QUEUE, name)
        assert number == value and where.startswith("iQueueCovers"), (name, number, where)
    queue = code(QUEUE)
    assert "fileprivate static let row: Double = 64" in queue and "private static let rowCover: CGFloat = 44" in queue
    #? the rows' sides as iQueue's (16), the words' 8 from the length, as before
    assert "private static let side: CGFloat = 16" in queue and "private static let footGap: CGFloat = 8" in queue
    #? the old heights were the look's: 48 a row, 60 the song playing's - neither is the queue's any more
    look = DWLOOK.read_text(encoding="utf-8")
    assert re.search(r"rowHeight: 48,\s+// dw\.ph: \.row height", look)
    assert re.search(r"tallRowHeight: 60,\s+// dw\.ph: \.row\.tall height", look)
    assert "tallRowHeight" not in queue
    #? every row 64 at least, the song playing's too, and Edit's: one named value
    assert ".padding(.horizontal, Self.side) .lookHeight(Self.row) .background(DWPalette.selbg)" in flat(
        member(queue, "private func playingRow"))
    assert ".padding(.horizontal, Self.side) .lookHeight(Self.row) .contentShape(Rectangle())" in phone_half(
        queue, "private func rowLabel")
    assert phone_half(queue, "struct QueueRowHeight: ViewModifier") == "content.lookHeight(UpNextScreen.row)"
    assert ".modifier(QueueRowHeight(phone: phone))" in member(queue, "private func editRow")
    #? the Mac's foot keeps its row of the look's: DWLook's rowHeight is the dock's foot's alone here
    assert queue.count("DWLook.here.rowHeight") == 1 and "DWLook.here.rowHeight" in member(queue, "private func macFoot")
    #? on the phone `lookHeight` is a least height: the row grows with its words at the larger text sizes, the cover
    #? keeping its frame
    raised = (APP / "Look" / "DWRaised.swift").read_text(encoding="utf-8")
    assert "if DWLook.here.grows {\n            frame(minHeight: CGFloat(height))" in raised


def test_every_row_on_the_phone_has_its_songs_cover():
    queue = code(QUEUE)
    #? one cover for every row: the song's, asked at a list row's size (below), 44 square in a frame of its own,
    #? square, unheard - (the queue's covers come sooner, test_ios_queue_covers_sooner.py) a larger size held standing in
    #? while it comes
    assert flat(member(queue, "private func cover")) == (
        "LibraryCover(id: id, pixels: CoverSize.row, standIn: true) .frame(width: Self.rowCover, height: Self.rowCover) "
        ".clipShape(Corners.artShape) .accessibilityHidden(true)")
    #? the song playing's
    assert "return HStack(spacing: Self.coverGap) { cover(playing.coverArt) VStack(alignment: .leading, spacing: 2) {" in flat(
        member(queue, "private func playingRow"))
    #? every row to come, History's and the older songs' (each drawn by rowLabel), 12 from its words
    assert ("HStack(spacing: Self.coverGap) { cover(track.coverArt) HStack(alignment: oneLine ? .firstTextBaseline : "
            ".center, spacing: Self.footGap) { text(track, artistAlone: artistAlone) .frame(maxWidth: .infinity, "
            "alignment: .leading)") in phone_half(queue, "private func rowLabel")
    for row in ("private func playRow", "private func historyRow", "private func pastRow"):
        assert flat(member(queue, row)).count("rowLabel(row.track") == 1, row
    #? and in Edit, dimmed with its words offline (the minus and the handle stay whole)
    assert ("HStack(spacing: Self.coverGap) { cover(row.track.coverArt) text(row.track, artistAlone: artistAlone) "
            ".frame(maxWidth: .infinity, alignment: .leading) } .modifier(UpNextDownload(songID: row.track.id, "
            "part: .look))") in phone_half(queue, "private func editRow")
    assert queue.count("cover(") - queue.count("private func cover(") == 3, "the song playing's, a row's, an Edit row's"
    #? one row for the whole list: no group draws its rows without their line (an album's had its title alone)
    assert not re.search(r"\blines\b", bare(QUEUE)) and "showsLines" not in queue
    page = re.search(r"\bvar body: some View \{", queue)
    body = flat(block(queue, page.end() - 1))
    assert body.count("rows(view.added) {") == 2
    assert body.count("rows(whole.rows, part: 0..<own, artistAlone: alone) {") == 2
    assert body.count("rows(whole.rows, part: own..<whole.rows.count) {") == 2
    assert ("editRow(row, index: index, rows: rows, artistAlone: artistAlone)" in queue
            and "playRow(row, next: next(index), artistAlone: artistAlone)" in queue)
    #? and the only CoverImage here is the dock's song playing's (the phone's rows ask through LibraryCover, the dock's
    #? rows are DockQueueRow's)
    assert queue.count("CoverImage(") == 1 and "CoverImage(" in member(queue, "private func macPlaying")
    assert queue.count("LibraryCover(") == 1


#? (After review) the phone's queue covers ask a list row's 128, as every other 44-or-48-point list row of the app does
#? (LibraryLook.rowCover's rows, Songs'): a 44-point CoverImage asks 44 x 3 = 132 on a 3x phone, which CoverSize.step
#? makes 400 - a tile's 640 KB decoded where a row's is 64 KB, crowding the Library's tiles out of CoverCache's 96 MB,
#? and missing the 128s the Library, Songs and Search already hold
def test_the_phones_queue_covers_ask_a_list_rows_size():
    routes = flat(bare(ROUTES))
    assert "public static let row = 128" in routes and "public static let tile = 400" in routes
    assert "public static let steps = [row, tile, hero]" in routes
    #? LibraryCover hands CoverImage the points that come to just under `pixels` at the screen's scale, so the step is
    #? `pixels`' own, whatever the scale
    tiles = code(TILES)
    #? (the queue's covers come sooner) its `standIn` passed on, off unless asked - the queue's rows' alone
    assert flat(member(tiles, "struct LibraryCover: View")) == (
        "let id: String? let pixels: Int var standIn = false @Environment(\\.displayScale) private var scale var body: "
        "some View { CoverImage(id: id, size: (CGFloat(pixels) - 0.5) / max(scale, 1), standIn: standIn) }")
    #? CoverImage asks the step for its points times the scale, rounded up - so on a 3x phone 44 points would be 400,
    #? and LibraryCover's 128 is 128 at either scale
    assert "private var step: Int { CoverSize.step(for: Int((size * scale).rounded(.up))) }" in flat(code(COVER))

    def step(points: float, scale: int) -> int:
        return min(size for size in (128, 400, 1024) if size >= math.ceil(points * scale))

    assert step(44, 3) == 400 and step(44, 2) == 128
    for scale in (2, 3):
        assert step((128 - 0.5) / scale, scale) == 128, scale
    #? the Library's rows ask so - the queue's the same
    assert "LibraryCover(id: album.coverArt, pixels: CoverSize.row)" in tiles
    assert "LibraryCover(id: id, pixels: CoverSize.row, standIn: true)" in flat(member(code(QUEUE), "private func cover"))
    #? the Mac's rows (28, 30 or 40 points at 2x: 56, 60, 80) are under 128 already: CoverImage at their points
    row = flat(member(code(PANELS), "struct DockQueueRow<Mark: View>: View"))
    assert "CoverImage(id: cover, size: side, standIn: true)" in row and max(28, 30, 40) * 2 <= 128


def test_the_phones_two_lines_and_length():
    queue = code(QUEUE)
    #? the title in white at the row's size, on one line
    assert flat(member(queue, "private func title")) == (
        "Text(words) .font(Typeface.Phone.text(.row)) .foregroundStyle(DWPalette.text) .lineLimit(1)")
    assert "static let text = hex(0xffffff)" in PALETTE.read_text(encoding="utf-8"), "iQueueCovers' #fff"
    #? under it its line (`rowLine`: "Artist · Album", the words the app had, UpNextWords.songLine - the artist alone
    #? under the album's own heading, below) small in the second colour (`.s.q`)
    text = flat(member(queue, "private func text"))
    assert text.startswith("VStack(alignment: .leading, spacing: 2) { let line = rowLine(track, artistAlone: artistAlone)")
    assert ("title(track.title) HStack(alignment: .firstTextBaseline, spacing: 4) { Text(line) "
            ".font(Typeface.Phone.text(.small)) .foregroundStyle(DWPalette.t2) .lineLimit(1) "
            "UpNextSongMark(songID: track.id) }") in text
    #? then the length in the readout face (`.mono.s.q`), centred on the two lines, on the title's baseline beside one
    row = phone_half(queue, "private func rowLabel")
    assert ("Text(AboutCard.trackTime(track.duration)) .font(Typeface.Phone.mono(.small)) "
            ".foregroundStyle(DWPalette.t2)") in row
    assert "let oneLine = rowLine(track, artistAlone: artistAlone).isEmpty" in row


# ----------------------------------------------------------------------------- the line, both apps

def test_under_the_albums_own_heading_a_rows_line_is_its_artist_on_both_apps():
    #? (After review - App Design's rule, iphone-redesign.md's queue section and mac-redesign.md "the Mac's queue has
    #? covers too") the second line is "Artist · Album", except under a "Next from <album>" heading, where it is the
    #? artist alone: the heading names the album. Core knows where (QueuePageWords.artistAlone - it was showsLines): under
    #? "From …" when every row is that album's, a compilation's rows by several artists too
    core = flat(member(code(TIME_LEFT), "public static func artistAlone(_ rows: [UpNextRow], title: String) -> Bool"))
    assert core == ('guard title.hasPrefix("From "), let first = rows.first?.track else { return false } '
                    "return rows.allSatisfy { $0.track.album == first.album }"), core
    assert "showsLines" not in code(TIME_LEFT)
    swift = flat(member(code(TIME_LEFT_TESTS), "func rowsSayTheirAlbumOnlyWhereTheHeadingHasnt"))
    for expected in ('#expect(QueuePageWords.artistAlone(one, title: "From Wilco (The Album)"))',
                     '#expect(!QueuePageWords.artistAlone(one, title: "Still to play"))',
                     "#expect(!QueuePageWords.artistAlone(one, title: UpNextWords.playingNext))",
                     '#expect(QueuePageWords.artistAlone(compilation, title: "From Wilco (The Album)"))',
                     '#expect(!QueuePageWords.artistAlone(many, title: "From Wilco (The Album)"))'):
        assert expected in swift, expected
    queue = code(QUEUE)
    #? the rule asked once, for both apps, of the list's own rows under their heading
    page = re.search(r"\bvar body: some View \{", queue)
    body = flat(block(queue, page.end() - 1))
    assert body.count("QueuePageWords.artistAlone(") == 1
    assert ("let own = split.list?.rows.count ?? 0 let alone = split.list.map { QueuePageWords.artistAlone($0.rows, "
            "title: $0.title) } ?? false if phone {") in body
    #? the phone's and the Mac's list rows each pass it; Playing Next's and Autoplay's rows don't (their default, false)
    #? (Title Case, 2 Dec) each under its heading drawn titled from the same list's title (titledHeading) - the rule
    #? reads the title, never the drawn heading: tests/test_ios_title_case.py
    assert body.count("heading(Self.titledHeading(list.title)) rows(whole.rows, part: 0..<own, artistAlone: alone) {") == 1
    assert body.count("macHeading(Self.titledHeading(list.title)) rows(whole.rows, part: 0..<own, artistAlone: alone) {") == 1
    assert body.count("artistAlone:") == 2
    assert "artistAlone: Bool = false," in flat(re.search(r"private func rows\([^{]*\{", queue).group(0))
    #? History's and the older songs' rows are never under an album's heading: their rowLabel's default - (U3b) the
    #? Mac's too, which pass only whether they are selected
    for row in ("private func historyRow", "private func pastRow"):
        assert "rowLabel(row.track) }" in flat(member(queue, row)), row
    assert "macActs(rowLabel(row.track, selected: picked == .entry(row.key))," in flat(member(queue, "private func macHistoryRow"))
    assert "macActs(rowLabel(row.track, selected: picked == .past(row.key))," in flat(member(queue, "private func macPastRow"))
    assert ("macActs(rowLabel(row.track, artistAlone: artistAlone, selected: picked == .entry(row.key)),"
            in flat(member(queue, "private func macRow")))
    assert "private func rowLabel(_ track: QueueTrack, artistAlone: Bool = false, selected: Bool = false)" in queue
    #? one line for both apps: the artist alone there, "Artist · Album" everywhere else - data, no words of its own
    assert flat(member(queue, "private func rowLine")) == (
        "artistAlone ? track.artist : UpNextWords.songLine(artist: track.artist, album: track.album)")
    #? the phone's row (out of Edit and in it, through `text`) and the Mac's (DockQueueRow, through macWords) both draw it
    assert flat(member(queue, "private func text")).count("rowLine(track, artistAlone: artistAlone)") == 1
    assert "line: rowLine(track, artistAlone: artistAlone)," in flat(member(queue, "private func macWords"))
    assert queue.count("rowLine(") - queue.count("private func rowLine(") == 3, "text's, the phone row's oneLine, macWords'"
    #? the song playing's rows as they were: "Artist · Album" (the phone's by digest in test_ios_dock_look.py)
    assert "UpNextWords.songLine(artist: playing.artist, album: playing.album)" in flat(member(queue, "private func macPlaying"))
    assert "rowLine" not in member(queue, "private func playingRow") and "rowLine" not in member(queue, "private func macPlaying")


# ----------------------------------------------------------------------------- the Mac

#? Album.dc.html's panel: a queue row `height: 40px` with its `.cover` 28 by 28 (was dw.css's `.row`, 30, no cover)
MAC_DRAWN = {"queueRow": 40, "queueCover": 28}


def row_sizes() -> dict[str, tuple[float, float]]:
    """View > Row Size's rows and covers, as MacRowSize says them (Small's row is MacLook.rowHeight)."""
    text = flat(bare(ROW_SIZE))
    height = re.search(r"public var rowHeight: Double \{ switch self \{ case \.small: return MacLook\.rowHeight "
                       r"case \.medium: return (\d+) case \.large: return (\d+) \} \}", text)
    cover = re.search(r"public var cover: Double \{ switch self \{ case \.small: return (\d+) case \.medium: return "
                      r"(\d+) case \.large: return (\d+) \} \}", text)
    small = float(re.search(r"public static let rowHeight: Double = (\d+)", MAC_LOOK.read_text(encoding="utf-8")).group(1))
    return {"small": (small, float(cover.group(1))), "medium": (float(height.group(1)), float(cover.group(2))),
            "large": (float(height.group(2)), float(cover.group(3)))}


def test_the_macs_rows_are_album_dc_htmls_numbers():
    for name, value in MAC_DRAWN.items():
        number, where = drawn(PANELS, name)
        assert number == value and where.startswith("Album.dc.html"), (name, number, where)
    panels = code(PANELS)
    row = flat(member(panels, "struct DockQueueRow<Mark: View>: View"))
    assert "let side = Self.coverSide(rowSize)" in row
    assert "static func coverSide(_ rowSize: MacRowSize) -> CGFloat { max(DockLook.queueCover, CGFloat(rowSize.cover)) }" \
        in row
    assert ".padding(.horizontal, DockLook.rowSide) .frame(height: max(DockLook.queueRow, CGFloat(rowSize.rowHeight))) " \
           ".contentShape(Rectangle())" in row
    assert ".dockRowHeight()" not in row, "40 at least, not Row Size's 30"
    #? at each Row Size: 40 and 28 where it was 30 (Small, the standard) or 40 (Medium); Large's own 52 and 40
    sizes = row_sizes()
    assert sizes["small"] == (30, 20) and sizes["medium"] == (40, 28) and sizes["large"] == (52, 40), sizes
    drawn_row = {size: (max(MAC_DRAWN["queueRow"], height), max(MAC_DRAWN["queueCover"], side))
                 for size, (height, side) in sizes.items()}
    assert drawn_row == {"small": (40, 28), "medium": (40, 28), "large": (52, 40)}, drawn_row
    #? its cover, 10 from its words (the panel's `.f.grow` gap, the song playing's too), square, unheard - (U7a) its
    #? click laid over the row from the Queue, outside the row's `.disabled` (test_ios_cover_full_size.py,
    #? test_a_dimmed_queue_songs_cover_opens)
    assert ("HStack(spacing: DockLook.rowSide) { CoverImage(id: cover, size: side, standIn: true) .frame(width: side, "
            "height: side) "
            ".clipShape(DWCorners.coverShape) .accessibilityHidden(true) HStack(alignment: line.isEmpty ? "
            ".firstTextBaseline : .center, spacing: DockLook.factGap) {") in row
    assert ("HStack(spacing: DockLook.rowSide) { CoverImage(id: playing.coverArt, size: DockLook.playingCover, "
            "standIn: true)") in flat(
        member(code(QUEUE), "private func macPlaying"))
    #? the title over its line - always two lines now (Small put them side by side) - then the mark and the length
    assert ("VStack(alignment: .leading, spacing: 1) { titleText if !line.isEmpty { lineText } } .frame(maxWidth: "
            ".infinity, alignment: .leading) mark Text(length) .font(DockType.smallReadout) "
            ".foregroundStyle(selected ? DWPalette.selt : DWPalette.t2) "
            ".frame(width: DockLook.lengthWidth, alignment: .trailing)") in row
    assert "rowSize != .small" not in row and "layoutPriority" not in row
    #? (U3b) its words in the lists' selection colours while it is the row selected, as MacColumnList's `.row.on`
    assert flat(member(panels, "private var titleText: some View")).startswith(
        "Text(title) .font(DockType.words) .foregroundStyle(selected ? DWPalette.selt : DWPalette.head)")
    assert flat(member(panels, "private var lineText: some View")).startswith(
        "Text(line) .font(DockType.small) .foregroundStyle(selected ? DWPalette.selt : DWPalette.t2)")
    #? each Queue row drawn by it, its line every row's (`rowLine`: the artist alone under the album's own heading -
    #? App Design's rule, test_under_the_albums_own_heading_a_rows_line_is_its_artist_on_both_apps) - (U3b) and whether
    #? it is the row selected; the Mac has no Edit rows
    assert flat(member(code(QUEUE), "private func macWords")) == (
        "DockQueueRow(cover: track.coverArt, title: track.title, line: rowLine(track, artistAlone: artistAlone), "
        "length: AboutCard.trackTime(track.duration), selected: selected) "
        "{ UpNextSongMark(songID: track.id) }")


def test_the_macs_queue_rows_have_no_number_column():
    row = flat(member(code(PANELS), "struct DockQueueRow<Mark: View>: View"))
    #? its three words - the title, the line, the length - and no number: no number's width, nothing counted
    assert re.findall(r"\bText\((\w+)\)", row) == ["length", "title", "line"], re.findall(r"\bText\((\w+)\)", row)
    assert "number" not in row.lower() and "DockLook.numberWidth" not in row
    stored = re.findall(r"\blet (\w+):", member(code(PANELS), "struct DockQueueRow<Mark: View>: View"))
    assert stored == ["cover", "title", "line", "length", "mark"], stored
    #? the number's width is the album songs' box's (DockSongRow) alone
    panels = code(PANELS)
    assert panels.count("DockLook.numberWidth") == 1 and "DockLook.numberWidth" in member(panels, "struct DockSongRow: View")


#? the dock's song playing as at a2ca6f07 (44 tall, its 30 cover, "Artist · Album", its mark and length) - unchanged
#? but (the queue's covers come sooner, 2 Dec) its cover's `standIn: true`: a larger size held while its own comes, as
#? every queue row's (it was 99a674d8dca0cfc2) - and (U7a, 3 Dec) its cover's click and its card's VoiceOver action,
#? the cover opening full size (test_ios_cover_full_size.py; it was 9002e3b80da93efc)
MAC_PLAYING = "996a231fed2f4347"


def test_the_macs_song_playing_is_as_it_was():
    playing = flat(member(code(QUEUE), "private func macPlaying"))
    assert hashlib.sha256(playing.encode("utf-8")).hexdigest()[:16] == MAC_PLAYING
    look = flat(member(code(PANELS), "enum DockLook"))
    assert "static let playingRow: CGFloat = 44" in look and "static let playingCover: CGFloat = 30" in look


# ----------------------------------------------------------------------------- VoiceOver

def test_a_cover_is_hidden_from_voiceover_and_every_row_says_what_it_said():
    #? CoverImage hides itself, and each queue cover says so again where it is drawn
    assert flat(member(code(COVER), "var body: some View")).count(".accessibilityHidden(true)") == 1
    queue = code(QUEUE)
    assert flat(member(queue, "private func cover")).endswith(".clipShape(Corners.artShape) .accessibilityHidden(true)")
    row = flat(member(code(PANELS), "struct DockQueueRow<Mark: View>: View"))
    assert ".clipShape(DWCorners.coverShape) .accessibilityHidden(true)" in row
    for text in (queue, code(PANELS)):
        assert ".accessibilityHidden(false)" not in text
    for drawn_cover in (flat(member(queue, "private func cover")), row):
        for said in (".accessibilityLabel(", ".accessibilityValue(", ".accessibilityHint(", ".accessibilityElement("):
            assert said not in drawn_cover, said
    #? each row's words as at a2ca6f07: a row to come "<title>, play now", History's and the older songs' "<title>,
    #? play again" (the Button's own label, over everything in it), Edit's one element "<title>, <Artist · Album>",
    #? the song playing's its words combined - its cover among them unheard - and a heading
    play = flat(member(queue, "private func playRow"))
    assert ".buttonStyle(.plain) .accessibilityLabel(UpNextWords.playNow(row.track.title)) " \
           ".modifier(UpNextDownload(songID: row.track.id, part: .row))" in play
    for again in ("private func historyRow", "private func pastRow"):
        assert ".buttonStyle(.plain) .accessibilityLabel(UpNextWords.playAgain(row.track.title)) " \
               ".modifier(UpNextDownload(songID: row.track.id, part: .row))" in flat(member(queue, again)), again
    edit = flat(member(queue, "private func editRow"))
    assert "let line = UpNextWords.songLine(artist: row.track.artist, album: row.track.album)" in edit
    assert (".modifier(QueueRowHeight(phone: phone)) .accessibilityElement(children: .ignore) "
            ".accessibilityLabel([title, line].filter { !$0.isEmpty }.joined(separator: \", \")) "
            ".modifier(UpNextDownload(songID: row.track.id, part: .words))") in edit
    playing = flat(member(queue, "private func playingRow"))
    assert ".accessibilityElement(children: .combine) .accessibilityAddTraits(.isHeader)" in playing


# ----------------------------------------------------------------------------- the one cover cache

def test_the_rows_covers_come_from_the_one_cover_cache():
    queue = code(QUEUE)
    panels = code(PANELS)
    drawn_covers = (flat(member(queue, "private func cover")), flat(member(panels, "struct DockQueueRow<Mark: View>: View")))
    #? CoverImage - the phone's through LibraryCover, which is CoverImage alone at a list row's size - and nothing of
    #? the queue's own: no fetch, no store, no decode, no task of its own
    assert drawn_covers[0].startswith("LibraryCover(id: id, pixels: CoverSize.row, standIn: true)")
    assert flat(member(code(APP / "Library" / "LibraryTiles.swift"), "struct LibraryCover: View")).endswith(
        "var body: some View { CoverImage(id: id, size: (CGFloat(pixels) - 0.5) / max(scale, 1), standIn: standIn) }")
    assert drawn_covers[1].count("CoverImage(id: cover, size: side, standIn: true)") == 1
    for drawn_cover in drawn_covers:
        for own in ("NSCache", "URLSession", "URLCache", "CoverCache", "KeptCovers", "UIImage", "Image(", ".task",
                    "Task", "await", "client", "coverRequest", "Data("):
            assert own not in drawn_cover.replace("CoverImage(", "").replace("LibraryCover(", ""), own
    for text in (queue, panels):
        for own in ("NSCache", "URLCache", "CoverCache", "KeptCovers", "UIImage", "byPreparingForDisplay"):
            assert own not in text, own
    #? the app has its caches as before, none new: the covers' one (CoverCache), the folders' and the artist pictures'
    app = {path.relative_to(APP).as_posix(): bare(path) for path in sorted(APP.rglob("*.swift"))}
    caches = sorted(found for text in app.values() for found in re.findall(r"\bclass (\w*Cache)\b", text))
    assert caches == ["ArtistPictureCache", "CoverCache", "FolderCoverCache"], caches
    assert sum(text.count("static let shared = CoverCache()") for text in app.values()) == 1
    #? CoverImage draws what the cache holds at once, else asks it once the view shows - a task called off as it goes
    cover = flat(member(code(COVER), "struct CoverImage: View"))
    assert "let image = loaded?.key == key ? loaded?.image : cached" in cover
    assert ("guard let id, let client = server.client, CoverCache.shared.cached(client: client, id: id, size: step) == nil "
            "else { return } if standIn { await standingIn(id: id, client: client, key: key) return } let got = await "
            "CoverCache.shared.load(client: client, id: id, size: step)") in cover
    assert ".task(id: asking) {" in cover and ".onDisappear { loaded = nil }" in cover
    #? one fetch however many rows wait on the same cover (by server, id and size), called off when none does
    cache = flat(member(code(COVER), "final class CoverCache"))
    assert "if let asking = loading[flight] { task = asking.task loading[flight] = (task, asking.waiting + 1) }" in cache
    assert "loading[flight] = nil task.cancel()" in cache
    assert '"\\(client.server.key)|\\(id)|\\(size)"' in cache
    #? a downloaded album's cover from the phone first, the disk's while deadwax can't be reached (CoverCache's own)
    assert "if archive == nil, let kept = KeptCovers.shared.url(for: id)," in cache
    assert "if self?.offline == true {" in cache and "Self.onDisk(request)" in cache
    #? the empty square while it comes and for a song with none: the cover's own ground, as everywhere
    assert "Rectangle().fill(Palette.coverEmpty)" in cover
