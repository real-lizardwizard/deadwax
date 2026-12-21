"""
Find another copy, the first slice of its server half (F4a, commit A; notes/audio-check.md "F4 - Find another
copy"): where an album came from is kept past its job (album_source, written at filing), the peers whose copy was
refused are kept by release (copy_refused), and a Find sent with `replaces` searches for a pressing already held
complete - FLAC folders only, the people whose copy is known bad marked with the reason and sorted last, or
"unknown" said when nobody knows who the copy came from.

Nothing replaces anything yet: an /enqueue carrying `replaces` is still refused as any second copy is.

Real SQLite, real FLACs with real tags in a scratch library (write_flac, as test_store_index.py), the real
organizer and poller for the filing, the whole app start() builds for the routes (no lifespan, so nothing
connects; real JSON, so a field pydantic dropped would show), and a fake slskd.
"""

import asyncio
import sqlite3

import pytest
from fastapi.testclient import TestClient

from src import audio_check_kept, library, poller, replace_copy, store_index
from src.api.app import start
from src.config import Config
from src.matching import rank_candidates
from src.poller import poll_downloads_once
from src.replace_copy import (NO_AUDIO, NO_RELEASE, NOT_IN_LIBRARY, OTHER_RELEASE, SOURCE_WORDS, UNKNOWN_SOURCE,
                              UNKNOWN_SOURCE_BUT, folder_problem, folders_problem, left_out, mark)
from src.routes import download as routes
from src.store import JobStore
from src.store_index import index_folder
from tests import test_damaged_downloads as filing
from tests.test_matching import make_file, make_response
from tests.test_store_index import DUMMY, RELEASE, on_disk

FIND = "/deadwax/download/find_candidates"
ENQUEUE = "/deadwax/download/enqueue"
NOON = "2026-12-20T12:00:00+00:00"


def run(coroutine):
    return asyncio.run(coroutine)


@pytest.fixture
def store(tmp_path):
    job_store = JobStore(str(tmp_path / "state" / "deadwax.db"))
    job_store.init()
    return job_store


@pytest.fixture(autouse=True)
def fresh(monkeypatch, tmp_path):
    library.clear_scan_cache()
    monkeypatch.setattr(store_index, "_FILING_NOW", {})
    monkeypatch.setattr(Config, "LIBRARY_PATH", str(tmp_path / "music"))
    monkeypatch.setattr(Config, "SLSKD_DOWNLOAD_PATH", None)
    #? the routes' tests don't depend on this machine having numpy and soundfile
    monkeypatch.setattr(audio_check_kept, "missing_libraries", lambda: None)
    yield
    library.clear_scan_cache()


def rows(store, table):
    with sqlite3.connect(store.path) as connection:
        connection.row_factory = sqlite3.Row
        return [dict(row) for row in connection.execute(f"SELECT * FROM {table}")]


def stamp(store, table, username, at):
    with sqlite3.connect(store.path) as connection:
        connection.execute(f"UPDATE {table} SET at = ? WHERE username = ?", (at, username))


# ================================================================ the two tables

def test_a_database_from_before_gains_both_tables(tmp_path):
    path = tmp_path / "old.db"
    with sqlite3.connect(path) as connection:
        connection.execute("""CREATE TABLE jobs (id INTEGER PRIMARY KEY AUTOINCREMENT, release_mbid TEXT,
            artist TEXT, album TEXT, year TEXT, username TEXT NOT NULL, directory TEXT,
            release_json TEXT NOT NULL, files_json TEXT NOT NULL, status TEXT NOT NULL, error TEXT,
            created_at TEXT NOT NULL, updated_at TEXT NOT NULL)""")
    old = JobStore(str(path))
    old.init()

    assert run(old.record_album_source(7, "alice", "share\\Dummy")) is True
    assert run(old.record_copy_refused("rel-1", "carol", "lossy")) is True
    assert [row["username"] for row in run(old.album_sources(7))] == ["alice"]
    assert [(row["username"], row["why"]) for row in run(old.copies_refused("rel-1"))] == [("carol", "lossy")]


def test_an_albums_sources_are_a_row_a_peer_newest_first(store):
    run(store.record_album_source(7, "alice", "share\\Dummy"))
    run(store.record_album_source(7, "bob", "music\\Dummy"))
    run(store.record_album_source(8, "zed", "z"))
    stamp(store, "album_source", "alice", "2026-01-01T00:00:00+00:00")
    #? the same peer again is the newest word on them, never a second row
    run(store.record_album_source(7, "alice", "share\\Dummy [FLAC]"))
    stamp(store, "album_source", "bob", "2026-01-02T00:00:00+00:00")

    assert [(row["username"], row["directory"]) for row in run(store.album_sources(7))] == \
        [("alice", "share\\Dummy [FLAC]"), ("bob", "music\\Dummy")]
    assert run(store.album_sources(9)) == [] and run(store.album_sources(None)) == []
    #? nobody, and no row, for a filing that names no peer or ended in no album
    assert run(store.record_album_source(7, "", "x")) is False and run(store.record_album_source(None, "al", "x")) is False
    assert len(rows(store, "album_source")) == 3


def test_a_refused_copy_is_kept_by_release_and_peer_and_the_newest_word_stands(store):
    run(store.record_copy_refused("rel-1", "carol", "lossy"))
    run(store.record_copy_refused("rel-1", "carol", "same"))
    run(store.record_copy_refused("rel-2", "carol", "damaged"))
    run(store.record_copy_refused("rel-1", "dave", "kept"))
    stamp(store, "copy_refused", "dave", "2020-01-01T00:00:00+00:00")

    assert [(row["username"], row["why"]) for row in run(store.copies_refused("rel-1"))] == [("carol", "same"), ("dave", "kept")]
    assert run(store.copies_refused("rel-3")) == [] and run(store.copies_refused(None)) == []
    assert run(store.record_copy_refused("", "carol", "lossy")) is False


def test_the_newest_job_that_filed_a_release_is_who_it_was_last_filed_from(store):
    async def job(peer, status, release="rel-1", at=None):
        job_id = await store.create_job(peer, f"share\\{peer}", [{"filename": "a.flac", "size": 1}],
                                        {**RELEASE, "release_mbid": release})
        await store.update_status(job_id, status, None)
        if at:
            with sqlite3.connect(store.path) as connection:
                connection.execute("UPDATE jobs SET updated_at = ? WHERE id = ?", (at, job_id))

    run(job("old", "organized", at="2026-01-01T00:00:00+00:00"))
    run(job("newest", "organized", at="2026-06-01T00:00:00+00:00"))
    #? a download that failed, one still coming and another release's filed nothing of this album
    run(job("failed", "failed", at="2026-07-01T00:00:00+00:00"))
    run(job("coming", "downloading", at="2026-08-01T00:00:00+00:00"))
    run(job("other", "organized", release="rel-2", at="2026-09-01T00:00:00+00:00"))

    assert run(store.last_filed_from("rel-1")) == {"username": "newest", "directory": "share\\newest",
                                                   "at": "2026-06-01T00:00:00+00:00"}
    assert run(store.last_filed_from("rel-9")) is None and run(store.last_filed_from(None)) is None


def test_a_merge_unions_the_two_folders_sources(tmp_path, store):
    root = str(tmp_path / "music")
    one = run(index_folder(store, root, on_disk(tmp_path / "music", f"{DUMMY} CD1", disc=1)))
    two = run(index_folder(store, root, on_disk(tmp_path / "music", DUMMY)))
    run(store.record_album_source(one, "alice", "a"))
    run(store.record_album_source(two, "bob", "b"))

    assert run(store.index_merge(root, f"{DUMMY} CD1", DUMMY)) == two
    assert sorted(row["username"] for row in run(store.album_sources(two))) == ["alice", "bob"]


def test_a_store_that_cant_be_read_knows_nobody_and_refuses_nothing(tmp_path):
    down = JobStore(str(tmp_path / "nowhere" / "x.db"))
    down.available = False

    assert run(down.album_sources(1)) == [] and run(down.copies_refused("rel-1")) == []
    assert run(down.last_filed_from("rel-1")) is None
    assert run(replace_copy.who_is_left_out(down, 1, "rel-1")) == {"known": False, "people": [], "words": UNKNOWN_SOURCE}
    assert run(replace_copy.who_is_left_out(None, 1, "rel-1"))["known"] is False


# ================================================================ written at filing

@pytest.fixture
def downloads(tmp_path, monkeypatch):
    folder = tmp_path / "downloads"
    folder.mkdir()
    monkeypatch.setattr(Config, "SLSKD_DOWNLOAD_PATH", str(folder))
    monkeypatch.setattr(Config, "SLSKD_INCOMPLETE_PATH", None)
    monkeypatch.setattr(Config, "FETCH_LYRICS", "off")
    monkeypatch.setattr(Config, "AUTO_RETRY_PEER", "off")
    return folder


def file_from(store, downloads, peer, seed=0):
    """A download from `peer` laid down as slskd leaves it, and one poll: the real organizer files it."""
    filing.lay_down(downloads, peer, seed=seed)
    job_id = filing.queue(store, peer=peer)
    run(poll_downloads_once(filing.Slskd({peer: filing.files_of(peer)}), store, {}))
    return run(store.get_job(job_id))


def test_a_filing_records_who_the_songs_came_from_and_clearing_the_job_keeps_it(store, downloads):
    job = file_from(store, downloads, "glassbeads")

    assert job["status"] == "organized"
    album_id = run(store.index_present(Config.LIBRARY_PATH, filing.RELEASE["release_mbid"]))[0]["id"]
    assert [(row["username"], row["directory"]) for row in run(store.album_sources(album_id))] == \
        [("glassbeads", "share\\Album (2001) [FLAC]")]

    #? "clear finished" deletes the job - which was the only record of the peer until now
    assert run(store.delete_jobs(("organized",))) == 1
    assert run(store.last_filed_from(filing.RELEASE["release_mbid"])) is None
    assert [row["username"] for row in run(store.album_sources(album_id))] == ["glassbeads"]


def test_a_download_that_filed_no_song_is_nobodys_source(store, downloads):
    file_from(store, downloads, "glassbeads")
    #? the same album from someone else: every song already there, nothing of theirs filed
    second = file_from(store, downloads, "sofaking", seed=1)

    assert second["status"] == "complete" and "already in the store" in second["error"]
    assert [row["username"] for row in rows(store, "album_source")] == ["glassbeads"]


@pytest.mark.parametrize("songs_filed, sources", [(0, []), (2, ["sofaking"])])
def test_a_download_that_filed_only_a_cover_is_nobodys_source(tmp_path, store, downloads, monkeypatch, songs_filed, sources):
    """The organizer's own count of what it placed decides (`tracks_organized`, the songs among `organized`): a
    filing that placed a cover and no song isn't where the album came from. The organizer is stood in for here -
    with real files it leaves the sidecars behind whenever it leaves a song (v1.0.2), so this is the rule's edge."""
    album = on_disk(tmp_path / "music")

    async def organized(*args, **kwargs):
        return {"organized": songs_filed + 1, "tracks_organized": songs_filed, "skipped": 2 - songs_filed,
                "duplicates": 0, "failed": 0, "plan": {"album_dir": str(tmp_path / "music" / album)}}

    monkeypatch.setattr(poller, "organize_job", organized)
    job_id = run(store.create_job("sofaking", "share\\Dummy", [{"filename": "share\\Dummy\\01.flac", "size": 1}], RELEASE))

    run(poller._organize_if_enabled(run(store.get_job(job_id)), store))

    assert [row["username"] for row in rows(store, "album_source")] == sources


# ================================================================ who is left out (pure)

def test_the_people_the_copy_came_from_and_those_refused_are_left_out_each_with_the_reason():
    answer = left_out([{"username": "alice", "directory": "a", "at": NOON}],
                      [{"username": "carol", "why": "lossy", "at": NOON}, {"username": "dave", "why": "kept", "at": NOON},
                       {"username": "erin", "why": "something new", "at": None}],
                      fallback={"username": "zed", "at": NOON})

    assert (answer["known"], answer["words"]) == (True, None)
    assert [(p["username"], p["reason"], p["why"], p["words"]) for p in answer["people"]] == [
        ("alice", "source", None, "The copy you have came from here"),
        ("carol", "refused", "lossy", "Their copy looked lossy, 20 Dec"),
        ("dave", "refused", "kept", "You kept yours over their copy, 20 Dec"),
        #? a code this version doesn't know, and no day to say: still left out, in plain words
        ("erin", "refused", "something new", "Their copy was refused"),
    ]


def test_the_last_job_is_who_it_came_from_only_when_nothing_was_recorded():
    fallback = {"username": "zed", "directory": "z", "at": NOON}

    assert [p["username"] for p in left_out([], [], fallback)["people"]] == ["zed"]
    assert left_out([], [], fallback)["known"] is True
    assert [p["username"] for p in left_out([{"username": "alice", "at": NOON}], [], fallback)["people"]] == ["alice"]


def test_someone_who_is_both_is_listed_once_as_where_the_copy_came_from():
    people = left_out([{"username": "alice", "at": NOON}], [{"username": "alice", "why": "lossy", "at": NOON}])["people"]

    assert [(p["username"], p["reason"], p["words"]) for p in people] == [("alice", "source", SOURCE_WORDS)]


def test_unknown_is_said_and_only_then():
    assert left_out([], []) == {"known": False, "people": [], "words": UNKNOWN_SOURCE}
    refused = left_out([], [{"username": "carol", "why": "same", "at": NOON}])
    assert (refused["known"], refused["words"]) == (False, UNKNOWN_SOURCE_BUT)
    assert [p["words"] for p in refused["people"]] == ["Their copy was the same copy you have, 20 Dec"]


def test_every_refusals_code_has_words():
    assert set(replace_copy.WHY_WORDS) == {"same", "lossy", "padded", "upsampled", "incomplete", "not_flac", "damaged", "kept"}
    assert replace_copy.day("not a time") == "" and replace_copy.day(None) == ""


def test_the_left_out_are_marked_whatever_their_folder_and_sorted_last_never_hidden():
    candidates = [{"username": "alice", "directory": "a\\one"}, {"username": "bob", "directory": "b"},
                  {"username": "carol", "directory": "c"}, {"username": "alice", "directory": "a\\two"},
                  {"username": "dave", "directory": "d"}]
    people = left_out([{"username": "alice", "at": NOON}], [{"username": "carol", "why": "damaged", "at": NOON}])["people"]

    marked = mark(candidates, people)

    assert [(c["username"], c["directory"]) for c in marked] == \
        [("bob", "b"), ("dave", "d"), ("alice", "a\\one"), ("carol", "c"), ("alice", "a\\two")]
    assert [c.get("left_out") for c in marked[:2]] == [None, None]
    assert marked[2]["left_out"] == {"reason": "source", "why": None, "words": SOURCE_WORDS, "at": NOON}
    assert marked[3]["left_out"]["words"] == "Their copy was damaged, 20 Dec"
    #? the candidates handed in are not changed
    assert all("left_out" not in candidate for candidate in candidates)


# ================================================================ the folder that can be asked about

def test_a_folder_of_flacs_matched_to_the_release_can_be_asked_about(tmp_path):
    on_disk(tmp_path)
    assert folder_problem(str(tmp_path), DUMMY, "rel-1") is None


def test_only_an_album_folder_inside_the_library_is_asked_about(tmp_path):
    on_disk(tmp_path / "music")
    (tmp_path / "outside").mkdir()
    root = str(tmp_path / "music")

    for path in ("", ".", "../outside", "Portishead/Nothing", "Portishead"):
        refusal = folder_problem(root, path, "rel-1")
        #? the artist's folder holds audio only further down: no album, as delete has it
        assert (refusal.status, refusal.words) == (400, NO_AUDIO if path == "Portishead" else NOT_IN_LIBRARY), path
    assert folder_problem("", DUMMY, "rel-1").words == NOT_IN_LIBRARY


def test_an_album_that_isnt_all_flac_is_refused_in_words(tmp_path):
    on_disk(tmp_path, tracks=2)
    on_disk(tmp_path, tracks=1, first=3, ext="mp3")
    (tmp_path / DUMMY / "cover.jpg").write_bytes(b"x")

    refusal = folder_problem(str(tmp_path), DUMMY, "rel-1")

    assert (refusal.status, refusal.words) == (409, "This album isn't all FLAC (1 of its 3 songs is MP3), so another "
                                                    "copy can't take its songs' places one for one.")


def test_an_album_matched_to_no_release_or_another_is_refused(tmp_path):
    on_disk(tmp_path, release="")
    on_disk(tmp_path, "Portishead/Third (2008)", release="rel-3")

    assert folder_problem(str(tmp_path), DUMMY, "rel-1").words == NO_RELEASE
    assert folder_problem(str(tmp_path), "Portishead/Third (2008)", None).words == NO_RELEASE
    refusal = folder_problem(str(tmp_path), "Portishead/Third (2008)", "rel-1")
    assert (refusal.status, refusal.words) == (409, OTHER_RELEASE)


def test_a_release_kept_in_more_than_one_folder_is_refused():
    assert folders_problem([]) is None and folders_problem([DUMMY]) is None
    refusal = folders_problem([f"{DUMMY} CD1", f"{DUMMY} CD2"])
    assert refusal.status == 409 and "in 2 folders" in refusal.words and f"{DUMMY} CD2" in refusal.words


# ================================================================ FLAC only

def shared(peer, extension="flac", names=("Track 1", "Track 2"), also=()):
    files = [make_file(f"@@{peer}\\Portishead\\Dummy\\0{n} {name}.{extension}") for n, name in enumerate(names, 1)]
    return make_response(peer, files + [make_file(f"@@{peer}\\Portishead\\Dummy\\{name}") for name in also])


def test_flac_only_keeps_folders_that_are_all_flac_before_the_limit_is_taken():
    responses = [shared("mp3s", "mp3"), shared("mixed", also=("03 Extra.mp3",)), shared("flacs", names=("Wrong", "Names"))]

    assert [c["username"] for c in rank_candidates(responses, RELEASE)][0] != "flacs"
    assert [c["username"] for c in rank_candidates(responses, RELEASE, flac_only=True)] == ["flacs"]
    #? filtered before the limit: the one FLAC folder is never lost behind better-scoring others
    assert [c["username"] for c in rank_candidates(responses, RELEASE, limit=1, flac_only=True)] == ["flacs"]
    assert len(rank_candidates(responses, RELEASE)) == 3


# ================================================================ Find with `replaces`

class Slskd:
    """slskd answering every search with the same folders, and recording what it is asked."""

    def __init__(self, responses=()):
        self.responses = list(responses)
        self.searched: list[list[str]] = []
        self.asked: list[str] = []

    async def search_all(self, queries, **kwargs):
        self.searched.append(list(queries))
        return list(self.responses)

    async def get_downloads(self, usernames=()):
        return []

    async def enqueue(self, username, files):
        self.asked.append(username)
        return True, ""


EVERYONE = [shared("alice"), shared("bob"), shared("carol"), shared("dave", "mp3"), shared("erin", also=("03 Extra.mp3",))]


def post(store, slskd, route=FIND, **fields):
    app = start()
    app.state.store = store
    app.state.slskd_client = slskd
    return TestClient(app).post(route, json={**RELEASE, **fields})  # no `with`: no lifespan


def held(tmp_path, store, **album):
    """The album on disk and in the store index; its store id."""
    root = tmp_path / "music"
    return run(index_folder(store, str(root), on_disk(root, **album)))


def test_the_request_keeps_replaces():
    """pydantic drops an undeclared field without a word - and this would then be an ordinary Find."""
    assert routes.FindCandidatesRequest(**RELEASE, replaces=DUMMY).model_dump()["replaces"] == DUMMY
    assert routes.FindCandidatesRequest(**RELEASE).replaces is None


def test_find_with_replaces_searches_a_pressing_held_complete_and_marks_who_is_left_out(tmp_path, store):
    album_id = held(tmp_path, store)
    run(store.record_album_source(album_id, "alice", "@@alice\\Portishead\\Dummy"))
    run(store.record_copy_refused("rel-1", "carol", "lossy"))
    stamp(store, "copy_refused", "carol", NOON)
    slskd = Slskd(EVERYONE)

    answer = post(store, slskd, replaces=DUMMY)

    assert answer.status_code == 200
    body = answer.json()
    assert slskd.searched == [["Portishead Dummy"]]
    #? FLAC only (dave's MP3s and erin's mixed folder are gone); alice and carol marked and last
    assert [c["username"] for c in body["candidates"]] == ["bob", "alice", "carol"]
    assert [c.get("left_out", {}).get("words") for c in body["candidates"]] == \
        [None, "The copy you have came from here", "Their copy looked lossy, 20 Dec"]
    assert (body["replaces"]["path"], body["replaces"]["known"], body["replaces"]["words"]) == (DUMMY, True, None)
    assert [(p["username"], p["reason"], p["why"]) for p in body["replaces"]["people"]] == \
        [("alice", "source", None), ("carol", "refused", "lossy")]
    #? and the store line as any Find gives it: held, complete
    assert (body["held"]["path"], body["held"]["complete"]) == (DUMMY, True)


def test_without_replaces_a_pressing_held_complete_is_still_not_searched_for(tmp_path, store):
    held(tmp_path, store)
    slskd = Slskd(EVERYONE)

    body = post(store, slskd).json()

    assert slskd.searched == [] and body["candidates"] == [] and "replaces" not in body


def test_an_ordinary_find_is_ranked_and_answered_as_before(tmp_path, store):
    slskd = Slskd(EVERYONE)

    body = post(store, slskd).json()

    assert sorted(c["username"] for c in body["candidates"]) == ["alice", "bob", "carol", "dave", "erin"]
    assert all("left_out" not in c for c in body["candidates"]) and "replaces" not in body


def test_an_album_filed_before_sources_were_kept_falls_back_to_its_last_job(tmp_path, store):
    held(tmp_path, store)

    async def filed():
        job_id = await store.create_job("bob", "@@bob\\Portishead\\Dummy", [{"filename": "a.flac", "size": 1}], RELEASE)
        await store.update_status(job_id, "organized", None)
    run(filed())

    body = post(store, Slskd(EVERYONE), replaces=DUMMY).json()

    assert (body["replaces"]["known"], body["replaces"]["words"]) == (True, None)
    assert [(p["username"], p["reason"]) for p in body["replaces"]["people"]] == [("bob", "source")]
    assert [c["username"] for c in body["candidates"]] == ["alice", "carol", "bob"]


def test_unknown_is_said_when_nobody_knows_who_the_copy_came_from(tmp_path, store):
    held(tmp_path, store)

    body = post(store, Slskd(EVERYONE), replaces=DUMMY).json()

    assert body["replaces"] == {"path": DUMMY, "known": False, "people": [], "words": UNKNOWN_SOURCE}
    assert [c["username"] for c in body["candidates"]] == ["alice", "bob", "carol"]
    assert all("left_out" not in c for c in body["candidates"])

    run(store.record_copy_refused("rel-1", "alice", "same"))
    body = post(store, Slskd(EVERYONE), replaces=DUMMY).json()
    assert (body["replaces"]["known"], body["replaces"]["words"]) == (False, UNKNOWN_SOURCE_BUT)
    assert [c["username"] for c in body["candidates"]] == ["bob", "carol", "alice"]


def test_a_folder_no_scan_has_seen_is_indexed_and_asked_about(tmp_path, store):
    on_disk(tmp_path / "music")
    slskd = Slskd(EVERYONE)

    body = post(store, slskd, replaces=DUMMY).json()

    assert slskd.searched and body["replaces"]["path"] == DUMMY
    assert [row["path"] for row in run(store.index_present(str(tmp_path / "music"), "rel-1"))] == [DUMMY]


@pytest.mark.parametrize("make, path, status, words", [
    (lambda root: on_disk(root, tracks=1, first=3, ext="mp3"), DUMMY, 409, "This album isn't all FLAC (1 of its 3 songs is MP3)"),
    (lambda root: on_disk(root, "Portishead/Third (2008)", release="rel-3"), "Portishead/Third (2008)", 409, OTHER_RELEASE),
    (lambda root: on_disk(root, "Portishead/Rip", release=""), "Portishead/Rip", 409, NO_RELEASE),
    (lambda root: None, "../elsewhere", 400, NOT_IN_LIBRARY),
    (lambda root: None, "Portishead", 400, NO_AUDIO),
])
def test_an_album_that_cant_be_asked_about_is_refused_in_words_and_nothing_is_searched(tmp_path, store, make, path, status, words):
    held(tmp_path, store)
    make(tmp_path / "music")
    slskd = Slskd(EVERYONE)

    answer = post(store, slskd, replaces=path)

    assert answer.status_code == status and answer.json()["detail"].startswith(words)
    assert slskd.searched == []


def test_a_release_in_two_folders_is_refused_and_nothing_is_searched(tmp_path, store):
    held(tmp_path, store, folder=f"{DUMMY} CD1", tracks=1, disc=1)
    held(tmp_path, store, folder=f"{DUMMY} CD2", tracks=1, first=2, disc=2)
    slskd = Slskd(EVERYONE)

    answer = post(store, slskd, replaces=f"{DUMMY} CD1")

    assert answer.status_code == 409 and answer.json()["detail"].startswith("This release is in 2 folders of the library")
    assert slskd.searched == []


def test_a_server_that_cant_check_flacs_doesnt_look_for_another_copy(tmp_path, store, monkeypatch):
    held(tmp_path, store)
    monkeypatch.setattr(audio_check_kept, "missing_libraries", lambda: "numpy and soundfile")
    slskd = Slskd(EVERYONE)

    answer = post(store, slskd, replaces=DUMMY)

    assert answer.status_code == 503 and slskd.searched == []
    #? a sentence for anyone, and the libraries only for whoever runs deadwax (auth.Explained)
    assert answer.json() == {"detail": routes.CANT_CHECK,
                             "why": "deadwax is running without numpy and soundfile, so it can't check what a file's sound holds"}
    #? an ordinary Find never asks
    assert post(store, slskd).status_code == 200


def test_a_download_of_the_release_already_under_way_still_stops_the_search(tmp_path, store):
    held(tmp_path, store)

    async def coming():
        return await store.create_job("bob", "share\\Dummy", [{"filename": f"share\\Dummy\\0{n}.flac", "size": 1}
                                                              for n in (1, 2)], RELEASE)
    job_id = run(coming())
    slskd = Slskd(EVERYONE)

    body = post(store, slskd, replaces=DUMMY).json()

    assert slskd.searched == [] and body["candidates"] == []
    assert body["downloading"]["job_id"] == job_id


def test_an_enqueue_carrying_replaces_is_still_refused_as_any_second_copy_is(tmp_path, store):
    """Until the replace is built: `replaces` on /enqueue is dropped, and the held pressing refuses it."""
    held(tmp_path, store)
    slskd = Slskd()
    app = start()
    app.state.store = store
    app.state.slskd_client = slskd

    answer = TestClient(app).post(ENQUEUE, json={
        "username": "bob", "directory": "@@bob\\Portishead\\Dummy", "release": RELEASE, "replaces": DUMMY,
        "files": [{"filename": f"@@bob\\Portishead\\Dummy\\0{n} Track {n}.flac", "size": 1} for n in (1, 2)]})

    assert (answer.status_code, answer.json()["detail"]) == (409, f"already in your library: {DUMMY}")
    assert slskd.asked == [] and run(store.jobs_with_status(("queued",))) == []
