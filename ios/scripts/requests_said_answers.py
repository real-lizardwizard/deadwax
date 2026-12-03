"""
The rows of `GET /deadwax/download/jobs` the iPhone and Mac apps' Requests say what happened from (U2c - notes/ios.md
"Requests say what happened (U2c)"): the real route, asked of the whole app (start()) with logins off, over a real
SQLite store that the server's own code wrote - poller._refuse_damaged refusing a copy as damaged and moving it on
(retry_next_peer, the comparison, the notice and the source's `tried` entry all its own), retry_next_peer as Another
source moves one by hand - and a fake slskd that accepts or declines a queue and lists each source's transfers. Each
case is one row the apps draw differently:

- moved on, downloading: refused as damaged and coming from the next source now - its notice not its error, two
  earlier sources (one damaged), its quality and size, bytes come;
- no other source: refused as damaged with nowhere to go - its notice is its error;
- a stop, and a weaker next source: failed with no notice, `next_source` describing the runner-up;
- the next ones asked wouldn't send it: refused as damaged, the next three asked declining - its notice not its error
  ("asking the next"), and a next source;
- moved by hand after a damaged copy, waiting: the notice cleared by the move, the damaged source earlier;
- (after review) slskd couldn't be reached: refused as damaged, and slskd itself failing as the next source was asked -
  the one wording the apps keep off the row, its red reason saying the damage;
- (after review) names that read as plumbing, moved on: FLAC_HUNTER's copy damaged, now coming from SoundError, which
  is missing "Trial and Error" - the server's own sentence, which ErrorWords.plumbing alone would have hidden;
- (second review) FLAC_HUNTER's copy damaged while slskd couldn't be reached: the notice kept off the row, and the
  error, which ErrorWords' plumbing check would turn into "It stopped, and deadwax couldn't say why.", the red reason
  as sent;
- an older server's row: the first case without what U2c reads, as a server before damaged downloads sends it.

Written to

  ios/DeadwaxKit/Tests/DeadwaxCoreTests/Fixtures/requests/said.json

which DeadwaxCoreTests' RequestsSaidTests decodes as JobsAnswer and draws (RequestsView, RequestNote, RequestSelected,
RequestSpoken); tests/test_ios_requests_said.py holds the file to what this makes now, so a change to what /jobs sends
fails there until it is written again (`.venv/bin/python ios/scripts/requests_said_answers.py`) and the apps' tests run
on it. The times the route sends (`created_at`, `updated_at`, a notice's `at`) are each set to one fixed moment, so
the file is the same each time it is made. Every peer's name is invented.
"""

import asyncio
import json
import sys
import tempfile
from contextlib import contextmanager
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from fastapi.testclient import TestClient  # noqa: E402

from src import poller  # noqa: E402
from src.api.app import start  # noqa: E402
from src.api.slskd_endpoint import slskd_down  # noqa: E402
from src.config import Config  # noqa: E402
from src.flac_check import STALE_TAIL  # noqa: E402
from src.store import JobStore  # noqa: E402

FIXTURE = ROOT / "ios" / "DeadwaxKit" / "Tests" / "DeadwaxCoreTests" / "Fixtures" / "requests" / "said.json"

TITLES = ["Mysterons", "Sour Times", "Strangers", "It Could Be Sweet", "Wandering Star", "It's a Fire", "Numb",
          "Roads", "Pedestal", "Biscuit", "Glory Box"]
TRACKS = [{"position": n, "disc": 1, "title": title} for n, title in enumerate(TITLES, 1)]
#? (after review) a tracklist whose last song's title reads as plumbing (ErrorWords.plumbing's /[A-Za-z]*Error/)
ERROR_TITLES = [*TITLES[:10], "Trial and Error"]
#? each source's folder on its share
FOLDERS = {"glassbeads": "Dummy (1994) [FLAC]", "sofaking": "Portishead - Dummy", "blueberry_jam": "Dummy",
           "thirdpeer": "Portishead Dummy FLAC", "quietpeer": "Dummy 1994", "farpeer": "Dummy (CD)",
           "slowpeer": "Portishead - Dummy [FLAC]", "FLAC_HUNTER": "Portishead - Dummy (1994) FLAC",
           "SoundError": "Dummy (10 songs)"}
FLAC_16 = {"formats": ["flac"], "bit_depths": [16], "sample_rates": [44100]}
MP3_320 = {"formats": ["mp3"], "bitrates": [320]}
#? 11 songs of this: 318 MB in all, as the apps write it
SONG_BYTES = 30_313_379
#? the one moment every time the route sends is set to
WHEN = "2026-12-02T10:00:00+00:00"
WHEN_AT = 1764669600.0
#? what an older server's row doesn't send: everything U2c reads
U2C_KEYS = ("quality", "total_size", "earlier_sources", "notice", "next_source")


def files_of(peer: str, extension: str = "flac", titles: list[str] = TITLES) -> list[dict]:
    return [{"filename": f"share\\{FOLDERS[peer]}\\{n:02d} - {title}.{extension}", "size": SONG_BYTES}
            for n, title in enumerate(titles, 1)]


def release(tag: str, titles: list[str] = TITLES) -> dict:
    """Dummy, under a release id of its own per case: a release downloading under another job is never moved to."""
    tracks = TRACKS if titles is TITLES else [{"position": n, "disc": 1, "title": t} for n, t in enumerate(titles, 1)]
    return {"artist": "Portishead", "album": "Dummy", "year": "1994", "release_mbid": f"u2c-{tag}",
            "release_group_mbid": "u2c-dummy", "tracks": tracks}


def alternative(peer: str, quality: dict | None = None, extension: str = "flac", **card) -> dict:
    return {"username": peer, "directory": f"share\\{FOLDERS[peer]}", "files": files_of(peer, extension),
            "quality": quality or FLAC_16, "has_free_slot": True, "queue_length": 0, **card}


class Slskd:
    """slskd: a queue accepted unless the peer is in `declines` (or, while `down`, slskd itself failing - its own
    refusal, slskd_endpoint.slskd_down); each peer in `transfers` listing those, the rest nothing; 4th in a queue."""

    def __init__(self, declines=()):
        self.declines = set(declines)
        self.down = False
        self.transfers: dict[str, list[dict]] = {}

    async def enqueue(self, username, files):
        if self.down:
            return False, slskd_down("slskd couldn't be reached")
        if username in self.declines:
            return False, f"{username} refused"
        return True, ""

    async def get_downloads(self, usernames=()):
        wanted = set(usernames)
        return [{"username": peer, "directories": [{"directory": "d", "files": files}]}
                for peer, files in self.transfers.items() if peer in wanted]

    async def cancel_download(self, username, transfer_id, remove=False):
        return True

    async def queue_position(self, username, transfer_id):
        return 4


def transfers(peer: str, done: int, moving: int = 0, state: str = "InProgress") -> list[dict]:
    """A peer's transfers: `done` songs finished, the next `moving` bytes in, the rest queued - or all in `state`."""
    listed = []
    for n, f in enumerate(files_of(peer)):
        if n < done:
            one = {"state": "Completed, Succeeded", "percentComplete": 100.0, "bytesTransferred": SONG_BYTES}
        elif n == done and moving:
            one = {"state": state, "percentComplete": round(100 * moving / SONG_BYTES, 2), "bytesTransferred": moving}
        else:
            one = {"state": "Queued, Remotely", "percentComplete": 0.0, "bytesTransferred": 0}
        listed.append({"id": f"{peer}-{n}", "filename": f["filename"], "size": SONG_BYTES, "averageSpeed": 0, **one})
    return listed


def damaged(songs: int, count: int) -> dict:
    """What the organizer's check hands _refuse_damaged: `count` of `songs` with extra data after their end."""
    return {"plan": {"songs": songs, "operations": []}, "damaged": [{"kind": STALE_TAIL}] * count}


async def cases(store: JobStore, slskd: Slskd) -> dict[str, int]:
    made = {}

    # moved on, downloading: blueberry_jam left by hand (Another source) for glassbeads, whose copy was damaged - and
    # on to sofaking by itself
    job = await store.create_job("blueberry_jam", f"share\\{FOLDERS['blueberry_jam']}", files_of("blueberry_jam"),
                                 release("moved"), [alternative("glassbeads"), alternative("sofaking")],
                                 quality=FLAC_16, source={"has_free_slot": True, "queue_length": 0})
    await store.update_status(job, "failed", "the peer refused to send it")
    assert (await poller.retry_next_peer(slskd, store, await store.get_job(job)))["moved"]
    await poller._refuse_damaged(slskd, store, await store.get_job(job), damaged(11, 3))
    await store.update_status(job, "downloading")
    slskd.transfers["sofaking"] = transfers("sofaking", done=3, moving=12_000_000)
    made["moved on, downloading"] = job

    # no other source: glassbeads' copy damaged, and nowhere to go
    job = await store.create_job("glassbeads", f"share\\{FOLDERS['glassbeads']}", files_of("glassbeads"),
                                 release("none"), [], quality=FLAC_16,
                                 source={"has_free_slot": True, "queue_length": 0})
    await poller._refuse_damaged(slskd, store, await store.get_job(job), damaged(11, 1))
    made["no other source"] = job

    # a stop, and a weaker next source: an MP3 runner-up, 5th in its queue
    job = await store.create_job("glassbeads", f"share\\{FOLDERS['glassbeads']}", files_of("glassbeads"),
                                 release("weaker"), [alternative("sofaking", quality=MP3_320, extension="mp3",
                                                                 has_free_slot=False, queue_length=4)],
                                 quality=FLAC_16, source={"has_free_slot": True, "queue_length": 0})
    await store.update_status(job, "failed", "the peer refused to send it")
    made["a stop, and a weaker next source"] = job

    # the next ones asked wouldn't send it: glassbeads' copy damaged, the three asked next declining, one left
    asked = ("thirdpeer", "quietpeer", "farpeer")
    slskd.declines |= set(asked)
    job = await store.create_job("glassbeads", f"share\\{FOLDERS['glassbeads']}", files_of("glassbeads"),
                                 release("asking"), [alternative(peer) for peer in (*asked, "slowpeer")],
                                 quality=FLAC_16, source={"has_free_slot": True, "queue_length": 0})
    await poller._refuse_damaged(slskd, store, await store.get_job(job), damaged(11, 2))
    slskd.declines -= set(asked)
    made["the next ones asked wouldn't send it"] = job

    # moved by hand after a damaged copy, waiting: glassbeads' copy damaged, on to sofaking, which stopped; Another
    # source moved it to thirdpeer, clearing the notice
    job = await store.create_job("glassbeads", f"share\\{FOLDERS['glassbeads']}", files_of("glassbeads"),
                                 release("waiting"), [alternative("sofaking"), alternative("thirdpeer")],
                                 quality=FLAC_16, source={"has_free_slot": True, "queue_length": 0})
    await poller._refuse_damaged(slskd, store, await store.get_job(job), damaged(11, 3))
    await store.update_status(job, "failed", "the peer refused to send it")
    assert (await poller.retry_next_peer(slskd, store, await store.get_job(job)))["moved"]
    slskd.transfers["thirdpeer"] = transfers("thirdpeer", done=0)
    made["moved by hand after a damaged copy, waiting"] = job

    # (after review) slskd couldn't be reached: glassbeads' copy damaged, and slskd itself failing as sofaking is asked
    slskd.down = True
    job = await store.create_job("glassbeads", f"share\\{FOLDERS['glassbeads']}", files_of("glassbeads"),
                                 release("down"), [alternative("sofaking")], quality=FLAC_16,
                                 source={"has_free_slot": True, "queue_length": 0})
    await poller._refuse_damaged(slskd, store, await store.get_job(job), damaged(11, 2))
    slskd.down = False
    made["slskd couldn't be reached"] = job

    # (after review) names that read as plumbing, moved on: FLAC_HUNTER's copy damaged, on to SoundError by itself -
    # which is missing "Trial and Error"
    job = await store.create_job("FLAC_HUNTER", f"share\\{FOLDERS['FLAC_HUNTER']}",
                                 files_of("FLAC_HUNTER", titles=ERROR_TITLES), release("plumbing", ERROR_TITLES),
                                 [alternative("SoundError", files=files_of("SoundError", titles=ERROR_TITLES[:10]))],
                                 quality=FLAC_16, source={"has_free_slot": True, "queue_length": 0})
    await poller._refuse_damaged(slskd, store, await store.get_job(job), damaged(11, 1))
    made["names that read as plumbing, moved on"] = job

    # (second review) FLAC_HUNTER's copy damaged while slskd couldn't be reached, as sofaking is asked
    slskd.down = True
    job = await store.create_job("FLAC_HUNTER", f"share\\{FOLDERS['FLAC_HUNTER']}", files_of("FLAC_HUNTER"),
                                 release("hunter-down"), [alternative("sofaking")], quality=FLAC_16,
                                 source={"has_free_slot": True, "queue_length": 0})
    await poller._refuse_damaged(slskd, store, await store.get_job(job), damaged(11, 2))
    slskd.down = False
    made["FLAC_HUNTER's copy damaged while slskd couldn't be reached"] = job
    return made


@contextmanager
def settings():
    """Logins off, nothing filed and no partials to tidy - each put back after."""
    kept = {name: getattr(Config, name) for name in ("AUTH_MODE", "LIBRARY_PATH", "SLSKD_DOWNLOAD_PATH",
                                                     "SLSKD_INCOMPLETE_PATH", "AUTO_RETRY_PEER")}
    try:
        Config.AUTH_MODE = None
        Config.LIBRARY_PATH = None
        Config.SLSKD_DOWNLOAD_PATH = None
        Config.SLSKD_INCOMPLETE_PATH = None
        Config.AUTO_RETRY_PEER = "off"
        yield
    finally:
        for name, value in kept.items():
            setattr(Config, name, value)


def fixed(row: dict) -> dict:
    """The row with every time it sends set to WHEN."""
    row = {**row, "created_at": WHEN, "updated_at": WHEN}
    if isinstance(row.get("notice"), dict) and "at" in row["notice"]:
        row["notice"] = {**row["notice"], "at": WHEN_AT}
    return row


def answers() -> dict:
    with settings(), tempfile.TemporaryDirectory(prefix="deadwax-u2c-") as scratch:
        store = JobStore(str(Path(scratch) / "deadwax.db"))
        store.init()
        slskd = Slskd()
        made = asyncio.run(cases(store, slskd))
        app = start()
        app.state.store = store
        app.state.slskd_client = slskd
        answer = TestClient(app).get("/deadwax/download/jobs")
        assert answer.status_code == 200, answer.text
        body = answer.json()
    rows = {row["id"]: fixed(row) for row in body["jobs"]}
    listed = [{"name": name, "row": rows[job]} for name, job in made.items()]
    older = {key: value for key, value in rows[made["moved on, downloading"]].items() if key not in U2C_KEYS}
    listed.append({"name": "an older server's row", "row": older})
    return {
        "made_from": "GET /deadwax/download/jobs over poller._refuse_damaged and retry_next_peer "
                     "(ios/scripts/requests_said_answers.py)",
        "tracking_enabled": body["tracking_enabled"],
        "cases": listed,
    }


def text() -> str:
    return json.dumps(answers(), indent=1, ensure_ascii=True) + "\n"


if __name__ == "__main__":
    FIXTURE.parent.mkdir(parents=True, exist_ok=True)
    FIXTURE.write_text(text(), encoding="utf-8")
