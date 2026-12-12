"""
What each album's files are (3.0.6) - src/album_files.py's summing up, and routes/navidrome.py's `/album_files`: per
album, the kinds of file its songs are (suffix, bit depth and sampling rate - or, with no bit depth, the sampling
rate and one mean bit rate), their size together and how many songs were counted. For the Mac app's Albums list
(Format, Quality, Size), asked only when one of those columns is shown; /album_index is untouched.

The pure half takes songs as plain dicts. The route's half is through the whole app start() builds (no lifespan)
with logins on, over tests/test_navidrome_shuffle.py's Shuffler - step 6's Navidrome shaped from 0.64.2's source:
search3's empty query pages every song, getAlbumList2 `starred` each user's own stars, token auth checked for real,
every call kept with who made it. Its songs' `size` and `bitRate` are SHAPED from Navidrome's source as remembered
(the Subsonic child's `size` in bytes and `bitRate` in kbps), not recorded from a running one.

What these hold:

  - A KIND: songs of one suffix, bit depth and sampling rate; with no bit depth, of one suffix and sampling rate,
    their bit rate one rounded mean (a half up) - a VBR album is one kind. (3.0.7) A kind with a bit depth carries its mean too.
  - THE ORDER: most songs first; then the suffix, the higher bit depth, the higher sampling rate - the same
    whatever order the songs came in. KINDS_MAX at most; the album's `songs` still counts the dropped ones'.
  - ODD VALUES are left out, never guessed: booleans, negatives, strings and floats for numbers, a suffix that
    isn't a string; a song with no album id isn't counted. `size` the sum of the sizes said, left out when none is.
  - THE ROUTE: the answer's shape, by Navidrome's album ids, A to Z; an ETag, a 304, a new tag when a file changes.
  - WHO IS ASKED: the signed-in user; `yours` only the albums they starred; with logins off and for break-glass
    the shared account and the store. A refused login the 401 that ends the session; no session a 401; a scope
    outside the two a 422 asking nothing; nothing else the app sends passed on.
  - FAILURES: Navidrome's, whole (never part of a library); a library past SHUFFLE_MAX the Shuffle's own 413.
  - ONE READ: the songs are the Shuffle's kept list - asked for once between the two routes.
"""

import random

import httpx
import pytest
from fastapi.testclient import TestClient

from src import auth
from src.album_files import KINDS_MAX, album_files
from src.api.navidrome_endpoint import navidrome
from src.config import Config
from src.routes import navidrome as navidrome_routes
from tests import test_navidrome_shuffle, test_personal_libraries
from tests.test_personal_libraries import NAVIDROME, failed, signed_in

#? the fixtures the route's tests build on, bound here as tests/test_navidrome_shuffle.py binds `on`
on = test_personal_libraries.on
shuffling = test_navidrome_shuffle.shuffling

FILES = "/deadwax/navidrome/album_files"
SHUFFLE = "/deadwax/navidrome/shuffle"


def flac(album: str, depth: int = 16, rate: int = 44100, size: int | None = 30_000_000, **more) -> dict:
    """SHAPED: a FLAC as Navidrome's search3 answers a song, in what the summing up reads."""
    song = {"albumId": album, "suffix": "flac", "bitDepth": depth, "samplingRate": rate, "bitRate": 950, **more}
    return song if size is None else {**song, "size": size}


def lossy(album: str, bit_rate: int | None, suffix: str = "mp3", rate: int = 44100, **more) -> dict:
    """SHAPED: a lossy file - Navidrome sends a bit depth of 0, when it sends one."""
    song = {"albumId": album, "suffix": suffix, "bitDepth": 0, "samplingRate": rate, **more}
    return song if bit_rate is None else {**song, "bitRate": bit_rate}


# ---------------------------------------------------------------- a kind

def test_an_album_of_one_kind():
    answer = album_files([flac("al-1", size=30_000_000), flac("al-1", size=31_000_000), flac("al-1", size=29_500_000)])

    assert answer == {"al-1": {"kinds": [{"suffix": "flac", "bitDepth": 16, "samplingRate": 44100, "bitRate": 950, "songs": 3}],
                               "size": 90_500_000, "songs": 3}}


def test_a_kind_with_a_bit_depth_carries_its_mean_bit_rate_too():
    """(3.0.7) 3.0.6 left it out of a kind with a bit depth, as if a depth meant lossless."""
    [kind] = album_files([flac("al-1", bitRate=901), flac("al-1", bitRate=1100)])["al-1"]["kinds"]

    assert kind == {"suffix": "flac", "bitDepth": 16, "samplingRate": 44100, "bitRate": 1001, "songs": 2}  # 1000.5


def test_an_aac_and_an_alac_of_the_same_depth_and_rate_are_told_apart_by_their_bit_rate():
    """(3.0.7) SHAPED: a tag reader says 16 bits of an AAC in an MP4 as it does of an ALAC - whether Navidrome
    passes that on is not recorded. Where it does, the two are one suffix, depth and rate, and only the bit rate
    says which: the Mac app calls an MP4 over 400 kbps ALAC."""
    def m4a(album: str, bit_rate: int) -> dict:
        return {"albumId": album, "suffix": "m4a", "bitDepth": 16, "samplingRate": 44100, "bitRate": bit_rate}

    answer = album_files([m4a("al-aac", 256), m4a("al-aac", 262), m4a("al-alac", 880), m4a("al-alac", 1012)])

    assert answer["al-aac"]["kinds"] == [{"suffix": "m4a", "bitDepth": 16, "samplingRate": 44100, "bitRate": 259, "songs": 2}]
    assert answer["al-alac"]["kinds"] == [{"suffix": "m4a", "bitDepth": 16, "samplingRate": 44100, "bitRate": 946, "songs": 2}]


def test_a_kind_with_a_bit_depth_whose_songs_say_no_bit_rate_carries_none():
    [kind] = album_files([flac("al-1", bitRate=None), flac("al-1", bitRate=0)])["al-1"]["kinds"]

    assert kind == {"suffix": "flac", "bitDepth": 16, "samplingRate": 44100, "songs": 2}


def test_two_kinds_come_most_songs_first():
    songs = [flac("al-1", 24, 96000), flac("al-1"), flac("al-1"), flac("al-1")]

    assert album_files(songs)["al-1"]["kinds"] == [
        {"suffix": "flac", "bitDepth": 16, "samplingRate": 44100, "bitRate": 950, "songs": 3},
        {"suffix": "flac", "bitDepth": 24, "samplingRate": 96000, "bitRate": 950, "songs": 1},
    ]


def test_each_album_is_its_own_and_the_ids_come_a_to_z():
    answer = album_files([flac("al-b"), lossy("al-a", 320), flac("al-b"), flac("al-c", 24, 48000)])

    assert list(answer) == ["al-a", "al-b", "al-c"]
    assert [entry["songs"] for entry in answer.values()] == [1, 2, 1]
    assert answer["al-a"]["kinds"] == [{"suffix": "mp3", "samplingRate": 44100, "bitRate": 320, "songs": 1}]


# ---------------------------------------------------------------- the order between kinds of as many songs

def test_a_tie_goes_by_suffix_then_the_higher_bit_depth_then_the_higher_sampling_rate():
    songs = [flac("al-1", 16, 44100), flac("al-1", 16, 48000), flac("al-1", 24, 44100), flac("al-1", 24, 96000),
             lossy("al-1", 256, "m4a"), {"albumId": "al-1", "suffix": "wav", "bitDepth": 16, "samplingRate": 44100},
             lossy("al-1", 192, "mp3", 48000), lossy("al-1", 192, "mp3", 44100)]

    kinds = album_files(songs)["al-1"]["kinds"]

    assert [(k["suffix"], k.get("bitDepth"), k.get("samplingRate")) for k in kinds] == [
        ("flac", 24, 96000), ("flac", 24, 44100), ("flac", 16, 48000), ("flac", 16, 44100),
        ("m4a", None, 44100), ("mp3", None, 48000), ("mp3", None, 44100), ("wav", 16, 44100),
    ]


def test_the_order_the_songs_came_in_changes_nothing():
    songs = [flac("al-1", 16, 44100), flac("al-1", 24, 96000), lossy("al-1", 200), lossy("al-1", 301),
             flac("al-2", 24, 48000), lossy("al-2", 128, "opus", 48000), flac("al-2", 24, 48000)]
    first = album_files(songs)

    shuffler = random.Random(7)
    for _ in range(20):
        mixed = list(songs)
        shuffler.shuffle(mixed)
        again = album_files(mixed)
        assert again == first and list(again) == list(first)
        assert [album["kinds"] for album in again.values()] == [album["kinds"] for album in first.values()]


# ---------------------------------------------------------------- lossy: one kind, one bit rate

def test_a_vbr_albums_songs_are_one_kind_with_their_mean_bit_rate():
    songs = [lossy("al-1", rate) for rate in (245, 251, 238, 260, 243)]

    assert album_files(songs)["al-1"]["kinds"] == [{"suffix": "mp3", "samplingRate": 44100, "bitRate": 247, "songs": 5}]


def test_the_mean_is_rounded_a_half_going_up():
    assert album_files([lossy("al-1", 245), lossy("al-1", 260)])["al-1"]["kinds"][0]["bitRate"] == 253  # 252.5
    assert album_files([lossy("al-1", 250), lossy("al-1", 251)])["al-1"]["kinds"][0]["bitRate"] == 251  # 250.5
    assert album_files([lossy("al-1", 250), lossy("al-1", 250), lossy("al-1", 251)])["al-1"]["kinds"][0]["bitRate"] == 250


def test_the_mean_is_of_the_songs_that_say_a_bit_rate_and_none_saying_one_leaves_it_out():
    some = album_files([lossy("al-1", 320), lossy("al-1", None), lossy("al-1", 0), lossy("al-1", 192)])
    none = album_files([lossy("al-1", None), lossy("al-1", 0)])

    assert some["al-1"]["kinds"] == [{"suffix": "mp3", "samplingRate": 44100, "bitRate": 256, "songs": 4}]
    assert none["al-1"]["kinds"] == [{"suffix": "mp3", "samplingRate": 44100, "songs": 2}]


def test_lossy_kinds_are_apart_by_suffix_and_sampling_rate_only():
    songs = [lossy("al-1", 320), lossy("al-1", 128), lossy("al-1", 160, "opus", 48000), lossy("al-1", 96, "mp3", 22050)]

    assert album_files(songs)["al-1"]["kinds"] == [
        {"suffix": "mp3", "samplingRate": 44100, "bitRate": 224, "songs": 2},
        {"suffix": "mp3", "samplingRate": 22050, "bitRate": 96, "songs": 1},
        {"suffix": "opus", "samplingRate": 48000, "bitRate": 160, "songs": 1},
    ]


def test_a_file_whose_server_sends_no_bit_depth_is_keyed_as_a_lossy_one_is():
    """A Navidrome too old for OpenSubsonic's fields: a FLAC with no bit depth and no sampling rate is still a kind
    - its suffix, and the mean bit rate, which is all that is known."""
    songs = [{"albumId": "al-1", "suffix": "flac", "bitRate": 900}, {"albumId": "al-1", "suffix": "flac", "bitRate": 1000}]

    assert album_files(songs)["al-1"]["kinds"] == [{"suffix": "flac", "bitRate": 950, "songs": 2}]


# ---------------------------------------------------------------- odd values

def test_a_suffix_is_lower_cased_and_one_that_is_not_a_string_is_empty():
    songs = [flac("al-1", suffix="FLAC"), flac("al-1", suffix="Flac"), flac("al-1", suffix=None), flac("al-1", suffix=7)]
    missing = {"albumId": "al-1", "bitDepth": 16, "samplingRate": 44100}

    assert album_files([*songs, missing])["al-1"]["kinds"] == [
        {"suffix": "", "bitDepth": 16, "samplingRate": 44100, "bitRate": 950, "songs": 3},
        {"suffix": "flac", "bitDepth": 16, "samplingRate": 44100, "bitRate": 950, "songs": 2},
    ]


@pytest.mark.parametrize("odd", [True, False, 0, -16, "16", 16.0, None, [16], {"bits": 16}])
def test_a_bit_depth_and_a_sampling_rate_count_only_as_whole_numbers_above_zero(odd):
    songs = [{"albumId": "al-1", "suffix": "flac", "bitDepth": odd, "samplingRate": odd, "bitRate": 900}]

    assert album_files(songs)["al-1"]["kinds"] == [{"suffix": "flac", "bitRate": 900, "songs": 1}]


@pytest.mark.parametrize("odd", [True, False, 0, -320, "320", 320.0, None, [320]])
def test_a_bit_rate_counts_only_as_a_whole_number_above_zero(odd):
    songs = [lossy("al-1", 128), {**lossy("al-1", None), "bitRate": odd}]

    assert album_files(songs)["al-1"]["kinds"] == [{"suffix": "mp3", "samplingRate": 44100, "bitRate": 128, "songs": 2}]


def test_a_boolean_is_never_a_number_here():
    """Python's True is an int: a bit depth of True must not make a kind of 1-bit files, nor a size of True a byte."""
    [entry] = album_files([{"albumId": "al-1", "suffix": "flac", "bitDepth": True, "samplingRate": True,
                            "bitRate": True, "size": True}]).values()

    assert entry == {"kinds": [{"suffix": "flac", "songs": 1}], "songs": 1}


def test_the_size_is_the_sum_of_the_sizes_said_and_zero_is_a_size():
    songs = [flac("al-1", size=100), flac("al-1", size=0), flac("al-1", size=None), flac("al-1", size=23)]
    odd = [{**flac("al-1", size=None), "size": value} for value in (True, -5, "40", 40.0, None)]

    assert album_files([*songs, *odd])["al-1"]["size"] == 123
    assert album_files([flac("al-2", size=0)])["al-2"]["size"] == 0


def test_no_song_saying_a_size_leaves_it_out():
    answer = album_files([flac("al-1", size=None), {**flac("al-1", size=None), "size": "big"}])

    assert answer == {"al-1": {"kinds": [{"suffix": "flac", "bitDepth": 16, "samplingRate": 44100, "bitRate": 950, "songs": 2}], "songs": 2}}


def test_a_size_past_32_bits_is_summed_whole():
    assert album_files([flac("al-1", size=3_000_000_000), flac("al-1", size=3_000_000_000)])["al-1"]["size"] == 6_000_000_000


@pytest.mark.parametrize("album", [None, 7, True, "", ["al-1"], 1.5])
def test_a_song_with_no_album_id_is_not_counted(album):
    songs = [flac("al-1"), {**flac("al-1"), "albumId": album}]
    del_id = {key: value for key, value in flac("al-1").items() if key != "albumId"}

    assert album_files([*songs, del_id]) == {
        "al-1": {"kinds": [{"suffix": "flac", "bitDepth": 16, "samplingRate": 44100, "bitRate": 950, "songs": 1}], "size": 30_000_000,
                 "songs": 1}}


def test_what_is_not_a_song_is_skipped_and_nothing_is_an_empty_answer():
    assert album_files([]) == {}
    assert album_files(["a song", None, 7, ["al-1"]]) == {}
    assert list(album_files(["a song", flac("al-1"), None])) == ["al-1"]


def test_the_songs_handed_in_are_left_as_they_were():
    songs = [flac("al-1", suffix="FLAC"), lossy("al-1", 320)]
    before = [dict(song) for song in songs]

    album_files(songs)

    assert songs == before


# ---------------------------------------------------------------- the cap

def test_at_most_eight_kinds_are_kept_most_songs_first_and_the_albums_songs_still_count_the_rest():
    assert KINDS_MAX == 8
    #? eleven kinds: sampling rate 1000 * n has n songs
    songs = [flac("al-1", 16, 1000 * n, size=1) for n in range(1, 12) for _ in range(n)]

    entry = album_files(songs)["al-1"]

    assert [(kind["samplingRate"], kind["songs"]) for kind in entry["kinds"]] == [(1000 * n, n) for n in range(11, 3, -1)]
    assert entry["songs"] == 66 and entry["size"] == 66
    assert sum(kind["songs"] for kind in entry["kinds"]) == 60  # the three dropped kinds' six songs


# ---------------------------------------------------------------- the route: its answer

def albums_of(client: TestClient, scope: str = "store") -> dict:
    answer = client.get(f"{FILES}?scope={scope}")
    assert answer.status_code == 200, answer.text
    assert set(answer.json()) == {"albums"}
    return answer.json()["albums"]


def test_the_store_is_every_album_with_its_files_summed_up(shuffling):
    albums = albums_of(signed_in(shuffling, "james"))

    #? the Shuffler's 450 songs: albums of ten, 16-bit 44.1 kHz FLAC, song n of 30,000,000 + n bytes
    assert list(albums) == sorted(f"al-{n}" for n in range(45))
    assert albums["al-3"] == {"kinds": [{"suffix": "flac", "bitDepth": 16, "samplingRate": 44100, "bitRate": 935, "songs": 10}],
                              "size": sum(30_000_000 + n for n in range(30, 40)), "songs": 10}
    assert all(set(entry) == {"kinds", "size", "songs"} for entry in albums.values())
    assert albums == album_files(shuffling.fake.library)


def test_an_album_of_mixed_files_says_each_kind(shuffling):
    library = shuffling.fake.library
    for n in (30, 31, 32):
        library[n].update({"suffix": "mp3", "bitDepth": 0, "bitRate": (192, 256, 320)[n - 30], "contentType": "audio/mpeg"})
    library[33].update({"bitDepth": 24, "samplingRate": 96000})
    for n in (34, 35):
        del library[n]["size"]

    entry = albums_of(signed_in(shuffling, "james"))["al-3"]

    assert entry["kinds"] == [
        {"suffix": "flac", "bitDepth": 16, "samplingRate": 44100, "bitRate": 937, "songs": 6},
        {"suffix": "mp3", "samplingRate": 44100, "bitRate": 256, "songs": 3},
        {"suffix": "flac", "bitDepth": 24, "samplingRate": 96000, "bitRate": 933, "songs": 1},
    ]
    assert entry["size"] == sum(30_000_000 + n for n in (30, 31, 32, 33, 36, 37, 38, 39)) and entry["songs"] == 10


def test_the_album_index_answers_what_it_always_did(shuffling):
    """The files are this route's alone: /album_index carries none of it, asked before or after."""
    james = signed_in(shuffling, "james")
    before = james.get("/deadwax/navidrome/album_index?scope=store").json()
    albums_of(james)
    after = james.get("/deadwax/navidrome/album_index?scope=store").json()

    assert before == after and set(before) == {"albums", "truncated"}
    assert all(set(album) <= set(navidrome_routes.INDEX_FIELDS) for album in after["albums"])
    #? and the ids this answers by are the index's own - an album with no song read (the fake's two) has no entry
    listed = {album["id"] for album in after["albums"]}
    assert set(albums_of(james)) == {album for album in listed if album.startswith("al-")} and len(listed) == 47


# ---------------------------------------------------------------- the ETag

def test_the_answer_carries_an_etag_and_an_unchanged_one_is_a_304(shuffling):
    james = signed_in(shuffling, "james")

    first = james.get(f"{FILES}?scope=store")
    again = james.get(f"{FILES}?scope=store")
    held = james.get(f"{FILES}?scope=store", headers={"If-None-Match": first.headers["etag"]})

    assert first.headers["cache-control"] == "no-cache" and first.headers["etag"].startswith('"')
    assert first.headers["content-type"] == "application/json"
    assert again.headers["etag"] == first.headers["etag"] and again.content == first.content
    assert held.status_code == 304 and held.content == b"" and held.headers["etag"] == first.headers["etag"]
    assert held.headers["cache-control"] == "no-cache"


def test_the_tag_is_the_same_whatever_order_navidrome_lists_the_songs_in(shuffling):
    james = signed_in(shuffling, "james")
    first = james.get(f"{FILES}?scope=store")

    navidrome_routes.forget_shuffles()
    shuffling.fake.library.reverse()
    again = james.get(f"{FILES}?scope=store", headers={"If-None-Match": first.headers["etag"]})

    assert again.status_code == 304


def test_a_file_that_changed_is_a_new_tag_once_the_songs_are_read_again(shuffling, monkeypatch):
    james = signed_in(shuffling, "james")
    first = james.get(f"{FILES}?scope=store")
    shuffling.fake.library[0].update({"bitDepth": 24, "samplingRate": 96000})

    #? the songs are the Shuffle's kept list: within its ten minutes the answer is from before the change...
    kept = james.get(f"{FILES}?scope=store", headers={"If-None-Match": first.headers["etag"]})
    assert kept.status_code == 304

    #? ...and after them it is read again
    monkeypatch.setattr(navidrome_routes, "SHUFFLE_LIST_TTL_S", 0)
    after = james.get(f"{FILES}?scope=store", headers={"If-None-Match": first.headers["etag"]})
    assert after.status_code == 200 and after.headers["etag"] != first.headers["etag"]
    assert after.json()["albums"]["al-0"]["kinds"] == [
        {"suffix": "flac", "bitDepth": 16, "samplingRate": 44100, "bitRate": 905, "songs": 9},
        {"suffix": "flac", "bitDepth": 24, "samplingRate": 96000, "bitRate": 900, "songs": 1},
    ]


def test_an_asker_who_takes_no_gzip_is_sent_the_same_answer_plain(shuffling):
    james = signed_in(shuffling, "james")
    packed = james.get(f"{FILES}?scope=store")
    plain = james.get(f"{FILES}?scope=store", headers={"Accept-Encoding": "identity"})

    assert packed.headers["content-encoding"] == "gzip" and "content-encoding" not in plain.headers
    assert plain.json() == packed.json() and plain.headers["etag"] == packed.headers["etag"]


# ---------------------------------------------------------------- who is asked

def test_yours_is_the_albums_you_starred_asked_as_you(shuffling):
    shuffling.fake.starred("ethan").update({"al-3", "al-7"})
    shuffling.fake.starred("james").add("al-1")

    albums = albums_of(signed_in(shuffling, "ethan"), "yours")

    assert list(albums) == ["al-3", "al-7"] and all(entry["songs"] == 10 for entry in albums.values())
    assert {user for user, _ in shuffling.fake.asked("getAlbumList2")} == {"ethan"}
    assert {user for user, _ in shuffling.fake.asked("search3")} == {"ethan"}
    assert [q["type"] for _, q in shuffling.fake.asked("getAlbumList2")] == ["starred"]


def test_each_persons_answer_is_their_own(shuffling):
    shuffling.fake.starred("ethan").add("al-3")
    shuffling.fake.starred("james").update({"al-1", "al-2"})

    assert list(albums_of(signed_in(shuffling, "ethan"), "yours")) == ["al-3"]
    assert list(albums_of(signed_in(shuffling, "james"), "yours")) == ["al-1", "al-2"]


def test_the_store_is_asked_as_the_asker_too(shuffling):
    assert len(albums_of(signed_in(shuffling, "ethan"))) == 45
    assert {user for user, _ in shuffling.fake.asked("search3")} == {"ethan"}
    assert shuffling.fake.asked("getAlbumList2") == []


def test_with_logins_off_yours_is_the_store_asked_as_the_shared_account(shuffling, monkeypatch):
    """More albums than /album_index's `yours` lists then, never fewer: the app reads by the ids it lists."""
    monkeypatch.setattr(Config, "AUTH_MODE", "off")
    shuffling.fake.starred("demo").add("al-4")

    albums = albums_of(TestClient(shuffling.app), "yours")

    assert len(albums) == 45 and "al-4" in albums
    assert shuffling.fake.asked("getAlbumList2") == []
    assert {user for user, _ in shuffling.fake.asked("search3")} == {"demo"}


def test_the_break_glass_admins_yours_is_the_store_as_the_shared_account(shuffling):
    glass = signed_in(shuffling, auth.BREAK_GLASS_USER)

    assert len(albums_of(glass, "yours")) == 45
    assert shuffling.fake.asked("getAlbumList2") == []
    assert {user for user, _ in shuffling.fake.asked("search3")} == {"demo"}


def test_a_refused_login_is_the_401_that_ends_the_session(shuffling):
    ethan = signed_in(shuffling, "ethan")
    shuffling.fake.passwords["ethan"] = "changed"

    answer = ethan.get(f"{FILES}?scope=yours")

    assert answer.status_code == 401 and answer.json()["detail"] == auth.LOGIN_GONE
    #? and nothing kept answers him afterwards
    assert ethan.get(f"{FILES}?scope=store").status_code == 401


def test_with_logins_on_the_files_need_a_session(shuffling):
    assert TestClient(shuffling.app).get(f"{FILES}?scope=store").status_code == 401
    assert shuffling.fake.asked("search3") == []


@pytest.mark.parametrize("path", [FILES, f"{FILES}?scope=frequent", f"{FILES}?scope=", f"{FILES}?scope=STORE"])
def test_a_scope_outside_the_two_is_refused_before_navidrome_is_asked(shuffling, path):
    client = signed_in(shuffling, "james")
    shuffling.fake.calls.clear()

    assert client.get(path).status_code == 422
    assert shuffling.fake.calls == []


def test_nothing_the_app_sends_reaches_navidrome_but_the_scope(shuffling):
    signed_in(shuffling, "ethan").get(f"{FILES}?scope=store&query=x&songCount=5&songOffset=9&u=james&musicFolderId=2&f=xml")

    [(user, q)] = shuffling.fake.asked("search3")
    assert user == "ethan"
    assert (q["query"], q["songCount"], q["songOffset"], q["f"]) == ("", str(navidrome_routes.SCAN_PAGE), "0", "json")
    assert "musicFolderId" not in q


# ---------------------------------------------------------------- failures

def test_a_navidrome_that_cant_be_reached_answers_as_every_route_does(shuffling):
    james = signed_in(shuffling, "james")
    james.get("/deadwax/navidrome/status")
    shuffling.fake.down = True

    answer = james.get(f"{FILES}?scope=store")

    assert answer.status_code == 502 and "couldn't be reached" in answer.json()["detail"]
    assert "albums" not in answer.json()


def test_a_page_of_songs_that_fails_fails_the_whole_answer_in_navidromes_words(shuffling, monkeypatch):
    """Never the files of part of a library: the third page failing is no answer at all - and nothing is kept of it."""
    monkeypatch.setattr(navidrome_routes, "SCAN_PAGE", 100)
    james = signed_in(shuffling, "james")
    real = shuffling.fake.handle

    def third_page_fails(request):
        if request.url.path.endswith("search3") and "songOffset=200" in str(request.url):
            return httpx.Response(200, json=failed(0, "database is locked"))
        return real(request)

    navidrome.client = httpx.AsyncClient(transport=httpx.MockTransport(third_page_fails), base_url=f"{NAVIDROME}/rest")
    answer = james.get(f"{FILES}?scope=store")
    navidrome.client = httpx.AsyncClient(transport=httpx.MockTransport(real), base_url=f"{NAVIDROME}/rest")

    assert answer.status_code == 502 and "database is locked" in answer.json()["detail"]
    assert "albums" not in answer.json()
    assert len(albums_of(james)) == 45


def test_a_library_too_big_to_read_is_the_shuffles_own_413(shuffling, monkeypatch):
    monkeypatch.setattr(navidrome_routes, "SHUFFLE_MAX", 100)

    answer = signed_in(shuffling, "james").get(f"{FILES}?scope=store")

    assert answer.status_code == 413 and answer.json()["detail"] == navidrome_routes.SHUFFLE_TOO_BIG


# ---------------------------------------------------------------- one read, shared with the Shuffle

def test_the_songs_are_read_once_between_this_and_the_shuffle(shuffling):
    james = signed_in(shuffling, "james")

    albums_of(james)
    assert len(shuffling.fake.asked("search3")) == 1
    assert james.get(f"{SHUFFLE}?scope=store").json()["total"] == 450
    albums_of(james)
    assert len(shuffling.fake.asked("search3")) == 1, "the Shuffle and a second ask answered from the songs kept"


def test_a_shuffles_songs_carry_the_two_fields_this_sums_up(shuffling):
    """`size` and `bitRate` are kept of every song (SHUFFLE_FIELDS) so this route has them - as Navidrome sent them."""
    james = signed_in(shuffling, "james")
    page = james.get(f"{SHUFFLE}?scope=store").json()["songs"]

    assert {"size", "bitRate"} <= set(navidrome_routes.SHUFFLE_FIELDS)
    sent = {song["id"]: song for song in shuffling.fake.library}
    assert all((song["size"], song["bitRate"]) == (sent[song["id"]]["size"], sent[song["id"]]["bitRate"]) for song in page)
