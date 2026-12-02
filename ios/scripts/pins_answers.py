"""
The server's answers the iPhone and Mac apps read pins from (notes/ios.md "Pins in the apps (27 Nov)"): what
`GET`/`PUT /deadwax/me/pins` and `POST /deadwax/me/pins/toggle` (src/routes/pins.py) send - asked of the whole app,
start(), over tests/test_pins.py's own fixtures: a real SQLite store over a scratch library of real folders (Dummy's
CD and Third, by Portishead) and a fake Navidrome holding them, logins off (the routes are a user's: the implicit admin
asks). Each toggle is sent as the app sends it, from what the app has in hand (`source`: Navidrome's album, the Get
page's pressing, an artist's page) - an album you have, one you don't, an artist by MusicBrainz id and one by name, an
album with no release id - then the whole list read, Edit's Done (one PUT, with `known`), an unpin, an album deleted
(gone) and one whose folder went (missing). Written to

  ios/DeadwaxKit/Tests/DeadwaxCoreTests/Fixtures/pins/answers.json

which DeadwaxCoreTests' PinsTests decodes as PinsAnswer, builds each toggle's and the PUT's body from (PinRules, from
the case's `source`) and holds to the body sent here, and runs the rules over (which pin is the page's, a row's line).
It carries tests/fixtures/name_folds.json's cases too, which the server's artist_ref and the web's foldArtistName are
held to, so PinRules.foldArtistName is. tests/test_ios_pins_contract.py holds the file to what this makes now, so a
change to the routes' answers fails there until it is written again (`.venv/bin/python ios/scripts/pins_answers.py`)
and the apps' tests run on it.

Names outside ASCII are written as JSON escapes, so the file holds none raw.
"""

import asyncio
import json
import shutil
import sys
import tempfile
from contextlib import contextmanager
from pathlib import Path
from unittest import mock
from urllib.parse import parse_qs, urlparse

import httpx

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tests"))

from src.api.navidrome_endpoint import navidrome  # noqa: E402
from src.config import Config  # noqa: E402
from src.routes import store_album as bridge  # noqa: E402
from src.store import JobStore  # noqa: E402
from tests import test_pins as T  # noqa: E402
from tests.test_navidrome import failed, ok  # noqa: E402

FIXTURE = ROOT / "ios" / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "pins" / "answers.json"
FOLDS = ROOT / "tests" / "fixtures" / "name_folds.json"

#? a release no folder holds and Navidrome hasn't: the album you don't have, on Get's page
LOOSE_TITLE = "Roseland NYC Live"
BJORK = "Björk"
RIP = "nd-rip"

#? Navidrome's albums, as its getAlbum answers them (the app's Album decodes these)
ALBUMS = {
    "nd-cd": {"id": "nd-cd", "name": "Dummy", "artist": "Portishead", "artistId": "ar-portishead",
              "coverArt": "al-nd-cd_0", "musicBrainzId": T.CD},
    "nd-third": {"id": "nd-third", "name": "Third", "artist": "Portishead", "artistId": "ar-portishead",
                 "coverArt": "al-nd-third_0", "musicBrainzId": T.THIRD},
    RIP: {"id": RIP, "name": "Old rip", "artist": "Portishead", "artistId": "ar-portishead", "coverArt": "al-nd-rip_0",
          "musicBrainzId": ""},
}

#? what the app has in hand for each toggle, and the body it sends from it (PinRules.toggleBody - the web's toggleBody)
DUMMY = {"album": ALBUMS["nd-cd"]}
THIRD = {"album": ALBUMS["nd-third"]}
OLD_RIP = {"album": ALBUMS[RIP]}
GET_PAGE = {"release": T.LOOSE, "title": LOOSE_TITLE, "artist": "Portishead"}
PORTISHEAD = {"artist": {"mbid": T.PORTISHEAD, "navidrome_id": "ar-portishead", "name": "Portishead",
                         "cover": "ar-portishead"}}
BJORK_PAGE = {"artist": {"mbid": None, "navidrome_id": "ar-bjork", "name": BJORK, "cover": "ar-bjork"}}


def album_body(album: dict, pinned: bool) -> dict:
    body = {"kind": "album", "pinned": pinned, "navidrome_id": album["id"]}
    if album["musicBrainzId"]:
        body["release_mbid"] = album["musicBrainzId"]
    if pinned:
        body.update({"label": album["name"], "sub": album["artist"], "cover": album["coverArt"]})
    return body


def release_body(page: dict, pinned: bool) -> dict:
    body = {"kind": "album", "pinned": pinned, "release_mbid": page["release"]}
    if pinned:
        body.update({"label": page["title"], "sub": page["artist"]})
    return body


def artist_body(artist: dict, pinned: bool) -> dict:
    body = {"kind": "artist", "pinned": pinned, "navidrome_id": artist["navidrome_id"], "name": artist["name"]}
    if artist["mbid"]:
        body["mbid"] = artist["mbid"]
    if pinned:
        body["cover"] = artist["cover"]
    return body


@contextmanager
def _navidrome():
    """tests/test_pins.py's fake Navidrome (its navidrome_up fixture, here outside pytest): getAlbum and search3 over
    ALBUMS - and the client as it was afterwards."""
    was = navidrome.client

    def handle(request: httpx.Request) -> httpx.Response:
        endpoint = request.url.path.rsplit("/", 1)[-1]
        q = {k: v[0] for k, v in parse_qs(urlparse(str(request.url)).query, keep_blank_values=True).items()}
        if endpoint == "getAlbum":
            album = ALBUMS.get(q.get("id"))
            return httpx.Response(200, json=ok(album=album) if album else failed(70, "Album not found"))
        if endpoint == "search3":
            words = q.get("query", "").lower().split()
            found = [album for album in ALBUMS.values()
                     if q.get("query") == album.get("musicBrainzId")
                     or (words and all(word in album["name"].lower() for word in words))]
            return httpx.Response(200, json=ok(searchResult3={"album": found}))
        return httpx.Response(200, json=failed(0, f"not this one: {endpoint}"))

    navidrome.client = httpx.AsyncClient(transport=httpx.MockTransport(handle), base_url="http://navidrome:4533/rest")
    try:
        yield
    finally:
        asyncio.run(navidrome.close_client())
        navidrome.client = was


def _case(name: str, client, method: str, path: str, body: dict | None = None, source: dict | None = None) -> dict:
    response = client.request(method, path, json=body) if body is not None else client.request(method, path)
    case = {"name": name, "method": method, "path": path}
    if source is not None:
        case["source"] = source
    if body is not None:
        case["body"] = body
    case.update({"status": response.status_code, "answer": response.json()})
    return case


def _refs(case: dict) -> list[dict]:
    return [{"kind": pin["kind"], "ref": pin["ref"]} for pin in case["answer"]["pins"]]


def answers() -> dict:
    bridge.forget_navidrome_ids()
    with tempfile.TemporaryDirectory() as folder:
        music = Path(folder) / "music"
        music.mkdir()
        store = JobStore(str(Path(folder) / "state" / "deadwax.db"))
        store.init()
        T.folder(music, T.CD_PATH, store, T.CD)
        T.folder(music, T.THIRD_PATH, store, T.THIRD, album_name="Third")
        with mock.patch.object(Config, "AUTH_MODE", None), mock.patch.object(Config, "LIBRARY_PATH", str(music)), \
                mock.patch.object(Config, "NAVIDROME_URL", "http://navidrome:4533"), \
                mock.patch.object(Config, "NAVIDROME_USER", "james"), \
                mock.patch.object(Config, "NAVIDROME_PASSWORD", "hunter2-very-secret"), _navidrome():
            client = T.client(store)
            steps = [_case("nothing pinned", client, "GET", T.ROUTE)]
            steps.append(_case("an album you have, pinned from its page: by its release and Navidrome's id", client,
                               "POST", T.TOGGLE, album_body(DUMMY["album"], True), DUMMY))
            steps.append(_case("an album you don't have, pinned from Get's page: by its release alone", client,
                               "POST", T.TOGGLE, release_body(GET_PAGE, True), GET_PAGE))
            steps.append(_case("an artist known by their MusicBrainz id", client, "POST", T.TOGGLE,
                               artist_body(PORTISHEAD["artist"], True), PORTISHEAD))
            steps.append(_case("an artist known by name alone: keyed on the name folded", client, "POST", T.TOGGLE,
                               artist_body(BJORK_PAGE["artist"], True), BJORK_PAGE))
            steps.append(_case("an album Navidrome has with no release id: can't be pinned", client, "POST", T.TOGGLE,
                               album_body(OLD_RIP["album"], True), OLD_RIP))
            whole = _case("every pin, newest first", client, "GET", T.ROUTE)
            steps.append(whole)
            #? Edit's Done on Albums: Dummy moved above the album you don't have - the artists where they were
            refs = _refs(whole)
            albums = [ref for ref in refs if ref["kind"] == "album"]
            order = [ref for ref in refs if ref["kind"] == "artist"] + list(reversed(albums))
            steps.append(_case("Edit's Done on Albums: the whole list in its new order, with what it was made from",
                               client, "PUT", T.ROUTE, {"pins": order, "known": refs}))
            steps.append(_case("Dummy unpinned from its page", client, "POST", T.TOGGLE,
                               album_body(DUMMY["album"], False), DUMMY))
            steps.append(_case("Björk unpinned from their page: by Navidrome's id and their name", client, "POST",
                               T.TOGGLE, artist_body(BJORK_PAGE["artist"], False), BJORK_PAGE))
            steps.append(_case("Third pinned", client, "POST", T.TOGGLE, album_body(THIRD["album"], True), THIRD))
            steps.append(_case("Dummy pinned again", client, "POST", T.TOGGLE, album_body(DUMMY["album"], True), DUMMY))
            #? Third deleted by deadwax: gone; Dummy's folder not there just now: missing
            shutil.rmtree(music / T.THIRD_PATH)
            asyncio.run(store.index_gone(str(music), T.THIRD_PATH, "deleted"))
            shutil.rmtree(music / T.CD_PATH)
            steps.append(_case("Third deleted, and Dummy's folder gone just now: gone and missing", client, "GET",
                               T.ROUTE))
    bridge.forget_navidrome_ids()
    folds = json.loads(FOLDS.read_text(encoding="utf-8"))["cases"]
    return {
        "made_from": "src/routes/pins.py over tests/test_pins.py's fixtures (ios/scripts/pins_answers.py)",
        "steps": steps,
        "name_folds": folds,
    }


def text() -> str:
    return json.dumps(answers(), indent=1, ensure_ascii=True) + "\n"


if __name__ == "__main__":
    FIXTURE.parent.mkdir(parents=True, exist_ok=True)
    FIXTURE.write_text(text(), encoding="utf-8")
    print(f"wrote {FIXTURE.relative_to(ROOT)}")
