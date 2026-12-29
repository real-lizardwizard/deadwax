"""
Changes made while deadwax, or Navidrome behind it, can't take them (notes/ios.md "Changes that may have gone through, 28
Dec"): what the App's sources must hold that Core's tests can't run.

  - A play counted: whether it is kept is Core's one rule (PendingPlays.keeps(_:after:), DownloadPlanTests), and one
    answered is put in the store of its own listener or nowhere.
  - A new playlist: waited for as long as Navidrome is; sent again by the same form only past a look at the playlists
    (PlaylistTries, PlaylistFlowTests), in the one write; its failure said where it can be read once its form has gone.
  - A Get, a Join or an Add whose connection dropped is one rule, RequestOverlays.unanswered (GetTests).
"""

import inspect
import re

from src.api import navidrome_endpoint
from src.routes import navidrome
from tests.test_ios_needs_look import timeouts
from tests.test_ios_tv import APP, IOS, _flat, app_code, bare, body, struct, tv_code

CORE = IOS / "DeadwaxKit" / "Sources" / "DeadwaxCore"


def test_whether_a_play_is_kept_is_cores_to_say_and_whose_it_is():
    code = app_code()["Models/PlayReporter.swift"]
    send = _flat(body(code, "private func send(_ report: PlayReport)"))
    # who is signed in as it goes, before anything is waited for
    assert send.index("let listener = server.person") < send.index("Task {")
    assert ("catch { guard PendingPlays.keeps(report, after: error) else { return } "
            "if (error as? APIFailure)?.answer != nil, listener != server.person { return } kept(report) }") in send
    # no status is named here, nor one kind of failure told from another
    assert not re.search(r"\b[45]\d\d\b|\.status\b|isCancellation|\.offline|\.timeout", code)
    # "now playing" is never kept, by the first door or the last
    assert "guard PendingPlays.keeps(report), case .played(let songID, let atMs) = report else { return }" in _flat(code)


def test_a_new_playlist_is_waited_for_as_long_as_navidrome_is():
    client = inspect.getsource(navidrome_endpoint.NavidromeClient)
    waits = re.search(r"httpx\.Timeout\(connect=([\d.]+), write=([\d.]+), read=([\d.]+), pool=([\d.]+)\)", client)
    navidromes = sum(float(seconds) for seconds in waits.groups())
    assert navidromes == 90
    # the route asks it the once, and reads the session before it (a store call that may wait out SQLite's 10 s)
    route = inspect.getsource(navidrome.create_playlist)
    assert route.count("await ") == 1 and 'await _write(client, "createPlaylist"' in route
    assert timeouts()["createPlaylist"] == 120 >= navidromes + 2 * 10


def test_a_playlist_that_may_have_been_made_is_looked_for_in_the_same_write():
    code = app_code()["Models/PlaylistsModel.swift"]
    create = _flat(body(code, "func create(name: String, songIDs: [String], picker: Bool, form: UUID) async throws -> Playlist"))
    # the look and the send are one write: nothing of the picker's goes between them, and a look that fails sends nothing
    write = create[create.index("let (made, answer) = try await write(gate)"):create.index("tries[form] = nil")]
    assert ("if sent.asksFirst(name), let made = sent.made(name, in: try await client.playlists()) { return (made, nil) } "
            "let answer = try await client.createPlaylist(name: name, songIDs: songIDs) return (answer.playlist, answer)") in write
    assert create.count("client.createPlaylist(") == 1 and "try?" not in create
    # what there was before is the list in hand at the form's first send, or one read then
    # - and that read holds the picker's others back as the send does, or a tap on a row under it takes the create's turn
    assert create.startswith("let gate: PlaylistWrites.Write? = picker ? .create : nil", create.index("{") + 2)
    assert ("if let known = tries[form] ?? list.map({ PlaylistTries(before: $0) }) { tried = known } else { tried = PlaylistTries("
            "before: try await write(gate) { (client: DeadwaxClient) in try await client.playlists() }) }") in create
    assert create.count("write(") == create.count("write(gate)") == 2
    # not made, as far as is known: remembered for the form, and the list asked for again when it may have been
    assert ("catch let error where !(error is Superseded) { tried.failed(name, error) tries[form] = tried "
            "if PlaylistTries.unknown(error) { Task { await ask(fresh: true) } } throw error }") in create
    # another person: nothing of the last one's
    assert "tries = [:]" in body(code, "func reset()")
    # each form is its own: a sheet, an opening of the picker, a page of the TV's
    code = {**app_code(), **{f"TV/{name}": text for name, text in tv_code().items()}}
    sent = {name: re.findall(r"playlists\.create\(.*?form: ([\w.]+)\)", _flat(text)) for name, text in code.items()}
    assert {name: forms for name, forms in sent.items() if forms} == {
        "Models/PlaylistPickerModel.swift": ["form"], "Playlists/PlaylistsScreen.swift": ["sheet.id"],
        "Mac/Library/MacPlaylistsPage.swift": ["sheet.id"], "TV/TVNewPlaylistPage.swift": ["making.id"]}
    assert "PlaylistPickerModel(flow: PlaylistPickerFlow(pick: pick), form: making.id)" in struct("TVNewPlaylistPage")


def test_a_playlist_not_made_is_said_once_its_form_has_gone():
    code = app_code()
    for page in ("Playlists/PlaylistsScreen.swift", "Mac/Library/MacPlaylistsPage.swift"):
        make = _flat(body(code[page], "private func make(_ name: String, from sheet:"))
        assert ("catch { guard newSheet != sheet else { throw error } "
                "player.say(ErrorWords.notice(PlaylistWords.couldntMake(name), error, admin: server.access.seesDetail)) return }") in make, page
    make = _flat(body(code["Models/PlaylistPickerModel.swift"], "func make(name: String"))
    assert make.index("flow.creating()") < make.index("playlists.create(")
    assert ("catch { guard let words = flow.notMade(name, error, admin: admin) else { throw error } "
            "said(words, playlists: playlists, player: player) }") in make


def test_a_connection_dropped_on_the_way_is_one_rule():
    overlays = _flat(bare((CORE / "RequestOverlays.swift").read_text(encoding="utf-8")))
    assert ("public static func unanswered(_ error: any Error) -> Bool { "
            "if case .offline(let none)? = error as? APIFailure { return none.lost } "
            "return ErrorWords.kind(of: error) == .timeout || (error as? URLError)?.code == .networkConnectionLost }") in overlays
    # what tells it from a connection never made is URLSession's own word for it, read in one place
    failure = _flat(bare((CORE / "APIFailure.swift").read_text(encoding="utf-8")))
    assert failure.count("none.lost = code == .networkConnectionLost") == 1
    # the Get, the Join, the Add and (Q17) an album's own Add and Remove each ask it, and nothing in the App names a lost connection itself
    code = app_code()
    asks = {name for name, text in code.items() if "RequestOverlays.unanswered(error)" in text}
    assert asks == {"Get/SourcesSheet.swift", "Get/StoreLineView.swift", "Models/AlbumModel.swift", "Models/LibraryModel.swift",
                    "Models/RequestsModel.swift", "Search/GroupView.swift"}
    assert not any("networkConnectionLost" in text for text in code.values())
    assert APP.is_dir()
