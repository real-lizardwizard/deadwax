"""
The library scan's answer as the iPhone and Mac apps read it (F4c - notes/ios.md "Find Another Copy, the ask"):
`GET /deadwax/library/albums?tracks=false`, the real route over real files, logins off. Four albums:

  - Dummy, tagged as Picard tags one: its release and its release group (MUSICBRAINZ_RELEASEGROUPID);
  - Third, tagged with a release alone - an older tagger's, or one written by hand;
  - a folder with no MusicBrainz id at all;
  - Debut by an artist whose accent the folder spells as two characters (NFD), as a Mac's Finder may write it: the path
    the scan sends is the folder's own spelling, and what the apps send back has to be the same bytes.

and `older`, the first of them as a server before the scan carried release groups sends it (no `release_group_mbid`).

Written to

  ios/DeadwaxKit/Tests/DeadwaxCoreTests/Fixtures/library/scan.json

which DeadwaxCoreTests' ScanAlbumTests decodes as ScanAnswer; tests/test_ios_edit_contract.py holds the file to what this
makes now, so a change to what the scan sends fails there until it is written again
(`.venv/bin/python ios/scripts/scan_answers.py`). Every time the scan sends is set to one fixed moment, and the library's folder to /music, so the file is the
same each time it is made. The ids are invented.
"""

import json
import sys
import tempfile
import unicodedata
from contextlib import contextmanager
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from fastapi.testclient import TestClient  # noqa: E402

from src import library  # noqa: E402
from src.api.app import start  # noqa: E402
from src.config import Config  # noqa: E402
from src.routes import library as library_route  # noqa: E402
from src.store import JobStore  # noqa: E402

FIXTURE = ROOT / "ios" / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "library" / "scan.json"

#? a FLAC's STREAMINFO and nothing else: tests/test_library.py write_flac's 42 bytes
FLAC_STREAMINFO = (
    b"fLaC" + b"\x80\x00\x00\x22"
    + b"\x10\x00\x10\x00\x00\x00\x00\x00\x00\x00\x0a\xc4\x42\xf0\x00\x00\x00\x00" + b"\x00" * 16
)

DUMMY = {"release": "5a1b2c3d-1111-4aaa-8bbb-000000000001", "group": "5a1b2c3d-2222-4aaa-8bbb-000000000001"}
THIRD = {"release": "5a1b2c3d-1111-4aaa-8bbb-000000000002"}
DEBUT = {"release": "5a1b2c3d-1111-4aaa-8bbb-000000000003", "group": "5a1b2c3d-2222-4aaa-8bbb-000000000003"}
BJORK = unicodedata.normalize("NFD", "Bj" + chr(0xF6) + "rk")

#? every time the scan sends, set to this one
WHEN = 1764669600


def album(root: Path, folder: str, artist: str, title: str, year: str, songs: list[str], ids: dict) -> None:
    from mutagen.flac import FLAC

    directory = root / folder
    directory.mkdir(parents=True)
    for number, song in enumerate(songs, 1):
        path = directory / f"{number:02d} - {song}.flac"
        path.write_bytes(FLAC_STREAMINFO)
        audio = FLAC(str(path))
        audio["title"], audio["artist"], audio["albumartist"] = song, artist, artist
        audio["album"], audio["date"], audio["tracknumber"] = title, year, str(number)
        if ids.get("release"):
            audio["musicbrainz_albumid"] = ids["release"]
        if ids.get("group"):
            audio["musicbrainz_releasegroupid"] = ids["group"]
        audio.save()


@contextmanager
def settings(root: Path):
    """The library at `root`, logins off and no Navidrome, the scan's caches emptied before and after."""
    kept = {name: getattr(Config, name) for name in ("AUTH_MODE", "LIBRARY_PATH", "NAVIDROME_URL")}
    loaded = library_route._cache_loaded_for
    library.clear_scan_cache()
    library_route._cache_loaded_for = None
    try:
        Config.AUTH_MODE = None
        Config.NAVIDROME_URL = None
        Config.LIBRARY_PATH = str(root)
        yield
    finally:
        for name, value in kept.items():
            setattr(Config, name, value)
        library_route._cache_loaded_for = loaded
        library.clear_scan_cache()


def fixed(listed: dict) -> dict:
    """The album with every time it sends set to WHEN."""
    return {key: WHEN if key in ("art_mtime", "modified_at", "changed_at") and value else value
            for key, value in listed.items()}


def answers() -> dict:
    with tempfile.TemporaryDirectory(prefix="deadwax-scan-") as scratch:
        root = Path(scratch) / "music"
        root.mkdir()
        album(root, "Portishead/Dummy (1994)", "Portishead", "Dummy", "1994", ["Mysterons", "Sour Times"], DUMMY)
        album(root, "Portishead/Third (2008)", "Portishead", "Third", "2008", ["Silence"], THIRD)
        album(root, "Portishead/Bits", "Portishead", "Bits", "", ["Untitled"], {})
        album(root, f"{BJORK}/Debut (1993)", BJORK, "Debut", "1993", ["Human Behaviour"], DEBUT)
        with settings(root):
            store = JobStore(str(Path(scratch) / "deadwax.db"))
            store.init()
            app = start()
            app.state.poller_task = SimpleNamespace(done=lambda: False)
            app.state.store = store
            answer = TestClient(app).get("/deadwax/library/albums", params={"tracks": "false"})
            assert answer.status_code == 200, answer.text
            scan = answer.json()
    #? made in a folder of its own each time
    scan["library_path"] = "/music"
    scan["albums"] = [fixed(each) for each in scan["albums"]]
    dummy = next(each for each in scan["albums"] if each["path"] == "Portishead/Dummy (1994)")
    return {
        "made_from": "GET /deadwax/library/albums?tracks=false over real files (ios/scripts/scan_answers.py)",
        "scan": scan,
        "older": {**scan, "albums": [{key: value for key, value in dummy.items() if key != "release_group_mbid"}]},
    }


def text() -> str:
    return json.dumps(answers(), indent=1, ensure_ascii=True) + "\n"


if __name__ == "__main__":
    FIXTURE.parent.mkdir(parents=True, exist_ok=True)
    FIXTURE.write_text(text(), encoding="utf-8")
