"""
Albums' Format, Quality and Size on the Mac (notes/ios.md "Albums' Format, Quality and Size (12 Dec)";
deadwax-plans/mac-album-files-start-note.md with App Design's ruling of 12 Dec). Read from the Swift source, as
test_ios_mac_columns_ticked.py reads C1's:

  - offered only by a deadwax of 3.0.7 or later, from /me's version (three whole numbers, anything from a hyphen on
    ignored) - an older one's menus never list the three, a kept order on one is read as none - and taken away again by
    FastAPI's own 404 while /me says the version it came under;
  - asked only while one of the three is ticked or the Mac-only order is on one, the server offering them and deadwax
    in reach - after the index's own load, once per scope and index generation, with that scope's last ETag;
  - each cell Core's words, the pointer's list and VoiceOver's words with it; the song lists' Quality said "24-bit,
    96 kHz" through the same rule;
  - the iPhone untouched: the model is the Albums page's alone, and nothing of it is asked on a phone.

Core's rules - the answer read, the words and marks, the orders, what's kept and when it asks - are Swift Testing's
(AlbumFilesColumnsTests, MacListOrdersTests, MacColumnsTests); the answer against the server's own is
test_ios_contract.py's.
"""

import inspect
import re
from pathlib import Path

import src
from src import album_files

REPO = Path(__file__).resolve().parent.parent
APP = REPO / "ios" / "App"
CORE = REPO / "ios" / "DeadwaxKit" / "Sources" / "DeadwaxCore"
TESTS = REPO / "ios" / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests"
ALBUMS = APP / "Mac" / "Library" / "MacAlbumsPage.swift"
MODEL = APP / "Mac" / "Library" / "MacAlbumFiles.swift"
WORDS = CORE / "AlbumFilesColumns.swift"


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


# ----------------------------------------------------------------------------- the gate


def test_offered_from_deadwax_3_0_7_by_mes_version():
    words = code(WORDS)
    assert "static let since = [3, 0, 7]" in words
    assert "public static func offered(version: String?) -> Bool { ServerVersion.reaches(version, since) }" in words
    #? (F4c) the parse, shared with Find Another Copy's own first version
    version = code(CORE / "ServerVersion.swift")
    assert body(version, "public static func reaches(_ version: String?, _ since: [Int]) -> Bool {") == (
        "guard let read = numbers(version) else { return false } return !read.lexicographicallyPrecedes(since)")
    offered = body(version, "public static func numbers(_ version: String?) -> [Int]? {")
    assert offered == ('let parts = (version ?? "").prefix { $0 != "-" }.split(separator: ".", '
                       'omittingEmptySubsequences: false) let numbers = parts.compactMap { $0.allSatisfy { $0.isASCII '
                       '&& $0.isNumber } ? Int($0) : nil } return parts.count == 3 && numbers.count == 3 ? '
                       'numbers : nil')
    # the gate is the server's: the version whose kinds all carry a bit rate - this repo's own is past it
    assert "bit rate whatever its depth since 3.0.7" in album_files.__doc__
    assert tuple(int(part) for part in src.__version__.split("-")[0].split(".")) >= (3, 0, 7)
    # the page asks the state, which asks the rule and the backstop
    page = code(ALBUMS)
    assert ("private var filesOffered: Bool { MacAlbumFiles.shared.state.offered(version: server.me?.version) }"
            in page)
    state = body(words, "public struct AlbumFilesState: Sendable, Equatable {")
    assert ("public func offered(version: String?) -> Bool { AlbumFilesWords.offered(version: version) && older != "
            "version }") in state


def test_an_older_server_lists_none_of_the_three():
    page = code(ALBUMS)
    # the columns handed to the list - and so to both menus - leave the three out while not offered
    assert body(page, "private var offeredColumns: [MacListColumn] {") == (
        "filesOffered ? Self.columns : Self.columns.filter { !AlbumFilesWords.keys.contains($0.key) }")
    assert "let shown = offeredColumns" in page
    assert re.search(r"MacColumnList\(columns: shown, rows: rows, key: \"albums\", hideable: true,", page)
    assert "cell(album, shown[column].key, playing: playing, files: files)" in page
    assert "Self.columns[column]" not in page
    # a kept order on one of them read as none
    assert ("private var mac: MacColumns.Sorted? { MacListOrders.Albums.mac(macOrder, files: filesOffered) }" in page)
    mac = body(code(CORE / "MacListOrders.swift"), "public static func mac(_ saved: String, files: Bool = true) -> "
                                                   "Sorted? {")
    assert mac == ("guard let sorted = read(saved, kinds: kinds), named(sorted) == nil, files || "
                   "!AlbumFilesWords.keys.contains(sorted.key) else { return nil } return sorted")
    assert 'public static let keys: Set<String> = ["format", "quality", "size"]' in code(WORDS)


def test_fastapis_own_404_takes_them_away_and_a_413_stops_the_scope():
    ended = body(code(WORDS), "public mutating func ended(")
    assert "guard person == self.person else { return }" in ended
    assert "if PlaylistPicture.olderDeadwax(error) { older = version }" in ended
    assert "if (error as? APIFailure)?.answer?.status == 413 { now.tooBig = true }" in ended
    # a failure is that generation's answer - nothing loops - and leaves the last answer as it was; cancelled, never asked
    assert ended.endswith("now.asked = generation scopes[scope] = now")
    assert "if APIFailure.isCancellation(error) { scopes[scope] = now return }" in ended
    # FastAPI's own words, never Navidrome's code-70 404's
    older = body(code(CORE / "PlaylistPicture.swift"), "static func olderDeadwax(_ error: any Error) -> Bool {")
    assert 'caseInsensitiveCompare("Not Found")' in older


def test_navidromes_own_404_is_never_read_as_an_older_deadwax():
    # (its review) Navidrome's code 70 comes back as a 404 too (src/api/navidrome_endpoint.py), in words of the
    # server's own: never among the words olderDeadwax takes as FastAPI's - a rewording there can't turn it into an
    # older deadwax and take the columns away - and the Swift test's copy is the server's very words
    from src.api import navidrome_endpoint

    words = navidrome_endpoint.SUBSONIC_ERRORS[70]
    assert "404 if code == 70 else 502" in inspect.getsource(navidrome_endpoint)
    older = body(code(CORE / "PlaylistPicture.swift"), "static func olderDeadwax(_ error: any Error) -> Bool {")
    matched = re.findall(r'caseInsensitiveCompare\("([^"]*)"\)', older)
    assert matched == ["Not Found", "Method Not Allowed"]
    assert "words.isEmpty ||" in older and words.strip()
    assert words.strip().casefold() not in {each.casefold() for each in matched}
    assert f'Self.failure(404, "{words}")' in (TESTS / "AlbumFilesColumnsTests.swift").read_text(encoding="utf-8")


# ----------------------------------------------------------------------------- the ask


def test_asked_only_while_ticked_or_sorted_by_one_after_the_index():
    page = code(ALBUMS)
    assert body(page, "private var filesWanted: Bool {") == (
        '!MacColumnStore.shared.kept("albums").ticked.isDisjoint(with: AlbumFilesWords.keys) || '
        'AlbumFilesWords.keys.contains(mac?.key ?? "")')
    task = (".task(id: FilesKey(person: server.person, scope: scope, generation: library.generations[scope] ?? 0, "
            "asks: filesWanted && filesOffered && reachability.online)) {")
    run = body(page, task)
    # (its review) a task whose key moved on while the index loaded (unticked, offline, a re-show moving the
    # generation) asks nothing: LibraryModel.load returns early on a cancelled task, so the ask would go beside the
    # index, and offline it would mark that generation asked
    assert run == ("guard filesWanted && filesOffered && reachability.online else { return } await library.load(scope) "
                   "guard !Task.isCancelled else { return } "
                   "await MacAlbumFiles.shared.load(scope, generation: library.generations[scope] ?? 0, server: server)")
    assert run.index("await library.load(scope)") < run.index("guard !Task.isCancelled else { return }") < run.index(
        "await MacAlbumFiles.shared.load(")
    assert body(page, "private struct FilesKey: Equatable {") == (
        "let person: Int let scope: AlbumScope let generation: Int let asks: Bool")
    # the one place it is asked
    callers = [path.relative_to(APP).as_posix() for path in APP.rglob("*.swift")
               if "MacAlbumFiles.shared.load(" in path.read_text(encoding="utf-8")]
    assert callers == ["Mac/Library/MacAlbumsPage.swift"] and page.count("MacAlbumFiles.shared.load(") == 1


def test_once_per_scope_and_generation_with_that_scopes_etag():
    words = code(WORDS)
    scope = body(words, "struct Scope: Sendable, Equatable {")
    assert scope == ("var albums: [String: AlbumFilesEntry]? var etag: String? var asked: Int? var serial = 0 "
                     "var out = false var tooBig = false")
    assert "private var scopes: [String: Scope] = [:]" in words
    wants = body(words, "public func wants(_ scope: String, generation: Int, version: String?, person: Int) -> Bool {")
    assert wants == ("let now = scopes[scope] ?? Scope() return person == self.person && offered(version: version) && "
                     "!now.out && !now.tooBig && now.asked != generation")
    assert body(words, "public mutating func asking(_ scope: String) -> String? {") == (
        "scopes[scope, default: Scope()].out = true return scopes[scope]?.etag")
    ended = body(words, "public mutating func ended(")
    assert "case .success(.fresh(let answer, let etag)): (now.albums, now.etag, now.serial) = (answer.albums, etag, " \
           "now.serial + 1) case .success(.unchanged): break" in ended
    # the model sends that scope's ETag with the scope, and its time is 30 s, as the radio's cold list
    model = code(MODEL)
    assert ("client.fetch(Routes.albumFiles, as: AlbumFilesAnswer.self, query: [(\"scope\", scope.rawValue)], "
            "ifNoneMatch: etag)") in model
    assert "let etag = state.asking(scope.rawValue)" in model
    assert "state.wants(scope.rawValue, generation: generation, version: version, person: person)" in model
    routes = (CORE / "Routes.swift").read_text(encoding="utf-8")
    assert ('public static let albumFiles = Endpoint(method: "GET", path: "/deadwax/navidrome/album_files", '
            'query: ["scope"])') in routes
    assert re.search(r"public static let timeouts: \[Endpoint: Double\] = \[[^\]]*\balbumFiles: 30,", routes)
    assert "Routes.albumFiles: 30" in (TESTS / "ClientTests.swift").read_text(encoding="utf-8")


def test_one_person_at_a_time_and_one_ask_out_per_scope():
    model = code(MODEL)
    load = body(model, "func load(_ scope: AlbumScope, generation: Int, server: ServerModel) async {")
    assert load.startswith("let person = server.person if state.person != person { state = AlbumFilesState(person: "
                           "person) out = [:] } if let ask = out[scope] { await ask.value }")
    assert load.endswith("out[scope] = ask await ask.value if out[scope] == ask { out[scope] = nil }")
    assert "state.ended(scope.rawValue, generation: generation, result, version: version, person: person)" in load
    # the page reads the kept answer for the person signed in now, never the last one's
    page = code(ALBUMS)
    assert "let files = MacAlbumFiles.shared.albums(scope, person: server.person)" in page
    assert body(model, "func albums(_ scope: AlbumScope, person: Int) -> [String: AlbumFilesEntry]? {") == (
        "state.albums(scope.rawValue, person: person)")


# ----------------------------------------------------------------------------- the cells and the order


def test_each_cell_is_cores_words():
    cell = body(code(ALBUMS), "private func cell(_ album: IndexAlbum, _ key: String, playing: String?, files: "
                              "[String: AlbumFilesEntry]?) -> some View {")
    assert "switch key {" in cell
    for case in ('case "format": readout(AlbumFilesWords.format(files?[album.id]))',
                 'case "quality": readout(AlbumFilesWords.quality(files?[album.id]))',
                 'case "size": MacReadout(words: AlbumFilesWords.size(files?[album.id]))'):
        assert case in cell, case
    assert body(code(ALBUMS), "private func readout(_ cell: AlbumFilesWords.Cell) -> some View {") == (
        "MacReadout(words: cell.words) .help(cell.help) .accessibilityLabel(cell.spoken)")
    # the three columns: the songs' own titles and widths, after Length, starting hidden
    for key, title, width in (("format", "format", 64), ("quality", "quality", 80), ("size", "size", 66)):
        assert (f'MacListColumn(title: MacAlbumFacts.Words.{title}, width: .fixed({width}), key: "{key}", '
                f'startsHidden: true)') in code(ALBUMS)


def test_sorting_by_one_sorts_again_when_its_answer_changes():
    page = code(ALBUMS)
    assert "let files: Int }" in body(page, "struct SortedKey: Equatable {") + " }"
    rows = body(page, "private var rows: [IndexAlbum] {")
    assert "let byFiles = AlbumFilesWords.keys.contains(mac.key)" in rows
    assert "files: byFiles ? MacAlbumFiles.shared.state.serial(scope.rawValue) : 0)" in rows
    assert ("MacListOrders.Albums.sorted(drawn.albums, found: drawn.view.found, by: mac, files: byFiles ? "
            "MacAlbumFiles.shared.albums(scope, person: server.person) : nil)") in rows
    # the serial moves only with a new answer: a 304 sorts nothing again
    assert "(now.albums, now.etag, now.serial) = (answer.albums, etag, now.serial + 1)" in code(WORDS)


def test_the_songs_quality_is_said_through_the_one_rule():
    for page, alac in ((APP / "Mac" / "Album" / "MacAlbumPage.swift", "alac"),
                       (APP / "Mac" / "Album" / "MacPlaylistPage.swift", "MacColumnFacts.alac([song])")):
        assert (f'case "quality": MacReadout(words: MacColumnFacts.quality(song, alac: {alac})) '
                f".accessibilityLabel(MacColumnFacts.quality(song, alac: {alac}, spoken: true))") in code(page)
    facts = code(CORE / "MacColumnFacts.swift")
    song = body(facts, "public static func quality(_ song: Song, alac: Bool, spoken: Bool = false) -> String {")
    assert song == ("quality(format: format(song, alac: alac), bits: song.bitDepth, hertz: song.samplingRate, "
                    "kbps: song.bitRate, spoken: spoken)")
    rule = body(facts, "static func quality(format: String, bits: Int?, hertz: Int?, kbps: Int?, spoken: Bool) -> "
                       "String {")
    assert 'spoken ? "\\(bits)-bit, \\(rate) kHz" : "\\(bits)/\\(rate)"' in rule
    # an album's kind through the same rule, its bit rate left out for a lossless format
    kind = body(code(WORDS), "static func quality(_ kind: AlbumFileKind, spoken: Bool = false) -> String {")
    assert "let kbps = AlbumInfo.lossless.contains(format.lowercased()) ? nil : kind.bitRate" in kind
    assert "MacColumnFacts.quality(format: format, bits: kind.bitDepth, hertz: kind.samplingRate, kbps: kbps, " \
           "spoken: spoken)" in kind


# ----------------------------------------------------------------------------- the iPhone


def test_nothing_is_asked_on_the_phone():
    # (Quality in the album editor, 15 Dec) the Mac's Edit album says its files in these words, by name - read from
    # Tags' own read, never the route (test_ios_edit_parts_look holds the phone's Edit to none)
    edit_words = {"Mac/Edit/MacTagsTab.swift": {"mixed", "song", "Cell"}, "Mac/Edit/MacEditHeader.swift": {"Cell"}}
    for path in sorted(APP.rglob("*.swift")):
        rel = path.relative_to(APP).as_posix()
        text = code(path)
        if rel in edit_words:
            assert set(re.findall(r"\bAlbumFilesWords\.(\w+)", text)) <= edit_words[rel], rel
            assert not re.search(r"\bAlbumFilesWords\b(?!\.)", text), rel
            text = re.sub(r"\bAlbumFilesWords\.", "", text)
        if rel not in ("Mac/Library/MacAlbumsPage.swift", "Mac/Library/MacAlbumFiles.swift"):
            for name in ("MacAlbumFiles", "AlbumFilesWords", "AlbumFilesState", "AlbumFilesEntry", "Routes.albumFiles"):
                assert name not in text, (rel, name)
    # the route asked by the model alone, the model read by the Albums page alone; the shared models untouched
    assert "Routes.albumFiles" in code(MODEL) and "Routes.albumFiles" not in code(ALBUMS)
    for shared in ("DeadwaxApp.swift", "Models/LibraryModel.swift", "Models/ServerModel.swift"):
        assert "AlbumFiles" not in code(APP / shared), shared
    # a Mac model, as MacColumnStore is: on the main actor, observed, one for the app
    assert "@MainActor @Observable final class MacAlbumFiles { static let shared = MacAlbumFiles()" in code(MODEL)
