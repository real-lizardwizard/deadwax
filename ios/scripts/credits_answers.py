"""
The server's answers the iPhone and Mac apps read a song's credits from (credits, slice C2; notes/ios.md "Credits on
Info, slice C2 (27 Nov)"): what `GET /deadwax/credits/song/{song_id}` (src/routes/credits.py) sends, asked through the
whole app - a real MusicBrainzClient over tests/test_song_credits.py's fake MusicBrainz and fake Navidrome, its
fixtures (tests/fixtures/credits/) and its own made cases - one answer for each level and for each way the app words
one: the song's own credits, a song with writers and production alone, the album's performers, the album's production
alone, the band dated, the band with only the year known (joined and left), the band undated, nothing on the album,
nothing on the song while other songs have some, no release id, and MusicBrainz down. Written to

  ios/DeadwaxKit/Tests/DeadwaxCoreTests/Fixtures/credits/answers.json

which DeadwaxCoreTests' CreditsTests decodes as SongCredits and words, case by case, and tests/test_ios_credits_contract.py
holds to what this makes now: so a change to the route's answer fails there until the file is written again
(`.venv/bin/python ios/scripts/credits_answers.py`) and the apps' tests run on it.

The names are MusicBrainz's own (the real sample) or made (the made cases); text outside ASCII is written as JSON escapes,
so the file holds none raw.
"""

import copy
import json
import sys
from contextlib import ExitStack
from pathlib import Path
from unittest import mock

import httpx
from fastapi.testclient import TestClient

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
sys.path.insert(0, str(ROOT / "tests"))

from src.api.app import start  # noqa: E402
from src.api.musicbrainz_endpoint import MusicBrainzClient, RateLimit, ResponseCache  # noqa: E402
from src.api.navidrome_endpoint import navidrome  # noqa: E402
from src.config import Config  # noqa: E402
from src.routes import credits as route  # noqa: E402
from tests import test_song_credits as made  # noqa: E402
from tests.test_personal_libraries import run  # noqa: E402

FIXTURE = ROOT / "ios" / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "credits" / "answers.json"

#? what plays and sings - every other kind of credit on a recording is production's or a work's
PERFORMING = ("instrument", "vocal", "performer")


def _without_performers(release: dict, position: int) -> dict:
    """The release with track `position` (of disc 1) left its writers and production but no performer."""
    release = copy.deepcopy(release)
    recording = release["media"][0]["tracks"][position - 1]["recording"]
    recording["relations"] = [r for r in recording["relations"] if r.get("type") not in PERFORMING]
    return release


def _uncredited(release: dict, position: int) -> dict:
    """The release with nothing of its own (no mastering, no engineers) and track `position` credited with nothing -
    its other songs as they are."""
    release = copy.deepcopy(release)
    release["relations"] = []
    release["media"][0]["tracks"][position - 1]["recording"]["relations"] = []
    return release


def _bare(release: dict) -> dict:
    """The release with no release group: the album's date is then Navidrome's original year alone."""
    release = copy.deepcopy(release)
    del release["release-group"]
    return release


def _undated(artist: dict) -> dict:
    """The band with no member's time in it dated."""
    artist = copy.deepcopy(artist)
    for relation in artist["relations"]:
        relation["begin"] = relation["end"] = None
    return artist


def _asked(answers: dict, album: dict, song: str, *, down: bool = False) -> dict:
    """The route's answer for `song` of `album`, MusicBrainz answering `answers` (or down) - asked as the app asks,
    with nothing kept from another case."""
    mb = made.MusicBrainz(answers)
    mb.down = down
    library = made.Library()
    library.add(album)
    with ExitStack() as patched:
        patched.enter_context(mock.patch.object(MusicBrainzClient, "cache", ResponseCache(ttl_seconds=60, max_entries=16)))
        patched.enter_context(mock.patch.object(MusicBrainzClient, "rate_limit", RateLimit()))
        patched.enter_context(mock.patch.object(Config, "MUSICBRAINZ_EMAIL", "james@example.com"))
        patched.enter_context(mock.patch.object(Config, "NAVIDROME_URL", "http://navidrome:4533"))
        patched.enter_context(mock.patch.object(Config, "NAVIDROME_USER", "james"))
        patched.enter_context(mock.patch.object(Config, "NAVIDROME_PASSWORD", "hunter2-very-secret"))
        patched.enter_context(mock.patch.object(route, "_no_artist", {}))
        navidrome.client = httpx.AsyncClient(transport=httpx.MockTransport(library.handle),
                                             base_url="http://navidrome:4533/rest")
        try:
            app = start()  # no `with`: no lifespan, nothing connects
            app.state.musicbrainz_client = made.connected(mb)
            said = TestClient(app).get(f"/deadwax/credits/song/{song}")
            assert said.status_code == 200, said.text
            return said.json()
        finally:
            run(navidrome.close_client())


def _cases() -> list[tuple[str, dict, dict, str, bool]]:
    """Each case: its name, what MusicBrainz answers, Navidrome's album, the song asked for, and whether MusicBrainz
    is down."""
    bib, case2, case3, case4a = made.BIB, made.CASE2["id"], made.CASE3["id"], made.CASE4A["id"]
    band = f"artist/{made.BAND}"
    album = made.navidrome_album
    return [
        ("song: the real sample's Back in Black, every part credited",
         {f"release/{bib}": made.REAL_GROUPED}, album(bib, 10), "so-6", False),
        ("song: its writers and production, no performer",
         {f"release/{bib}": _without_performers(made.REAL_GROUPED, 6)}, album(bib, 10), "so-6", False),
        ("album: the release's performers, the song credited with none",
         {f"release/{case2}": made.CASE2}, album(case2, 3, year=1999), "so-2", False),
        ("album: the release's own production alone, the song not placed (nine songs against ten)",
         {f"release/{bib}": made.REAL_GROUPED}, album(bib, 9), "so-6", False),
        ("band: its members on the album's day",
         {f"release/{case3}": made.CASE3, band: made.CASE3_ARTIST}, album(case3, 4, year=1978), "so-1", False),
        ("band: the album's year alone, so some joined or left that year",
         {f"release/{case3}": _bare(made.CASE3), band: made.CASE3_ARTIST}, album(case3, 4, year=1978), "so-1", False),
        ("band: no member's time in it dated",
         {f"release/{case3}": made.CASE3, band: _undated(made.CASE3_ARTIST)}, album(case3, 4, year=1978), "so-1",
         False),
        ("none: nothing on the album",
         {f"release/{case4a}": made.CASE4A}, album(case4a, 2, year=2011), "so-1", False),
        ("none: nothing on the song, though other songs have credits",
         {f"release/{bib}": _uncredited(made.REAL_GROUPED, 6)}, album(bib, 10), "so-6", False),
        ("unmatched: the album has no release id",
         {}, album("", 10), "so-6", False),
        ("unavailable: MusicBrainz down, nothing kept",
         {f"release/{bib}": made.REAL_GROUPED}, album(bib, 10), "so-6", True),
    ]


def answers() -> dict:
    return {
        "made_from": "GET /deadwax/credits/song/{song_id} over tests/test_song_credits.py's fakes "
                     "(ios/scripts/credits_answers.py)",
        "cases": [{"name": name, "answer": _asked(given, album, song, down=down)}
                  for name, given, album, song, down in _cases()],
    }


def text() -> str:
    return json.dumps(answers(), indent=1, ensure_ascii=True) + "\n"


if __name__ == "__main__":
    FIXTURE.parent.mkdir(parents=True, exist_ok=True)
    FIXTURE.write_text(text(), encoding="utf-8")
    print(f"wrote {FIXTURE.relative_to(ROOT)}")
