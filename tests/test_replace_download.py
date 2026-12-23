"""
The replace joined to a download (F4a, commit C; notes/audio-check.md "F4 - Find another copy"): an /enqueue
carrying `replaces` fetches a copy to take an album's place, the poller CHECKS it where slskd left it instead
of filing it, and by what the check says it replaces the album's songs, is refused and the next source asked
(three an ask), or waits for its listener - whose answers POST /download/jobs/{id}/replacement takes.

Everything is real but Soulseek and the measuring: small FLAC files (tests/test_flac_mp4.py's encoder, each seed
its own audio) tagged by the real organizer in a library and a slskd folder on a temp folder; the real store,
poller, replace_copy and routes (the whole app start() builds, real JSON); the fake slskd the damaged downloads'
tests have. What the audio check says of a song is given by its audio (`says`) - but for the tests that keep a
real row under the audio's key, which is how any check is kept.
"""

import asyncio
import json
import os
import sqlite3
import tempfile
import time
from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from mutagen.flac import FLAC

from src import audio_check, audio_check_kept, library, poller, replace_copy, store_index
from src.api.app import start
from src.config import Config
from src.poller import (check_again, poll_downloads_once, retry_next_peer, retry_same_peer, settle_interrupted_filing,
                        untried_alternatives)
from src.replace_copy import audio_id, snapshot
from src.routes import download as routes
from src.store import JobStore
from tests.test_audio_check import measured
from tests.test_damaged_downloads import (FLAC_16, FOLDERS, RELEASE, Slskd, alternative, files_of, lay_down, remote,
                                          song, stale)
from tests.test_replace_copy import NAMES, PATH, Killed, old_album, staged_name, verdict

ENQUEUE = "/deadwax/download/enqueue"
JOBS = "/deadwax/download/jobs"
FIND = "/deadwax/download/find_candidates"
FIRST, SECOND, THIRD = "glassbeads", "sofaking", "thirdpeer"
#? each peer's copy is its own audio; seed 0 is the audio the album already holds
SEED = {FIRST: 1, SECOND: 2, THIRD: 3}
LOSSY = verdict("lossy", "lossy")
BORDERLINE = verdict("borderline", borderline=True)


def run(awaitable):
    return asyncio.run(awaitable)


@pytest.fixture
def world(tmp_path, monkeypatch):
    downloads, music = tmp_path / "downloads", tmp_path / "music"
    downloads.mkdir()
    music.mkdir()
    library.clear_scan_cache()
    for name, value in (("SLSKD_DOWNLOAD_PATH", str(downloads)), ("LIBRARY_PATH", str(music)),
                        ("SLSKD_INCOMPLETE_PATH", None), ("FETCH_LYRICS", "off"), ("AUTO_RETRY_PEER", "off")):
        monkeypatch.setattr(Config, name, value)
    for name, empty in (("_ALBUM_LOCKS", {}), ("_SONGS_LOCKS", {}), ("_REPLACING", set()), ("_FILING_NOW", {})):
        monkeypatch.setattr(store_index, name, empty)
    monkeypatch.setattr(audio_check_kept, "missing_libraries", lambda: None)
    #? two more peers than the damaged downloads' tests have, each with a folder of its own
    monkeypatch.setitem(FOLDERS, "fourth", "Album 4")
    monkeypatch.setitem(FOLDERS, "decliner", "Album D")
    store = JobStore(str(tmp_path / "state" / "deadwax.db"))
    store.init()
    yield downloads, music, store
    library.clear_scan_cache()


class Says(dict):
    """What the check says of a song, by its audio: {audio_id: a Verdict, or an exception to raise} - any other
    is judged clean - and `checked`, the files it was asked about."""

    def __init__(self):
        super().__init__()
        self.checked: list[str] = []


@pytest.fixture
def says(monkeypatch):
    said = Says()

    async def check_file(store, path, again=False, stop=None):
        said.checked.append(Path(path).name)
        found = said.get(audio_id(path), verdict())
        if isinstance(found, Exception):
            raise found
        return found, True

    monkeypatch.setattr(audio_check_kept, "check_file", check_file)
    return said


@pytest.fixture
def after(monkeypatch):
    """What a finished replace hands to the levels and to the check, as after a filing: the songs' paths."""
    handed = {"levels": [], "check": []}
    monkeypatch.setattr(poller, "_measure_later", lambda results, store, paths=None: handed["levels"].append(paths) or "task")
    monkeypatch.setattr(poller, "_check_later",
                        lambda results, store, after=None, paths=None: handed["check"].append((after, paths)))
    return handed


def rows(store, table, where=""):
    with sqlite3.connect(store.path) as connection:
        connection.row_factory = sqlite3.Row
        return [dict(row) for row in connection.execute(f"SELECT * FROM {table} {where}")]


def app_of(store, slskd):
    app = start()
    app.state.store = store
    app.state.slskd_client = slskd
    return TestClient(app)  # no `with`: no lifespan, so nothing connects and no poller runs


def body(peer=FIRST, alternatives=(SECOND, THIRD), replaces=PATH, **more):
    return {"username": peer, "directory": f"share\\{FOLDERS[peer]}", "files": files_of(peer), "release": RELEASE,
            "quality": FLAC_16, "alternatives": [alternative(name) for name in alternatives],
            **({"replaces": replaces} if replaces else {}), **more}


def ask(world, peer=FIRST, alternatives=(SECOND, THIRD), left_out=None, songs=(1, 2, 3), **job) -> int:
    """The old album in the library, and the job an /enqueue with `replaces` makes for another copy of it."""
    _, music, store = world
    folder = music / PATH
    if not folder.exists():
        old_album(music, songs=songs)
    return run(store.create_job(peer, f"share\\{FOLDERS[peer]}", files_of(peer), RELEASE,
                                [alternative(name) for name in alternatives], quality=FLAC_16,
                                replaces={"path": PATH, "old": snapshot(folder), "left_out": left_out or {}, "tries": 0},
                                **job))


def arrives(world, slskd, peer, **lay):
    """The peer's copy lands in slskd's folder, every transfer done."""
    lay.setdefault("seed", SEED[peer])
    written = lay_down(world[0], peer, **lay)
    slskd.done[peer] = files_of(peer)
    return written


def poll(world, slskd):
    run(poll_downloads_once(slskd, world[2], {}))


def job_of(world, job_id):
    return run(world[2].get_job(job_id))


def audio(world) -> list[str]:
    """The album's songs' audio, as it is now."""
    return [audio_id(world[1] / PATH / name) for name in NAMES]


def audio_of(seed: int) -> list[str]:
    """The audio of the three songs lay_down() writes for this seed."""
    found = []
    with tempfile.TemporaryDirectory() as folder:
        for n in (1, 2, 3):
            path = Path(folder) / f"{n}.flac"
            path.write_bytes(song(seed * 10 + n))
            found.append(audio_id(path))
    return found


OLD, NEW = audio_of(0), {peer: audio_of(seed) for peer, seed in SEED.items()}


def row_of(world, slskd, job_id) -> dict:
    listed = app_of(world[2], slskd).get(JOBS).json()["jobs"]
    return next(job for job in listed if job["id"] == job_id)


def answer(world, slskd, job_id, said, **seen):
    """An answer - with `state` and `peer` when given, what the row it was pressed on showed."""
    return app_of(world[2], slskd).post(f"{JOBS}/{job_id}/replacement", json={"answer": said, **seen})


# ================================================================ /enqueue with `replaces`

def test_the_request_keeps_replaces():
    """pydantic drops an undeclared field without a word - and this would then be an ordinary download."""
    assert routes.EnqueueRequest(**body()).replaces == PATH
    assert routes.EnqueueRequest(**body(replaces=None)).replaces is None


def test_a_database_from_before_gains_the_column_and_its_downloads_replace_nothing(tmp_path):
    path = tmp_path / "state" / "deadwax.db"
    before = JobStore(str(path))
    before.init()
    job_id = run(before.create_job(FIRST, f"share\\{FOLDERS[FIRST]}", files_of(FIRST), RELEASE))
    with sqlite3.connect(path) as connection:
        connection.execute("ALTER TABLE jobs DROP COLUMN replaces_json")

    store = JobStore(str(path))
    store.init()

    assert run(store.get_job(job_id))["replaces"] is None
    assert next(job for job in run(store.list_jobs()) if job["id"] == job_id)["replaces"] is None
    assert run(store.replacements_due()) == []
    #? and Clear finished takes its finished downloads as it did (REPLACE_WAITS reads NULL as no)
    run(store.update_status(job_id, "complete"))
    assert run(store.delete_jobs(("complete",))) == 1


def test_an_enqueue_with_replaces_keeps_the_album_as_it_is_and_who_is_left_out(world):
    downloads, music, store = world
    folder = old_album(music)
    album_id = run(store_index.index_folder(store, str(music), PATH))
    run(store.record_album_source(album_id, "oldpeer", "share\\Old"))
    run(store.record_copy_refused(RELEASE["release_mbid"], "carol", "lossy"))
    slskd = Slskd()

    made = app_of(store, slskd).post(ENQUEUE, json=body())

    assert made.status_code == 200 and made.json()["queued"] == 3 and slskd.asked == [FIRST]
    job = run(store.get_job(made.json()["job_id"]))
    assert job["status"] == "queued" and job["username"] == FIRST
    assert job["replaces"] == {"path": PATH, "tries": 0, "old": snapshot(folder),
                               "left_out": {"oldpeer": "source", "carol": "refused"}}
    assert list(job["replaces"]["old"].values()) == OLD


def test_an_ordinary_download_of_a_release_held_is_refused_exactly_as_before(world):
    downloads, music, store = world
    old_album(music)
    run(store_index.index_folder(store, str(music), PATH))
    slskd = Slskd()

    refused = app_of(store, slskd).post(ENQUEUE, json=body(replaces=None))

    assert (refused.status_code, refused.json()["detail"]) == (409, f"already in your library: {PATH}")
    assert slskd.asked == [] and rows(store, "jobs") == []


@pytest.mark.parametrize("spelled", [f"{PATH}/", f"Dummy Band/../{PATH}", f"./{PATH}", "Dummy Band//Album (2001)"])
def test_the_path_must_be_spelled_as_the_library_lists_it(world, spelled):
    downloads, music, store = world
    old_album(music)
    slskd = Slskd()

    refused = app_of(store, slskd).post(ENQUEUE, json=body(replaces=spelled))

    assert (refused.status_code, refused.json()["detail"]) == (400, replace_copy.OTHER_PATH)
    assert slskd.asked == [] and rows(store, "jobs") == []


def test_an_enqueue_with_replaces_is_refused_as_a_find_for_another_copy_is(world, monkeypatch):
    downloads, music, store = world
    slskd = Slskd()
    client = app_of(store, slskd)

    assert client.post(ENQUEUE, json=body()).json()["detail"] == replace_copy.NOT_IN_LIBRARY
    folder = old_album(music)
    #? matched to another release than the one asked for
    other = {**body(), "release": {**RELEASE, "release_mbid": "another"}}
    assert client.post(ENQUEUE, json=other).json()["detail"] == replace_copy.OTHER_RELEASE
    #? a server that can check no file's sound: a sentence for anyone, the libraries for whoever runs deadwax
    monkeypatch.setattr(audio_check_kept, "missing_libraries", lambda: "numpy")
    cant = client.post(ENQUEUE, json=body())
    assert (cant.status_code, cant.json()["detail"]) == (503, routes.CANT_CHECK) and "numpy" in cant.json()["why"]
    monkeypatch.setattr(audio_check_kept, "missing_libraries", lambda: None)
    #? not all FLAC
    (folder / "04 - Extra.mp3").write_bytes(b"ID3 an mp3")
    assert client.post(ENQUEUE, json=body()).json()["detail"].startswith("This album isn't all FLAC")
    (folder / "04 - Extra.mp3").unlink()
    #? the release kept in two folders
    old_album(music, path="Dummy Band/Album (2001) CD2")
    run(store_index.index_folder(store, str(music), "Dummy Band/Album (2001) CD2"))
    two = client.post(ENQUEUE, json=body())
    assert two.status_code == 409 and two.json()["detail"].startswith("This release is in 2 folders of the library")

    assert slskd.asked == [] and rows(store, "jobs") == []


def test_a_server_that_files_nothing_takes_no_replacement(world, monkeypatch):
    downloads, music, store = world
    old_album(music)
    monkeypatch.setattr(Config, "SLSKD_DOWNLOAD_PATH", None)
    slskd = Slskd()

    cant = app_of(store, slskd).post(ENQUEUE, json=body())

    assert (cant.status_code, cant.json()["detail"]) == (503, routes.CANT_REPLACE)
    assert "SLSKD_DOWNLOAD_PATH" in cant.json()["why"] and slskd.asked == []


def test_a_download_of_the_release_under_way_still_refuses_and_a_replace_under_way_refuses_every_other(world):
    downloads, music, store = world
    slskd = Slskd()
    client = app_of(store, slskd)
    job_id = ask(world)

    #? a second copy to replace it, and an ordinary download, while the first is coming
    for again in (body(SECOND), body(SECOND, replaces=None)):
        refused = client.post(ENQUEUE, json=again)
        assert (refused.status_code, refused.json()["detail"]) == (409, f"already downloading from {FIRST}")
    assert slskd.asked == [] and [job["id"] for job in rows(store, "jobs")] == [job_id]


def test_only_flac_runners_up_are_kept_whatever_the_client_sent(world):
    downloads, music, store = world
    old_album(music)
    sent = body(alternatives=())
    sent["alternatives"] = [alternative(SECOND, extension="mp3"), alternative(THIRD),
                            {**alternative(SECOND), "files": files_of(SECOND) + [{"filename": "share\\x\\04.mp3", "size": 1}]}]

    job_id = app_of(store, Slskd()).post(ENQUEUE, json=sent).json()["job_id"]

    assert [a["username"] for a in run(store.get_job(job_id))["alternatives"]] == [THIRD]
    #? a cover beside the songs is no reason to drop a folder; no audio at all is
    assert replace_copy.all_flac(files_of(THIRD) + [{"filename": "share\\x\\cover.jpg"}]) is True
    assert replace_copy.all_flac([{"filename": "share\\x\\cover.jpg"}]) is False and replace_copy.all_flac([]) is False


def test_the_people_left_out_are_never_the_next_source(world):
    job_id = ask(world, alternatives=(SECOND, THIRD), left_out={SECOND: "refused"})
    job = job_of(world, job_id)

    assert [a["username"] for a in untried_alternatives(job)] == [THIRD]
    #? an ordinary download's runners-up are what they were
    assert [a["username"] for a in untried_alternatives({**job, "replaces": None})] == [SECOND, THIRD]


# ================================================================ the poller: checked, never filed

def test_a_copy_that_passes_takes_the_albums_place_and_nothing_else_changes(world, says, after):
    downloads, music, store = world
    job_id = ask(world, left_out={"oldpeer": "source", "carol": "refused"})
    album_id = run(store_index.index_folder(store, str(music), PATH))
    run(store.record_album_source(album_id, "oldpeer", "share\\Old"))
    run(store.record_album_source(album_id, "fillpeer", "share\\Fill"))
    before = {name: FLAC(str(music / PATH / name)) for name in NAMES}
    slskd = Slskd()
    arrives(world, slskd, FIRST)

    poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["error"], job["checking"]) == ("organized", None, 0)
    assert audio(world) == NEW[FIRST] and sorted(p.name for p in (music / PATH).iterdir()) == sorted(NAMES)
    #? each song judged where slskd left it, before anything moved
    assert says.checked == NAMES
    #? the old songs' tags, hand edits and pictures carried
    for name in NAMES:
        now = FLAC(str(music / PATH / name))
        assert now["title"] == before[name]["title"] and now["genre"] == ["Trip Hop", "Dub"]
        assert [p.data for p in now.pictures] == [p.data for p in before[name].pictures]
    #? the download is gone from slskd's folder, as a filed one's is
    assert not (downloads / FOLDERS[FIRST]).exists()
    said = f"Replaced 3 songs with the copy from {FIRST}."
    assert job["replaces"] == {"path": PATH, "state": "replaced", "said": said}
    #? who the songs came from is the new peer alone; the old copy's source is remembered as replaced - by the
    #? job's own record of the ask, never the peer who only filled a gap since, nor one refused before
    assert [(row["album_id"], row["username"], row["directory"]) for row in rows(store, "album_source")] == \
        [(album_id, FIRST, f"share\\{FOLDERS[FIRST]}")]
    assert [(row["username"], row["why"]) for row in rows(store, "copy_refused")] == [("oldpeer", "replaced")]
    #? as after a filing: the levels and the check, of the songs where they are now - but no review, no grant
    paths = [str(music / PATH / name) for name in NAMES]
    assert after["levels"] == [paths] and after["check"] == [("task", paths)]
    assert rows(store, "album_review") == [] and rows(store, "library_membership") == []
    assert job["library_grant"] is None and rows(store, "refused_files") == []
    assert run(store.index_present(str(music), RELEASE["release_mbid"]))[0]["id"] == album_id


@pytest.mark.parametrize("path", ["Dummy Band/Album (2001) {mine}", "Dummy Band/Album (2001) [Deluxe edition]",
                                  "Dummy Band, The/Album (2001)"],
                         ids=["renamed by hand", "an edition in its name", "another spelling of the artist"])
def test_an_album_in_a_folder_the_template_wouldnt_name_is_asked_for_and_replaced_where_it_is(world, says, after, path):
    """The whole of it for an album whose folder a filing of its release would never name: asked through
    /enqueue, checked and replaced by the poller in the folder it is in - nothing filed anywhere else. Before
    this the download came, and the job ended "Nothing was replaced ... would be filed into"."""
    downloads, music, store = world
    folder = old_album(music, path=path)
    run(store_index.index_folder(store, str(music), path))
    slskd = Slskd()

    made = app_of(store, slskd).post(ENQUEUE, json=body(replaces=path))

    assert made.status_code == 200, made.json()
    job_id = made.json()["job_id"]
    arrives(world, slskd, FIRST)
    poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["error"]) == ("organized", None)
    assert [audio_id(folder / name) for name in NAMES] == NEW[FIRST]
    assert sorted(p.name for p in folder.iterdir()) == sorted(NAMES)
    assert job["replaces"]["state"] == "replaced" and job["replaces"]["said"] == f"Replaced 3 songs with the copy from {FIRST}."
    #? and nowhere else: no folder of the template's name was made, and slskd's is cleared
    assert not (music / PATH).exists() and not (downloads / FOLDERS[FIRST]).exists()
    assert sorted(str(p.relative_to(music)) for p in music.rglob("*") if p.is_dir()) == sorted({path.split("/")[0], path})
    assert after["check"] == [("task", [str(folder / name) for name in NAMES])]


def test_the_same_audio_is_refused_before_anything_is_measured_and_the_next_source_asked(world, says):
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    copy = arrives(world, slskd, FIRST, seed=0)

    poll(world, slskd)

    job = job_of(world, job_id)
    assert says.checked == [], "known by the songs' own fingerprints"
    assert (job["status"], job["username"], job["error"]) == ("queued", SECOND, None) and slskd.asked == [SECOND]
    assert job["notice"]["text"].startswith(f"The copy from {FIRST} is the same copy you have. Now coming from {SECOND}")
    assert (job["notice"]["kind"], job["notice"]["from"], job["notice"]["to"]) == ("refused", FIRST, SECOND)
    assert "moving" not in job["notice"]
    assert job["tried"][0] == {"username": FIRST, "directory": f"share\\{FOLDERS[FIRST]}", "refused": "same"}
    assert job["replaces"]["tries"] == 1 and "state" not in job["replaces"] and "files" not in job["replaces"]
    assert [(row["username"], row["why"]) for row in rows(store, "copy_refused")] == [(FIRST, "same")]
    #? nothing in the library changed, and the refused copy stays where slskd put it - never to be filed
    assert audio(world) == OLD
    assert {p.name: p.read_bytes() for p in (downloads / FOLDERS[FIRST]).iterdir()} == copy
    assert sorted(Path(row["path"]).name for row in rows(store, "refused_files")) == NAMES
    assert {row["username"] for row in rows(store, "refused_files")} == {FIRST}
    #? the list says whose copy was refused before this one, and the code Sources' words are keyed on
    listed = row_of(world, slskd, job_id)
    assert [(e["username"], e.get("refused")) for e in listed["earlier_sources"]] == [(FIRST, "same")]
    assert (listed["replaces"]["state"], listed["replaces"]["sources_left"]) == ("coming", 1)


def test_a_copy_that_raises_an_album_issue_is_refused_with_the_evidence(world, says):
    downloads, music, store = world
    job_id = ask(world)
    #? two of its three songs look lossy: half or more, the album's own flag
    says.update({NEW[FIRST][0]: LOSSY, NEW[FIRST][1]: LOSSY})
    slskd = Slskd()
    arrives(world, slskd, FIRST)

    poll(world, slskd)

    job = job_of(world, job_id)
    assert says.checked == NAMES and job["username"] == SECOND and audio(world) == OLD
    assert job["notice"]["text"].startswith(
        f"The copy from {FIRST} looks lossy (2 of 3 songs have nothing above 16.0 kHz. An MP3 of ")
    assert f"). Now coming from {SECOND}" in job["notice"]["text"]
    assert [(row["username"], row["why"]) for row in rows(store, "copy_refused")] == [(FIRST, "lossy")]
    assert job["tried"][0]["refused"] == "lossy" and len(rows(store, "refused_files")) == 3


def test_a_copy_that_isnt_whole_is_refused_as_missing_songs(world, says):
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)
    (downloads / FOLDERS[FIRST] / NAMES[2]).unlink()

    poll(world, slskd)

    job = job_of(world, job_id)
    assert job["notice"]["text"].startswith(f"The copy from {FIRST} is missing songs (it lacks 1 of the album's 3 songs). Now coming")
    assert [(row["username"], row["why"]) for row in rows(store, "copy_refused")] == [(FIRST, "incomplete")]
    assert says.checked == [] and audio(world) == OLD and len(rows(store, "refused_files")) == 2


def test_a_copy_that_isnt_all_flac_is_refused(world, says):
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)
    (downloads / FOLDERS[FIRST] / NAMES[1]).rename(downloads / FOLDERS[FIRST] / "02 - Glass.mp3")
    files = files_of(FIRST)
    files[1] = {"filename": remote(FIRST, 2, "mp3"), "size": files[1]["size"]}
    with sqlite3.connect(store.path) as connection:
        connection.execute("UPDATE jobs SET files_json = ? WHERE id = ?", (json.dumps(files), job_id))
    slskd.done[FIRST] = files

    poll(world, slskd)

    job = job_of(world, job_id)
    assert job["notice"]["text"].startswith(f"The copy from {FIRST} isn't all FLAC (1 of its songs is not FLAC). Now")
    assert [(row["username"], row["why"]) for row in rows(store, "copy_refused")] == [(FIRST, "not_flac")]
    assert says.checked == [] and audio(world) == OLD


def test_a_damaged_copy_is_refused_as_a_damaged_download_is_and_remembered(world, says):
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST, damaged={2: stale(song(12))})

    poll(world, slskd)

    job = job_of(world, job_id)
    assert job["notice"]["text"].startswith(
        f"The copy from {FIRST} was damaged (extra data after the end of 1 of 3 songs). Now coming from {SECOND}")
    #? the damaged downloads' own kind and `tried` mark, so every app draws it as it draws one - and the code
    assert job["notice"]["kind"] == "damaged"
    assert (job["tried"][0]["refused"], job["tried"][0]["damaged"]) == ("damaged", "extra data after the end of 1 of 3 songs")
    assert [(row["username"], row["why"]) for row in rows(store, "copy_refused")] == [(FIRST, "damaged")]
    assert says.checked == [] and audio(world) == OLD and len(rows(store, "refused_files")) == 3


@pytest.mark.parametrize("found, why, words", [
    ({1: BORDERLINE}, "borderline",
     "This copy is waiting for you: 1 of its 3 songs cuts off where the best lossy files do, and plenty of real masters."),
    ({0: LOSSY}, "findings", "This copy is waiting for you: 1 of its 3 songs looks like a fake FLAC, too few to refuse it."),
    ({0: audio_check_kept.NotChecked("it couldn't be read just now"), 2: RuntimeError("no numpy")}, "unjudged",
     "This copy is waiting for you: 2 of its 3 songs couldn't be checked."),
])
def test_a_copy_with_a_lesser_finding_waits_for_its_listener_with_the_evidence(world, says, found, why, words):
    downloads, music, store = world
    job_id = ask(world)
    says.update({NEW[FIRST][n]: said for n, said in found.items()})
    slskd = Slskd()
    copy = arrives(world, slskd, FIRST)

    poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["error"], job["checking"], job["username"]) == ("complete", words, 0, FIRST)
    assert slskd.asked == [] and audio(world) == OLD
    assert (job["replaces"]["state"], job["replaces"]["why"]) == ("held", why)
    #? both snapshots and the copy's files are kept with it, for whichever answer comes
    assert list(job["replaces"]["new"].values()) == NEW[FIRST] and list(job["replaces"]["old"].values()) == OLD
    assert sorted(Path(entry[0]).name for entry in job["replaces"]["files"]) == NAMES
    assert job["replaces"]["evidence"]["flacs"] == 3 and job["replaces"]["evidence"]["flagged"] is False
    assert {p.name: p.read_bytes() for p in (downloads / FOLDERS[FIRST]).iterdir()} == copy
    assert rows(store, "copy_refused") == [] and rows(store, "refused_files") == []
    #? and it waits: a second poll does nothing to it
    poll(world, slskd)
    assert job_of(world, job_id)["replaces"] == job["replaces"]


def test_an_album_that_changed_since_the_ask_ends_the_job_in_the_plans_own_words(world, says):
    downloads, music, store = world
    job_id = ask(world)
    (music / PATH / NAMES[1]).write_bytes(song(42))
    slskd = Slskd()
    arrives(world, slskd, FIRST)

    poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["replaces"]["state"]) == ("complete", "ended")
    assert job["error"] == f"Nothing was replaced: {NAMES[1]} has changed since you asked, so nothing was replaced."
    assert slskd.asked == [] and rows(store, "copy_refused") == [] and says.checked == []
    assert row_of(world, slskd, job_id)["replaces"]["answers"] == []


def test_a_refusal_that_is_the_servers_pauses_the_job_and_replace_tries_it_again(world, says, monkeypatch):
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)

    with monkeypatch.context() as patch:
        patch.setattr(replace_copy.shutil, "disk_usage", lambda folder: type("Usage", (), {"free": 10})())
        poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["replaces"]["state"]) == ("complete", "paused")
    assert job["error"].startswith("This copy is downloaded, but it couldn't be put in place yet: the new songs need ")
    assert audio(world) == OLD and slskd.asked == [] and "new" not in job["replaces"]
    listed = row_of(world, slskd, job_id)["replaces"]
    assert listed["answers"] == ["replace", "another", "keep"]
    #? (review L2) the row's sentence is a listener's; the plan's own words are the admin's `detail`
    assert listed["words"] == ("This copy is downloaded, but it couldn't be put in place yet. There isn't enough room "
                               "beside the album for the new songs.")
    assert listed["detail"].startswith("the new songs need ") and listed["detail"].endswith(" free")

    #? room made: "replace" has it checked again from the start, at the poller's next pass
    assert answer(world, slskd, job_id, "replace").status_code == 200
    waiting = job_of(world, job_id)
    assert (waiting["status"], waiting["checking"], waiting["replaces"]["state"]) == ("organizing", 1, "check")
    assert audio(world) == OLD
    poll(world, slskd)
    assert job_of(world, job_id)["status"] == "organized" and audio(world) == NEW[FIRST]


def test_a_copy_slskd_is_still_moving_in_is_only_polled_again(world, says):
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)
    last = downloads / FOLDERS[FIRST] / NAMES[2]
    whole = last.read_bytes()
    #? cut short and written this moment: slskd is still copying it in, and nothing is judged of it
    last.write_bytes(whole[:-700])

    poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["error"], job["checking"]) == ("downloading", None, 0)
    assert says.checked == [] and audio(world) == OLD and rows(store, "copy_refused") == []
    #? it has landed by the next poll
    last.write_bytes(whole)
    os.utime(last, (time.time() - 600, time.time() - 600))
    poll(world, slskd)
    assert job_of(world, job_id)["status"] == "organized" and audio(world) == NEW[FIRST]


def test_a_server_that_stopped_filing_while_it_came_pauses_it_and_says_so(world, says, monkeypatch):
    """SLSKD_DOWNLOAD_PATH or LIBRARY_PATH unset in the settings while the copy was coming: an ordinary download
    ends `complete` there; this one would wait with no answer open, for ever."""
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)

    with monkeypatch.context() as patch:
        patch.setattr(Config, "LIBRARY_PATH", None)
        poll(world, slskd)

        job = job_of(world, job_id)
        assert (job["status"], job["replaces"]["state"]) == ("complete", "paused")
        assert job["error"] == ("This copy is downloaded, but it couldn't be put in place yet: this server isn't adding "
                                "downloads to the library just now.")
        #? and "replace" says why not, to whoever runs deadwax, rather than waiting on a check that can't come
        cant = answer(world, slskd, job_id, "replace")
        assert (cant.status_code, cant.json()["detail"]) == (503, routes.CANT_REPLACE)
        assert "LIBRARY_PATH" in cant.json()["why"] and job_of(world, job_id)["status"] == "complete"
        #? a stop caught it being checked, and the server files nothing at the start after: paused, never `complete`
        #? with no state
        run(store.replacement(job_id, {**job["replaces"], "state": "check"}, "organizing", checking=True))
        assert run(check_again(store, slskd)) == 1
        assert job_of(world, job_id)["replaces"]["state"] == "paused" and says.checked == []

    #? filing again: "replace" checks it and puts it in place
    assert answer(world, slskd, job_id, "replace").status_code == 200
    poll(world, slskd)
    assert job_of(world, job_id)["status"] == "organized" and audio(world) == NEW[FIRST]


def test_a_check_that_raises_pauses_the_job_and_never_stops_the_poller(world, says, monkeypatch):
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)

    def broken(*args, **kwargs):
        raise OSError("the disk went away")

    monkeypatch.setattr(replace_copy, "plan_replace", broken)

    poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["replaces"]["state"]) == ("complete", "paused")
    assert job["error"] == "This copy is downloaded, but it couldn't be put in place yet: OSError: the disk went away."
    listed = row_of(world, slskd, job_id)["replaces"]
    assert listed["words"] == ("This copy is downloaded, but it couldn't be put in place yet. Something went wrong that "
                               "deadwax didn't expect.")
    assert listed["detail"] == "OSError: the disk went away"


def test_a_song_of_the_copy_is_checked_once_and_kept_by_its_audio_as_any_check_is(world, monkeypatch):
    """The real check_file: a row kept under the audio's key - wherever that audio was checked - is its verdict,
    and nothing is measured again. Two of the copy's songs were seen before and looked lossy."""
    downloads, music, store = world
    audio_check_kept.forget()
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)
    measuring = []
    monkeypatch.setattr(audio_check_kept, "_measure", lambda path, stop: measuring.append(Path(path).name) or measured(slope=1.0))
    for key in NEW[FIRST][:2]:
        run(audio_check_kept.keep(store, audio_check.row_of(key, measured(cut=16000))))

    poll(world, slskd)

    assert measuring == [NAMES[2]], "the two kept were read from memory"
    assert [(row["username"], row["why"]) for row in rows(store, "copy_refused")] == [(FIRST, "lossy")]
    #? and the third song's measurement is kept under its own audio's key
    assert NEW[FIRST][2] in run(audio_check_kept.verdicts(store))
    assert job_of(world, job_id)["username"] == SECOND and audio(world) == OLD
    audio_check_kept.forget()


def test_songs_the_old_copy_lacked_are_added_and_checked_too(world, says, after):
    downloads, music, store = world
    job_id = ask(world, songs=(1, 2))
    slskd = Slskd()
    arrives(world, slskd, FIRST)

    poll(world, slskd)

    job = job_of(world, job_id)
    assert job["replaces"]["said"] == f"Replaced 2 songs with the copy from {FIRST}, and added 1 song your copy lacked."
    assert audio(world) == NEW[FIRST] and says.checked == NAMES
    assert after["levels"] == [[str(music / PATH / name) for name in NAMES]]


def test_a_gap_that_looks_lossy_holds_the_copy(world, says):
    downloads, music, store = world
    job_id = ask(world, songs=(1, 2))
    says.update({NEW[FIRST][2]: LOSSY})
    slskd = Slskd()
    arrives(world, slskd, FIRST)

    poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["replaces"]["state"], job["replaces"]["why"]) == ("complete", "held", "findings")
    assert not (music / PATH / NAMES[2]).exists()


# ================================================================ three an ask

def refused_three_times(world, says, slskd, job_id):
    """Each of the three sources' copies looks lossy, one after another."""
    for peer in (FIRST, SECOND, THIRD):
        says.update({key: LOSSY for key in NEW[peer]})
        arrives(world, slskd, peer)
        poll(world, slskd)


def test_three_copies_refused_and_it_stops_and_says_so(world, says):
    downloads, music, store = world
    job_id = ask(world, alternatives=(SECOND, THIRD, "fourth"))
    slskd = Slskd()

    refused_three_times(world, says, slskd, job_id)

    job = job_of(world, job_id)
    assert slskd.asked == [SECOND, THIRD], "the fourth source was never asked"
    assert (job["status"], job["username"], job["replaces"]["tries"]) == ("failed", THIRD, 3)
    assert job["error"].startswith(f"The copy from {THIRD} looks lossy (") and job["error"].endswith(
        "). Three copies were tried and none could replace yours. Your album is unchanged.")
    assert job["notice"]["text"] == job["error"] and "moving" not in job["notice"]
    assert [row["username"] for row in rows(store, "copy_refused")] == [FIRST, SECOND, THIRD]
    assert audio(world) == OLD and len(rows(store, "refused_files")) == 9
    #? its transfers leave slskd's list, as a cancelled download's do
    assert {peer for peer, _ in slskd.removed} >= {THIRD}
    #? and a second poll asks nobody
    poll(world, slskd)
    assert slskd.asked == [SECOND, THIRD]
    listed = row_of(world, slskd, job_id)["replaces"]
    assert (listed["state"], listed["answers"], listed["sources_left"], listed["words"]) == ("failed", ["another"], 1, job["error"])


def test_a_damaged_copy_counts_toward_the_three_and_a_source_that_declines_does_not(world, says):
    downloads, music, store = world
    job_id = ask(world, alternatives=("decliner", SECOND, THIRD, "fourth"))
    slskd = Slskd(declines={"decliner"})
    arrives(world, slskd, FIRST, damaged={1: stale(song(11))})
    poll(world, slskd)
    assert slskd.asked == ["decliner", SECOND] and job_of(world, job_id)["replaces"]["tries"] == 1

    for peer in (SECOND, THIRD):
        says.update({key: LOSSY for key in NEW[peer]})
        arrives(world, slskd, peer)
        poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["replaces"]["tries"]) == ("failed", 3) and replace_copy.THREE_TRIED in job["error"]
    assert slskd.asked == ["decliner", SECOND, THIRD]


def test_try_another_source_starts_a_new_three(world, says):
    downloads, music, store = world
    job_id = ask(world, alternatives=(SECOND, THIRD, "fourth"))
    slskd = Slskd()
    refused_three_times(world, says, slskd, job_id)

    assert answer(world, slskd, job_id, "another").status_code == 200
    waiting = job_of(world, job_id)
    assert (waiting["status"], waiting["replaces"]["tries"], waiting["notice"]["moving"]) == ("failed", 0, True)
    assert slskd.asked == [SECOND, THIRD], "the move is the poller's next pass"
    poll(world, slskd)

    job = job_of(world, job_id)
    assert slskd.asked == [SECOND, THIRD, "fourth"] and (job["status"], job["username"]) == ("queued", "fourth")
    assert job["notice"]["text"].startswith(f"The copy from {THIRD} looks lossy (") and job["notice"]["to"] == "fourth"
    #? the fourth's is refused too: the first of a new three, not a fourth
    says.update({key: LOSSY for key in audio_of(4)})
    lay_down(downloads, "fourth", seed=4)
    slskd.done["fourth"] = files_of("fourth")
    poll(world, slskd)
    ended = job_of(world, job_id)
    assert ended["replaces"]["tries"] == 1 and replace_copy.THREE_TRIED not in ended["error"]
    assert ended["error"] == ended["notice"]["text"] and ended["error"].endswith("and there is no other source.")


# ================================================================ the answers

def held(world, says, slskd, **job):
    """A copy held for its listener: one borderline song."""
    job_id = ask(world, **job)
    says.update({NEW[FIRST][1]: BORDERLINE})
    arrives(world, slskd, FIRST)
    poll(world, slskd)
    assert job_of(world, job_id)["replaces"]["state"] == "held"
    return job_id


def test_replace_anyway_replaces_at_the_pollers_next_pass(world, says, after):
    downloads, music, store = world
    slskd = Slskd()
    job_id = held(world, says, slskd)
    assert row_of(world, slskd, job_id)["replaces"]["answers"] == ["replace", "another", "keep"]

    took = answer(world, slskd, job_id, "replace")

    assert (took.status_code, took.json()) == (200, {"status": "ok", "answer": "replace"})
    waiting = job_of(world, job_id)
    assert (waiting["status"], waiting["error"], waiting["checking"], waiting["replaces"]["state"]) == \
        ("organizing", None, 0, "replace")
    assert audio(world) == OLD, "only recorded: nothing is written by the request"
    assert row_of(world, slskd, job_id)["replaces"]["state"] == "replacing"
    says.checked.clear()
    poll(world, slskd)

    job = job_of(world, job_id)
    assert job["status"] == "organized" and audio(world) == NEW[FIRST]
    assert says.checked == [], "replaced as it was checked: not checked again"
    assert job["replaces"]["said"] == f"Replaced 3 songs with the copy from {FIRST}."
    assert len(after["levels"]) == 1 and rows(store, "copy_refused") == []


def test_try_another_source_gives_up_the_copy_in_hand_and_moves_on(world, says):
    downloads, music, store = world
    slskd = Slskd()
    job_id = held(world, says, slskd)
    copy = {p.name: p.read_bytes() for p in (downloads / FOLDERS[FIRST]).iterdir()}

    assert answer(world, slskd, job_id, "another").status_code == 200

    waiting = job_of(world, job_id)
    assert (waiting["status"], waiting["error"]) == ("failed", f"You passed on the copy from {FIRST}.")
    assert waiting["notice"]["moving"] is True and waiting["replaces"]["tries"] == 0
    assert "new" not in waiting["replaces"] and "state" not in waiting["replaces"]
    assert [(row["username"], row["why"]) for row in rows(store, "copy_refused")] == [(FIRST, "kept")]
    assert sorted(Path(row["path"]).name for row in rows(store, "refused_files")) == NAMES
    assert slskd.asked == [] and row_of(world, slskd, job_id)["replaces"]["state"] == "moving"
    poll(world, slskd)

    job = job_of(world, job_id)
    assert slskd.asked == [SECOND] and (job["status"], job["username"]) == ("queued", SECOND)
    assert job["notice"]["text"].startswith(f"You passed on the copy from {FIRST}. Now coming from {SECOND}")
    #? the copy passed on stays where slskd put it, and the next one - written beside it - is the one checked
    assert {p.name: p.read_bytes() for p in (downloads / FOLDERS[FIRST]).iterdir()} == copy
    arrives(world, slskd, SECOND)
    poll(world, slskd)
    assert job_of(world, job_id)["status"] == "organized" and audio(world) == NEW[SECOND]


def test_another_is_not_open_with_no_source_left_so_the_copy_in_hand_is_never_given_up_for_nothing(world, says):
    downloads, music, store = world
    slskd = Slskd()
    job_id = held(world, says, slskd, alternatives=())

    assert row_of(world, slskd, job_id)["replaces"]["answers"] == ["replace", "keep"]
    refused = answer(world, slskd, job_id, "another")

    assert (refused.status_code, refused.json()["detail"]) == (409, routes.NOT_OPEN)
    assert job_of(world, job_id)["replaces"]["state"] == "held" and rows(store, "copy_refused") == []


def test_keep_what_i_have_ends_it_and_the_download_is_never_filed(world, says):
    downloads, music, store = world
    slskd = Slskd()
    job_id = held(world, says, slskd)
    copy = {p.name: p.read_bytes() for p in (downloads / FOLDERS[FIRST]).iterdir()}

    assert answer(world, slskd, job_id, "keep").status_code == 200

    job = job_of(world, job_id)
    assert (job["status"], job["error"], job["notice"]) == ("complete", "You kept the copy you have.", None)
    assert job["replaces"]["state"] == "kept" and "new" not in job["replaces"]
    assert [(row["username"], row["why"]) for row in rows(store, "copy_refused")] == [(FIRST, "kept")]
    assert job["tried"][0]["refused"] == "kept"
    #? left where slskd put it - out of slskd's list, and passed over by every later filing
    assert {p.name: p.read_bytes() for p in (downloads / FOLDERS[FIRST]).iterdir()} == copy
    assert sorted(Path(row["path"]).name for row in rows(store, "refused_files")) == NAMES
    assert len(slskd.removed) == 3 and slskd.asked == [] and audio(world) == OLD
    listed = row_of(world, slskd, job_id)["replaces"]
    assert (listed["state"], listed["answers"], listed["words"]) == ("kept", [], "You kept the copy you have.")
    #? a poll leaves it be, and an ordinary Get of the same folder files none of it
    poll(world, slskd)
    plan = poller.plan_organization({"id": 99, "username": FIRST, "directory": f"share\\{FOLDERS[FIRST]}",
                                     "files": files_of(FIRST), "release": RELEASE}, str(downloads), str(music),
                                    True, run(store.refused_files()))
    assert plan["operations"] == []


@pytest.mark.parametrize("said", ["replace", "another", "keep", "finish"])
def test_an_answer_that_isnt_open_is_refused_and_changes_nothing(world, says, said):
    downloads, music, store = world
    slskd = Slskd()
    job_id = ask(world)
    before = job_of(world, job_id)

    #? still coming: nothing to answer yet
    refused = answer(world, slskd, job_id, said)

    assert (refused.status_code, refused.json()["detail"]) == (409, routes.NOT_OPEN)
    assert job_of(world, job_id) == before and slskd.asked == []


def test_only_a_download_that_replaces_a_copy_is_answered(world):
    downloads, music, store = world
    slskd = Slskd()
    ordinary = run(store.create_job(FIRST, f"share\\{FOLDERS[FIRST]}", files_of(FIRST), RELEASE))

    refused = answer(world, slskd, ordinary, "keep")
    assert (refused.status_code, refused.json()["detail"]) == (409, routes.NOT_REPLACING)
    assert answer(world, slskd, 999, "keep").status_code == 404
    assert app_of(store, slskd).post(f"{JOBS}/{ordinary}/replacement", json={"answer": "undo"}).status_code == 422


# ================================================================ an answer names the copy it was pressed on

def test_replace_anyway_asked_over_one_peers_copy_is_never_taken_for_the_next_peers(world, says):
    """The question is up over the first peer's held copy; elsewhere "Try another source" is answered, and the
    second peer's copy arrives and is held too. The row reads the same - held, the same three answers - and the
    old question's yes must not replace the album with a copy its asker never saw."""
    downloads, music, store = world
    slskd = Slskd()
    job_id = held(world, says, slskd)
    seen = row_of(world, slskd, job_id)
    assert (seen["replaces"]["state"], seen["username"]) == ("held", FIRST)
    assert answer(world, slskd, job_id, "another").status_code == 200
    poll(world, slskd)
    says.update({NEW[SECOND][0]: BORDERLINE})
    arrives(world, slskd, SECOND)
    poll(world, slskd)
    now = row_of(world, slskd, job_id)
    assert (now["replaces"]["state"], now["username"]) == ("held", SECOND)
    assert now["replaces"]["answers"] == seen["replaces"]["answers"] == ["replace", "another", "keep"]
    before = job_of(world, job_id)

    refused = answer(world, slskd, job_id, "replace", state=seen["replaces"]["state"], peer=seen["username"])

    assert (refused.status_code, refused.json()["detail"]) == (409, routes.CHANGED_SINCE)
    assert refused.json()["detail"] == "This download has changed since you looked. Look again, then answer."
    assert job_of(world, job_id) == before, "nothing recorded"
    poll(world, slskd)
    assert job_of(world, job_id)["replaces"]["state"] == "held" and audio(world) == OLD
    #? looked at again - the row as it is now - the same answer is taken
    assert answer(world, slskd, job_id, "replace", state="held", peer=SECOND).status_code == 200
    poll(world, slskd)
    assert job_of(world, job_id)["status"] == "organized" and audio(world) == NEW[SECOND]


def test_try_again_pressed_on_a_paused_row_never_replaces_a_copy_held_since(world, says, monkeypatch):
    """A paused copy's "Try again" is `replace`, and so is a held copy's "Replace anyway" - which asks first. The
    paused row is drawn; someone else presses Try again, the check runs and HOLDS the copy; the old row's button
    must not replace the album with a doubtful copy that nobody was asked about."""
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)
    with monkeypatch.context() as patch:
        patch.setattr(replace_copy.shutil, "disk_usage", lambda folder: type("Usage", (), {"free": 10})())
        poll(world, slskd)
    seen = row_of(world, slskd, job_id)
    assert (seen["replaces"]["state"], seen["username"], seen["replaces"]["answers"]) == \
        ("paused", FIRST, ["replace", "another", "keep"])
    #? somebody else's Try again: checked at the next pass, and this time a song of it is doubtful
    assert answer(world, slskd, job_id, "replace").status_code == 200
    says.update({NEW[FIRST][1]: BORDERLINE})
    poll(world, slskd)
    now = row_of(world, slskd, job_id)
    assert (now["replaces"]["state"], now["username"]) == ("held", FIRST)
    assert "replace" in now["replaces"]["answers"], "the very answer the old row sends is open for a held copy too"
    before = job_of(world, job_id)

    refused = answer(world, slskd, job_id, "replace", state="paused", peer=FIRST)

    assert (refused.status_code, refused.json()["detail"]) == (409, routes.CHANGED_SINCE)
    assert job_of(world, job_id) == before
    poll(world, slskd)
    after = job_of(world, job_id)
    assert (after["status"], after["replaces"]["state"]) == ("complete", "held"), "NOT replaced, and still held"
    assert audio(world) == OLD


@pytest.mark.parametrize("seen, taken", [
    ({}, True),
    ({"state": None, "peer": None}, True),
    ({"state": "held", "peer": FIRST}, True),
    ({"state": "held"}, True),
    ({"peer": FIRST}, True),
    ({"state": "paused"}, False),
    ({"peer": SECOND}, False),
    ({"state": "held", "peer": SECOND}, False),
    ({"state": "paused", "peer": FIRST}, False),
    ({"state": ""}, False),
    ({"peer": ""}, False),
])
def test_an_answer_is_taken_only_for_the_row_it_was_pressed_on_and_as_ever_when_it_names_none(world, says, seen, taken):
    downloads, music, store = world
    slskd = Slskd()
    job_id = held(world, says, slskd)
    before = job_of(world, job_id)

    answered = answer(world, slskd, job_id, "keep", **seen)

    if taken:
        assert answered.status_code == 200 and job_of(world, job_id)["replaces"]["state"] == "kept"
    else:
        assert (answered.status_code, answered.json()["detail"]) == (409, routes.CHANGED_SINCE)
        assert job_of(world, job_id) == before and rows(store, "copy_refused") == []


def test_a_row_that_changed_is_said_before_whether_the_answer_is_open(world, says):
    """`another` isn't open with no source left (NOT_OPEN) - but pressed on a row that has changed, the reason
    nothing happened is that it changed. And a download that replaces nothing is said first of all."""
    downloads, music, store = world
    slskd = Slskd()
    job_id = held(world, says, slskd, alternatives=())

    changed = answer(world, slskd, job_id, "another", state="paused", peer=FIRST)
    assert (changed.status_code, changed.json()["detail"]) == (409, routes.CHANGED_SINCE)
    as_it_is = answer(world, slskd, job_id, "another", state="held", peer=FIRST)
    assert (as_it_is.status_code, as_it_is.json()["detail"]) == (409, routes.NOT_OPEN)
    ordinary = run(store.create_job(SECOND, f"share\\{FOLDERS[SECOND]}", files_of(SECOND), RELEASE))
    nothing = answer(world, slskd, ordinary, "keep", state="held", peer=FIRST)
    assert (nothing.status_code, nothing.json()["detail"]) == (409, routes.NOT_REPLACING)
    assert job_of(world, job_id)["replaces"]["state"] == "held"


# ================================================================ a stop, and the start after it

def test_a_stop_while_the_copy_was_being_checked_is_checked_again_at_the_start(world, says, monkeypatch):
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)

    async def killed(store, path, again=False, stop=None):
        raise Killed()

    with monkeypatch.context() as patch:
        patch.setattr(audio_check_kept, "check_file", killed)
        with pytest.raises(Killed):
            poll(world, slskd)
    caught = job_of(world, job_id)
    assert (caught["status"], caught["checking"]) == ("organizing", 1) and audio(world) == OLD

    #? the start: never settled as a stop mid-replace, and checked again
    assert run(settle_interrupted_filing(store)) == 0
    assert job_of(world, job_id)["status"] == "organizing"
    assert run(check_again(store, slskd)) == 1

    assert job_of(world, job_id)["status"] == "organized" and audio(world) == NEW[FIRST]


def test_a_stop_part_way_through_the_replace_is_settled_in_words_and_never_run_again_unattended(world, says, monkeypatch):
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)
    real, calls = replace_copy._swap, []

    def stopping(*args):
        calls.append(args)
        if len(calls) == 2:
            raise Killed()
        return real(*args)

    monkeypatch.setattr(replace_copy, "_swap", stopping)
    with pytest.raises(Killed):
        poll(world, slskd)
    part = [NEW[FIRST][0], OLD[1], OLD[2]]
    caught = job_of(world, job_id)
    assert (caught["status"], caught["checking"], caught["replaces"]["state"]) == ("organizing", 0, "replace")
    assert audio(world) == part and list(caught["replaces"]["new"].values()) == NEW[FIRST]
    monkeypatch.setattr(replace_copy, "_swap", real)

    #? the start: settled, in words - and neither the start nor any poll after it goes on by itself
    assert run(settle_interrupted_filing(store)) == 1
    assert run(check_again(store, slskd)) == 0
    poll(world, slskd)
    job = job_of(world, job_id)
    assert (job["status"], job["error"], job["replaces"]["state"]) == ("complete", replace_copy.STOPPED_REPLACING, "stopped")
    assert audio(world) == part
    assert row_of(world, slskd, job_id)["replaces"]["answers"] == ["finish"]
    for other in ("replace", "another", "keep"):
        assert answer(world, slskd, job_id, other).status_code == 409

    #? "finish": the plan made again, song by song, at the poller's next pass
    assert answer(world, slskd, job_id, "finish").status_code == 200
    assert audio(world) == part
    poll(world, slskd)
    done = job_of(world, job_id)
    assert done["status"] == "organized" and audio(world) == NEW[FIRST]
    assert done["replaces"]["said"] == f"Replaced 3 songs with the copy from {FIRST}."
    assert not (downloads / FOLDERS[FIRST]).exists()


@pytest.mark.parametrize("state, checking, settled, checked_again", [("replace", 0, 1, 0), ("check", 1, 0, 1)])
def test_an_answer_recorded_and_then_a_stop_is_settled_by_what_it_was(world, says, state, checking, settled, checked_again):
    """`replace` or `finish` recorded, and deadwax stopped before the poller's next pass: one that was to replace
    waits for "finish" - nothing replaces unattended after a start - and one that was to be checked is checked."""
    downloads, music, store = world
    slskd = Slskd()
    job_id = held(world, says, slskd)
    replaces = job_of(world, job_id)["replaces"]
    if state == "check":
        replaces = {key: value for key, value in replaces.items() if key != "new"}
    run(store.replacement(job_id, {**replaces, "state": state}, "organizing", checking=bool(checking)))

    assert run(settle_interrupted_filing(store)) == settled
    if settled:
        job = job_of(world, job_id)
        assert (job["status"], job["error"], job["replaces"]["state"]) == ("complete", replace_copy.STOPPED_REPLACING, "stopped")
        assert audio(world) == OLD
    assert run(check_again(store, slskd)) == checked_again
    if checked_again:
        #? checked again, and held again: the song is borderline still
        assert job_of(world, job_id)["replaces"]["state"] == "held" and audio(world) == OLD


def test_a_replace_that_fails_part_way_says_how_far_it_got_and_finish_goes_on(world, says, monkeypatch):
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)
    real, calls = replace_copy._swap, []

    def failing(*args):
        calls.append(args)
        if len(calls) == 2:
            raise OSError("the disk is read-only")
        return real(*args)

    monkeypatch.setattr(replace_copy, "_swap", failing)

    poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["replaces"]["state"]) == ("complete", "stopped")
    assert job["error"] == ("The replace didn't finish: stopped after 1 of 3 songs (OSError: the disk is read-only) - "
                            "each song is there once, old or new.")
    assert audio(world) == [NEW[FIRST][0], OLD[1], OLD[2]]
    monkeypatch.setattr(replace_copy, "_swap", real)
    assert answer(world, slskd, job_id, "finish").status_code == 200
    poll(world, slskd)
    assert job_of(world, job_id)["status"] == "organized" and audio(world) == NEW[FIRST]


# ================================================================ the retries, the join, Find, the list

def test_both_retries_waive_the_held_copy_for_a_job_that_replaces_it_and_for_no_other(world):
    downloads, music, store = world
    job_id = ask(world)
    run(store_index.index_folder(store, str(music), PATH))
    ordinary = run(store.create_job(FIRST, f"share\\{FOLDERS[FIRST]}", files_of(FIRST), RELEASE, [alternative(SECOND)]))
    for each in (job_id, ordinary):
        run(store.update_status(each, "failed", "the peer refused to send it"))
    slskd = Slskd()

    #? an ordinary download of a release the library holds is refused by both, exactly as before
    job = job_of(world, ordinary)
    assert run(retry_next_peer(slskd, store, job))["problem"] == f"already in your library: {PATH}"
    assert run(retry_same_peer(slskd, store, job))["problem"] == f"already in your library: {PATH}"
    assert slskd.asked == []

    again = run(retry_same_peer(slskd, store, job_of(world, job_id)))
    assert (again["retried"], again["problem"]) == (True, None) and slskd.asked == [FIRST]
    run(store.update_status(job_id, "failed", "the peer refused to send it"))
    moved = run(retry_next_peer(slskd, store, job_of(world, job_id)))
    assert (moved["moved"], moved["username"], moved["problem"]) == (True, SECOND, None)
    #? and one already under way still stops the other's retry
    assert run(retry_next_peer(slskd, store, job_of(world, ordinary)))["problem"] == f"already downloading from {SECOND}"


def test_nobody_joins_a_replace_and_nothing_offers_one(world):
    downloads, music, store = world
    job_id = ask(world)
    run(store_index.index_folder(store, str(music), PATH))
    slskd = Slskd()
    client = app_of(store, slskd)

    joined = client.post(f"{JOBS}/{job_id}/join")
    assert (joined.status_code, joined.json()["detail"]) == (409, routes.NOT_JOINED)
    #? to an ordinary Find or store_state the album is simply held; a Find for another copy stops at it
    find = {**RELEASE, "tracks": RELEASE["tracks"]}
    state = client.post("/deadwax/download/store_state", json=find).json()
    assert state["downloading"] is None and state["downloading_part"] is None and state["held"]["complete"] is True
    stopped = client.post(FIND, json={**find, "replaces": PATH}).json()
    assert stopped["downloading"]["job_id"] == job_id and stopped["candidates"] == []
    assert run(store_index.in_flight(store, RELEASE["release_mbid"], release=RELEASE)) is None
    assert run(store_index.in_flight(store, RELEASE["release_mbid"], release=RELEASE, replacing=True))["id"] == job_id


def test_clear_finished_never_takes_a_replace_that_waits_for_an_answer(world, says):
    downloads, music, store = world
    slskd = Slskd()
    job_id = held(world, says, slskd)
    client = app_of(store, slskd)

    assert client.post(f"{JOBS}/clear").json()["removed"] == 0
    assert job_of(world, job_id)["replaces"]["state"] == "held"
    #? answered, it is a finished download like any other
    assert answer(world, slskd, job_id, "keep").status_code == 200
    assert client.post(f"{JOBS}/clear").json()["removed"] == 1 and job_of(world, job_id) is None
    #? and what was remembered of its peer outlives the row
    assert [(row["username"], row["why"]) for row in rows(store, "copy_refused")] == [(FIRST, "kept")]


def test_the_list_says_where_a_replace_stands_and_an_ordinary_row_is_as_it_was(world, says):
    downloads, music, store = world
    slskd = Slskd()
    job_id = ask(world)
    ordinary = run(store.create_job("zed", "share\\Other", [{"filename": "share\\Other\\01.flac", "size": 1}],
                                    {**RELEASE, "release_mbid": "another"}))

    assert "replaces" not in row_of(world, slskd, ordinary)
    coming = row_of(world, slskd, job_id)
    #? (logins are off here: the one user is the admin, so `detail` is there - tests/test_logins.py has it kept
    #? from everyone else)
    assert coming["replaces"] == {"path": PATH, "state": "coming", "why": None, "evidence": None, "words": None,
                                  "detail": None, "answers": [], "sources_left": 2}
    says.update({NEW[FIRST][1]: BORDERLINE})
    arrives(world, slskd, FIRST)
    poll(world, slskd)

    listed = row_of(world, slskd, job_id)
    assert listed["status"] == "complete" and listed["outcome"] is None
    waits = listed["replaces"]
    assert (waits["state"], waits["why"], waits["answers"], waits["sources_left"]) == \
        ("held", "borderline", ["replace", "another", "keep"], 2)
    assert waits["words"] == listed["error"] and waits["words"].startswith("This copy is waiting for you: ")
    assert (waits["evidence"]["flacs"], waits["evidence"]["borderline"], waits["evidence"]["suspect"]) == (3, 1, 0)
    #? the two snapshots and the copy's files stay on the server - and are never read for a list polled twice a second
    assert set(waits) == {"path", "state", "why", "evidence", "words", "detail", "answers", "sources_left"}
    polled = next(job for job in run(store.list_jobs()) if job["id"] == job_id)["replaces"]
    assert set(polled) == {"path", "tries", "left_out", "state", "why", "evidence", "said"}


@pytest.mark.parametrize("job, state", [
    ({"status": "queued"}, "coming"), ({"status": "downloading"}, "coming"), ({"status": "cancelled"}, "cancelled"),
    ({"status": "organizing", "checking": 1}, "checking"), ({"status": "organizing", "checking": 0}, "replacing"),
    ({"status": "complete"}, "checking"), ({"status": "organized"}, "replaced"),
    ({"status": "failed", "notice": {"moving": True}}, "moving"), ({"status": "failed", "notice": {"text": "x"}}, "failed"),
    ({"status": "complete", "replaces": {"state": "held"}}, "held"),
    ({"status": "complete", "replaces": {"state": "paused"}}, "paused"),
    ({"status": "complete", "replaces": {"state": "stopped"}}, "stopped"),
    ({"status": "complete", "replaces": {"state": "kept"}}, "kept"),
    ({"status": "complete", "replaces": {"state": "ended"}}, "ended"),
    #? a state left over from an answer never outlives the status it was written with
    ({"status": "queued", "replaces": {"state": "held"}}, "coming"),
    ({"status": "failed", "replaces": {"state": "held"}}, "failed"),
])
def test_where_a_replace_stands_is_read_from_its_status_and_what_it_waits_for(job, state):
    assert replace_copy.row_state(job) == state


@pytest.mark.parametrize("state, left, open_", [
    ("held", 2, ["replace", "another", "keep"]), ("held", 0, ["replace", "keep"]),
    ("paused", 1, ["replace", "another", "keep"]), ("stopped", 3, ["finish"]),
    ("kept", 3, []), ("ended", 3, []),
])
def test_which_answers_are_open(state, left, open_):
    assert replace_copy.answers({"status": "complete", "replaces": {"state": state}}, left) == open_


def test_no_answer_is_open_while_it_is_coming_being_checked_replaced_or_moving():
    for job in ({"status": "queued"}, {"status": "organizing", "checking": 1}, {"status": "organizing"},
                {"status": "organized"}, {"status": "failed", "notice": {"moving": True}}):
        assert replace_copy.answers(job, 5) == []
    for status in ("failed", "cancelled"):
        assert replace_copy.answers({"status": status}, 1) == ["another"]
        assert replace_copy.answers({"status": status}, 0) == []


def test_a_copy_that_failed_to_arrive_can_be_moved_on_by_another(world, says):
    downloads, music, store = world
    slskd = Slskd()
    job_id = ask(world)
    run(store.update_status(job_id, "failed", "the peer refused to send it"))

    assert answer(world, slskd, job_id, "another").status_code == 200
    poll(world, slskd)

    job = job_of(world, job_id)
    assert slskd.asked == [SECOND] and (job["status"], job["username"]) == ("queued", SECOND)
    assert job["notice"]["text"].startswith(f"The copy from {FIRST} didn't arrive. Now coming from {SECOND}")
    #? nobody's copy was refused: it never came
    assert rows(store, "copy_refused") == [] and "refused" not in job["tried"][0]


# ================================================================ the words

def test_every_sentence_a_row_can_show_is_a_listeners(world):
    """No setting, path, address or exception's name in any sentence of deadwax's own: the plan's words follow
    a lead and a colon, and are what they are."""
    sentences = [replace_copy.THREE_TRIED, replace_copy.WAITING, replace_copy.KEPT_WORDS, replace_copy.NOTHING_REPLACED,
                 replace_copy.NOT_YET, replace_copy.NOT_FINISHED, replace_copy.STOPPED_REPLACING,
                 replace_copy.REPLACED_WORDS, replace_copy.ADDED_WORDS, replace_copy.PASSED_ON, replace_copy.DIDNT_ARRIVE,
                 routes.NOT_JOINED, routes.NOT_REPLACING, routes.NOT_OPEN, routes.CANT_REPLACE,
                 *replace_copy.COPY_WORDS.values(), *replace_copy.HELD_WHY.values()]
    for sentence in sentences:
        assert not any(word in sentence for word in ("slskd", "SLSKD", "_PATH", "/", "Error", "http")), sentence
    #? every refusal's code has its words, in Sources and on the row
    assert set(replace_copy.COPY_WORDS) | {"kept", "replaced"} == set(replace_copy.WHY_WORDS)
    assert replace_copy.WHY_WORDS["replaced"] == "You replaced their copy"
    assert replace_copy.copy_said("bob", "same") == "The copy from bob is the same copy you have"
    assert replace_copy.copy_said("bob", "lossy", "Every song stops. Dead.") == "The copy from bob looks lossy (Every song stops. Dead)"
    assert replace_copy.copy_said("bob", "kept") == "You passed on the copy from bob"


# ================================================================ C's review

class Meanwhile(Slskd):
    """slskd as the damaged downloads' tests have it, with something that happens between the pass reading its jobs
    and a job's turn: `meanwhile` runs once, inside the pass's one ask of slskd. `state` and `percent` are what it
    says of every transfer."""

    def __init__(self, meanwhile, state="Completed, Succeeded", percent=100.0, **more):
        super().__init__(**more)
        self.meanwhile, self.state, self.percent = meanwhile, state, percent

    async def get_downloads(self, usernames=()):
        usernames = list(usernames)
        if self.meanwhile is not None:
            happens, self.meanwhile = self.meanwhile, None
            await happens()
        listed = await super().get_downloads(usernames)
        for peer in listed:
            for file in peer["directories"][0]["files"]:
                file.update(state=self.state, percentComplete=self.percent)
        return listed


def everything_in(folder: Path) -> dict:
    return {str(p.relative_to(folder)): p.read_bytes() for p in sorted(folder.rglob("*")) if p.is_file()}


@pytest.mark.parametrize("replacing", [True, False])
def test_a_cancel_that_lands_during_a_pass_is_never_overwritten_and_nothing_is_checked_replaced_or_filed(
        world, says, replacing):
    """(M1) The pass reads its jobs once and can spend minutes on one of them. A download cancelled before its own
    turn stays cancelled: its album isn't replaced - and an ordinary download isn't filed, which it was before."""
    downloads, music, store = world
    if replacing:
        job_id = ask(world)
    else:
        job_id = run(store.create_job(FIRST, f"share\\{FOLDERS[FIRST]}", files_of(FIRST), RELEASE))
    lay_down(downloads, FIRST, seed=SEED[FIRST])

    async def cancelled():
        await store.update_status(job_id, "cancelled")

    slskd = Meanwhile(cancelled, done={FIRST: files_of(FIRST)})
    before = everything_in(music), everything_in(downloads)

    poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["error"], job["checking"]) == ("cancelled", None, 0)
    assert (everything_in(music), everything_in(downloads)) == before and says.checked == []
    assert rows(store, "copy_refused") == [] and rows(store, "album_source") == []
    #? and the next pass doesn't look at it at all
    poll(world, slskd)
    assert job_of(world, job_id)["status"] == "cancelled" and (everything_in(music), everything_in(downloads)) == before


def test_a_download_moved_to_another_source_during_a_pass_is_not_finished_by_the_old_sources_transfers(world, says):
    """(M1) Cancelled and sent to its next source before its turn: it is open again - from somebody else. What
    slskd said of the first source's transfers finishes nothing."""
    downloads, music, store = world
    job_id = ask(world)
    lay_down(downloads, FIRST, seed=SEED[FIRST])

    async def moved():
        await store.update_status(job_id, "cancelled")
        assert (await retry_next_peer(slskd, store, await store.get_job(job_id)))["moved"] is True

    slskd = Meanwhile(moved, done={FIRST: files_of(FIRST)})

    poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["username"]) == ("queued", SECOND) and says.checked == [] and audio(world) == OLD
    #? the second source's copy, once it is there, is the one checked
    arrives(world, slskd, SECOND)
    poll(world, slskd)
    assert job_of(world, job_id)["status"] == "organized" and audio(world) == NEW[SECOND]


def test_a_cancel_during_a_pass_is_not_overwritten_as_failed_nor_started_again_by_auto_retry(world, monkeypatch):
    downloads, music, store = world
    monkeypatch.setattr(Config, "AUTO_RETRY_PEER", "on")
    job_id = run(store.create_job(FIRST, f"share\\{FOLDERS[FIRST]}", files_of(FIRST), RELEASE, [alternative(SECOND)]))

    async def cancelled():
        await store.update_status(job_id, "cancelled")

    slskd = Meanwhile(cancelled, state="Completed, Rejected", done={FIRST: files_of(FIRST)})

    poll(world, slskd)

    assert job_of(world, job_id)["status"] == "cancelled" and slskd.asked == []
    #? where one that wasn't cancelled fails, and moves on by itself, as it always did
    other = run(store.create_job(THIRD, f"share\\{FOLDERS[THIRD]}", files_of(THIRD), {**RELEASE, "release_mbid": "another"},
                                 [alternative(SECOND)]))
    slskd.done[THIRD] = files_of(THIRD)
    poll(world, slskd)
    assert (job_of(world, other)["status"], job_of(world, other)["username"]) == ("queued", SECOND) and slskd.asked == [SECOND]


def test_a_cancel_during_a_pass_is_not_overwritten_as_downloading(world):
    downloads, music, store = world
    job_id = run(store.create_job(FIRST, f"share\\{FOLDERS[FIRST]}", files_of(FIRST), RELEASE))
    still = run(store.create_job(THIRD, f"share\\{FOLDERS[THIRD]}", files_of(THIRD), {**RELEASE, "release_mbid": "another"}))

    async def cancelled():
        await store.update_status(job_id, "cancelled")

    slskd = Meanwhile(cancelled, state="InProgress", percent=40.0, done={FIRST: files_of(FIRST), THIRD: files_of(THIRD)})

    poll(world, slskd)

    assert job_of(world, job_id)["status"] == "cancelled" and job_of(world, still)["status"] == "downloading"


def test_the_pollers_verdict_is_written_only_while_the_job_is_open_and_from_that_source(world):
    downloads, music, store = world
    job_id = run(store.create_job(FIRST, f"share\\{FOLDERS[FIRST]}", files_of(FIRST), RELEASE))

    assert run(store.settle_open(job_id, "downloading", username=FIRST)) is True
    assert run(store.settle_open(job_id, "complete", username=SECOND)) is False
    assert run(store.settle_open(job_id, "complete", username=FIRST)) is True
    for status in ("complete", "organizing", "organized", "failed", "cancelled"):
        run(store.update_status(job_id, status))
        assert run(store.settle_open(job_id, "failed", "the transfer failed", FIRST)) is False
        assert run(store.settle_open(job_id, "complete")) is False
        assert (job_of(world, job_id)["status"], job_of(world, job_id)["error"]) == (status, None)
    assert run(store.settle_open(999, "complete")) is False


def stopped_part_way(world, says, slskd, monkeypatch) -> int:
    """A replace a stop caught after its first song, settled at the start after: one song new, two old."""
    job_id = ask(world)
    arrives(world, slskd, FIRST)
    real, calls = replace_copy._swap, []

    def stopping(*args):
        calls.append(args)
        if len(calls) == 2:
            raise Killed()
        return real(*args)

    with monkeypatch.context() as patch:
        patch.setattr(replace_copy, "_swap", stopping)
        with pytest.raises(Killed):
            poll(world, slskd)
    assert run(settle_interrupted_filing(world[2])) == 1
    assert audio(world) == [NEW[FIRST][0], OLD[1], OLD[2]]
    return job_id


def test_finish_that_meets_a_server_refusal_stays_stopped_and_counts_the_new_songs(world, says, monkeypatch):
    """(M2) It was `paused` - replace, another, keep - and said "nothing was replaced"; "keep" then answered "You
    kept the copy you have" of an album one song new and two old."""
    downloads, music, store = world
    slskd = Slskd()
    job_id = stopped_part_way(world, says, slskd, monkeypatch)
    part = audio(world)

    with monkeypatch.context() as patch:
        patch.setattr(replace_copy.shutil, "disk_usage", lambda folder: type("Usage", (), {"free": 10})())
        assert answer(world, slskd, job_id, "finish").status_code == 200
        poll(world, slskd)

    job = job_of(world, job_id)
    assert (job["status"], job["replaces"]["state"], job["replaces"]["begun"]) == ("complete", "stopped", True)
    listed = row_of(world, slskd, job_id)["replaces"]
    assert listed["answers"] == ["finish"]
    assert listed["words"] == ("The replace didn't finish. 1 of this album's 3 songs is the new copy's and the rest are "
                               "as they were. There isn't enough room beside the album for the new songs. Finish "
                               "replacing to do the rest.")
    assert job["error"].startswith("The replace didn't finish. 1 of this album's 3 songs is the new copy's and the rest "
                                   "are as they were: the new songs need ")
    assert "othing was replaced" not in job["error"] + listed["words"]
    for other in ("keep", "another", "replace"):
        assert answer(world, slskd, job_id, other).status_code == 409
    assert audio(world) == part and rows(store, "copy_refused") == []

    #? room again: finish finishes
    assert answer(world, slskd, job_id, "finish").status_code == 200
    poll(world, slskd)
    assert job_of(world, job_id)["status"] == "organized" and audio(world) == NEW[FIRST]


def test_a_replace_stopped_before_its_first_song_stays_stopped_when_finish_meets_a_server_refusal(world, says, monkeypatch):
    """(M2, the ruling's "it came from `stopped`") Nothing is new yet, but it had begun: "finish" stays its only
    answer, and the count says so."""
    downloads, music, store = world
    slskd = Slskd()
    job_id = held(world, says, slskd)
    assert answer(world, slskd, job_id, "replace").status_code == 200
    #? deadwax stops before the poller's next pass, and starts again
    assert run(settle_interrupted_filing(store)) == 1
    assert job_of(world, job_id)["replaces"]["begun"] is True and audio(world) == OLD

    with monkeypatch.context() as patch:
        patch.setattr(replace_copy.shutil, "disk_usage", lambda folder: type("Usage", (), {"free": 10})())
        assert answer(world, slskd, job_id, "finish").status_code == 200
        poll(world, slskd)

    listed = row_of(world, slskd, job_id)["replaces"]
    assert (listed["state"], listed["answers"]) == ("stopped", ["finish"]) and audio(world) == OLD
    assert listed["words"] == ("The replace didn't finish. 0 of this album's 3 songs are the new copy's and the rest are "
                               "as they were. There isn't enough room beside the album for the new songs. Finish "
                               "replacing to do the rest.")
    assert answer(world, slskd, job_id, "finish").status_code == 200
    poll(world, slskd)
    assert job_of(world, job_id)["status"] == "organized" and audio(world) == NEW[FIRST]


def test_an_album_refusal_on_a_finish_counts_the_new_songs_and_never_says_nothing_was_replaced(world, says, monkeypatch):
    """(L1)"""
    downloads, music, store = world
    slskd = Slskd()
    job_id = stopped_part_way(world, says, slskd, monkeypatch)
    (music / PATH / NAMES[2]).write_bytes(song(42))

    assert answer(world, slskd, job_id, "finish").status_code == 200
    poll(world, slskd)

    job = job_of(world, job_id)
    listed = row_of(world, slskd, job_id)["replaces"]
    assert (job["status"], listed["state"], listed["answers"]) == ("complete", "ended", [])
    assert listed["words"] == ("1 of this album's 3 songs is the new copy's and the rest are as they were. The album "
                               "isn't as it was when the replace began, so it stops here.")
    assert job["error"] == (f"1 of this album's 3 songs is the new copy's and the rest are as they were: {NAMES[2]} has "
                            f"changed since you asked.")
    assert listed["detail"] == f"{NAMES[2]} has changed since you asked, so nothing was replaced"
    assert audio(world)[:2] == [NEW[FIRST][0], OLD[1]]
    #? nothing of the job's is left staged beside the songs
    assert sorted(p.name for p in (music / PATH).iterdir()) == sorted(NAMES)


@pytest.mark.parametrize("about, why, new, begun, state, said", [
    ("server", "room", 0, False, "paused", "This copy is downloaded, but it couldn't be put in place yet. There isn't "
                                           "enough room beside the album for the new songs."),
    ("server", "locked", 0, False, "paused", "This copy is downloaded, but it couldn't be put in place yet. deadwax "
                                             "can't move files out of the download folder."),
    ("server", "overlap", 0, False, "paused", "This copy is downloaded, but it couldn't be put in place yet. The "
                                              "download folder and the library overlap."),
    ("server", "moved", 0, False, "paused", "This copy is downloaded, but it couldn't be put in place yet. The copy's "
                                            "files aren't where they were when it was checked."),
    ("server", "filing", 0, False, "paused", "This copy is downloaded, but it couldn't be put in place yet. This server "
                                             "isn't adding downloads to the library just now."),
    ("server", None, 0, False, "paused", "This copy is downloaded, but it couldn't be put in place yet. Something went "
                                         "wrong that deadwax didn't expect."),
    #? (M2) songs already new, or a replace that had begun: stopped, whatever the server's reason
    ("server", "locked", 2, False, "stopped", "The replace didn't finish. 2 of this album's 3 songs are the new copy's "
                                              "and the rest are as they were. deadwax can't move files out of the "
                                              "download folder. Finish replacing to do the rest."),
    ("server", "room", 0, True, "stopped", "The replace didn't finish. 0 of this album's 3 songs are the new copy's and "
                                           "the rest are as they were. There isn't enough room beside the album for "
                                           "the new songs. Finish replacing to do the rest."),
    ("album", None, 0, False, "ended", "Nothing was replaced. This album isn't as it was when you asked."),
    ("album", None, 0, True, "ended", "Nothing was replaced. This album isn't as it was when you asked."),
    ("album", None, 2, True, "ended", "2 of this album's 3 songs are the new copy's and the rest are as they were. The "
                                      "album isn't as it was when the replace began, so it stops here."),
])
def test_what_a_refusal_that_isnt_the_copys_makes_of_the_job(about, why, new, begun, state, said):
    words = "/downloads/Album (drwxr-xr-x root) can't be written by uid 1000, so nothing was replaced"
    settled = replace_copy.settled({"about": about, "why": why, "words": words}, new, 3, begun)

    assert settled[:2] == (state, said)
    #? (L2) the listener's sentence carries none of the plan's own words; the job's error carries them all
    assert "/" not in said and "uid" not in said and "/downloads/Album (drwxr-xr-x root)" in settled[2]
    #? (L1) and with songs already new, neither says that nothing was replaced
    assert ("nothing was replaced" in settled[2].lower()) is (new == 0)
    assert ("nothing was replaced" in said.lower()) is (state == "ended" and new == 0)


@pytest.mark.skipif(os.geteuid() == 0, reason="root may write anywhere")
def test_a_download_folder_deadwax_cant_clear_never_puts_its_path_on_a_listeners_row(world, says):
    """(L2) What the review showed: `replaces.words` carried an absolute download path and the folder's mode."""
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)
    os.chmod(downloads / FOLDERS[FIRST], 0o555)
    try:
        poll(world, slskd)
    finally:
        os.chmod(downloads / FOLDERS[FIRST], 0o755)

    job = job_of(world, job_id)
    listed = row_of(world, slskd, job_id)["replaces"]
    assert listed["state"] == "paused" and str(downloads) in job["error"] and str(downloads) in listed["detail"]
    assert listed["words"] == ("This copy is downloaded, but it couldn't be put in place yet. deadwax can't move files "
                               "out of the download folder.")


def test_a_copy_whose_files_changed_since_it_was_checked_says_so_without_naming_one(world, says):
    downloads, music, store = world
    slskd = Slskd()
    job_id = held(world, says, slskd)
    (downloads / FOLDERS[FIRST] / NAMES[0]).write_bytes(song(77))

    assert answer(world, slskd, job_id, "replace").status_code == 200
    poll(world, slskd)

    listed = row_of(world, slskd, job_id)["replaces"]
    assert (listed["state"], listed["answers"]) == ("paused", ["replace", "another", "keep"]) and audio(world) == OLD
    assert listed["words"] == ("This copy is downloaded, but it couldn't be put in place yet. The copy's files aren't "
                               "where they were when it was checked.")
    assert NAMES[0] in listed["detail"] and NAMES[0] not in listed["words"]


def test_a_rows_words_are_the_replaces_own_and_only_while_they_are_about_where_it_stands(world, says):
    """(L2) `words` is never the job's error passed through: a copy refused says so while the job is at that
    source; once it has moved on, or fails as any download does, the row's own error and notice say it."""
    downloads, music, store = world
    slskd = Slskd()
    job_id = ask(world, alternatives=(SECOND,))
    arrives(world, slskd, FIRST, seed=0)
    poll(world, slskd)

    #? moved to the second source: coming, and nothing of the first's refusal as its words
    listed = row_of(world, slskd, job_id)
    assert (listed["replaces"]["state"], listed["replaces"]["words"]) == ("coming", None)
    assert listed["notice"]["text"].startswith(f"The copy from {FIRST} is the same copy you have. Now coming from")
    #? the second's transfer fails as any does: slskd's words are the row's error, never the replace's words
    run(store.update_status(job_id, "failed", "Completed, Rejected: /home/slskd/x is not shared"))
    listed = row_of(world, slskd, job_id)
    assert (listed["replaces"]["state"], listed["replaces"]["words"], listed["replaces"]["detail"]) == ("failed", None, None)
    assert listed["error"] == "Completed, Rejected: /home/slskd/x is not shared"


def test_a_copy_refused_with_nobody_left_to_ask_says_so_in_the_rows_words(world, says):
    """(3.0.17) The row draws `words` in the error's place and has no answer open, so `words` says how it ended."""
    downloads, music, store = world
    slskd = Slskd()
    job_id = ask(world, alternatives=())
    arrives(world, slskd, FIRST, seed=0)

    poll(world, slskd)

    listed = row_of(world, slskd, job_id)
    assert listed["error"] == f"The copy from {FIRST} is the same copy you have and there is no other source."
    assert (listed["replaces"]["state"], listed["replaces"]["answers"]) == ("failed", [])
    assert listed["replaces"]["words"] == listed["error"]
    #? and what the replace keeps of the ask is still there for "another", were a source to turn up
    kept = job_of(world, job_id)["replaces"]
    assert kept["path"] and kept["old"] and kept["tries"] == 1


def test_retry_after_the_three_asks_nobody_and_says_another_is_the_door(world, says):
    """(L3) Each click on Retry asked a fourth source, a fifth..."""
    downloads, music, store = world
    job_id = ask(world, alternatives=(SECOND, THIRD, "fourth"))
    slskd = Slskd()
    refused_three_times(world, says, slskd, job_id)
    asked = list(slskd.asked)

    retried = app_of(store, slskd).post(f"{JOBS}/{job_id}/retry")

    assert retried.status_code == 200 and retried.json()["moved"] is False
    assert retried.json()["problem"] == "three copies have been tried for this album - try another source to start again"
    assert slskd.asked == asked and job_of(world, job_id)["status"] == "failed"
    #? two refused is not three: Retry still moves it on
    again = run(store.create_job(FIRST, f"share\\{FOLDERS[FIRST]}", files_of(FIRST), {**RELEASE, "release_mbid": "another"},
                                 [alternative(SECOND)], replaces={"path": "Other/Album", "old": {}, "left_out": {}, "tries": 2}))
    run(store.update_status(again, "failed", "the peer refused"))
    assert run(retry_next_peer(slskd, store, job_of(world, again)))["moved"] is True
    #? and "another" is the door
    assert answer(world, slskd, job_id, "another").status_code == 200
    poll(world, slskd)
    assert job_of(world, job_id)["username"] == "fourth"


def test_the_start_clears_what_a_stopped_replace_left_staged_and_nothing_else(world, says, monkeypatch):
    """(L4) Whole songs, staged beside the album's, stayed there until somebody answered "finish"."""
    downloads, music, store = world
    slskd = Slskd()
    job_id = ask(world)
    arrives(world, slskd, FIRST)
    real, calls = replace_copy._swap, []

    def stopping(*args):
        calls.append(args)
        if len(calls) == 2:
            raise Killed()
        return real(*args)

    with monkeypatch.context() as patch:
        patch.setattr(replace_copy, "_swap", stopping)
        with pytest.raises(Killed):
            poll(world, slskd)
    folder = music / PATH
    staged = [staged_name(name, job_id) for name in NAMES[1:]]
    #? another job's staged song, and a hidden file of somebody's own, beside them
    others = [staged_name(NAMES[0], job_id + 1), ".DS_Store"]
    for name in others:
        (folder / name).write_bytes(b"not this job's")
    assert sorted(p.name for p in folder.iterdir()) == sorted(NAMES + staged + others)

    assert run(settle_interrupted_filing(store)) == 1

    assert sorted(p.name for p in folder.iterdir()) == sorted(NAMES + others)
    assert audio(world) == [NEW[FIRST][0], OLD[1], OLD[2]]
    #? and "finish" stages them again and finishes
    assert answer(world, slskd, job_id, "finish").status_code == 200
    poll(world, slskd)
    assert job_of(world, job_id)["status"] == "organized" and audio(world) == NEW[FIRST]


@pytest.mark.parametrize("path", [f"Dummy Band/../{PATH}", f"{PATH}/", f"./{PATH}", "", "../outside", "Nobody/Nothing"])
def test_the_starts_clearing_touches_only_the_folder_the_library_lists_the_album_under(world, path):
    downloads, music, store = world
    folder = old_album(music)
    names = [staged_name(NAMES[0], 7), staged_name(NAMES[1], 7) + ".part"]
    for where in (folder, folder.parent, music):
        for name in names:
            (where / name).write_bytes(b"staged")
    before = everything_in(music)

    assert poller._clear_staged({"id": 7, "album": "Album", "replaces": {"path": path}}) == 0
    assert everything_in(music) == before
    #? the listed spelling: this job's two names, in that folder alone
    assert poller._clear_staged({"id": 7, "album": "Album", "replaces": {"path": PATH}}) == 2
    assert sorted(set(before) - set(everything_in(music))) == sorted(f"{PATH}/{name}" for name in names)


@pytest.mark.parametrize("said", ["keep", "another"])
def test_a_copy_paused_before_its_files_were_noted_has_them_noted_when_it_is_given_up(world, says, monkeypatch, said):
    """(L5) Paused before the check got as far as the files (here: a server that wasn't filing when it arrived):
    "keep" and "another" wrote nothing to refused_files, so a later download could file the copy passed on."""
    downloads, music, store = world
    job_id = ask(world)
    slskd = Slskd()
    arrives(world, slskd, FIRST)
    with monkeypatch.context() as patch:
        patch.setattr(Config, "LIBRARY_PATH", None)
        poll(world, slskd)
    paused = job_of(world, job_id)
    assert paused["replaces"]["state"] == "paused" and "files" not in paused["replaces"]

    assert answer(world, slskd, job_id, said).status_code == 200

    assert sorted(Path(row["path"]).name for row in rows(store, "refused_files")) == NAMES
    assert {row["username"] for row in rows(store, "refused_files")} == {FIRST}
    assert [(row["username"], row["why"]) for row in rows(store, "copy_refused")] == [(FIRST, "kept")]
