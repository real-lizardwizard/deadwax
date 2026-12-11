"""
(P3b - notes/ios.md "A playlist's picture, P3b") The iPhone and Mac apps' playlist Edit: a picture of your own, kept in
Navidrome through deadwax 3.0.1's routes (src/routes/navidrome.py's picture routes, src/routes/own_password.py's
/me/navidrome_key). Core's rules are PlaylistPictureTests' (Swift); this holds, from the source, what they can't:

  - the app's limit and words are the server's own (PICTURE_MAX_BYTES, PICTURE_TOO_LARGE, PICTURE_TOO_OLD and its why,
    deadwax's two 502s' words, the needs-password kind), and the key's body is the one field KeyBody takes;
  - the picture goes as the body, byte for byte, with its type - never JSON;
  - your password is never logged, kept or put in an address: it lives in the sheet's state alone, forgotten as the
    sheet goes and as the sign-in or Now Playing comes over it, and its form and body say nothing of it;
  - each wait is worked out from the server's own;
  - the box is drawn only where it is offered (a Navidrome sign-in), and the covers of a picture changed here draw
    again: the rev in every CoverImage's key and the cache's, each size let go from memory and the disk, never kept on
    the disk after, the picture sent drawn in - before any list draws the new cover id;
  - (the fix round) Done runs Core's order (PlaylistPicture.done, whose branches PlaylistPictureTests run) as whoever
    is signed in now, and another person signing in lets the last one's picture and password sheet go.
"""

import re

from src.api import navidrome_admin
from src.playlists import SAVED_UNREAD
from src.routes import navidrome
from src.routes.own_password import KeyBody
from tests.test_ios_contract import CORE, _code, swift_function, swift_struct
from tests.test_ios_edit import block
from tests.test_ios_needs_look import APP, app_file, swift_like, timeouts

PICTURE = (CORE / "PlaylistPicture.swift").read_text(encoding="utf-8")
BOX = app_file("Playlists", "PlaylistPictureBox.swift")
MODEL = app_file("Models", "PlaylistsModel.swift")
VIEW = app_file("Playlists", "PlaylistView.swift")
COVERS = app_file("Shared", "CoverImage.swift")


def words(name: str, text: str = PICTURE) -> str:
    """A `static let <name> = "..."`, its `+`-joined pieces joined."""
    found = re.search(r"static let " + name + r' = ((?:"[^"\n]*"\s*(?:\+\s*)?)+)', text)
    assert found, f"no {name}"
    return "".join(re.findall(r'"([^"\n]*)"', found.group(1)))


def sheet() -> str:
    return BOX[BOX.index("struct PlaylistKeySheet: View {"):]


def test_the_apps_limit_and_words_are_the_servers():
    own = (CORE / "OwnPicture.swift").read_text(encoding="utf-8")
    assert navidrome.PICTURE_MAX_BYTES == 10_000_000 - 1024
    assert "public static let playlist = Limit(most: 10_000_000 - 1024, tooLarge: PlaylistPicture.Words.tooLarge, " \
           "side: 3000)" in own
    assert words("tooLarge") == navidrome.PICTURE_TOO_LARGE
    # too old: the box's words, and the 501's, are the server's pair
    assert words("navidromeTooOld") == navidrome.PICTURE_TOO_OLD
    assert words("navidromeTooOldWhy") == navidrome.PICTURE_TOO_OLD_WHY
    # deadwax's two 502s, told apart by their words alone (App Design's 7)
    assert words("savedUnread") == SAVED_UNREAD
    assert words("unknown") == navidrome.PICTURE_UNKNOWN
    # the mark the app asks for your password on
    assert 'Refused(409, PICTURE_NEEDS_PASSWORD, "needs_password")' in _source(navidrome._picture_fail)


def test_the_reasons_for_a_null_are_the_servers():
    # (3.0.3, now merged here) GET .../picture's `unknown`: the three the route answers are the three Core reads by name
    # - no_answer by name too, though anything else falls to it - and a known answer carries none
    route = _source(navidrome.playlist_picture)
    sent = set(re.findall(r'unknown = (?:None, )?"(\w+)"', route))
    assert sent == {"too_old", "needs_password", "no_answer"}
    assert '{"has_picture": has} if unknown is None else {"has_picture": has, "unknown": unknown}' in route
    known = PICTURE[PICTURE.index("public func known(seesDetail: Bool) -> Known {"):]
    known = known[:known.index("\n        }\n")]
    assert 'case nil, "needs_password": return .needsPassword' in known
    assert 'case "too_old": return .unavailable(Words.navidromeTooOld(runs: seesDetail))' in known
    assert "default: return .noAnswer" in known
    assert set(re.findall(r'"(\w+)"', known)) | {"no_answer"} == sent
    assert 'case 409 where answer.kind == "needs_password":' in _code(PICTURE)
    # the key's body: the password, nothing else
    assert set(KeyBody.model_fields) == {"password"} and KeyBody.model_config["extra"] == "forbid"
    # its one stored field (the others are the redaction's, computed)
    assert re.findall(r"public (?:let|var) (\w+): [\w.]+\n", swift_struct("NavidromeKeyForm")) == ["password"]


def _source(function) -> str:
    import inspect
    return inspect.getsource(function)


def test_the_picture_is_the_body_as_it_is():
    send = swift_function("PlaylistPicture.swift", "setPlaylistPicture")
    assert "var built = request(Routes.setPlaylistPicture, path: [\"playlist_id\": id])" in send
    assert "built.body = picture" in send and 'built.headers["Content-Type"] = OwnPicture.mime(kind)' in send
    assert "JSONEncoder" not in send
    # what it sends is a Ready's - made only by Core's prepare, `within: .playlist` - or Remove's nothing
    assert "return OwnPicture.prepare(data, within: .playlist)" in swift_like(MODEL, "choose")
    assert "var pending: PlaylistPicture.Change? { chosen.map { .set($0.bytes, $0.kind) } ?? (removing ? .remove : nil) }" \
        in MODEL


def test_no_password_is_logged_kept_or_put_in_an_address():
    key = swift_like(MODEL, "keepKey")
    transport = app_file("URLSessionTransport.swift")
    for code in (_code(sheet()), _code(key), _code(PICTURE), _code(transport)):
        for leak in ("print(", "Logger", "os_log", "NSLog", "UserDefaults", "AppStorage", "dump(", "Keychain"):
            assert leak not in code, leak
    for code in (sheet(), key, PICTURE):
        assert "URLQueryItem" not in code and "query:" not in _code(code).replace("query: [])", "")
    # the field lives in the sheet's state alone - the model holds only why it asks - emptied as it goes, and as the
    # sign-in or Now Playing comes over it
    assert "@State private var form = NavidromeKeyForm()" in sheet()
    assert "NavidromeKeyForm" not in MODEL.replace("func keepKey(_ form: NavidromeKeyForm, client: DeadwaxClient?)", "")
    assert ".onDisappear { forget() }" in sheet() and "if over { forget() }" in sheet() and "if shown { forget() }" in sheet()
    assert "form = NavidromeKeyForm()" in swift_like(sheet(), "forget")
    form = swift_struct("NavidromeKeyForm")
    assert 'public var description: String { "NavidromeKeyForm(redacted)" }' in form
    assert "public var customMirror: Mirror { Mirror(self, children: [], displayStyle: .struct) }" in form


def test_the_waits_are_the_servers_with_room():
    native, write = navidrome_admin.TIMEOUT_SECONDS, navidrome_admin.WRITE_TIMEOUT_SECONDS
    login, busy = 10.0, 10.0
    waits = timeouts()
    # whether it has one: the kept key's row, then one native read (its connection and its read) - past it, Edit sends
    # without asking, which costs nothing (a 409 then asks)
    assert waits["playlistPicture"] == 30 >= busy + 2 * native
    # a set or a remove: the key's row, the native write (its connection and its read) and the key written back, the
    # playlist read either side - as an album's picture, 120; a slower Navidrome is the unanswered case, said as such
    assert waits["setPlaylistPicture"] == waits["removePlaylistPicture"] == waits["artUpload"] == 120
    assert 120 >= 2 * busy + 2 * write + 2 * (2 * native)
    # the key, as Change password's is counted: the throttle's getUser, a native login, the session and three store calls
    assert waits["navidromeKey"] == 120 >= 2 * login + 2 * native + 4 * busy
    assert "timeout = httpx.Timeout(WRITE_TIMEOUT_SECONDS if write else TIMEOUT_SECONDS)" in _source(navidrome_admin)


def test_the_box_is_drawn_only_where_it_is_offered():
    begin = swift_like(MODEL, "beginEdit")
    assert "guard PlaylistPicture.offered(access), let client else { return }" in begin
    assert begin.index("picture = nil") < begin.index("PlaylistPicture.offered(access)")
    assert "public static func offered(_ access: Access) -> Bool { access.loginsOn && !access.isBreakGlass }" in PICTURE
    assert "if model.picture != nil {\n                    PlaylistPictureBox(model: model, photos: $photos, files: $files)" \
        in VIEW
    # first in the form after why Done was refused, which Done scrolls to
    sections = VIEW[VIEW.index("@ViewBuilder private func editSections()"):]
    assert sections.index("ErrorNote(failure)") < sections.index("PlaylistPictureBox(") < sections.index("TextField(")
    # a 501, an older deadwax, logins off: remembered for the run, by server
    assert "if let words = Self.unavailable[client.server.key] { return picture = .unavailable(words) }" in begin
    assert "Self.unavailable[client.server.key] = words" in swift_like(MODEL, "unavailable")


def test_the_covers_of_a_picture_changed_here_draw_again():
    image = COVERS[COVERS.index("struct CoverImage: View"):COVERS.index("final class CoverCache")]
    assert '|\\(step)|\\(CoverRevs.shared.rev(for: id))"' in image
    changed = block(COVERS, COVERS.index("{", COVERS.index("func changed(client: DeadwaxClient")))
    assert "for size in CoverSize.steps {" in changed
    assert "images.removeObject(forKey: key as NSString)" in changed
    assert "URLSessionTransport.coverCache?.removeCachedResponse(for: request)" in changed
    assert "client.coverRequest(coverID: id, size: size)" in changed
    # seeded from the bytes sent (a set's: a remove has none), at every size, drawn first; then, nothing awaited, the
    # old keys let go, the rev moved and the drawing put under the new id's key - so no fetch lands between
    order = [changed.index(step) for step in (
        "CGImageSourceCreateWithData(picture as CFData, nil)", "CoverSize.steps.map { ($0, Self.thumbnail(source, size: $0)) }",
        "for id in ids {", "CoverRevs.shared.changed(ids, rev: rev)",
        "images.setObject(image, forKey: Self.key(client, ids[ids.count - 1], size) as NSString, cost: Self.cost(image))")]
    assert order == sorted(order)
    assert "await" not in _code(changed[changed.index("for id in ids {"):])
    # (the review's 1) the rev in the cache's own key too - a fetch from before the change lands where none looks -
    # and a cover asked for with one is never kept on the disk (Core's coverAsked: PlaylistPictureTests)
    key = block(COVERS, COVERS.index("{", COVERS.index("private static func key(_ client: DeadwaxClient")))
    assert 'let rev = CoverRevs.shared.rev(for: id)' in key
    assert 'return "\\(client.server.key)|\\(id)|\\(size)" + (rev.isEmpty ? "" : "|\\(rev)")' in key
    load = COVERS[COVERS.index("private func load(client: DeadwaxClient, id: String, size: Int, againAfter"):
                  COVERS.index("func changed(client: DeadwaxClient")]
    assert "client.cover(coverID:" not in load
    asked = load[load.index("let asked = PlaylistPicture.coverAsked(client.coverRequest(coverID: id, size: size), "
                            "rev: CoverRevs.shared.rev(for: id))"):]
    # (the second read's window) and, its answer in, what the transport kept of it let go again if its picture changed
    # here while it was out - by the rev alone, never Task.isCancelled (Core's keptStale: PlaylistPictureTests)
    assert _code(asked[:asked.index("} catch APIFailure.answered(_) {")]).split() == (
        "let asked = PlaylistPicture.coverAsked(client.coverRequest(coverID: id, size: size), rev: "
        "CoverRevs.shared.rev(for: id)) data = try await client.answer(asked).body if PlaylistPicture.keptStale(asked, "
        "rev: CoverRevs.shared.rev(for: id)) { URLSessionTransport.coverCache?.removeCachedResponse(for: "
        "URLSessionTransport.coverKey(asked)) }").split()
    assert "isCancelled" not in asked[:asked.index("} catch APIFailure.answered(_) {")]
    # and before any list hears of the new cover id: the covers first, then the page, the list and a download
    took = swift_like(MODEL, "took")
    assert took.index("await CoverCache.shared.changed(") < took.index("playlists.pictured(route.id, now: saved)")
    # (the second read's 4) and none of it once another person signed in during the covers' await
    assert took.index("let generation = playlists.generation") < took.index("await CoverCache.shared.changed(") \
        < took.index("guard generation == playlists.generation else { return .notSent }") < took.index("if let saved {")
    # a downloaded playlist reads again when its cover id moves (App Design's 6)
    downloads = (CORE / "PlaylistDownloads.swift").read_text(encoding="utf-8")
    assert "listed.coverArt != entry.answer?.playlist.coverArt" in downloads
    # and the CoverCache memory key is as it was (test_ios_queue_covers.py)
    assert '"\\(client.server.key)|\\(id)|\\(size)"' in COVERS
    assert APP.joinpath("Playlists", "PlaylistPictureBox.swift").exists()


def test_done_runs_cores_order_as_whoever_is_signed_in_now():
    done = swift_like(MODEL, "done")
    # (the review's 7) the order is Core's, run here with the page's steps; busy, nothing is sent at all
    assert done.lstrip().startswith("guard !busy else { return .notSent }")
    assert "return await PlaylistPicture.done(" in done and "online: online" in done
    assert "saveRest: { await self.saveRest(playlists, then: true).unsaved }" in done
    assert "refused: refuse, send: { await self.send($0, client: client, playlists: playlists, restSaved: $1) })" in done
    assert "var unsaved: Done? { self == .saved ? nil : self }" in MODEL
    # (the review's 2) a picture made ready once the box can't take it is never chosen
    assert "guard editing, picture?.takes == true else { return }" in swift_like(MODEL, "choose")
    # (the review's 4) Done, and the password's Continue, as the one signed in now - not who began Edit; (the second
    # read's 3) the page keeps no client of its own
    assert "model.done(playlists: playlists, client: server.client)" in VIEW
    key = swift_like(MODEL, "keepKey")
    assert key.lstrip().startswith("guard keyAsk != nil, let client else { return .signedOut }\n")
    assert "private var client" not in MODEL and "self.client" not in MODEL
    assert "await model.keepKey(form, client: server.client)" in sheet()
    assert "picture = picture?.keyKept" in key


def test_another_person_signing_in_lets_the_last_ones_picture_go():
    load = swift_like(MODEL, "load")
    changed = load[load.index("if key != self.key {"):load.index("// a downloaded playlist's answer kept on this phone")]
    # the question, the password sheet (its Continue then sends nothing: keepKey's guard), what was chosen, what it knew
    for step in ("flow.reset()", "asked?.cancel()", "keyAsk = nil", "putPictureDown()", "picture = nil"):
        assert step in changed, step
    assert "chosen = nil" in swift_like(MODEL, "putPictureDown") and "removing = false" in swift_like(MODEL, "putPictureDown")
    # and the sheet is the model's keyAsk's: nil, it goes
    assert ".appSheet(item: $model.keyAsk) { (ask: PlaylistPageModel.KeyAsk) in" in VIEW
