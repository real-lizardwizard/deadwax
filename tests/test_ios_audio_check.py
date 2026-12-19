"""
The apps' fake FLAC check (F3a - notes/ios.md "Fake FLACs in the apps' Library care (F3a)"): Library care's fourth run,
one album a call through `POST /library/audio_check` (3.0.8), read from the apps' own source (DeadwaxCore's
AudioCheck.swift, Routes.swift, ScanAlbums.swift) and held to the server's:

- who may - Look after the library, as the route is (tests/test_logins.py ROUTES) and as the web's `parts.audio` is;
- what it SENDS - the folder alone, as the web does: `again` and `kept_only` left to their defaults, so only what has
  nothing kept is read;
- what it READS - the route's answer, each song and the album's summary, and the scan's `audio_check` on each album and
  on the whole, from the real routes over real FLACs (made by tests/test_audio_check.py's fixtures - numpy and
  soundfile, skipped without them as the other audio tests are);
- how long it waits - the album's own wait, its floor the route's 120 s (App Design's ruling 8), and a 503 ending the run.

The rules of the run itself are the web's, held case for case by Fixtures/care/library-care-vectors.json
(ios/scripts/export-library-care-vectors.cjs) - this file holds only the wire.
"""

import inspect
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from src import audio_check_kept  # noqa: E402
from src.routes import library as library_route  # noqa: E402
from tests import test_audio_check  # noqa: E402
from tests.test_audio_check import ALBUMS, CHECK, LOSSY_ALBUM, REAL_ALBUM, album_of, client  # noqa: E402
from tests.test_ios_contract import CORE, _code, assert_decodes, fields  # noqa: E402
from tests.test_ios_needs_look import timeouts  # noqa: E402
from tests.test_logins import ROUTES  # noqa: E402

# tests/test_audio_check.py's fixtures, used by name: bound by assignment, since pyflakes reads an imported fixture as
# an unused import
files = test_audio_check.files
root = test_audio_check.root
store = test_audio_check.store
fresh = test_audio_check.fresh

CHECKS = (CORE / "AudioCheck.swift").read_text(encoding="utf-8")


def client_function(name: str) -> str:
    """The body of AudioCheck.swift's `func <name>` (one only), comments blanked."""
    code = _code(CHECKS)
    found = list(re.finditer(r"\bfunc\s+" + name + r"\b[^{]*\{", code))
    assert len(found) == 1, name
    start = found[0].end() - 1
    depth = 0
    for index in range(start, len(code)):
        depth += {"{": 1, "}": -1}.get(code[index], 0)
        if depth == 0:
            return code[start + 1:index]
    raise AssertionError("unbalanced braces")


def test_the_route_is_the_servers_and_look_after_the_librarys():
    text = (CORE / "Routes.swift").read_text(encoding="utf-8")
    assert 'public static let audioCheck = Endpoint(method: "POST", path: "/deadwax/library/audio_check", query: [])' in text
    assert ROUTES[("POST", "/deadwax/library/audio_check")] == "library"
    # the part that draws it is Look after the library's, as the web's `parts.audio` is
    care = _code((CORE / "LibraryCare.swift").read_text(encoding="utf-8"))
    assert "CareParts(shown: library || edit, rescan: library, held: library, bulk: edit, audio: library)" in care


def test_it_sends_the_folder_alone_as_the_web_does():
    assert fields("AudioCheckBody") == {"album_path": False}
    model = library_route.AudioCheckRequest.model_fields
    assert set(model) == {"album_path", "again", "kept_only"}
    # what it leaves out is what a run wants: only songs with nothing kept are read, and they are measured
    assert model["again"].default is False and model["kept_only"].default is False
    call = client_function("checkAudio")
    assert "request(Routes.audioCheck, json: try Self.json(AudioCheckBody(albumPath: album.path)))" in call
    assert "built.timeout = AudioCheck.wait(album)" in call
    # a client gone answers a 204 (src/routes/library.py check_audio) - read as no answer, never as a failure to decode
    assert "accept: [200, 204]" in call and "guard response.status == 200 else { return nil }" in call
    assert "return Response(status_code=204)" in inspect.getsource(library_route.check_audio)


def test_it_reads_the_routes_answer_and_the_scans(root, store, files):
    album_of(files, root, LOSSY_ALBUM, ["lossy", "lossy-19", "real", "borderline"])
    album_of(files, root, REAL_ALBUM, ["real", "padded"])
    app = client(store)
    #? (the very first scan enrols the albums for review: the second is the settled one)
    app.get(ALBUMS)
    scan = app.get(ALBUMS, params={"tracks": "false"}).json()
    assert_decodes("AudioCheckScan", scan["audio_check"])
    album_fields = fields("AudioCheckAlbum")
    for album in scan["albums"]:
        assert_decodes("AudioCheckAlbum", album["audio_check"], album_fields)
        assert album["audio_check"]["unchecked"] > 0
    assert "audio_check" in fields("ScanAlbum") and "audio_check" in fields("ScanAnswer")

    answer = app.post(CHECK, json={"album_path": LOSSY_ALBUM}).json()
    assert_decodes("AudioCheckAnswer", answer)
    assert_decodes("AudioCheckAlbum", answer["album"], album_fields)
    song_fields = fields("AudioCheckSong")
    for song in answer["songs"]:
        assert_decodes("AudioCheckSong", song, song_fields)
    assert answer["album"]["flagged"] and answer["album"]["evidence"]["looks_lossy"]
    # read only for what is kept (an album's detail - no app asks it: F3b draws the scan's own `evidence`): the same
    # shape - its real song kept already, as the same audio on the album checked above; its padded one never read, its
    # words a string all the same
    kept = app.post(CHECK, json={"album_path": REAL_ALBUM, "kept_only": True}).json()
    assert [song["state"] for song in kept["songs"]] == ["checked", "unchecked"]
    for song in kept["songs"]:
        assert_decodes("AudioCheckSong", song, song_fields)


def test_a_server_that_can_check_nothing_says_so_twice(root, store, files, monkeypatch):
    album_of(files, root, REAL_ALBUM, ["real"])
    monkeypatch.setattr(audio_check_kept, "missing_libraries", lambda: "numpy, soundfile")
    app = client(store)
    app.get(ALBUMS)
    # the scan says so beforehand - the apps draw no button then, and say why
    said = app.get(ALBUMS, params={"tracks": "false"}).json()["audio_check"]
    assert said["available"] is False and said["missing"] == "numpy, soundfile"
    assert_decodes("AudioCheckScan", said)
    # and a call that is made anyway is a 503 - the apps end the run on it, the album not done, as the web does
    refused = app.post(CHECK, json={"album_path": REAL_ALBUM})
    assert refused.status_code == 503 and "numpy, soundfile" in refused.json()["detail"]
    step = _code(CHECKS)
    assert "if status == 503 { return .cannot(words) }" in step
    assert "if status == 403 { return .forbidden(words) }" in step


def test_each_call_is_waited_for_by_its_album_inside_a_floor_and_a_ceiling():
    given = timeouts()
    # App Design's ruling 8: the album's unchecked songs x 15 s, + 90 s, to the minute; never under 120 s or over 900 s -
    # a call past it counts as away, deadwax keeping what it measured for the next run
    constants = dict(re.findall(r"public static let (perSong|margin|floor|ceiling): Double = (\d+)", CHECKS))
    assert constants == {"perSong": "15", "margin": "90", "floor": "120", "ceiling": "900"}
    assert given["audioCheck"] == float(constants["floor"])
    wait = client_function("wait")
    assert "((songs * perSong + margin) / 60).rounded(.up) * 60" in wait
    assert "min(ceiling, max(floor, minutes))" in wait
    # the server reads one song at a time in the whole process, about a minute of each (src/audio_check_kept.py): a
    # long album is the call that needs the most
    assert "one song at a time" in inspect.getsource(library_route.check_audio)
