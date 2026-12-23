"""
The replace itself (F4a, commit B and its review; notes/audio-check.md "F4 - Find another copy"): src/replace_copy.py's writer -
the ninth to the library - which no route reaches yet. A downloaded copy's songs take the old songs' places one
for one: staged beside them by copy under names nothing reads as music, given the old songs' tags and pictures,
and only when every one is whole renamed over the old, a song at a time.

Everything here is real: small FLAC files encoded by tests/test_flac_mp4.py (each seed its own audio, with the
MD5 of it in STREAMINFO), tagged by the real organizer and by mutagen, in a library and a slskd folder on a temp
folder; the real plan_organization finds and pairs the download. A stop is a BaseException raised at a chosen
step, so no handler of the writer's runs - as a killed process leaves it.
"""

import asyncio
import os
import shutil
import threading
from contextlib import AsyncExitStack
from pathlib import Path

import pytest
from mutagen.flac import FLAC, Picture, SeekPoint, SeekTable

from src import audio_check, organizer, replace_copy, store_index
from src.config import Config
from src.replace_copy import (ALBUM, COPY, DONE, HELD, PENDING, REFUSED, REPLACE, SERVER, WAIT, audio_id, carried,
                              clear_staged, execute_replace, passes, plan_replace, snapshot, staged_name)
from tests.test_damaged_downloads import FOLDERS, RELEASE, TITLES, TRACKS, files_of, lay_down, song, stale

PATH = "Dummy Band/Album (2001)"
NAMES = [f"0{n} - {title}.flac" for n, title in enumerate(TITLES, 1)]
PEER = "sofaking"
COVER = bytes([0xFF, 0xD8, 0xFF, 0xE0]) + bytes(range(256)) * 300
#? what a hand left on the old songs beside the organizer's own tags, in this order: a key twice, in two
#? spellings; words that aren't ASCII; and what describes the OLD audio and the encoder that made the old file
#? what the new file says of itself, and so keeps (own): its channel mask and its ENCODER comment
ITS_OWN = [b"WAVEFORMATEXTENSIBLE_CHANNEL_MASK=0x0003", b"encoder=NewEncoder 2.0 -8"]
BY_HAND = [("GENRE", "Trip Hop"), ("genre", "Dub"), ("COMMENT", "bought in Kraków — mine"),
           ("REPLAYGAIN_TRACK_GAIN", "-7.02 dB"), ("replaygain_album_peak", "0.988"), ("R128_TRACK_GAIN", "-256"),
           ("WAVEFORMATEXTENSIBLE_CHANNEL_MASK", "0x060f"), ("Mood", "late"), ("ENCODER", "OldEncoder 0.9 -5")]


class Killed(BaseException):
    """The process stopped here: nothing after it ran, no handler, no clean-up."""


@pytest.fixture
def world(tmp_path, monkeypatch):
    downloads, library = tmp_path / "downloads", tmp_path / "music"
    downloads.mkdir()
    library.mkdir()
    monkeypatch.setattr(Config, "SLSKD_DOWNLOAD_PATH", str(downloads))
    monkeypatch.setattr(Config, "LIBRARY_PATH", str(library))
    monkeypatch.setattr(store_index, "_ALBUM_LOCKS", {})
    monkeypatch.setattr(store_index, "_SONGS_LOCKS", {})
    monkeypatch.setattr(store_index, "_REPLACING", set())
    return downloads, library


def old_album(library: Path, songs=(1, 2, 3), path: str = PATH, by_hand: bool = True) -> Path:
    """The album as it is in the library: each song tagged as a filing tags it, then edited by hand - with a
    cover and a back in it, an encoder's name and a seek table of its own."""
    folder = library / path
    folder.mkdir(parents=True)
    for n in songs:
        target = folder / NAMES[n - 1]
        target.write_bytes(song(n))
        organizer.write_tags(target, RELEASE, TRACKS[n - 1])
        if by_hand:
            audio = FLAC(str(target))
            audio.tags.vendor = "OldEncoder 0.9"
            audio.tags.extend(BY_HAND)
            for kind, data in ((3, COVER), (4, COVER[::-1])):
                picture = Picture()
                picture.type, picture.mime, picture.desc, picture.data = kind, "image/jpeg", f"picture {kind}", data
                picture.width, picture.height, picture.depth = 600, 600, 24
                audio.add_picture(picture)
            seek_table(audio, [SeekPoint(0, 0, 4096)])
            audio.save()
    return folder


def seek_table(audio: FLAC, points: list) -> None:
    if audio.seektable is None:
        audio.seektable = SeekTable(None)
        audio.metadata_blocks.append(audio.seektable)
    audio.seektable.seekpoints = points


def new_copy(downloads: Path, songs=(1, 2, 3), seed: int = 1, **lay) -> dict:
    """Another copy from PEER as slskd leaves it (its own audio: seed 1), and the job that asked for it."""
    written = lay_down(downloads, PEER, seed=seed, **lay)
    folder = downloads / FOLDERS[PEER]
    for n in (1, 2, 3):
        if n not in songs:
            (folder / NAMES[n - 1]).unlink()
    for name in written:
        if (folder / name).suffix == ".flac" and (folder / name).exists() and not lay.get("damaged"):
            own(folder / name)
    return {"id": 7, "username": PEER, "directory": f"share\\{FOLDERS[PEER]}", "release": RELEASE,
            "files": [entry for n, entry in enumerate(files_of(PEER), 1) if n in songs]}


def own(path: Path) -> None:
    """What is the new file's own: its encoder's name, its channel mask, a seek table - and the sharer's tags."""
    stamp = path.stat().st_mtime
    audio = FLAC(str(path))
    if audio.tags is None:
        audio.add_tags()
    audio.tags.vendor = "NewEncoder 2.0"
    audio.tags.extend([("TITLE", "the sharer's title"), ("WAVEFORMATEXTENSIBLE_CHANNEL_MASK", "0x0003"),
                       ("REPLAYGAIN_TRACK_GAIN", "+1.00 dB"), ("encoder", "NewEncoder 2.0 -8")])
    seek_table(audio, [SeekPoint(0, 0, 4096), SeekPoint(4096, 100, 4096)])
    audio.save()
    os.utime(path, (stamp, stamp))


def parts(path) -> tuple[dict[int, list[bytes]], bytes]:
    """A FLAC file's metadata blocks by type, each as its own bytes, and the audio frames after them."""
    data = Path(path).read_bytes()
    assert data[:4] == b"fLaC"
    at, found = 4, {}
    while True:
        header, length = data[at], int.from_bytes(data[at + 1:at + 4], "big")
        found.setdefault(header & 0x7F, []).append(data[at + 4:at + 4 + length])
        at += 4 + length
        if header & 0x80:
            return found, data[at:]


def comments(block: bytes) -> tuple[bytes, list[bytes]]:
    """A VORBIS_COMMENT block's vendor string and its comments, each as the bytes it is."""
    size = int.from_bytes(block[:4], "little")
    vendor, at = block[4:4 + size], 4 + size
    count, at = int.from_bytes(block[at:at + 4], "little"), at + 4
    listed = []
    for _ in range(count):
        size = int.from_bytes(block[at:at + 4], "little")
        listed.append(block[at + 4:at + 4 + size])
        at += 4 + size
    return vendor, listed


def everything(root: Path) -> dict[str, bytes]:
    return {str(p.relative_to(root)): p.read_bytes() for p in sorted(root.rglob("*")) if p.is_file()}


def plan(job, world, old, new=None, **more):
    downloads, library = world
    return plan_replace(job, more.pop("path", PATH), old, new, str(downloads), str(library), **more)


def execute(job, world, old, new, **more):
    downloads, library = world
    return execute_replace(job, more.pop("path", PATH), old, new, str(downloads), str(library), **more)


def checked(world, **copy):
    """The usual start: the old album, another copy downloaded, and both snapshots as the check would keep them."""
    downloads, library = world
    folder = old_album(library)
    old = snapshot(folder)
    job = new_copy(downloads, **copy)
    first = plan(job, world, old)
    assert first["ok"], first["refusal"]
    return folder, old, job, first["new"]


# ================================================================ what a song is

def test_a_songs_audio_id_is_its_audio_key_and_survives_a_retag_and_a_rename(tmp_path):
    path = tmp_path / "a.flac"
    path.write_bytes(song(1))
    before = audio_id(path)
    organizer.write_tags(path, RELEASE, TRACKS[0])
    path.rename(tmp_path / "b.flac")

    assert before.startswith("s:") and audio_id(tmp_path / "b.flac") == before
    assert before == audio_check.file_key(replace_copy.streaminfo_of(tmp_path / "b.flac"), 0, 0), "the check's own key"
    (tmp_path / "c.flac").write_bytes(song(2))
    assert audio_id(tmp_path / "c.flac") != before
    (tmp_path / "d.mp3").write_bytes(b"ID3 not a flac")
    assert audio_id(tmp_path / "d.mp3") is None and audio_id(tmp_path / "nothing.flac") is None


def test_a_flac_with_no_md5_still_has_an_id_and_is_never_the_same_audio(tmp_path):
    data = bytearray(song(1))
    data[26:42] = bytes(16)  # STREAMINFO's MD5: an encoder that skipped it
    (tmp_path / "a.flac").write_bytes(data)

    found = audio_id(tmp_path / "a.flac")

    assert found.startswith("z:") and len(found) == 66
    songs = [{"old_id": found, "new_id": found, "flac": True, "verdict": audio_check.Verdict(kind="nothing")}]
    assert passes(songs)["decision"] == REPLACE, "identical ids, but nothing says they are the same audio"


def test_a_snapshot_is_each_song_by_name_and_the_staged_names_are_no_songs(world):
    folder = old_album(world[1])
    (folder / "cover.jpg").write_bytes(COVER)
    (folder / staged_name(NAMES[0], 7)).write_bytes(song(9))
    (folder / (staged_name(NAMES[1], 7) + ".part")).write_bytes(song(9)[:500])

    taken = snapshot(folder)

    assert sorted(taken) == NAMES and all(value.startswith("s:") for value in taken.values())
    #? nothing that reads a folder for music sees a staged song: not the organizer, not the store index
    assert [entry["name"] for entry in organizer.existing_tracks(folder)] == NAMES
    #? and only this job's are cleared, whole or part - never another job's, nor a hidden file of anyone else's
    #? that happens to end the same way
    others = [staged_name(NAMES[2], 8), staged_name(NAMES[2], 17), ".notes.deadwax-new-7", ".DS_Store"]
    for name in others:
        (folder / name).write_bytes(b"not this job's")
    assert clear_staged(folder, 7) == 2
    assert sorted(p.name for p in folder.iterdir() if p.name.startswith(".")) == sorted(others)


def test_a_staged_name_is_hidden_short_and_no_songs_whatever_the_song_is_called():
    long = "01 - " + "K" * 235 + ".flac"
    names = [staged_name(name, 7) for name in (NAMES[0], NAMES[1], long, "ĉu ne — 曲.flac")]

    assert len(long.encode()) == 245 and len(set(names)) == 4
    for name in names:
        assert name.startswith(".") and name.endswith(".deadwax-new-7") and len(name) == 31
        assert replace_copy.file_extension(name) not in replace_copy.AUDIO_EXTENSIONS
        assert replace_copy.file_extension(name + ".part") not in replace_copy.AUDIO_EXTENSIONS
    assert staged_name(NAMES[0], 7) != staged_name(NAMES[0], 8), "it names the job"


# ================================================================ the tags carried over

def test_the_comments_carried_are_the_old_songs_less_what_describes_its_audio():
    old = [("TITLE", "Krakow"), *BY_HAND, ("r128_album_gain", "-300"), ("ReplayGain_Reference_Loudness", "89 dB")]
    new = [("TITLE", "theirs"), ("Encoder", "theirs 2.0"), ("waveformatextensible_channel_mask", "0x0003"),
           ("REPLAYGAIN_TRACK_GAIN", "+1 dB"), ("ENCODERSETTINGS", "theirs, and no ENCODER")]

    #? the old file's ENCODER says what made the OLD file: the new one keeps its own, as it keeps its mask
    assert carried(old, new) == [("TITLE", "Krakow"), ("GENRE", "Trip Hop"), ("genre", "Dub"),
                                 ("COMMENT", "bought in Kraków — mine"), ("Mood", "late"),
                                 ("Encoder", "theirs 2.0"), ("waveformatextensible_channel_mask", "0x0003")]
    assert carried(old, []) == carried(old, new)[:-2], "and a new file that names no encoder is given none"


def test_a_replaced_song_is_the_new_audio_with_the_old_songs_tags_and_pictures_byte_for_byte(world):
    downloads, library = world
    folder, old, job, new = checked(world)
    before = {name: parts(folder / name) for name in NAMES}
    sources = {name: parts(downloads / FOLDERS[PEER] / name) for name in NAMES}
    os.chmod(folder / NAMES[0], 0o640)
    modes = {name: (folder / name).stat().st_mode for name in NAMES}

    results = execute(job, world, old, new)

    assert (results["refusal"], results["failed"], results["replaced"], results["filled"]) == (None, None, 3, 0)
    assert sorted(p.name for p in folder.iterdir()) == NAMES, "the same names, and nothing beside them"
    for name in NAMES:
        (was, _), (theirs, frames), (now, audio) = before[name], sources[name], parts(folder / name)
        #? the sound: every frame, and STREAMINFO - its rate, depth, length and the audio's own MD5
        assert audio == frames and now[0] == theirs[0] and now[0] != was[0]
        #? the pictures: each block the old song had, as it was
        assert now[6] == was[6] and len(now[6]) == 2
        #? the comments: the old song's own bytes, in its order, less its levels and its channel mask...
        vendor, listed = comments(now[4][0])
        kept = [c for c in comments(was[4][0])[1]
                if not c.lower().startswith((b"replaygain_", b"r128_", b"waveformatextensible_channel_mask", b"encoder="))]
        assert listed == kept + ITS_OWN and b"ENCODER=OldEncoder 0.9 -5" in comments(was[4][0])[1]
        assert b"GENRE=Trip Hop" in listed and b"genre=Dub" in listed and "COMMENT=bought in Kraków — mine".encode() in listed
        assert listed.index(b"GENRE=Trip Hop") + 1 == listed.index(b"genre=Dub"), "a key twice, in its two spellings, in order"
        assert not any(b"sharer" in c for c in listed), "none of the sharer's tags"
        #? ...and what is the new file's own: its encoder's name, its seek table
        assert vendor == b"NewEncoder 2.0" and now[3] == theirs[3] and now[3] != was[3]
        assert (folder / name).stat().st_mode == modes[name]
    assert snapshot(folder) == new
    #? the download is gone from slskd's folder, as after a filing
    assert results["removed_dirs"] == [str(downloads / FOLDERS[PEER])] and everything(downloads) == {}


def test_an_old_song_with_no_tags_at_all_leaves_the_new_one_with_none(world):
    downloads, library = world
    folder = old_album(library, by_hand=False)
    stripped = FLAC(str(folder / NAMES[0]))
    stripped.delete()
    stripped.save()
    #? the organizer still knows it by its name; the other two say which release the folder is
    old, job = snapshot(folder), new_copy(downloads)
    new = plan(job, world, old)["new"]

    assert execute(job, world, old, new)["replaced"] == 3
    assert [c for c in comments(parts(folder / NAMES[0])[0][4][0])[1]] == ITS_OWN
    assert FLAC(str(folder / NAMES[1]))["title"] == ["Glass"]


# ================================================================ what passes

#? what each finding rests on, as judge() would have left it - the album's evidence reads them
EVIDENCE = {"lossy": {"cliff_hz": 16000, "rate": 44100, "bits": 16}, "upsampled": {"cliff_hz": 22000, "rate": 96000, "bits": 24},
            "padded": {"rate": 44100, "bits": 24, "bits_used": 16}, "borderline": {"cliff_hz": 20500, "rate": 44100}}


def verdict(kind="nothing", *findings, borderline=False):
    return audio_check.Verdict(kind=kind, findings=tuple(findings), borderline=borderline, **EVIDENCE.get(kind, {}))


def judged(count=12, **verdicts):
    """`count` songs of another copy, each judged clean but those given: judged(lossy=5, borderline=1)."""
    kinds = [kind for kind, many in verdicts.items() for _ in range(many)]
    songs = []
    for n in range(count):
        kind = kinds[n] if n < len(kinds) else "nothing"
        found = {"borderline": verdict("borderline", borderline=True), "unjudged": None,
                 "unreadable": audio_check.unreadable("a depth nothing here opens"), "same": verdict(),
                 "nothing": verdict()}[kind] if kind not in audio_check.FLAGGING else verdict(kind, kind)
        songs.append({"old": f"{n:02d}.flac", "old_id": f"s:old{n}", "flac": True, "verdict": found,
                      "new_id": f"s:old{n}" if kind == "same" else f"s:new{n}"})
    return songs


def test_a_copy_whose_every_song_was_judged_clean_replaces():
    answer = passes(judged())

    assert (answer["decision"], answer["why"]) == (REPLACE, None)
    assert (answer["album"]["judged"], answer["album"]["suspect"], answer["album"]["flagged"]) == (12, 0, False)


@pytest.mark.parametrize("verdicts, decision, why", [
    #? the album's own flag takes half its songs: refused, with the finding it is flagged for
    ({"lossy": 6}, REFUSED, "lossy"), ({"lossy": 12}, REFUSED, "lossy"),
    ({"padded": 7}, REFUSED, "padded"), ({"upsampled": 6}, REFUSED, "upsampled"),
    ({"lossy": 2, "padded": 4}, REFUSED, "padded"),
    #? under half - 5 lossy of 12 flags no album, and must never replace by itself: held
    ({"lossy": 5}, HELD, "findings"), ({"lossy": 1}, HELD, "findings"), ({"padded": 1, "borderline": 3}, HELD, "findings"),
    ({"borderline": 1}, HELD, "borderline"), ({"borderline": 12}, HELD, "borderline"),
    ({"unjudged": 1}, HELD, "unjudged"), ({"unreadable": 1}, HELD, "unjudged"), ({"unjudged": 12}, HELD, "unjudged"),
    #? the same audio by half or more of the songs: known before anything is measured
    ({"same": 6}, REFUSED, "same"), ({"same": 12}, REFUSED, "same"), ({"same": 5}, REPLACE, None),
    ({"same": 6, "lossy": 6}, REFUSED, "same"),
])
def test_what_passes(verdicts, decision, why):
    answer = passes(judged(**verdicts))
    assert (answer["decision"], answer["why"]) == (decision, why)


def test_the_same_audio_is_refused_with_nothing_measured_yet():
    songs = [{**entry, "verdict": None} for entry in judged(same=6)]
    assert passes(songs) == {"decision": REFUSED, "why": "same", "album": None}


def test_a_copy_that_isnt_whole_or_isnt_flac_is_refused_whatever_else():
    lacking = judged()
    lacking[3].update(new_id=None, verdict=None)
    mp3 = judged()
    mp3[3].update(flac=False, new_id=None, verdict=None)

    assert passes(lacking) == {"decision": REFUSED, "why": "incomplete", "album": None}
    assert passes(mp3) == {"decision": REFUSED, "why": "not_flac", "album": None}
    assert passes([])["why"] == "incomplete"


def test_songs_the_old_copy_lacked_are_judged_with_the_rest():
    assert passes(judged(count=4), also=[verdict(), verdict()])["decision"] == REPLACE
    assert passes(judged(count=4), also=[verdict("lossy", "lossy")])["decision"] == HELD
    assert passes(judged(count=4), also=[None])["why"] == "unjudged"
    #? 4 lossy of 8 with them: the album the copy would make is flagged
    assert passes(judged(count=4), also=[verdict("lossy", "lossy")] * 4)["why"] == "lossy"


# ================================================================ the plan

def test_the_plan_pairs_each_new_song_with_the_old_one_it_replaces_and_touches_nothing(world):
    downloads, library = world
    folder = old_album(library)
    old, job = snapshot(folder), new_copy(downloads)
    library_before, downloads_before = everything(library), everything(downloads)

    made = plan(job, world, old)

    assert (made["ok"], made["refusal"], made["gaps"], made["spare"]) == (True, None, [], [])
    assert [(s["old"], Path(s["source"]).name, s["state"], s["flac"]) for s in made["songs"]] == \
        [(name, name, PENDING, True) for name in NAMES]
    assert [s["old_id"] for s in made["songs"]] == [old[name] for name in NAMES]
    assert made["new"] == {name: audio_id(downloads / FOLDERS[PEER] / name) for name in NAMES}
    assert [Path(s["staged"]).name for s in made["songs"]] == [staged_name(name, 7) for name in NAMES]
    assert made["source_dirs"] == [str(downloads / FOLDERS[PEER])]
    assert (everything(library), everything(downloads)) == (library_before, downloads_before)
    #? and what passes() is handed: nothing shared with the old copy
    assert passes([{**s, "verdict": verdict()} for s in made["songs"]])["decision"] == REPLACE


def nothing_written(world, job, old, new, about, words, why=None, **more):
    """The plan refuses with these words, and the execute - which makes the plan again itself - writes nothing."""
    downloads, library = world
    before = everything(library), everything(downloads)
    made = plan(job, world, old, new, **more)
    assert made["ok"] is False and (made["refusal"]["about"], made["refusal"]["why"]) == (about, why), made["refusal"]
    assert words in made["refusal"]["words"], made["refusal"]["words"]
    results = execute(job, world, old, new or {"x": "y"}, **more)
    assert results["refusal"] is not None and (results["replaced"], results["filled"], results["failed"]) == (0, 0, None)
    assert (everything(library), everything(downloads)) == before
    return made


@pytest.mark.parametrize("path, words", [
    ("", "that album is not inside the library"), ("../outside", "that album is not inside the library"),
    ("Dummy Band/Nowhere", "that album is not inside the library"),
    ("Dummy Band", "that folder holds no audio, so it isn't an album"),
])
def test_only_an_album_folder_inside_the_library_is_replaced(world, path, words):
    folder, old, job, new = checked(world)
    (world[1].parent / "outside").mkdir()

    nothing_written(world, job, old, new, ALBUM, words, path=path)


def test_an_album_retagged_as_another_release_since_the_ask_is_not_replaced(world):
    folder, old, job, new = checked(world)
    for name in NAMES:
        audio = FLAC(str(folder / name))
        audio["musicbrainz_albumid"] = "another-pressing"
        audio.save()

    #? its audio is what it was, so only the release says the album is no longer the one asked about
    assert snapshot(folder) == old
    nothing_written(world, job, old, new, ALBUM, "matched to another release")


def test_an_album_that_gained_an_mp3_since_the_ask_is_not_replaced(world):
    folder, old, job, new = checked(world)
    (folder / "04 - Extra.mp3").write_bytes(b"ID3 an mp3")

    nothing_written(world, job, old, new, ALBUM, "This album isn't all FLAC")


def test_a_song_deleted_since_the_ask_ends_it(world):
    folder, old, job, new = checked(world)
    (folder / NAMES[1]).unlink()

    nothing_written(world, job, old, new, ALBUM, "02 - Glass.flac isn't in the album any more")


def test_a_song_that_is_other_audio_than_at_the_ask_ends_it(world):
    folder, old, job, new = checked(world)
    (folder / NAMES[1]).write_bytes(song(55))
    organizer.write_tags(folder / NAMES[1], RELEASE, TRACKS[1])

    nothing_written(world, job, old, new, ALBUM, "02 - Glass.flac has changed since you asked")


def test_a_song_added_since_the_ask_ends_it(world):
    folder, old, job, new = checked(world)
    (folder / "04 - Hidden.flac").write_bytes(song(56))

    nothing_written(world, job, old, new, ALBUM, "04 - Hidden.flac was added to the album since you asked")


def test_a_symlinked_song_is_refused(world):
    folder, old, job, new = checked(world)
    elsewhere = world[1].parent / "elsewhere.flac"
    (folder / NAMES[0]).rename(elsewhere)
    (folder / NAMES[0]).symlink_to(elsewhere)

    #? read through the link it is the very same song - and a rename over it would leave the real file behind
    assert snapshot(folder) == old
    nothing_written(world, job, old, new, ALBUM, f"01 - Krakow.flac {organizer.LINK_REFUSED}")
    assert (folder / NAMES[0]).is_symlink() and elsewhere.is_file()


#? (F4a, the fix after commit C) where the template WOULD file the release today is beside the point: a replace files
#? nowhere. Each of these is a folder resolve_album_dir would never name for RELEASE ("Dummy Band/Album (2001)")
ELSEWHERE = ["Dummy Band/Album (2001) {mine}", "Dummy Band/Album (2001) [Deluxe edition]", "Dummy Band, The/Album (2001)",
             "Dummy Band/Album"]


@pytest.mark.parametrize("path", ELSEWHERE, ids=["renamed by hand", "an edition in its name", "another spelling of the artist",
                                                 "an older template's name"])
@pytest.mark.parametrize("twin", [False, True], ids=["alone", "beside an untagged copy where a filing would go"])
def test_an_album_in_a_folder_the_template_wouldnt_name_pairs_every_song_and_is_replaced(world, path, twin):
    downloads, library = world
    folder = old_album(library, path=path)
    old, job = snapshot(folder), new_copy(downloads)
    if twin:
        #? an untagged copy under the very name the organizer gives the release: a filing of it would go there
        old_album(library, by_hand=False)
        for name in NAMES:
            audio = FLAC(str(library / PATH / name))
            del audio["musicbrainz_albumid"]
            audio.save()
    assert organizer.resolve_album_dir(str(library), RELEASE, quiet=True)[0] == library / PATH != folder
    others = {name: data for name, data in everything(library).items() if not name.startswith(f"{path}/")}
    theirs = {name: audio_id(downloads / FOLDERS[PEER] / name) for name in NAMES}

    made = plan(job, world, old, path=path)

    assert (made["ok"], made["refusal"], made["gaps"], made["spare"]) == (True, None, [], [])
    assert made["album_dir"] == str(folder)
    assert [(s["old"], Path(s["source"]).name, s["state"]) for s in made["songs"]] == [(name, name, PENDING) for name in NAMES]
    assert made["new"] == theirs
    results = execute(job, world, old, made["new"], path=path)

    assert (results["replaced"], results["filled"], results["failed"], results["refusal"]) == (3, 0, None, None)
    assert {name: audio_id(folder / name) for name in NAMES} == theirs
    assert sorted(p.name for p in folder.iterdir()) == NAMES and everything(downloads) == {}
    #? nothing was filed anywhere else: the folder a filing would name is as it was, there or not
    assert {name: data for name, data in everything(library).items() if not name.startswith(f"{path}/")} == others
    assert (library / PATH).exists() is twin


def test_a_song_such_an_album_lacked_is_filed_into_the_albums_own_folder(world):
    downloads, library = world
    path = ELSEWHERE[0]
    folder = old_album(library, songs=(1, 2), path=path)
    old, job = snapshot(folder), new_copy(downloads)

    made = plan(job, world, old, path=path)

    assert made["ok"] and [(Path(g["source"]).name, g["target"], g["state"]) for g in made["gaps"]] == \
        [(NAMES[2], str(folder / NAMES[2]), PENDING)]
    results = execute(job, world, old, made["new"], path=path)
    assert (results["replaced"], results["filled"], results["failed"]) == (2, 1, None)
    assert sorted(p.name for p in folder.iterdir()) == NAMES and not (library / PATH).exists()
    assert everything(downloads) == {}


def test_a_plan_of_another_folders_is_still_never_replaced_from(world, monkeypatch):
    """The guard kept: plan_replace plans against the album's own folder, so this can't arise by itself - a
    plan that answered another folder all the same replaces nothing."""
    downloads, library = world
    folder = old_album(library)
    old, job = snapshot(folder), new_copy(downloads)
    real = organizer.plan_organization

    def elsewhere(*args, **more):
        assert Path(more["into"]) == folder, "the album's own folder is what the plan is made against"
        return {**real(*args, **more), "album_dir": str(library / "Dummy Band" / "Somewhere Else")}

    monkeypatch.setattr(replace_copy, "plan_organization", elsewhere)
    nothing_written(world, job, old, None, ALBUM, "this release would be filed into")


def test_an_ordinary_filings_plan_is_what_it_was_and_never_takes_the_folder_by_itself(world, monkeypatch):
    """`into` is plan_replace's alone. Without it the folder is resolve_album_dir's, asked exactly as before -
    even with the release held in a folder of another name - and the plan is the same plan to the byte."""
    import json

    downloads, library = world
    old_album(library, path=ELSEWHERE[0])
    job = new_copy(downloads)
    asked = []
    real = organizer.resolve_album_dir

    def resolve(*args, **more):
        asked.append((args, more))
        return real(*args, **more)

    monkeypatch.setattr(organizer, "resolve_album_dir", resolve)
    usual = organizer.plan_organization(job, str(downloads), str(library))
    assert asked == [((str(library), RELEASE), {"manual": False, "job_id": 7})]
    named = organizer.plan_organization(job, str(downloads), str(library), True, frozenset(), None)
    assert json.dumps(usual, sort_keys=True, default=str) == json.dumps(named, sort_keys=True, default=str)
    assert usual["album_dir"] == str(library / PATH)
    assert [(Path(op["source"]).name, op["target"], op.get("duplicate_of")) for op in usual["operations"]
            if not op.get("companion")] == [(name, str(library / PATH / name), None) for name in NAMES]

    #? and with it: the folder asked for, resolve_album_dir not asked at all, each song the twin of the one there
    asked.clear()
    into = organizer.plan_organization(job, str(downloads), str(library), into=library / ELSEWHERE[0])
    assert asked == [] and into["album_dir"] == str(library / ELSEWHERE[0])
    assert [(op["target"], op["duplicate_of"]) for op in into["operations"]] == \
        [(str(library / ELSEWHERE[0] / name), name) for name in NAMES]
    #? everything that isn't the folder's is the same answer
    same = ("job_id", "source_dirs", "read_only_dirs", "overlap", "problems", "matched_tracks", "total_tracks", "damaged",
            "arriving", "songs")
    assert {key: into[key] for key in same} == {key: usual[key] for key in same}


def test_slskds_folder_inside_the_library_replaces_nothing(tmp_path, monkeypatch):
    library = tmp_path / "music"
    downloads = library / "downloads"
    downloads.mkdir(parents=True)
    world = (downloads, library)
    folder = old_album(library)
    old, job = snapshot(folder), new_copy(downloads)

    nothing_written(world, job, old, None, SERVER, "SLSKD_DOWNLOAD_PATH is inside LIBRARY_PATH", "overlap")


def test_a_damaged_copy_is_the_copys_refusal_with_its_songs_named(world):
    downloads, library = world
    folder = old_album(library)
    old, job = snapshot(folder), new_copy(downloads, damaged={2: stale(song(12))})

    made = nothing_written(world, job, old, None, COPY, "1 of its 3 songs damaged", "damaged")
    assert [d["file"] for d in made["damaged"]] == [NAMES[1]]


def test_a_copy_still_arriving_only_waits(world):
    downloads, library = world
    folder = old_album(library)
    old, job = snapshot(folder), new_copy(downloads)
    arriving = downloads / FOLDERS[PEER] / NAMES[2]
    arriving.write_bytes(arriving.read_bytes()[:-700])  # written just now, and not the size the peer reported

    nothing_written(world, job, old, None, WAIT, "still moving the download")


def test_a_copy_lacking_a_song_is_not_whole(world):
    downloads, library = world
    folder = old_album(library)
    old, job = snapshot(folder), new_copy(downloads, songs=(1, 3))

    made = nothing_written(world, job, old, None, COPY, "it has no 02 - Glass.flac", "incomplete")
    assert [(s["old"], s["state"], s["new_id"] is None) for s in made["songs"]] == \
        [(NAMES[0], PENDING, False), (NAMES[1], None, True), (NAMES[2], PENDING, False)]
    assert passes([{**s, "verdict": verdict()} for s in made["songs"]])["why"] == "incomplete"


def test_a_copy_with_an_mp3_for_a_song_is_not_flac(world):
    downloads, library = world
    folder = old_album(library)
    old, job = snapshot(folder), new_copy(downloads)
    (downloads / FOLDERS[PEER] / NAMES[1]).rename(downloads / FOLDERS[PEER] / "02 - Glass.mp3")
    job["files"][1] = files_of(PEER, "mp3")[1]

    made = nothing_written(world, job, old, None, COPY, "1 of its songs is not FLAC", "not_flac")
    assert [s["flac"] for s in made["songs"]] == [True, False, True]
    assert passes([{**s, "verdict": verdict()} for s in made["songs"]])["why"] == "not_flac"


def test_a_refused_downloads_files_are_never_the_copy(world):
    """A file a refused download left in slskd's folder (the store's refused_files) is no source of anything."""
    downloads, library = world
    folder = old_album(library)
    old, job = snapshot(folder), new_copy(downloads)
    left = {organizer.file_identity(downloads / FOLDERS[PEER] / NAMES[0])}

    nothing_written(world, job, old, None, COPY, "it has no 01 - Krakow.flac", "incomplete", refused=left)


def test_the_file_replaced_is_the_file_that_was_checked(world):
    downloads, library = world
    folder, old, job, new = checked(world)
    swapped = downloads / FOLDERS[PEER] / NAMES[1]
    stamp = swapped.stat().st_mtime
    swapped.write_bytes(song(77))
    os.utime(swapped, (stamp, stamp))

    nothing_written(world, job, old, new, SERVER, "02 - Glass.flac in slskd's folder isn't the file that was checked", "moved")


def test_a_download_gone_since_it_was_checked_blames_nobody(world):
    downloads, library = world
    folder, old, job, new = checked(world)
    (downloads / FOLDERS[PEER] / NAMES[1]).unlink()

    nothing_written(world, job, old, new, SERVER, "the copy's 02 - Glass.flac isn't in slskd's folder any more", "moved")


def test_a_copy_never_checked_is_never_executed(world):
    downloads, library = world
    folder = old_album(library)
    old, job = snapshot(folder), new_copy(downloads)
    before = everything(library), everything(downloads)

    for unchecked in (None, {}):
        results = execute(job, world, old, unchecked)
        assert results["refusal"] == {"about": SERVER, "why": None, "words": "the copy was never checked"}
        assert results["replaced"] == 0 and (everything(library), everything(downloads)) == before


@pytest.mark.skipif(os.geteuid() == 0, reason="root may write anywhere")
def test_a_download_folder_deadwax_cant_clear_replaces_nothing(world):
    downloads, library = world
    folder, old, job, new = checked(world)
    os.chmod(downloads / FOLDERS[PEER], 0o555)
    try:
        nothing_written(world, job, old, new, SERVER, FOLDERS[PEER], "locked")
    finally:
        os.chmod(downloads / FOLDERS[PEER], 0o755)


def test_no_room_for_the_new_songs_beside_the_old_replaces_nothing(world, monkeypatch):
    folder, old, job, new = checked(world)
    asked = []

    def usage(path):
        asked.append(Path(path))
        return SimpleUsage(free=1_000)

    monkeypatch.setattr(replace_copy.shutil, "disk_usage", usage)

    nothing_written(world, job, old, new, SERVER, "beside the old ones until they are swapped", "room")
    assert asked[0] == folder, "asked of the library, where they are staged"


class SimpleUsage:
    def __init__(self, free):
        self.total, self.used, self.free = free * 2, free, free


# ================================================================ stops, and finishing

def stop_at(monkeypatch, step: str, call: int):
    """Kill the run as it reaches the `call`-th `carry_tags` (a song copied beside the album's, not yet tagged: the
    real `.part`) or the `call`-th `_swap`. What it returns lets the run go on."""
    real, calls = getattr(replace_copy, step), []

    def stopping(*args, **kwargs):
        calls.append(args)
        if len(calls) == call:
            raise Killed()
        return real(*args, **kwargs)

    monkeypatch.setattr(replace_copy, step, stopping)
    return lambda: monkeypatch.setattr(replace_copy, step, real)


STAGED = [staged_name(name, 7) for name in NAMES]
STOPS = [
    #? (the step, which call of it), the songs new afterwards, the names left staged
    ("carry_tags", 1, 0, [STAGED[0] + ".part"]),
    ("carry_tags", 3, 0, [STAGED[0], STAGED[1], STAGED[2] + ".part"]),
    ("_swap", 1, 0, STAGED),
    ("_swap", 2, 1, STAGED[1:]),
    ("_swap", 3, 2, STAGED[2:]),
]


@pytest.mark.parametrize("step, call, swapped, staged", STOPS, ids=["staged none", "staged some", "staged all",
                                                                    "swapped one", "swapped some"])
def test_a_stop_leaves_each_song_once_old_or_new_and_a_second_run_finishes(world, monkeypatch, step, call, swapped, staged):
    downloads, library = world
    folder, old, job, new = checked(world)
    was = {name: (folder / name).read_bytes() for name in NAMES}
    download_was = everything(downloads)
    resume = stop_at(monkeypatch, step, call)

    with pytest.raises(Killed):
        execute(job, world, old, new)

    #? never neither, never both: every name still there, a song under each - the old file to the byte, or the new audio
    left = snapshot(folder)
    assert sorted(left) == NAMES
    assert [left[name] == new[name] for name in NAMES] == [n < swapped for n in range(3)]
    assert all((folder / name).read_bytes() == was[name] for name in NAMES[swapped:])
    assert sorted(p.name for p in folder.iterdir() if p.name not in NAMES) == sorted(staged)
    assert everything(downloads) == download_was, "the download is whole until every song is in the library"
    #? the plan made again says where it stands, song by song
    again = plan(job, world, old, new)
    assert again["ok"] and [s["state"] for s in again["songs"]] == [DONE] * swapped + [PENDING] * (3 - swapped)

    resume()
    results = execute(job, world, old, new)

    assert (results["refusal"], results["failed"], results["already"], results["replaced"]) == (None, None, swapped, 3 - swapped)
    assert sorted(p.name for p in folder.iterdir()) == NAMES and snapshot(folder) == new
    assert all(FLAC(str(folder / name))["genre"] == ["Trip Hop", "Dub"] for name in NAMES), "swapped before the stop or after"
    assert everything(downloads) == {}


def test_a_stop_while_the_download_is_cleared_is_finished_too(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = checked(world)
    real, calls = Path.unlink, []

    def unlink(self, *args, **kwargs):
        if self.parent == downloads / FOLDERS[PEER]:
            calls.append(self.name)
            if len(calls) == 2:
                raise Killed()
        return real(self, *args, **kwargs)

    monkeypatch.setattr(Path, "unlink", unlink)
    with pytest.raises(Killed):
        execute(job, world, old, new)
    monkeypatch.setattr(Path, "unlink", real)

    assert snapshot(folder) == new and sorted(everything(downloads)) == [f"{FOLDERS[PEER]}/{name}" for name in NAMES[1:]]
    results = execute(job, world, old, new)
    assert (results["refusal"], results["already"], results["replaced"]) == (None, 3, 0)
    assert everything(downloads) == {} and sorted(p.name for p in folder.iterdir()) == NAMES


def test_a_run_after_everything_is_done_does_nothing(world):
    downloads, library = world
    folder, old, job, new = checked(world)
    execute(job, world, old, new)
    after = everything(library)

    results = execute(job, world, old, new)

    assert (results["refusal"], results["failed"], results["already"], results["replaced"], results["removed_dirs"]) == \
        (None, None, 3, 0, [])
    assert everything(library) == after


def test_a_finish_reads_the_old_songs_tags_again(world, monkeypatch):
    """What a stopped run staged is made afresh: a tag edited between the stop and the finish is the one carried."""
    folder, old, job, new = checked(world)
    resume = stop_at(monkeypatch, "_swap", 2)
    with pytest.raises(Killed):
        execute(job, world, old, new)
    edited = FLAC(str(folder / NAMES[2]))
    edited["title"] = "Static (my title)"
    edited.save()
    #? and a staged song of this job's that no song is waiting for any more goes with the rest
    (folder / (staged_name("09 - Gone.flac", 7) + ".part")).write_bytes(b"half a copy")
    resume()

    assert execute(job, world, old, new)["replaced"] == 2
    assert FLAC(str(folder / NAMES[2]))["title"] == ["Static (my title)"] and snapshot(folder) == new
    assert sorted(p.name for p in folder.iterdir()) == NAMES


def test_each_staged_song_is_synced_before_it_is_whole_and_the_folder_before_and_after_the_swaps(world, monkeypatch):
    folder, old, job, new = checked(world)
    order = []
    real_sync, real_swap, real_replace = replace_copy._synced, replace_copy._swap, os.replace
    monkeypatch.setattr(replace_copy, "_synced", lambda path: (order.append(("sync", Path(path).name)), real_sync(path))[1])
    monkeypatch.setattr(replace_copy, "_swap", lambda *args: (order.append(("swap", args[1].name)), real_swap(*args))[1])
    monkeypatch.setattr(replace_copy.os, "replace",
                        lambda a, b: (order.append(("whole", Path(b).name)) if str(a).endswith(".part") else None,
                                      real_replace(a, b))[1])

    assert execute(job, world, old, new)["replaced"] == 3

    staged = [staged_name(name, 7) for name in NAMES]
    assert order == [step for name in staged for step in (("sync", name + ".part"), ("whole", name))] + \
        [("sync", folder.name)] + [("swap", name) for name in NAMES] + [("sync", folder.name)]


def test_a_failure_while_staging_leaves_the_album_as_it_was_and_says_so(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = checked(world)
    before = everything(library), everything(downloads)
    real, calls = replace_copy.carry_tags, []

    def failing(*args):
        calls.append(args)
        if len(calls) == 2:
            raise OSError(28, "No space left on device")
        return real(*args)

    monkeypatch.setattr(replace_copy, "carry_tags", failing)

    results = execute(job, world, old, new)

    assert results["replaced"] == 0 and "nothing was replaced" in results["failed"] and "No space left" in results["failed"]
    assert (everything(library), everything(downloads)) == before, "the staged songs are cleared, the download kept"


def test_a_failure_between_swaps_says_how_far_it_got_and_a_second_run_finishes(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = checked(world)
    real, calls = replace_copy._swap, []

    def failing(*args):
        calls.append(args)
        if len(calls) == 2:
            raise PermissionError(13, "Permission denied")
        return real(*args)

    monkeypatch.setattr(replace_copy, "_swap", failing)
    results = execute(job, world, old, new)

    assert results["replaced"] == 1 and results["failed"].startswith("stopped after 1 of 3 songs (PermissionError")
    assert len(everything(downloads)) == 3 and sorted(snapshot(folder)) == NAMES
    assert sorted(p.name for p in folder.iterdir()) == NAMES, "what was staged for the rest is not left hidden beside them"
    monkeypatch.setattr(replace_copy, "_swap", real)
    assert execute(job, world, old, new)["replaced"] == 2 and snapshot(folder) == new


def test_a_song_that_isnt_the_same_audio_once_tagged_is_never_swapped_in(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = checked(world)
    before = everything(library)

    def corrupting(old_song, staged):
        data = bytearray(Path(staged).read_bytes())
        data[30] ^= 0xFF  # a byte of STREAMINFO's MD5
        Path(staged).write_bytes(data)

    monkeypatch.setattr(replace_copy, "carry_tags", corrupting)

    results = execute(job, world, old, new)

    assert "was not the audio that was checked once tagged" in results["failed"] and everything(library) == before


# ================================================================ gaps, and what is nobody's

def test_a_song_the_old_copy_lacked_is_filed_under_the_organizers_name_after_the_swaps(world):
    downloads, library = world
    folder = old_album(library, songs=(1, 2))
    old, job = snapshot(folder), new_copy(downloads)
    theirs = parts(downloads / FOLDERS[PEER] / NAMES[2])
    first = plan(job, world, old)

    assert first["ok"] and [(Path(g["source"]).name, Path(g["target"]).name, g["state"]) for g in first["gaps"]] == \
        [(NAMES[2], NAMES[2], PENDING)]
    assert sorted(first["new"]) == NAMES, "the copy's snapshot holds the gap under the name it is filed as"
    results = execute(job, world, old, first["new"])

    assert (results["replaced"], results["filled"], results["failed"]) == (2, 1, None)
    assert sorted(p.name for p in folder.iterdir()) == NAMES and everything(downloads) == {}
    filled = FLAC(str(folder / NAMES[2]))
    #? tagged from the release, as a filing tags a song - never with a neighbour's hand edits
    assert filled["title"] == ["Static"] and filled["musicbrainz_albumid"] == [RELEASE["release_mbid"]]
    assert "genre" not in filled and parts(folder / NAMES[2])[1] == theirs[1]


def gap_world(world):
    """The old copy lacks its third song, the new one has it: the album, both snapshots, the job."""
    downloads, library = world
    folder = old_album(library, songs=(1, 2))
    old, job = snapshot(folder), new_copy(downloads)
    return folder, old, job, plan(job, world, old)["new"]


def test_a_stop_before_the_gap_is_filed_is_finished_and_it_was_whole_and_tagged_while_it_waited(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = gap_world(world)
    #? the third swap is the gap's: both songs are new, the gap staged
    resume = stop_at(monkeypatch, "_swap", 3)
    with pytest.raises(Killed):
        execute(job, world, old, new)
    waiting = folder / staged_name(NAMES[2], 7)
    assert sorted(p.name for p in folder.iterdir()) == sorted(NAMES[:2] + [waiting.name])
    #? (review M5) every tag it will be given is on it before it is placed: nothing is tagged where it lands
    assert FLAC(str(waiting))["title"] == ["Static"] and FLAC(str(waiting))["musicbrainz_albumid"] == [RELEASE["release_mbid"]]
    resume()

    results = execute(job, world, old, new)

    assert (results["already"], results["replaced"], results["filled"], results["failed"]) == (2, 0, 1, None)
    assert sorted(p.name for p in folder.iterdir()) == NAMES and everything(downloads) == {}
    assert FLAC(str(folder / NAMES[2]))["title"] == ["Static"]


def test_a_gap_is_tagged_and_synced_before_it_is_whole_and_nothing_is_tagged_once_swapped(world, monkeypatch):
    folder, old, job, new = gap_world(world)
    order = []
    real_tags, real_sync, real_swap, real_replace = replace_copy.write_tags, replace_copy._synced, replace_copy._swap, os.replace
    monkeypatch.setattr(replace_copy, "write_tags",
                        lambda path, *args, **kwargs: (order.append(("tag", Path(path).name)), real_tags(path, *args, **kwargs))[1])
    monkeypatch.setattr(replace_copy, "_synced", lambda path: (order.append(("sync", Path(path).name)), real_sync(path))[1])
    monkeypatch.setattr(replace_copy, "_swap", lambda *args: (order.append(("swap", args[1].name)), real_swap(*args))[1])
    monkeypatch.setattr(replace_copy.os, "replace",
                        lambda a, b: (order.append(("whole", Path(b).name)) if str(a).endswith(".part") else None,
                                      real_replace(a, b))[1])

    assert execute(job, world, old, new)["filled"] == 1

    gap = staged_name(NAMES[2], 7)
    assert order == [step for name in STAGED[:2] for step in (("sync", name + ".part"), ("whole", name))] + \
        [("tag", gap + ".part"), ("sync", gap + ".part"), ("whole", gap), ("sync", folder.name)] + \
        [("swap", name) for name in NAMES] + [("sync", folder.name)]


def spared(world, folder, results):
    """The gap was nobody's place after all: the songs replaced, the gap left in slskd's folder with its folder,
    nothing of it in the album or beside it."""
    downloads, library = world
    source = downloads / FOLDERS[PEER] / NAMES[2]
    assert (results["refusal"], results["failed"], results["replaced"], results["filled"]) == (None, None, 2, 0)
    assert sorted(p.name for p in folder.iterdir()) == NAMES[:2]
    assert sorted(everything(downloads)) == [f"{FOLDERS[PEER]}/{NAMES[2]}"] and results["removed_dirs"] == []
    assert results["plan"]["gaps"] == [] and results["plan"]["spare"] == [str(source)]


def test_a_gap_that_cant_be_tagged_is_left_in_slskds_folder_and_the_songs_are_replaced_all_the_same(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = gap_world(world)
    monkeypatch.setattr(replace_copy, "write_tags", lambda *args, **kwargs: None)  # as write_tags forgives a failure

    spared(world, folder, execute(job, world, old, new))


@pytest.mark.parametrize("theirs", [False, True], ids=["untagged", "carrying the release's id already"])
def test_a_gap_with_an_id3_block_in_front_cant_be_tagged_by_its_staged_name_and_is_left(world, theirs):
    """(the second review, N2) Without a `.flac` to go by, mutagen doesn't take a FLAC with ID3v2 in front of its
    stream for a FLAC - so it isn't tagged, whatever tags the sharer left on it, and it isn't placed. That is the
    gap's alone: it no longer fails the staging of every song."""
    downloads, library = world
    folder, old, job, new = gap_world(world)
    source = downloads / FOLDERS[PEER] / NAMES[2]
    stamp = source.stat().st_mtime
    if theirs:
        audio = FLAC(str(source))
        audio["musicbrainz_albumid"] = RELEASE["release_mbid"]
        audio.save()
    source.write_bytes(id3_in_front(source.read_bytes(), 100))
    os.utime(source, (stamp, stamp))
    #? deadwax reads it (its audio is the audio that was checked), and so does mutagen by its own name
    assert audio_id(source) == new[NAMES[2]] and "the sharer's title" in FLAC(str(source))["title"]
    assert plan(job, world, old, new)["ok"]
    #? whether it is the release's by its tags is read by opening it as the FLAC it is, whatever it is called
    nameless = library.parent / ".0123456789abcdef.deadwax-new-7.part"
    shutil.copyfile(source, nameless)
    assert replace_copy.tagged_as(nameless, RELEASE) is theirs

    spared(world, folder, execute(job, world, old, new))


def test_a_song_with_an_id3_block_in_front_is_given_the_old_songs_tags_as_any_other(world):
    """...and a SONG's staged copy has no such trouble: the old tags are carried by opening it as the FLAC it is
    (carry_tags), never by what its name says."""
    downloads, library = world
    folder = old_album(library)
    old, job = snapshot(folder), new_copy(downloads)
    source = downloads / FOLDERS[PEER] / NAMES[1]
    stamp, frames = source.stat().st_mtime, parts(source)[1]
    source.write_bytes(id3_in_front(source.read_bytes(), 100))
    os.utime(source, (stamp, stamp))
    new = plan(job, world, old)["new"]

    results = execute(job, world, old, new)

    assert (results["refusal"], results["failed"], results["replaced"]) == (None, None, 3)
    placed = folder / NAMES[1]
    assert audio_id(placed) == new[NAMES[1]] and placed.read_bytes().endswith(frames)
    assert FLAC(str(placed))["genre"] == ["Trip Hop", "Dub"] and FLAC(str(placed))["title"] == ["Glass"]
    assert snapshot(folder) == new and everything(downloads) == {}


def test_a_gap_found_in_place_without_the_releases_tags_is_made_again_from_its_source(world, monkeypatch):
    """Nothing this writes leaves one so (a gap is tagged before it is placed) - a hand's copy of the download's
    file could. It is never tagged where it lies: staged again from its source, tagged, and swapped over itself."""
    downloads, library = world
    folder, old, job, new = gap_world(world)
    resume = stop_at(monkeypatch, "_swap", 3)
    with pytest.raises(Killed):
        execute(job, world, old, new)
    resume()
    placed = folder / NAMES[2]
    shutil.copyfile(downloads / FOLDERS[PEER] / NAMES[2], placed)
    was = placed.stat().st_ino

    again = plan(job, world, old, new)
    assert again["ok"] and [(g["state"], g["tagged"]) for g in again["gaps"]] == [(DONE, False)]
    results = execute(job, world, old, new)

    assert (results["already"], results["replaced"], results["filled"], results["failed"]) == (2, 0, 0, None)
    assert FLAC(str(placed))["title"] == ["Static"] and FLAC(str(placed))["musicbrainz_albumid"] == [RELEASE["release_mbid"]]
    assert placed.stat().st_ino != was, "another file renamed over it, not this one written to"
    assert snapshot(folder) == new and sorted(p.name for p in folder.iterdir()) == NAMES and everything(downloads) == {}


def test_a_gap_in_place_tagged_by_someone_while_it_was_staged_again_is_left_as_theirs(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = gap_world(world)
    resume = stop_at(monkeypatch, "_swap", 3)
    with pytest.raises(Killed):
        execute(job, world, old, new)
    resume()
    placed = folder / NAMES[2]
    shutil.copyfile(downloads / FOLDERS[PEER] / NAMES[2], placed)

    def tagged_by_hand():
        organizer.write_tags(placed, RELEASE, TRACKS[2])
        audio = FLAC(str(placed))
        audio["title"] = "Static (my title)"
        audio.save()

    meanwhile(monkeypatch, folder, tagged_by_hand)
    results = execute(job, world, old, new)

    assert results["failed"] is None and FLAC(str(placed))["title"] == ["Static (my title)"]
    assert sorted(p.name for p in folder.iterdir()) == NAMES and everything(downloads) == {}


def test_a_gap_in_place_with_the_releases_tags_is_left_as_it_is_even_edited_since(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = gap_world(world)
    real = Path.unlink

    def unlink(self, *args, **kwargs):
        #? the run is stopped as it starts to clear the download: every song is in place
        if self.parent == downloads / FOLDERS[PEER]:
            raise Killed()
        return real(self, *args, **kwargs)

    monkeypatch.setattr(Path, "unlink", unlink)
    with pytest.raises(Killed):
        execute(job, world, old, new)
    monkeypatch.setattr(Path, "unlink", real)
    edited = FLAC(str(folder / NAMES[2]))
    edited["title"] = "Static (my title)"
    edited.save()
    was = (folder / NAMES[2]).read_bytes()

    again = plan(job, world, old, new)
    assert [(g["state"], g["tagged"]) for g in again["gaps"]] == [(DONE, True)]
    staged = []
    monkeypatch.setattr(replace_copy, "_stage", lambda *args, **kwargs: staged.append(args))
    results = execute(job, world, old, new)

    assert (results["already"], results["replaced"], results["filled"]) == (2, 0, 0)
    assert (folder / NAMES[2]).read_bytes() == was and everything(downloads) == {}
    assert staged == [], "nor is a second copy of it made beside it, only to be thrown away"


def test_a_gaps_name_taken_while_it_ran_is_never_clobbered_and_its_download_is_kept(world, monkeypatch):
    downloads, library = world
    folder = old_album(library, songs=(1, 2))
    old, job = snapshot(folder), new_copy(downloads)
    new = plan(job, world, old)["new"]
    real, calls = replace_copy._swap, []

    def swapping(*args):
        if not calls:
            #? someone else's song lands under the gap's name once everything is staged
            (folder / NAMES[2]).write_bytes(song(99))
        calls.append(args)
        return real(*args)

    monkeypatch.setattr(replace_copy, "_swap", swapping)

    results = execute(job, world, old, new)

    assert (results["replaced"], results["filled"], results["failed"]) == (2, 0, None)
    assert (folder / NAMES[2]).read_bytes() == song(99) and sorted(p.name for p in folder.iterdir()) == NAMES
    #? the library doesn't hold that song of the copy's, so its download is not cleared - nor its folder
    assert sorted(everything(downloads)) == [f"{FOLDERS[PEER]}/{NAMES[2]}"] and results["removed_dirs"] == []


def test_a_second_file_of_one_song_is_nobodys_place_and_keeps_the_download_folder(world):
    downloads, library = world
    folder, old, job, new = checked(world)
    spare = downloads / FOLDERS[PEER] / "01 - Krakow (demo).flac"
    spare.write_bytes(song(88))
    stamp = (downloads / FOLDERS[PEER] / NAMES[0]).stat().st_mtime
    os.utime(spare, (stamp, stamp))
    job["files"].append({"filename": f"share\\{FOLDERS[PEER]}\\01 - Krakow (demo).flac", "size": 30_000_000})

    made = plan(job, world, old, new)
    assert made["ok"] and made["spare"] == [str(spare)] and made["gaps"] == []
    results = execute(job, world, old, new)

    assert results["replaced"] == 3 and sorted(p.name for p in folder.iterdir()) == NAMES
    #? music nobody filed is never deleted: it stays, and so does its folder
    assert sorted(everything(downloads)) == [f"{FOLDERS[PEER]}/01 - Krakow (demo).flac"] and results["removed_dirs"] == []


def test_a_song_that_is_the_same_audio_is_left_as_it_is_and_its_source_cleared(world):
    """Under half the same is no refusal - and that song is already `done`: nothing is swapped over itself."""
    downloads, library = world
    folder = old_album(library)
    old, job = snapshot(folder), new_copy(downloads)
    same = downloads / FOLDERS[PEER] / NAMES[0]
    stamp = same.stat().st_mtime
    same.write_bytes(song(1))  # the very audio the old copy's first song is
    os.utime(same, (stamp, stamp))
    was = (folder / NAMES[0]).read_bytes()
    first = plan(job, world, old)

    assert [s["state"] for s in first["songs"]] == [DONE, PENDING, PENDING] and first["new"][NAMES[0]] == old[NAMES[0]]
    assert passes([{**s, "verdict": verdict()} for s in first["songs"]])["decision"] == REPLACE
    results = execute(job, world, old, first["new"])

    assert (results["already"], results["replaced"]) == (1, 2)
    assert (folder / NAMES[0]).read_bytes() == was and everything(downloads) == {}


# ================================================================ one at a time

def test_replace_runs_under_the_releases_lock_and_the_albums_and_tells_the_scan(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = checked(world)
    seen, forgotten = [], []
    real = replace_copy.execute_replace

    def watching(*args):
        seen.append((dict(store_index._RELEASE_LOCKS)[RELEASE["release_mbid"]][0].locked(),
                     store_index.album_lock(PATH).locked(), store_index._SONGS_LOCKS[PATH][0].locked(),
                     store_index.being_replaced(PATH)))
        return real(*args)

    monkeypatch.setattr(replace_copy, "execute_replace", watching)
    monkeypatch.setattr(replace_copy, "forget_cached_album", forgotten.append)

    results = asyncio.run(replace_copy.replace(job, PATH, old, new, str(downloads), str(library)))

    #? the release's lock, the album's, the lock on its songs - and the album marked as being replaced
    assert results["replaced"] == 3 and seen == [(True, True, True, True)]
    assert forgotten == [str(folder)]
    assert store_index._RELEASE_LOCKS == {} and not store_index.album_lock(PATH).locked()
    assert store_index._SONGS_LOCKS == {} and not store_index.being_replaced(PATH)
    #? the lock an apply and a cover take (routes/library.py) is this very one
    from src.routes import library as library_routes
    assert library_routes.album_lock is store_index.album_lock


def test_replace_takes_the_albums_lock_before_the_lock_on_its_songs_and_is_marked_before_it_waits_for_that(world, monkeypatch):
    """(the second review) In this order: the release's lock, the album's, the songs'. And the album is marked as
    being replaced from BEFORE the songs' lock is waited for - whoever comes for that lock from then on is told so
    at once (routes/library.py) and never queues behind the replace - but not while it only waits behind an Apply."""
    downloads, library = world
    folder, old, job, new = checked(world)
    ran = []
    monkeypatch.setattr(replace_copy, "execute_replace", lambda *args: ran.append(args) or {"refusal": {"about": ALBUM}})
    release = RELEASE["release_mbid"]

    async def turns(until=lambda: False):
        for _ in range(500):
            await asyncio.sleep(0.002)
            if until():
                break
        for _ in range(10):
            await asyncio.sleep(0)

    async def scene():
        stages = []
        async with AsyncExitStack() as edit:
            async with store_index.album_lock(PATH):  # an Apply, waiting on Navidrome
                running = asyncio.ensure_future(replace_copy.replace(job, PATH, old, new, str(downloads), str(library)))
                await turns(lambda: release in store_index._RELEASE_LOCKS)
                stages.append((store_index._RELEASE_LOCKS[release][0].locked(), store_index.being_replaced(PATH),
                               PATH in store_index._SONGS_LOCKS, len(ran)))
                #? a tag edit, being written - which is not kept waiting by a replace that is itself waiting
                await asyncio.wait_for(edit.enter_async_context(store_index.songs_lock(PATH)), 5)
            await turns(lambda: store_index.being_replaced(PATH))
            stages.append((store_index.album_lock(PATH).locked(), store_index.being_replaced(PATH),
                           store_index._SONGS_LOCKS[PATH][1], len(ran)))
            #? cancelled while it waits for the songs' lock: the mark goes with it
            running.cancel()
            await turns(running.done)
            stages.append((running.cancelled(), store_index.being_replaced(PATH), store_index.album_lock(PATH).locked(),
                           len(ran)))
        return stages

    assert asyncio.run(scene()) == [
        (True, False, False, 0),   # behind the Apply: the release's lock taken, nothing of the songs' asked for yet
        (True, True, 2, 0),        # the album's lock taken, marked, waiting for the songs' lock - nothing started
        (True, False, False, 0),   # cancelled: unmarked, the album's lock let go, nothing ever started
    ]


def test_a_refused_replace_tells_the_scan_nothing(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = checked(world)
    (folder / NAMES[1]).unlink()
    forgotten = []
    monkeypatch.setattr(replace_copy, "forget_cached_album", forgotten.append)

    results = asyncio.run(replace_copy.replace(job, PATH, old, new, str(downloads), str(library)))

    assert results["refusal"]["about"] == ALBUM and forgotten == []


# ================================================================ the review of commit B

def meanwhile(monkeypatch, folder, act):
    """Run `act` once every new song is staged whole and before any is swapped: as the folder is synced, the last
    thing before the swaps. Someone else's write to the album while the replace was busy."""
    real, done = replace_copy._synced, []

    def synced(path):
        real(path)
        if Path(path) == folder and not done:
            done.append(path)
            act()

    monkeypatch.setattr(replace_copy, "_synced", synced)


def id3_in_front(data: bytes, size: int = 70_000) -> bytes:
    """A FLAC with an ID3v2 block before the stream too large for deadwax to find STREAMINFO behind (levels.HEAD_READ)
    - which mutagen and the damaged check both read without complaint."""
    packed = bytes((size >> shift) & 0x7F for shift in (21, 14, 7, 0))
    return b"ID3" + bytes([3, 0, 0]) + packed + bytes(size) + data


# ---------------------------------------------------------------- H1: nothing is overwritten unseen

def test_a_tag_edit_saved_while_the_songs_were_staged_is_never_swapped_over(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = checked(world)

    def edit():
        audio = FLAC(str(folder / NAMES[1]))
        audio["title"] = "Glass (my title)"
        audio.save()

    meanwhile(monkeypatch, folder, edit)
    results = execute(job, world, old, new)

    assert results["replaced"] == 1 and results["refusal"] is None
    assert results["failed"].startswith("stopped after 1 of 3 songs: 02 - Glass.flac was changed while the new songs")
    #? the song is the old audio with the edit, the one before it is new, and nothing of the run is left beside them
    assert FLAC(str(folder / NAMES[1]))["title"] == ["Glass (my title)"]
    left = snapshot(folder)
    assert [left[name] == new[name] for name in NAMES] == [True, False, False] and left[NAMES[1]] == old[NAMES[1]]
    assert sorted(p.name for p in folder.iterdir()) == NAMES and len(everything(downloads)) == 3

    #? a finish plans again, and reads the tags as they are now
    results = execute(job, world, old, new)
    assert (results["already"], results["replaced"], results["failed"]) == (1, 2, None) and snapshot(folder) == new
    assert FLAC(str(folder / NAMES[1]))["title"] == ["Glass (my title)"]


def test_an_edit_saved_just_after_a_songs_tags_were_read_is_seen_too(world, monkeypatch):
    """Which file the old song was is noted BEFORE its tags are read: an edit that lands straight after the read
    is not in the staged song, so the staged song must not go over it."""
    folder, old, job, new = checked(world)
    real, calls = replace_copy.carry_tags, []

    def then_edited(old_song, staged):
        real(old_song, staged)
        calls.append(old_song)
        if len(calls) == 1:
            audio = FLAC(str(old_song))
            audio["title"] = "Krakow (my title)"
            audio.save()

    monkeypatch.setattr(replace_copy, "carry_tags", then_edited)

    results = execute(job, world, old, new)

    assert results["replaced"] == 0 and "01 - Krakow.flac was changed while" in results["failed"]
    assert FLAC(str(folder / NAMES[0]))["title"] == ["Krakow (my title)"]


def test_an_edit_of_the_same_length_with_its_time_put_back_is_seen_by_the_inodes_own_time(world, monkeypatch):
    """(the second review, N1) The same file, the same size, the same time of writing, the same audio - and another
    title. Only the time the inode itself last changed, which nothing sets back, says so."""
    folder, old, job, new = checked(world)
    target = folder / NAMES[1]

    def edit():
        kept, data = target.stat(), target.read_bytes()
        assert data.count(b"=Glass") == 1
        with open(target, "r+b") as handle:
            handle.seek(data.index(b"=Glass") + 1)
            handle.write(b"Grass")
        os.utime(target, ns=(kept.st_atime_ns, kept.st_mtime_ns))
        after = target.stat()
        assert (after.st_ino, after.st_size, after.st_mtime_ns) == (kept.st_ino, kept.st_size, kept.st_mtime_ns)

    meanwhile(monkeypatch, folder, edit)
    results = execute(job, world, old, new)

    assert results["replaced"] == 1 and "02 - Glass.flac was changed while" in results["failed"]
    assert FLAC(str(folder / NAMES[1]))["title"] == ["Grass"] and audio_id(folder / NAMES[1]) == old[NAMES[1]]


@pytest.mark.parametrize("which", ["a song's", "a gap's"])
def test_a_staged_song_that_is_no_longer_the_song_that_was_checked_is_never_swapped_in(world, monkeypatch, which):
    """(the second review, N4) It was whole and the checked audio when it was staged, and it has waited since
    under a name anyone could write to: the look before each swap asks it again."""
    downloads, library = world
    folder, old, job, new = gap_world(world)
    name = NAMES[1] if which == "a song's" else NAMES[2]
    meanwhile(monkeypatch, folder, lambda: (folder / staged_name(name, 7)).write_bytes(song(99)))

    results = execute(job, world, old, new)

    replaced = 1 if which == "a song's" else 2
    assert (results["replaced"], results["filled"]) == (replaced, 0)
    assert results["failed"].startswith(f"stopped after {replaced} of 2 songs: what was put beside {name} is no longer the song")
    left = snapshot(folder)
    assert sorted(left) == NAMES[:2] and song(99) not in [p.read_bytes() for p in folder.iterdir()]
    assert [left[n] == new[n] for n in NAMES[:2]] == [True, which == "a gap's"] and len(everything(downloads)) == 3


def test_a_gap_made_again_whose_staged_copy_changed_is_never_swapped_over_the_one_in_place(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = gap_world(world)
    resume = stop_at(monkeypatch, "_swap", 3)
    with pytest.raises(Killed):
        execute(job, world, old, new)
    resume()
    placed = folder / NAMES[2]
    shutil.copyfile(downloads / FOLDERS[PEER] / NAMES[2], placed)  # in place, by a hand: not the release's by its tags
    was = placed.read_bytes()
    meanwhile(monkeypatch, folder, lambda: (folder / staged_name(NAMES[2], 7)).write_bytes(song(99)))

    results = execute(job, world, old, new)

    assert "what was put beside 03 - Static.flac is no longer the song that was checked" in results["failed"]
    assert placed.read_bytes() == was and sorted(p.name for p in folder.iterdir()) == NAMES


def test_no_id_is_never_the_same_audio_where_a_song_is_staged_or_swapped(world):
    """(review L2) None == None says nothing: the plan lets neither through, and neither step would take one."""
    downloads, library = world
    folder, old, job, new = checked(world)
    #? a FLAC mutagen tags without complaint and deadwax finds no STREAMINFO in: its id is None before and after
    unread = library.parent / "unread.flac"
    unread.write_bytes(id3_in_front(song(9)))
    staged = folder / staged_name(NAMES[0], 7)

    with pytest.raises(OSError, match="was not the audio that was checked"):
        replace_copy._stage(unread, staged, None, old=folder / NAMES[0])
    assert audio_id(staged.with_name(staged.name + ".part")) is None and not staged.exists(), "never whole"
    assert "was changed while" in replace_copy._moved_on(unread, None, replace_copy._identity(unread))
    #? and with the very file it was, only its audio says it is another song
    seen = replace_copy._identity(folder / NAMES[0])
    assert "was changed while" in replace_copy._moved_on(folder / NAMES[0], "s:another", seen)
    assert "no longer the song that was checked" in replace_copy._not_the_song(unread, None, NAMES[0])
    #? nor is a link to the right audio the staged song: the rename would put the link where the song was
    link = folder / staged_name(NAMES[1], 7)
    link.symlink_to(downloads / FOLDERS[PEER] / NAMES[1])
    assert audio_id(link) == new[NAMES[1]] and "no longer the song" in replace_copy._not_the_song(link, new[NAMES[1]], NAMES[1])
    assert replace_copy._not_the_song(downloads / FOLDERS[PEER] / NAMES[1], new[NAMES[1]], NAMES[1]) is None
    assert replace_copy._moved_on(folder / NAMES[0], old[NAMES[0]], replace_copy._identity(folder / NAMES[0])) is None


def test_a_song_whose_audio_changed_while_the_songs_were_staged_is_never_swapped_over(world, monkeypatch):
    """The very file, its size and its time as they were - only its audio says it is another song now."""
    downloads, library = world
    folder, old, job, new = checked(world)
    target = folder / NAMES[0]

    def other_audio():
        kept = target.stat()
        with open(target, "r+b") as handle:
            handle.seek(30)
            byte = handle.read(1)
            handle.seek(30)
            handle.write(bytes([byte[0] ^ 0xFF]))  # a byte of STREAMINFO's MD5
        os.utime(target, ns=(kept.st_atime_ns, kept.st_mtime_ns))

    meanwhile(monkeypatch, folder, other_audio)
    results = execute(job, world, old, new)

    assert results["replaced"] == 0 and "01 - Krakow.flac was changed while" in results["failed"]
    assert audio_id(target) not in (old[NAMES[0]], new[NAMES[0]]) and sorted(p.name for p in folder.iterdir()) == NAMES
    #? and the album is no longer the one asked about: the plan made again says so
    assert plan(job, world, old, new)["refusal"]["about"] == ALBUM


def test_a_song_deleted_while_the_songs_were_staged_does_not_come_back(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = checked(world)
    meanwhile(monkeypatch, folder, lambda: (folder / NAMES[0]).unlink())

    results = execute(job, world, old, new)

    assert results["replaced"] == 0
    assert results["failed"].startswith("stopped after 0 of 3 songs: 01 - Krakow.flac isn't in the album any more")
    assert sorted(p.name for p in folder.iterdir()) == NAMES[1:] and len(everything(downloads)) == 3


def test_a_song_made_a_link_while_the_songs_were_staged_is_never_swapped_over(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = checked(world)
    elsewhere = library.parent / "elsewhere.flac"

    def link():
        (folder / NAMES[0]).rename(elsewhere)
        (folder / NAMES[0]).symlink_to(elsewhere)

    meanwhile(monkeypatch, folder, link)
    results = execute(job, world, old, new)

    assert results["replaced"] == 0 and f"01 - Krakow.flac {organizer.LINK_REFUSED}" in results["failed"]
    assert (folder / NAMES[0]).is_symlink() and audio_id(elsewhere) == old[NAMES[0]]


# ---------------------------------------------------------------- M1: the song staged is the song checked

def test_a_download_changed_after_the_plan_is_never_staged_as_the_song_that_was_checked(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = checked(world)
    before = everything(library)
    real, calls = shutil.copyfile, []

    def copying(source, target):
        if not calls:
            #? the execute's own plan has read the download; slskd (or anyone) writes another file under the name
            Path(source).write_bytes(song(77))
        calls.append(source)
        return real(source, target)

    monkeypatch.setattr(replace_copy.shutil, "copyfile", copying)

    results = execute(job, world, old, new)

    assert "01 - Krakow.flac was not the audio that was checked once tagged" in results["failed"]
    assert results["replaced"] == 0 and everything(library) == before


# ---------------------------------------------------------------- M2: one album, one spelling of its path

@pytest.mark.parametrize("path", ["Dummy Band/../Dummy Band/Album (2001)", "Dummy Band//Album (2001)",
                                  "Dummy Band/Album (2001)/", "./Dummy Band/Album (2001)", "Linked/Album (2001)",
                                  "dummy band/album (2001)"])
def test_an_album_named_any_other_way_than_the_library_lists_it_is_not_replaced(world, monkeypatch, path):
    downloads, library = world
    folder, old, job, new = checked(world)
    (library / "Linked").symlink_to(library / "Dummy Band")
    #? a disk that folds case opens the album under the last of these; one that doesn't has no such folder
    words = replace_copy.OTHER_PATH if (library / path).is_dir() else replace_copy.NOT_IN_LIBRARY

    nothing_written(world, job, old, new, ALBUM, words, path=path)
    assert replace_copy.folder_problem(str(library), path, RELEASE["release_mbid"]).status == 400, "refused at the ask too"
    assert replace_copy.folder_problem(str(library), PATH, RELEASE["release_mbid"]) is None

    #? and replace() takes no lock under such a name, and starts nothing
    ran = []
    monkeypatch.setattr(replace_copy, "execute_replace", lambda *args: ran.append(args))
    results = asyncio.run(replace_copy.replace(job, path, old, new, str(downloads), str(library)))
    assert results["refusal"] == {"about": ALBUM, "why": None, "words": replace_copy.OTHER_PATH} and results["replaced"] == 0
    assert ran == [] and store_index._ALBUM_LOCKS == {} and store_index._RELEASE_LOCKS == {}


# ---------------------------------------------------------------- M3: the locks outlast a cancelled caller

def test_a_cancelled_replace_keeps_both_locks_until_its_thread_has_ended(world, monkeypatch):
    downloads, library = world
    folder, old, job, new = checked(world)
    started, go_on, forgotten = threading.Event(), threading.Event(), []
    real = replace_copy.execute_replace

    def slow(*args):
        started.set()
        assert go_on.wait(10)
        return real(*args)

    monkeypatch.setattr(replace_copy, "execute_replace", slow)
    monkeypatch.setattr(replace_copy, "forget_cached_album", forgotten.append)

    async def scene():
        running = asyncio.ensure_future(replace_copy.replace(job, PATH, old, new, str(downloads), str(library)))
        await asyncio.to_thread(started.wait, 10)
        held = []
        for _ in range(2):  # cancelled, and cancelled again while it waits
            running.cancel()
            for _ in range(5):
                await asyncio.sleep(0)
            held.append((running.done(), store_index.album_lock(PATH).locked(),
                         store_index._RELEASE_LOCKS[RELEASE["release_mbid"]][0].locked(),
                         store_index._SONGS_LOCKS[PATH][0].locked(), store_index.being_replaced(PATH)))
        go_on.set()
        with pytest.raises(asyncio.CancelledError):
            await running
        return held

    held = asyncio.run(scene())

    assert held == [(False, True, True, True, True)] * 2, "the thread writes on: nobody else is let at the album"
    #? the thread finished its work, the scan was told, and the locks are free
    assert snapshot(folder) == new and forgotten == [str(folder)]
    assert not store_index.album_lock(PATH).locked() and store_index._RELEASE_LOCKS == {}
    assert store_index._SONGS_LOCKS == {} and not store_index.being_replaced(PATH), "the mark goes once the thread has ended"


# ---------------------------------------------------------------- M4: a refusal leaves nothing staged

@pytest.mark.parametrize("about", [ALBUM, SERVER, "never checked"])
def test_a_refusal_after_a_stop_clears_what_the_stopped_run_staged(world, monkeypatch, about):
    downloads, library = world
    folder, old, job, new = checked(world)
    resume = stop_at(monkeypatch, "_swap", 1)
    with pytest.raises(Killed):
        execute(job, world, old, new)
    resume()
    (folder / staged_name(NAMES[0], 8)).write_bytes(b"another job's")
    assert len([p for p in folder.iterdir() if p.name.startswith(".")]) == 4
    if about == ALBUM:
        (folder / "04 - Hidden.flac").write_bytes(song(56))
    elif about == SERVER:
        (downloads / FOLDERS[PEER] / NAMES[1]).unlink()

    results = execute(job, world, old, None if about == "never checked" else new)

    assert results["refusal"]["about"] == (SERVER if about == "never checked" else about)
    assert [p.name for p in folder.iterdir() if p.name.startswith(".")] == [staged_name(NAMES[0], 8)]
    assert all((folder / name).is_file() for name in NAMES)


def test_a_refusal_of_a_folder_that_isnt_the_albums_clears_nothing_in_it(world):
    """Only once the plan has found the folder to be the album's: a path that is refused is nobody's to tidy."""
    downloads, library = world
    folder, old, job, new = checked(world)
    other = library / "Dummy Band" / "Other (1999)"
    other.mkdir()
    (other / staged_name(NAMES[0], 7)).write_bytes(b"looks like this job's")

    results = execute(job, world, old, new, path="Dummy Band/Other (1999)")

    assert results["refusal"]["about"] == ALBUM and (other / staged_name(NAMES[0], 7)).is_file()


# ---------------------------------------------------------------- L1: a link is never a gap

@pytest.mark.parametrize("to", ["nowhere", "the same audio"])
def test_a_link_under_a_gaps_name_is_never_read_or_written_as_the_gap(world, monkeypatch, to):
    downloads, library = world
    folder, old, job, new = gap_world(world)
    resume = stop_at(monkeypatch, "_swap", 3)
    with pytest.raises(Killed):
        execute(job, world, old, new)
    resume()
    #? a link under the gap's name - to the very audio of the copy's third song, elsewhere, or to nothing
    elsewhere = library.parent / "elsewhere.flac"
    if to == "the same audio":
        shutil.copyfile(downloads / FOLDERS[PEER] / NAMES[2], elsewhere)
    was = elsewhere.read_bytes() if elsewhere.exists() else None
    (folder / NAMES[2]).symlink_to(elsewhere)

    again = plan(job, world, old, new)
    assert again["ok"] and again["gaps"] == [] and again["spare"] == [str(downloads / FOLDERS[PEER] / NAMES[2])]
    results = execute(job, world, old, new)

    assert (results["already"], results["filled"], results["failed"]) == (2, 0, None)
    assert (folder / NAMES[2]).is_symlink(), "the link is still the link"
    assert (elsewhere.read_bytes() if elsewhere.exists() else None) == was, "and nothing was written through it"
    assert sorted(everything(downloads)) == [f"{FOLDERS[PEER]}/{NAMES[2]}"], "and the library doesn't hold that song"


@pytest.mark.parametrize("to", ["nowhere", "the same audio"])
def test_a_link_put_under_a_gaps_name_while_it_ran_is_never_clobbered_nor_taken_for_the_song(world, monkeypatch, to):
    downloads, library = world
    folder, old, job, new = gap_world(world)
    elsewhere = library.parent / "elsewhere.flac"

    def link():
        if to == "the same audio":
            shutil.copyfile(downloads / FOLDERS[PEER] / NAMES[2], elsewhere)
        (folder / NAMES[2]).symlink_to(elsewhere)

    meanwhile(monkeypatch, folder, link)
    results = execute(job, world, old, new)

    assert (results["replaced"], results["filled"], results["failed"]) == (2, 0, None)
    assert (folder / NAMES[2]).is_symlink() and sorted(p.name for p in folder.iterdir()) == NAMES
    assert sorted(everything(downloads)) == [f"{FOLDERS[PEER]}/{NAMES[2]}"] and results["removed_dirs"] == []


# ---------------------------------------------------------------- L2: a song that can't be read

def test_an_album_with_a_song_deadwax_cant_read_is_refused_at_the_ask_and_at_the_plan(world):
    downloads, library = world
    folder = old_album(library)
    (folder / NAMES[0]).write_bytes(id3_in_front((folder / NAMES[0]).read_bytes()))
    assert FLAC(str(folder / NAMES[0]))["title"] == ["Krakow"] and audio_id(folder / NAMES[0]) is None
    old, job = snapshot(folder), new_copy(downloads)
    assert old[NAMES[0]] is None

    asked = replace_copy.folder_problem(str(library), PATH, RELEASE["release_mbid"])
    assert asked.status == 409 and asked.words.startswith("deadwax can't read 01 - Krakow.flac as a FLAC")
    #? no id then and none now is not "the same song as at the ask": nothing is planned
    nothing_written(world, job, old, None, ALBUM, "deadwax can't read 01 - Krakow.flac as a FLAC")


def test_a_snapshot_with_a_song_it_couldnt_read_plans_nothing_even_once_the_song_reads(world):
    folder, old, job, new = checked(world)

    nothing_written(world, job, {**old, NAMES[1]: None}, new, ALBUM, "deadwax can't read 02 - Glass.flac as a FLAC")


@pytest.mark.parametrize("songs, unreadable", [((1, 2, 3), 2), ((1, 2), 3)], ids=["a song's", "a gap's"])
def test_a_new_song_deadwax_cant_read_is_the_copys_damage_not_a_song_it_lacks(world, songs, unreadable):
    downloads, library = world
    folder = old_album(library, songs=songs)
    old, job = snapshot(folder), new_copy(downloads)
    source = downloads / FOLDERS[PEER] / NAMES[unreadable - 1]
    stamp = source.stat().st_mtime
    source.write_bytes(id3_in_front(source.read_bytes()))
    os.utime(source, (stamp, stamp))

    made = nothing_written(world, job, old, None, COPY, "1 of its 3 songs damaged", "damaged")
    assert [(d["file"], d["kind"]) for d in made["damaged"]] == [(NAMES[unreadable - 1], "unreadable")]
    assert NAMES[unreadable - 1] not in made["new"]


def test_a_checked_song_deadwax_can_no_longer_read_is_not_the_file_that_was_checked(world):
    downloads, library = world
    folder, old, job, new = checked(world)
    source = downloads / FOLDERS[PEER] / NAMES[1]
    stamp = source.stat().st_mtime
    source.write_bytes(id3_in_front(source.read_bytes()))
    os.utime(source, (stamp, stamp))

    nothing_written(world, job, old, new, SERVER, "02 - Glass.flac in slskd's folder isn't the file that was checked", "moved")


# ---------------------------------------------------------------- L3: a long name stages

def test_an_album_whose_song_has_a_very_long_name_is_replaced(world):
    downloads, library = world
    folder = old_album(library)
    long = "01 - " + "K" * 235 + ".flac"
    (folder / NAMES[0]).rename(folder / long)
    names = sorted([long] + NAMES[1:])
    old, job = snapshot(folder), new_copy(downloads)
    new = plan(job, world, old)["new"]
    assert sorted(new) == names

    results = execute(job, world, old, new)

    assert (results["refusal"], results["failed"], results["replaced"]) == (None, None, 3)
    assert sorted(p.name for p in folder.iterdir()) == names and snapshot(folder) == new


# ---------------------------------------------------------------- L4: a cover is nobody's song

def test_a_copy_that_pairs_with_no_song_is_incomplete_and_its_cover_is_no_gap(world):
    downloads, library = world
    folder = old_album(library)
    #? the album's songs are numbered as no song of the release is: nothing of the copy is any of them
    for n, name in enumerate(NAMES):
        audio = FLAC(str(folder / name))
        audio["tracknumber"] = str(n + 7)
        audio.save()
        (folder / name).rename(folder / f"0{n + 7} - Other.flac")
    old, job = snapshot(folder), new_copy(downloads, extras={"cover.jpg": COVER})

    made = nothing_written(world, job, old, None, COPY, "it has no 07 - Other.flac (and 2 more)", "incomplete")
    assert [Path(g["target"]).name for g in made["gaps"]] == NAMES and "cover.jpg" not in made["new"]
    assert not any("cover" in Path(path).name for path in made["spare"])


# ---------------------------------------------------------------- L5: no snapshot, no replace

@pytest.mark.parametrize("old", [{}, None])
def test_an_album_with_no_snapshot_of_how_it_was_is_never_replaced(world, old):
    downloads, library = world
    folder = old_album(library, songs=(1, 2))
    job = new_copy(downloads)
    new = plan(job, world, snapshot(folder))["new"]

    nothing_written(world, job, old, new, ALBUM, "nothing was kept of the album as it was when you asked")
    nothing_written(world, job, old, None, ALBUM, "nothing was kept of the album as it was when you asked")
