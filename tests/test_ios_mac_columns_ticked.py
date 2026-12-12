"""
More columns to tick (C1 - notes/ios.md "More columns to tick (C1)"; deadwax-plans/mac-columns-start-note.md and App
Design's rulings on it of 11 Dec). Read from the Swift source, as test_ios_mac_columns.py reads U5a's:

  - a column may start hidden - Albums' Genre, Length, Plays, Last Played and Added; an album's and a playlist's songs'
    Artist, Year, Format, Quality and Size - on those three lists alone, each of which offers hiding;
  - what's kept gains `ticked`, written only when it holds something, the version still 1: a Mac that ticks nothing
    writes the very value it wrote before (MacColumnsTests holds the bytes), and Reset Columns' Kept() empties it;
  - each set read for its own kind of column: `hidden` for a column shipped shown, `ticked` for one that starts hidden;
  - the squeeze runs too for a ticked column with no width kept, and past the leasts the ticked ones are given up from
    the right - still ticked - never a column shipped shown, the name or the •••;
  - the cells by their column's key; the Title's artist left out while Artist is ticked; Albums' five sort as Mac-only
    orders, by absolute times - only the cells' words read a `now`, as Artists' do; the song lists still sort nothing;
  - the iPhone untouched: nothing of it outside the Mac's own files.

Core's rules - the round trips, the menus, the squeeze and the give-up worked through at every width - are Swift
Testing's (MacColumnsTests, MacListOrdersTests, MacColumnFactsTests).
"""

import re
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
TESTS = REPO / "ios" / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests"
ALBUMS = APP / "Mac" / "Library" / "MacAlbumsPage.swift"
ALBUM = APP / "Mac" / "Album" / "MacAlbumPage.swift"
PLAYLIST = APP / "Mac" / "Album" / "MacPlaylistPage.swift"
HEADER = APP / "Mac" / "Components" / "MacColumnHeader.swift"
STORE = APP / "Mac" / "Components" / "MacColumnStore.swift"
LIST = APP / "Mac" / "Components" / "MacColumnList.swift"


def code(path: Path) -> str:
    """A Swift file with its // comments blanked, whitespace folded (no line read here holds a // in a string)."""
    return " ".join(re.sub(r"//[^\n]*", "", path.read_text(encoding="utf-8")).split())


def body(text: str, opening: str) -> str:
    """What the one member opening with `opening` holds, from its first `{` to its partner."""
    assert text.count(opening) == 1, f"{opening}: {text.count(opening)}"
    start = text.index("{", text.index(opening) + len(opening) - 1)
    depth = 0
    for at in range(start, len(text)):
        depth += {"{": 1, "}": -1}.get(text[at], 0)
        if depth == 0:
            return text[start + 1:at].strip()
    raise AssertionError("unbalanced")


COLUMN = re.compile(r'MacListColumn\(title: ([\w.]+), width: \.(fixed\((\d+)\)|flexible), key: "(\w+)"'
                    r'(, startsHidden: true)?\)')
TEST_COLUMN = re.compile(r'Column\(key: "(\w+)", title: "[^"]*", width: \.(fixed\((\d+)\)|flexible), control: \w+'
                         r'(, startsHidden: true)?\)')

#? each list's columns in order: key, width (None: flexible), whether it starts hidden - App Design's orders
EXPECTED = {
    #? (Albums' Format, Quality and Size) Format, Quality and Size after Length, at the songs' widths
    ALBUMS: [("album", None, False), ("artist", 150, False), ("year", 54, False), ("genre", 110, True),
             ("songs", 58, False), ("length", 66, True), ("format", 64, True), ("quality", 80, True),
             ("size", 66, True), ("plays", 70, True), ("lastPlayed", 124, True), ("added", 100, True)],
    ALBUM: [("number", 46, False), ("title", None, False), ("artist", 150, True), ("year", 54, True),
            ("plays", 70, False), ("length", 66, False), ("format", 64, True), ("quality", 80, True),
            ("size", 66, True), ("more", 44, False)],
    PLAYLIST: [("number", 46, False), ("title", None, False), ("artist", 150, True), ("album", 190, False),
               ("year", 54, True), ("length", 66, False), ("format", 64, True), ("quality", 80, True),
               ("size", 66, True)],
}
#? the Swift tests' copies, which work the narrow windows through: MacColumnsTests' albumsC1, albumC1, playlistC1
TEST_COPIES = {ALBUMS: "static let albumsC1 = [", ALBUM: "static let albumC1 = [", PLAYLIST: "static let playlistC1 = ["}


def bracketed(text: str, opening: str) -> str:
    """What the one `[` that `opening` ends with holds, up to its partner."""
    assert text.count(opening) == 1, opening
    start = text.index(opening) + len(opening) - 1
    depth = 0
    for at in range(start, len(text)):
        depth += {"[": 1, "]": -1}.get(text[at], 0)
        if depth == 0:
            return text[start + 1:at]
    raise AssertionError("unbalanced")


def columns(path: Path) -> list:
    found = COLUMN.findall(code(path))
    return [(key, int(points) if points else None, bool(hidden)) for _, _, points, key, hidden in found]


# ----------------------------------------------------------------------------- which columns start hidden


def test_three_lists_start_columns_hidden_and_each_offers_hiding():
    for path, wanted in EXPECTED.items():
        assert columns(path) == wanted, path.name
        # the list offers hiding, or a column that starts hidden could never be shown
        #? (Albums' Format, Quality and Size) Albums hands the list the columns its server offers (`shown`)
        call = re.search(r"MacColumnList\(columns: (?:Self\.columns|shown),.*?selected:", code(path)).group(0)
        assert "hideable: true" in call, path.name
        assert ("columns: shown," in call) == (path == ALBUMS), path.name
    # no other file declares one
    every = sorted(path.relative_to(APP).as_posix() for path in APP.rglob("*.swift")
                   if "startsHidden: true" in path.read_text(encoding="utf-8"))
    assert every == ["Mac/Album/MacAlbumPage.swift", "Mac/Album/MacPlaylistPage.swift",
                     "Mac/Library/MacAlbumsPage.swift"]
    # the list's column says it, false by default; the header hands it to Core's rules
    assert "let key: String var startsHidden = false }" in code(LIST)
    rules = body(code(HEADER), "private var rules: [MacColumns.Column] {")
    assert ("MacColumns.Column(key: columns[index].key, title: columns[index].title, width: columns[index].width, "
            "control: controls.contains(index), startsHidden: columns[index].startsHidden)") in rules


def test_the_swift_tests_work_through_the_pages_own_columns():
    tests = code(TESTS / "MacColumnsTests.swift")
    for path, opening in TEST_COPIES.items():
        copy = bracketed(tests, opening)
        found = [(key, int(points) if points else None, bool(hidden))
                 for key, _, points, hidden in TEST_COLUMN.findall(copy)]
        assert found == EXPECTED[path], path.name


# ----------------------------------------------------------------------------- what's kept


def test_ticked_is_kept_beside_hidden_written_only_when_it_holds_something():
    columns_swift = code(CORE / "MacColumns.swift")
    kept = body(columns_swift, "public struct Kept: Codable, Equatable, Sendable {")
    assert "public var ticked: Set<String>" in kept
    assert "hidden: Set<String> = [], ticked: Set<String> = []) {" in kept
    assert "public var sized: Bool { !points.isEmpty || !shares.isEmpty }" in kept
    assert "public var isEmpty: Bool { !sized && hidden.isEmpty && ticked.isEmpty }" in kept
    assert "case points, shares, hidden, ticked }" in kept
    # read when present, an old value reading as none ticked - every key kept, nothing filtered out
    decode = body(kept, "public init(from decoder: Decoder) throws {")
    assert decode.endswith("hidden = Set(try values.decodeIfPresent([String].self, forKey: .hidden) ?? []) "
                           "ticked = Set(try values.decodeIfPresent([String].self, forKey: .ticked) ?? [])")
    # written only when not empty: a Mac that ticks nothing writes the very value it wrote before
    encode = body(kept, "public func encode(to encoder: Encoder) throws {")
    assert encode == ("var values = encoder.container(keyedBy: CodingKeys.self) try values.encode(points, forKey: "
                      ".points) try values.encode(shares, forKey: .shares) try values.encode(hidden.sorted(), forKey: "
                      ".hidden) if !ticked.isEmpty { try values.encode(ticked.sorted(), forKey: .ticked) }")
    # never filtered against the columns a build knows: a tick of a column a later build or server offers survives -
    # a list dropped only when nothing of it is kept
    prefs = body(columns_swift, "public enum Prefs {")
    assert prefs.count(".filter") == 2 and prefs.count(".filter { !$0.value.isEmpty }") == 2
    # the version kept at 1: another would read every Mac's widths as nothing kept
    assert "public static let version = 1" in columns_swift
    # Reset Columns: an empty Kept - `ticked` emptied with the widths and the hidden
    assert "func reset(_ list: String) { keep(MacColumns.Kept(), for: list) }" in code(STORE)


def test_each_set_is_read_for_its_own_kind_of_column():
    rules = code(CORE / "MacColumns.swift")
    assert body(rules, "static func shows(_ column: Column, hidden: Set<String>, ticked: Set<String>) -> Bool {") == (
        "column.startsHidden ? ticked.contains(column.key) : !hidden.contains(column.key)")
    shown = body(rules, "public static func shown(_ columns: [Column], hidden: Set<String>, ticked: Set<String> = []) "
                        "-> [Int] {")
    assert shown == ("let hideable = Set(self.hideable(columns)) return columns.indices.filter { (index: Int) -> Bool "
                     "in !hideable.contains(index) || shows(columns[index], hidden: hidden, ticked: ticked) }")
    menu = body(rules, "public static func menu(_ columns: [Column], words: [String], kept: Kept) -> MacMenu.Columns {")
    assert "shown: shows(columns[index], hidden: kept.hidden, ticked: kept.ticked))" in menu
    toggled = body(rules, "public static func toggled(_ kept: Kept, key: String, of columns: [Column] = []) -> Kept {")
    assert toggled == ("var now = kept if columns.contains(where: { (column: Column) -> Bool in column.key == key && "
                       "column.startsHidden }) { now.ticked.formSymmetricDifference([key]) } else if "
                       "now.hidden.contains(key) { now.hidden.remove(key) } else { now.hidden.insert(key) } return now")
    # the header's right-click and View > Columns both by the list's own columns
    assert "MacColumnStore.shared.toggle(choice.key, in: key, of: rules)" in code(HEADER)
    assert "MacColumnStore.shared.toggle(key, in: list, of: columns)" in code(STORE)


# ----------------------------------------------------------------------------- narrow windows


def test_past_the_leasts_the_ticked_ones_are_given_up_from_the_right():
    rules = code(CORE / "MacColumns.swift")
    given = body(rules, "public static func given(_ columns: [Column], shown: [Int], total: Double, grow: Double) -> "
                        "[Int] {")
    assert given == ("var shown = shown while let last = shown.last(where: { (index: Int) -> Bool in "
                     "columns[index].startsHidden }), leasts(shown.map { (index: Int) -> Column in columns[index] }, "
                     "grow: grow).reduce(0, +) > total { shown.removeAll { (index: Int) -> Bool in index == last } } "
                     "return shown")
    # given up in the fit alone, over the page's width - what's kept untouched, so a column given up stays ticked
    fit = body(code(HEADER), "func fit(_ total: Double) -> MacColumnFit {")
    assert fit.count("MacColumns.given(") == 1 and "MacColumns.given(every, shown: ticked, total: total, grow: grow)" in fit
    assert rules.count("given(") == 1 + 0 and "MacColumns.given(" not in code(STORE)
    # the menus list every column of the list, given up or not: View > Columns is told `every`
    assert 'front.told(key ?? "", columns: every, words: words)' in fit
    # the squeeze for a ticked column drawn with no width kept; nothing ticked drawn, MacTable's as before
    widths = body(rules, "public static func widths(_ columns: [Column], kept: Kept, total: Double, grow: Double) -> "
                         "[Double] {")
    assert widths.startswith("guard kept.sized || columns.contains(where: \\.startsHidden) else { return "
                             "MacTable.widths(columns.map(\\.width), total: total) }")


# ----------------------------------------------------------------------------- the pages


def test_the_cells_follow_their_columns_key():
    albums = body(code(ALBUMS), "private func cell(_ album: IndexAlbum, _ key: String, playing: String?, files: "
                                "[String: AlbumFilesEntry]?) -> some View {")
    assert "switch key {" in albums
    for case, says in (('case "genre":', 'Text(album.genre ?? "") .help(album.genre ?? "") .foregroundStyle(DWPalette.t2)'),
                       ('case "length":', "MacReadout(words: MacColumnFacts.length(album))"),
                       ('case "plays":', "MacReadout(words: MacAlbumFacts.plays(album.playCount))"),
                       ('case "lastPlayed":', "Text(ArtistTotals.lastPlayedWords(ArtistTotals.playedAt(album), now: now))"
                                              " .font(Typeface.Mac.text(.small)) .foregroundStyle(DWPalette.t2)"),
                       #? (Albums' Format, Quality and Size) Core's words for the album the kept answer names
                       ('case "format":', "readout(AlbumFilesWords.format(files?[album.id]))"),
                       ('case "quality":', "readout(AlbumFilesWords.quality(files?[album.id]))"),
                       ('case "size":', "MacReadout(words: AlbumFilesWords.size(files?[album.id]))"),
                       ("default:", "Text(ArtistTotals.lastPlayedWords(MacColumnFacts.addedAt(album), now: now))"
                                    " .font(Typeface.Mac.text(.small)) .foregroundStyle(DWPalette.t2)")):
        assert f"{case} {says}" in albums, case
    album = body(code(ALBUM), "private func cell(_ line: Line, _ column: Int, album: Album, heard: QueueTrack?, "
                              "alac: Bool, byArtist: Bool) -> some View {")
    playlist = body(code(PLAYLIST), "@ViewBuilder private func cell(_ line: Line, _ column: Int, heard: QueueTrack?, "
                                    "byArtist: Bool) -> some View {")
    for text, alac in ((album, "alac"), (playlist, "MacColumnFacts.alac([song])")):
        assert "switch Self.columns[column].key {" in text
        assert 'case "artist": MacSongArtist(song: song)' in text
        assert 'case "year": MacReadout(words: MacColumnFacts.year(song))' in text
        assert f'case "format": MacReadout(words: MacColumnFacts.format(song, alac: {alac}))' in text
        #? (Albums' Format, Quality and Size) said "24-bit, 96 kHz" by VoiceOver, the shared rule's
        assert (f'case "quality": MacReadout(words: MacColumnFacts.quality(song, alac: {alac})) '
                f".accessibilityLabel(MacColumnFacts.quality(song, alac: {alac}, spoken: true))") in text
        assert 'case "size": MacReadout(words: MacColumnFacts.size(song))' in text
    # the ••• still the album page's last column, its cell the switch's default
    assert "controls: [Self.columns.count - 1]" in code(ALBUM) and album.count("default:") == 1
    assert "QueueMenu(request: row(line, album))" in album[album.index("default:"):]
    # the album's MP4s called ALAC or AAC once for the album, as its Properties are
    assert "let alac = MacColumnFacts.alac(songs)" in code(ALBUM)
    assert "MacReadout" not in code(LIST) and code(ALBUM).count("struct MacReadout: View {") == 1
    assert ("struct MacReadout: View { let words: String var body: some View { Text(words)"
            ".font(Typeface.Mac.mono(.small)).foregroundStyle(DWPalette.t2) } }") in code(ALBUM)


def test_the_titles_artist_is_left_out_while_artist_is_ticked():
    album = code(ALBUM)
    assert 'let byArtist = MacColumnStore.shared.kept("album").ticked.contains("artist")' in album
    assert "cell(line, column, album: album, heard: heard, alac: alac, byArtist: byArtist)" in album
    assert "if !byArtist, let artist = AlbumPageLines.artistShown(song, albumArtist: album.artist) {" in album
    playlist = code(PLAYLIST)
    assert 'let byArtist = MacColumnStore.shared.kept("playlist").ticked.contains("artist")' in playlist
    assert "cell(line, column, heard: heard, byArtist: byArtist)" in playlist
    assert "if !byArtist, let artist = song.artist, !artist.isEmpty {" in playlist
    # the list keys read are the pages' own
    assert 'key: "album", hideable: true' in album and 'key: "playlist", hideable: true' in playlist


def test_albums_new_columns_sort_as_mac_only_orders_and_their_words_read_a_now():
    orders = code(CORE / "MacListOrders.swift")
    albums = body(orders, "public enum Albums {")
    #? (Albums' Format, Quality and Size) and the files' three: Format A to Z, Quality Highest First, Size Largest First
    assert ('public static let kinds: [String: Kind] = ["album": .text, "artist": .text, "year": .date, "songs": .count, '
            '"genre": .text, "length": .length, "plays": .count, "lastPlayed": .date, "added": .date, "format": .text, '
            '"quality": .grouped(first: MacColumns.Words.highestFirst, last: MacColumns.Words.lowestFirst), '
            '"size": .size]') in albums
    # none joined to the pop-up: Added is never Recently Added
    named = body(albums, "public static func named(_ sorted: Sorted) -> AlbumSort? {")
    for key in ("genre", "length", "plays", "lastPlayed", "added", "format", "quality", "size"):
        assert f'"{key}"' not in named, key
    facts = body(albums, "public static func facts(_ albums: [IndexAlbum], key: String) -> [Fact] {")
    for case in ('case "genre": return .words(album.genre)',
                 'case "length": return .number((album.duration ?? 0) > 0 ? album.duration : nil)',
                 'case "plays": return .number((album.playCount ?? 0) > 0 ? album.playCount.map(Double.init) : nil)',
                 'case "lastPlayed": return .number(ArtistTotals.playedAt(album).map(Double.init))',
                 'case "added": return .number(MacColumnFacts.addedAt(album).map(Double.init))'):
        assert case in facts, case
    # the dates' words read against a `now` taken at appearing and at a day's change, as Artists' are (the sort reads
    # the times themselves, above)
    page = code(ALBUMS)
    assert "@State private var now = ArtistTotals.now()" in page
    assert (".onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) "
            "{ _ in now = ArtistTotals.now() }") in page
    assert "now = ArtistTotals.now()" in body(page, ".onAppear {")
    assert "Date()" not in page
    # the song lists still sort nothing (test_ios_mac_columns.py's five lists): no order, no MacListOrders
    for path in (ALBUM, PLAYLIST):
        assert "MacListSort(" not in code(path) and "MacListOrders" not in code(path) and "sort:" not in code(path)


def test_the_iphone_is_untouched():
    # nothing of C1 outside the Mac's own files: the phone never draws these lists nor asks the store
    for path in sorted(APP.rglob("*.swift")):
        rel = path.relative_to(APP).as_posix()
        text = code(path)
        if not rel.startswith("Mac/"):
            for name in ("MacColumnFacts", "startsHidden", "kept.ticked", '.ticked.contains("artist")', "MacReadout",
                         "MacSongArtist", "LibraryColumnWords.genre", "MacAlbumFacts.Words.quality",
                         "AlbumFilesWords", "MacAlbumFiles"):
                assert name not in text, (rel, name)
    # Core's new words read by the three Mac pages alone, and Core's own orders
    users = sorted(path.relative_to(APP).as_posix() for path in APP.rglob("*.swift")
                   if "MacColumnFacts" in path.read_text(encoding="utf-8"))
    assert users == ["Mac/Album/MacAlbumPage.swift", "Mac/Album/MacPlaylistPage.swift",
                     "Mac/Library/MacAlbumsPage.swift"]
