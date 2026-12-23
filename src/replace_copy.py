"""
Find another copy (F4; notes/audio-check.md "F4 - Find another copy"): an album Needs a look flags as a fake
FLAC is asked of Soulseek again, the people whose copy is known bad left out of the picking - and a copy that
passes takes the old songs' places, one for one.

Two halves. THE ASK only reads: whether an album folder can be asked about at all (folder_problem), and who is
left out of its Sources and why (left_out, mark - pure; who_is_left_out reads the store). THE REPLACE is the
NINTH WRITER to the library, plan/execute like the other eight: plan_replace() touches nothing, and
execute_replace() makes the plan again itself, never taking one from a caller. It ends in songs being deleted
and there is no undo, so every guard a delete has is here, and these:

  - the album is named by its path and two SNAPSHOTS - each song's file name and audio (audio_id): `old` as
    the album was at the ask, `new` as the copy was when it was checked. A song is `pending` (still the old
    audio), `done` (already the new) or anything else - and anything else replaces nothing. That is also all
    "finish" is after a stop: the plan made again, song by song.
  - NEVER NEITHER, NEVER BOTH. Every new song is first COPIED into the album's folder under a name nothing reads
    as music (staged_name: a dot, no audio extension), given the old song's tags and pictures, and synced. Only
    when all are there is each renamed over its old song - one atomic rename a song. The download stays whole in
    slskd's folder until every song is in the library; only then are its files removed, as a filing's are.
  - what a stop leaves: staged files (remade by the next run, cleared by clear_staged), and each song there
    exactly once, old or new.
  - NOTHING IS OVERWRITTEN UNSEEN. Staging takes a while, and the album is other writers' too: each old song is
    looked at again in the moment before it is renamed over (_moved_on) - still a file, still the audio of the
    ask, still the very file whose tags were read. Anything else stops the run there, in words.
"""

import asyncio
import hashlib
import os
import re
import shutil
import stat
from datetime import datetime
from pathlib import Path

from src import audio_check, loudness
from src.levels import streaminfo_of
from src.library import forget_cached_album, note_library_changed
from src.logger import logger
from src.matching import AUDIO_EXTENSIONS, file_extension
from src.organizer import (LINK_REFUSED, can_move_out_of, cleanup_source_dirs, in_library, is_within,
                           plan_organization, read_album_mbid, why_cannot_move_out_of, write_tags)
from src.tagkeys import easy_file
from src.store_index import album_lock, release_lock, replacing, songs_lock

#? why a candidate is left out: the copy you have came from them, or their copy was refused before
SOURCE, REFUSED = "source", "refused"

SOURCE_WORDS = "The copy you have came from here"
#? copy_refused.why -> what Sources says of that peer, before the day ("Their copy looked lossy, 20 Dec")
WHY_WORDS = {
    "same": "Their copy was the same copy you have",
    "lossy": "Their copy looked lossy",
    "padded": "Their copy was 24-bit in name only",
    "upsampled": "Their copy looked upsampled",
    "incomplete": "Their copy was missing songs",
    "not_flac": "Their copy wasn't all FLAC",
    "damaged": "Their copy was damaged",
    "kept": "You kept yours over their copy",
    "replaced": "You replaced their copy",
}
UNKNOWN_WHY = "Their copy was refused"
UNKNOWN_SOURCE = "deadwax doesn't know who this copy came from, so nobody is left out."
UNKNOWN_SOURCE_BUT = "deadwax doesn't know who this copy came from, so only people whose copy was refused before are left out."

NOT_IN_LIBRARY = "that album is not inside the library"
NO_AUDIO = "that folder holds no audio, so it isn't an album"
OTHER_PATH = ("That isn't the path the library lists this album under (it is reached through a link, or spelled "
              "another way), so another copy can't take its place.")
NO_RELEASE = "Apply a release first: this album isn't matched to a release, so deadwax can't tell which copy to look for."
OTHER_RELEASE = "This album is matched to another release than the one asked for. Open it again and try once more."


class Refused(Exception):
    """An ask refused before anything was searched: the HTTP status and the sentence a listener reads."""

    def __init__(self, status: int, words: str):
        super().__init__(words)
        self.status, self.words = status, words


def folder_problem(root: str, replaces: str, release_mbid: str | None) -> Refused | None:
    """
    Why this album folder (relative to the library) can't be asked about, or None: it must be inside the library,
    not its root, and hold audio directly (delete's own guards - library.delete_album); named by the one path the
    library lists it under (listed_path); every song of it a FLAC
    (a new FLAC takes an old song's exact name, which no MP3's can be) and one whose audio can be told apart
    (audio_id); and matched to the release asked for (Sources needs the tracklist). Reads the folder's listing,
    each song's first bytes and its tags: a thread's work.
    """
    directory = Path(root) / replaces if root and replaces else None
    if directory is None or not is_within(directory, Path(root)) or directory.resolve() == Path(root).resolve() \
            or not directory.is_dir():
        return Refused(400, NOT_IN_LIBRARY)
    #? (review M2) one album, one spelling of its path: it is what the album's lock is kept under
    if listed_path(root, replaces) != replaces:
        return Refused(400, OTHER_PATH)
    kinds = [file_extension(entry.name) for entry in directory.iterdir() if entry.is_file()]
    songs = [kind for kind in kinds if kind in AUDIO_EXTENSIONS]
    if not songs:
        return Refused(400, NO_AUDIO)
    others = [kind for kind in songs if kind != "flac"]
    if others:
        return Refused(409, f"This album isn't all FLAC ({len(others)} of its {len(songs)} songs "
                            f"{'is' if len(others) == 1 else 'are'} {' and '.join(sorted({k.upper() for k in others}))}), "
                            f"so another copy can't take its songs' places one for one.")
    #? (review L2) a song deadwax can't tell from another - no STREAMINFO where it reads one (a large ID3 block in
    #? front of the stream) - could never be known to be the song that was asked about
    unread = sorted(entry.name for entry in directory.iterdir()
                    if entry.is_file() and file_extension(entry.name) == "flac" and audio_id(entry) is None)
    if unread:
        return Refused(409, f"deadwax can't read {unread[0]}{f' (and {len(unread) - 1} more)' if len(unread) > 1 else ''} "
                            f"as a FLAC, so another copy can't take this album's place.")
    held = read_album_mbid(directory)
    if not held or not (release_mbid or "").strip():
        return Refused(409, NO_RELEASE)
    return Refused(409, OTHER_RELEASE) if held != release_mbid.strip() else None


def folders_problem(paths: list[str]) -> Refused | None:
    """A release kept in more than one folder (a set stored one per disc - store_index.held_copy's `paths`) is
    refused: the songs one folder lacks would be filed into it beside nothing, the other disc's own."""
    if len(paths) < 2:
        return None
    return Refused(409, f"This release is in {len(paths)} folders of the library ({', '.join(paths)}), and another "
                        f"copy can only take the place of an album kept in one.")


def day(at: str | None) -> str:
    """ "20 Dec", from a stored time - in the server's own zone. '' for one that can't be read."""
    try:
        when = datetime.fromisoformat(at or "").astimezone()
    except ValueError:
        return ""
    return f"{when.day} {when:%b}"


def left_out(sources: list[dict], refused: list[dict], fallback: dict | None = None) -> dict:
    """
    Who is left out of an album's Sources, and why - pure. `sources` are its album_source rows, `fallback` the
    peer of the newest job that filed its release (for an album filed before those rows existed; used only when
    there are none), `refused` its release's copy_refused rows. A peer is listed once, as the source if both.

    {known (whether deadwax knows who the copy came from), words (said when it doesn't, else None),
     people: [{username, reason ("source" or "refused"), why (the refusal's code), words, at}]}
    """
    came_from = sources or ([fallback] if fallback else [])
    people, seen = [], set()
    for row in came_from:
        if row.get("username") and row["username"] not in seen:
            seen.add(row["username"])
            people.append({"username": row["username"], "reason": SOURCE, "why": None, "words": SOURCE_WORDS,
                           "at": row.get("at")})
    for row in refused:
        if row.get("username") and row["username"] not in seen:
            seen.add(row["username"])
            when = day(row.get("at"))
            words = WHY_WORDS.get(row.get("why") or "", UNKNOWN_WHY)
            people.append({"username": row["username"], "reason": REFUSED, "why": row.get("why"),
                           "words": f"{words}, {when}" if when else words, "at": row.get("at")})
    known = bool(came_from)
    return {"known": known, "people": people,
            "words": None if known else UNKNOWN_SOURCE_BUT if people else UNKNOWN_SOURCE}


def mark(candidates: list[dict], people: list[dict]) -> list[dict]:
    """The candidates with each left-out peer's marked - `left_out`: {reason, why, words, at}, whatever folder
    of theirs it is - and sorted last, the order otherwise kept. Never hidden: visible reasoning. Pure."""
    by_name = {person["username"]: {key: person[key] for key in ("reason", "why", "words", "at")} for person in people}
    marked = [{**candidate, "left_out": by_name[candidate["username"]]} if candidate.get("username") in by_name
              else candidate for candidate in candidates]
    return sorted(marked, key=lambda candidate: "left_out" in candidate)


async def who_is_left_out(store, album_id: int | None, release_mbid: str | None) -> dict:
    """left_out() for the album at this store id, read from the store. A store that can't be read knows nobody."""
    if store is None or not getattr(store, "available", False):
        return left_out([], [])
    sources, refused = await asyncio.gather(store.album_sources(album_id), store.copies_refused(release_mbid))
    return left_out(sources, refused, None if sources else await store.last_filed_from(release_mbid))


# ================================================================ the replace: what passes

REPLACE, REFUSED, HELD = "replace", "refused", "held"
#? audio_check's finding -> copy_refused's code (WHY_WORDS)
_WHY_OF = {audio_check.ISSUE_OF[kind]: kind for kind in audio_check.FLAGGING}


def passes(songs: list[dict], also=()) -> dict:
    """
    Whether a copy takes the old one's place by itself - pure. `songs` is one entry for each song the OLD copy
    has, as plan_replace gives them (`old_id`, `new_id` - None when the copy has no such song - and `flac`, False
    when its file for it is no FLAC), each with the audio check's `verdict` of the new song (audio_check.Verdict; None while it isn't checked); `also`,
    the verdicts of songs the copy brings that the old one lacked.

    {decision, why, album}: REFUSED with copy_refused's code - `not_flac`, `incomplete` (not every song), `same`
    (half or more of the songs are the very audio already here, by their `s:` id - known before anything is
    measured), or the finding the copy as an album is flagged for (`lossy`, `padded`, `upsampled`). REPLACE only
    when every song was judged and NONE has a finding or is borderline - stricter than the album's own flag,
    which takes half its songs: 5 lossy of 12 must not replace anything by itself. Anything between is HELD for
    whoever asked, `why` saying which: `findings`, `borderline` or `unjudged`. `album` is the copy's verdict as
    the scan carries one (AlbumVerdict.summary) - the evidence.
    """
    def answer(decision, why, album=None):
        return {"decision": decision, "why": why, "album": album.summary() if album else None}

    if any(song.get("flac") is False for song in songs):
        return answer(REFUSED, "not_flac")
    if not songs or any(song.get("new_id") is None for song in songs):
        return answer(REFUSED, "incomplete")
    shared = sum(1 for song in songs if song["new_id"] == song.get("old_id") and str(song["new_id"]).startswith("s:"))
    if shared * 2 >= len(songs):
        return answer(REFUSED, "same")
    album = audio_check.album_verdict([song.get("verdict") for song in songs] + list(also))
    if album.flagged:
        return answer(REFUSED, _WHY_OF[album.issues[0]], album)
    if album.judged == album.flacs and not album.suspect and not album.borderline:
        return answer(REPLACE, None, album)
    return answer(HELD, "findings" if album.suspect else "borderline" if album.borderline else "unjudged", album)


# ================================================================ the replace: what a song is

def audio_id(path) -> str | None:
    """
    A FLAC's audio, whatever its tags or name: the audio key its loudness and its check are kept under (`s:` and
    the SHA-256 of its STREAMINFO, which holds the decoded audio's MD5) - or `z:` and the same hash for a file whose
    encoder left the MD5 empty (its rate, depth, length and frame sizes still tell an old song from its
    replacement; it is never counted as "the same audio"). None for a file that isn't a FLAC this reads.
    """
    info = streaminfo_of(path)
    if info is None:
        return None
    return loudness.audio_key(info, None) or "z:" + hashlib.sha256(info).hexdigest()


def snapshot(directory) -> dict[str, str | None]:
    """An album folder as the replace knows it: {file name: audio_id} for each audio file directly in it. Taken
    at the ask and kept with the job; a replace compares the folder against it, song by song."""
    return {entry.name: audio_id(entry) for entry in sorted(Path(directory).iterdir())
            if file_extension(entry.name) in AUDIO_EXTENSIONS and (entry.is_file() or entry.is_symlink())}


STAGED = ".deadwax-new-"
#? how much of the song name's SHA-256 a staged name carries (review L3): 64 bits, one folder's songs
STAGED_HASH = 16


def staged_name(name: str, job_id) -> str:
    """What a new song is called while it waits beside the old one: hidden, no audio file's extension, and short
    whatever the song is called (review L3: a 245-byte name with the job and `.part` after it was no name at all)
    - a hash of the song's name, then the job's id."""
    return f".{hashlib.sha256(name.encode('utf-8', 'surrogateescape')).hexdigest()[:STAGED_HASH]}{STAGED}{job_id}"


def clear_staged(directory, job_id) -> int:
    """Remove what a stopped replace of this job left staged in the folder (whole or `.part`) - only names this
    module makes for this job, and never through a link. How many."""
    mine = re.compile(rf"\.[0-9a-f]{{{STAGED_HASH}}}{re.escape(STAGED)}{re.escape(str(job_id))}(\.part)?")
    removed = 0
    for entry in list(Path(directory).iterdir()):
        if mine.fullmatch(entry.name) and not (entry.is_dir() and not entry.is_symlink()):
            entry.unlink()
            removed += 1
    return removed


def listed_path(root: str, replaces: str) -> str | None:
    """
    The one spelling of an album's path a replace takes (review M2): relative to the library, as the disk resolves
    and lists it. `A/../A/B`, `A//B/`, `./A/B`, a path through a linked artist folder, and - where the disk folds
    case - `a/b` all open the album at `A/B`, and each would have been held under a lock of its own. None for a
    path that can't be resolved inside the library.
    """
    try:
        base = Path(root).resolve()
        found = (base / replaces).resolve().relative_to(base)
        current = base
        for part in found.parts:
            if part not in os.listdir(current):
                return None
            current = current / part
    except (OSError, ValueError):
        return None
    return found.as_posix()



#? the old song's tags that describe the OLD audio, never carried: its levels - and its channel mask and its
#? ENCODER comment (review), which are the new file's own to say
CHANNEL_MASK = "waveformatextensible_channel_mask"
NOT_CARRIED = ("replaygain_", "r128_")
ITS_OWN = (CHANNEL_MASK, "encoder")


def carried(old: list[tuple[str, str]], new: list[tuple[str, str]]) -> list[tuple[str, str]]:
    """The comments a new song is given - pure: every one of the old song's as it is and in its order (hand edits,
    a key twice, its own spelling), less ReplayGain and R128, the channel mask and ENCODER; then the new file's
    own mask and ENCODER, in its order."""
    def of_the_audio(key: str) -> bool:
        return key.lower().startswith(NOT_CARRIED) or key.lower() in ITS_OWN

    return [pair for pair in old if not of_the_audio(pair[0])] + [pair for pair in new if pair[0].lower() in ITS_OWN]


def carry_tags(old, new) -> None:
    """Give the FLAC at `new` the old song's Vorbis comments (carried) and its pictures, as they are. The new
    file keeps what is its own: its audio and STREAMINFO, its encoder's vendor string, seek table and cue sheet."""
    from mutagen.flac import FLAC

    theirs, mine = FLAC(str(old)), FLAC(str(new))
    if mine.tags is None:
        mine.add_tags()
    mine.tags[:] = carried(list(theirs.tags or []), list(mine.tags))
    mine.clear_pictures()
    for picture in theirs.pictures:
        mine.add_picture(picture)
    mine.save()


def tagged_as(path, release: dict) -> bool:
    """Whether the song at `path` is already tagged as this release's (review M5) - by the release id in its tags,
    where an album's identity lives: a title someone has since edited by hand is still the release's song."""
    from mutagen.flac import FLAC

    try:
        #? opened as the FLAC it is, whatever its name: a staged song has no `.flac` to be typed by
        audio = FLAC(str(path))
        return bool(release.get("release_mbid")) and list(audio.get("musicbrainz_albumid") or []) == [release["release_mbid"]]
    except Exception:
        return False


# ================================================================ the replace: the plan

PENDING, DONE = "pending", "done"
#? whose a refusal is: the ALBUM's (it isn't what it was at the ask - the job ends), the COPY's (that source is
#? refused, with copy_refused's code), the SERVER's (folders or room - it can be tried again; its `why` is which,
#? for a listener's sentence: overlap, moved, locked, room - CANT), or only WAIT
ALBUM, COPY, SERVER, WAIT = "album", "copy", "server", "wait"


def _nothing_planned(job: dict, replaces: str, new: dict | None) -> dict:
    return {"ok": False, "refusal": None, "job_id": job.get("id"), "path": replaces, "album_dir": None, "songs": [],
            "gaps": [], "spare": [], "new": dict(new or {}), "damaged": [], "source_dirs": []}


def plan_replace(job: dict, replaces: str, old: dict, new: dict | None, download_root: str, library_root: str,
                 refused: frozenset | set = frozenset()) -> dict:
    """
    Everything a replace of the album at `replaces` (relative to the library) by this job's download would do.
    Touches nothing. `old` and `new` are the two snapshots ({file name of the OLD song: audio_id}); `new` is None
    while the copy is only being looked at - the plan's own `new` is then what to keep for the replace.

    The download's files are found and matched to the release exactly as a filing's are (plan_organization: the
    damaged check, the refused files, slskd's folder against the library's), and the old song each would
    duplicate is the song it replaces - the organizer's own judgement of "the same song", disc and track.

    {ok, refusal: {about, why, words} or None, album_dir, songs: [{old, old_id, new_id, flac, source, staged,
    state}] - every song of `old`, `new_id` None for one the copy lacks -, gaps: [{source, target, staged, track,
    new_id, state, tagged}] (songs the old copy lacked, filed under the organizer's name; `tagged` is whether one
    already in place carries the release's tags), spare (files of the download that are nobody's place: left
    where they are), new (the copy's snapshot - a gap under the name it is filed as), damaged, source_dirs}.
    """
    release = job.get("release") or {}
    plan = _nothing_planned(job, replaces, new)

    def refuse(about: str, words: str, why: str | None = None) -> dict:
        plan["refusal"] = {"about": about, "why": why, "words": words}
        return plan

    #? the album: delete's guards, every song a FLAC, still the release asked for
    problem = folder_problem(library_root, replaces, release.get("release_mbid"))
    if problem is not None:
        return refuse(ALBUM, problem.words)
    directory = Path(library_root) / replaces
    plan["album_dir"] = str(directory)
    #? (review L5) no snapshot of the album is no album to compare with: every song of the copy would be a "gap"
    if not old:
        return refuse(ALBUM, "nothing was kept of the album as it was when you asked, so nothing was replaced")
    now = {}
    for name in sorted(old):
        path = directory / name
        if path.is_symlink():
            return refuse(ALBUM, f"{name} {LINK_REFUSED}")
        if not path.is_file():
            return refuse(ALBUM, f"{name} isn't in the album any more, so nothing was replaced")
        now[name] = audio_id(path)
        #? (review L2) a song with no id is never "the same as it was": None == None says nothing of its audio
        if old[name] is None or now[name] is None:
            return refuse(ALBUM, f"deadwax can't read {name} as a FLAC, so nothing was replaced")
    #? a song added to the folder while any song is still the old one: the album isn't what was asked about (and
    #? the organizer could take the added file for a song's twin). Once every song is new, what is beside them
    #? is the replace's own filling of gaps, or nobody's business
    added = sorted(entry.name for entry in directory.iterdir()
                   if file_extension(entry.name) in AUDIO_EXTENSIONS and entry.name not in old)
    if added and any(now[name] == old[name] != (new or {}).get(name) for name in old):
        return refuse(ALBUM, f"{added[0]} was added to the album since you asked, so nothing was replaced")

    #? the download: found, matched and checked as a filing's - against the album's OWN folder (`into`), not the
    #? one the release would be filed into today: an album renamed by hand, carrying an edition in its name or
    #? kept under an artist folder spelled another way is paired song for song all the same
    filing = plan_organization(job, download_root, library_root, True, refused, into=directory)
    if filing.get("overlap"):
        return refuse(SERVER, f"{filing['overlap']}, so nothing was replaced", "overlap")
    if filing.get("arriving"):
        return refuse(WAIT, "slskd is still moving the download into its folder")
    if filing.get("damaged"):
        plan["damaged"] = list(filing["damaged"])
        return refuse(COPY, f"{len(filing['damaged'])} of its {filing.get('songs')} songs damaged", "damaged")
    #? a guard only, since the plan is made against the album's own folder: nothing is ever replaced from a plan
    #? of another folder's
    if filing.get("album_dir") and Path(filing["album_dir"]).resolve() != directory.resolve():
        return refuse(ALBUM, f"this release would be filed into {filing['album_dir']}, not {replaces}, so nothing was replaced")

    pairs: dict[str, dict] = {}
    for operation in filing["operations"]:
        #? (review L4) a cover or a log the organizer would file beside the songs (it plans them only when the
        #? download pairs with nothing here) is nobody's song: never a gap, and it stays in slskd's folder
        if operation.get("companion"):
            continue
        source, twin = Path(operation["source"]), operation.get("duplicate_of")
        target = (directory / twin) if twin else Path(operation["target"])
        inside = target.parent.resolve() == directory.resolve() and target.name not in old
        if twin in old and twin not in pairs:
            pairs[twin] = operation
            continue
        gap = {"source": str(source), "target": str(target), "track": operation.get("track"),
               "new_id": audio_id(source), "staged": str(directory / staged_name(target.name, job.get("id")))}
        #? (review L1) a link under a gap's name is never the gap, placed or to come: nothing is read or written
        #? through it
        if inside and not target.is_symlink() and gap["new_id"] is not None \
                and gap["new_id"] == (new or {}).get(target.name) == audio_id(target):
            #? a song the old copy lacked, already in place - from a run a stop cut short, which tagged it before
            #? it was placed (review M5); one that isn't the release's by its tags is staged again from its source
            plan["gaps"].append({**gap, "state": DONE, "tagged": tagged_as(target, release)})
        elif twin or operation.get("exists") or not inside or target.is_symlink():
            #? a second file of one song, a twin of a song added since, a name that's taken: never clobbered
            plan["spare"].append(str(source))
        else:
            plan["gaps"].append({**gap, "state": PENDING, "tagged": False})

    not_flac, unchecked, unread = [], [], []
    for name in sorted(old):
        source = pairs[name]["source"] if name in pairs else None
        flac = source is None or Path(source).suffix.lower() == ".flac"
        copy_id = audio_id(source) if source and flac else None
        if source and flac and copy_id is None:
            #? (review L2) a file is there for the song and deadwax can't read it: the copy's own fault, not a
            #? song it lacks - or, once checked, no longer the file that was
            (unchecked if new else unread).append(str(source))
        new_id = (new or {}).get(name) or copy_id
        if new_id is not None and now[name] == new_id:
            state = DONE
        elif now[name] == old[name]:
            state = PENDING if copy_id else None
        else:
            return refuse(ALBUM, f"{name} has changed since you asked, so nothing was replaced")
        if not flac:
            not_flac.append(Path(source).name)
        elif new and copy_id and copy_id != new.get(name):
            unchecked.append(str(source))
        plan["songs"].append({"old": name, "old_id": old[name], "new_id": new_id if state else None, "flac": flac,
                              "source": source, "state": state,
                              "staged": str(directory / staged_name(name, job.get("id")))})
    pending = [entry for entry in plan["songs"] + plan["gaps"] if entry["state"] == PENDING]
    for gap in plan["gaps"]:
        if Path(gap["source"]).suffix.lower() != ".flac":
            not_flac.append(Path(gap["source"]).name)
        elif gap["state"] == PENDING and (gap["new_id"] is None or (new and gap["new_id"] != new.get(Path(gap["target"]).name))):
            (unchecked if new else unread).append(gap["source"])
    if not new:
        plan["new"] = {song["old"]: song["new_id"] for song in plan["songs"] if song["new_id"]}
        plan["new"].update({Path(gap["target"]).name: gap["new_id"] for gap in plan["gaps"] if gap["new_id"]})
    plan["source_dirs"] = sorted({str(Path(entry["source"]).parent) for entry in plan["songs"] + plan["gaps"]
                                  if entry["source"]})

    if unread:
        plan["damaged"] = [{"file": Path(source).name, "source": source, "kind": "unreadable",
                            "why": "it can't be read as a FLAC", "extra": None} for source in unread]
        return refuse(COPY, f"{len(unread)} of its {filing.get('songs')} songs damaged", "damaged")
    if not_flac:
        return refuse(COPY, f"{len(not_flac)} of its songs {'is' if len(not_flac) == 1 else 'are'} not FLAC", "not_flac")
    if unchecked:
        return refuse(SERVER, f"{Path(unchecked[0]).name} in slskd's folder isn't the file that was checked, so nothing "
                              f"was replaced", "moved")
    lacking = [song["old"] for song in plan["songs"] if song["state"] is None]
    gone = [name for name in lacking if name in (new or {})]
    if gone:
        return refuse(SERVER, f"the copy's {gone[0]} isn't in slskd's folder any more, so nothing was replaced", "moved")
    if lacking:
        return refuse(COPY, f"it has no {lacking[0]}" + (f" (and {len(lacking) - 1} more)" if len(lacking) > 1 else ""),
                      "incomplete")
    locked = [folder for folder in plan["source_dirs"] if not can_move_out_of(Path(folder))]
    if locked:
        return refuse(SERVER, "; ".join(why_cannot_move_out_of(folder) for folder in locked), "locked")
    needed = sum(os.path.getsize(entry["source"]) for entry in pending)
    free = shutil.disk_usage(directory).free
    if needed > free:
        return refuse(SERVER, f"the new songs need {_megabytes(needed)} beside the old ones until they are swapped, "
                              f"and the library has {_megabytes(free)} free", "room")
    plan["ok"] = True
    return plan


def _megabytes(size: int) -> str:
    return f"{size / 1_000_000:,.0f} MB"


# ================================================================ the replace: the execute

def _synced(path) -> None:
    """Flushed to the disk - a file or a folder (its names); a filesystem that can't sync a folder is let be."""
    try:
        handle = os.open(path, os.O_RDONLY)
    except OSError:
        return
    try:
        os.fsync(handle)
    except OSError:
        pass
    finally:
        os.close(handle)


def _identity(path) -> tuple[int, int, int, int]:
    """Which file is at a path, and as last written: its inode, size, time of change and - (the second review,
    N1) an edit of the same length whose time was put back got past the first three - the time its inode last
    changed, which nothing sets. Never through a link."""
    found = os.lstat(path)
    return found.st_ino, found.st_size, found.st_mtime_ns, found.st_ctime_ns


class Untaggable(OSError):
    """A song the old copy lacked that couldn't be given the release's tags under its staged name."""


def _stage(source: Path, staged: Path, new_id: str | None, old: Path | None = None, release: dict | None = None,
           track: dict | None = None) -> tuple[int, int, int] | None:
    """
    One new song copied beside the album's own under its staged name - as `.part` until it is whole, tagged and
    synced, so a name without `.part` is always a whole song with every tag it will ever be given here: the old
    song's tags, pictures and permissions (`old`), or for a song the old copy lacked the release's, as a filing
    tags one (review M5: never in place afterwards, where a stop would leave it half said and unsynced). A gap that
    can't be tagged so raises Untaggable, its `.part` removed.

    Its audio once tagged must be the audio that was CHECKED - the plan's `new_id` (review M1), not whatever the
    download's file has become since. Returns which file `old` was when its tags were read (_identity), for the
    look before the swap.
    """
    part = staged.with_name(staged.name + ".part")
    shutil.copyfile(source, part)
    seen = None
    if old is not None:
        seen = _identity(old)
        carry_tags(old, part)
        try:
            os.chmod(part, stat.S_IMODE(old.stat().st_mode))
        except OSError:
            pass
    else:
        #? (the second review, N2) only a file mutagen types as FLAC without a `.flac` to go by is tagged: one with
        #? an ID3v2 block in front of the stream it takes for something else, or for nothing. And write_tags
        #? forgives a file it can't tag (a filing would rather file it untagged), so it is asked afterwards.
        #? Either way the gap is not placed - and that is the gap's alone, never the whole staging's (Untaggable)
        from mutagen.flac import FLAC

        try:
            a_flac = isinstance(easy_file(part), FLAC)
        except Exception:
            a_flac = False
        if a_flac:
            write_tags(part, release or {}, track, drop_stale_release_id=True)
        if not a_flac or not tagged_as(part, release or {}):
            part.unlink()
            raise Untaggable(f"{source.name} couldn't be tagged")
    if new_id is None or audio_id(part) != new_id:
        raise OSError(f"{source.name} was not the audio that was checked once tagged")
    _synced(part)
    os.replace(part, staged)
    return seen


def _moved_on(target: Path, audio: str | None, seen: tuple | None) -> str | None:
    """
    Why the file at `target` must not be renamed over (review H1), or None: the plan read it, and everything staged
    since took time. It must still be a file and no link, the very file whose tags were read (`seen`: an edit
    saved meanwhile would be lost under the swap), and the audio it was (`audio`).
    """
    if target.is_symlink():
        return f"{target.name} {LINK_REFUSED}"
    if not target.is_file():
        return f"{target.name} isn't in the album any more"
    if _identity(target) != seen or audio is None or audio_id(target) != audio:
        return f"{target.name} was changed while the new songs were being put beside it"
    return None


def _not_the_song(staged: Path, new_id: str | None, name: str) -> str | None:
    """Why the staged file must not be renamed into place (the second review, N4), or None: it was whole, synced
    and the checked audio when it was staged, and it has waited since under a name anyone could write to."""
    if new_id is None or staged.is_symlink() or audio_id(staged) != new_id:
        return f"what was put beside {name} is no longer the song that was checked"
    return None


def _swap(staged: Path, target: Path) -> None:
    """The one step that replaces a song: an atomic rename over it. The old song is gone, the new one is there."""
    os.replace(staged, target)


def _unstage(directory, job_id) -> None:
    try:
        clear_staged(directory, job_id)
    except OSError:
        pass


def execute_replace(job: dict, replaces: str, old: dict, new: dict, download_root: str, library_root: str,
                    refused: frozenset | set = frozenset()) -> dict:
    """
    Replace the album's songs with the download's - or finish a replace a stop left part done: the plan is made
    again here (plan_replace), so each song is swapped only if it is still the old one - and looked at once more
    in the moment before its swap (_moved_on).

    {plan, refusal (the plan's, nothing of the album written), replaced, already (songs that were the new audio
    before this run), filled (gaps filed), failed (why it stopped, in words - what was swapped stays swapped, and
    a second run finishes), removed_dirs}. Whatever it answers, nothing of this job's is left staged in the folder.
    """
    plan = plan_replace(job, replaces, old, new, download_root, library_root, refused)
    results = {"plan": plan, "refusal": plan["refusal"], "replaced": 0, "filled": 0, "failed": None, "removed_dirs": [],
               "already": sum(1 for song in plan["songs"] if song["state"] == DONE)}
    if not plan["ok"] or not new:
        results["refusal"] = plan["refusal"] or {"about": SERVER, "why": None, "words": "the copy was never checked"}
        #? (review M4) a refusal after a stop: the whole songs that run staged are nobody's now. Only once the
        #? plan has found the folder to be the album's (album_dir), and only this job's names
        if plan["album_dir"]:
            _unstage(plan["album_dir"], plan["job_id"])
        return results
    directory, release = Path(plan["album_dir"]), job.get("release") or {}
    pending = [song for song in plan["songs"] if song["state"] == PENDING]
    gaps = [gap for gap in plan["gaps"] if gap["state"] == PENDING]
    #? a gap in place whose tags aren't the release's (review M5): made again from its source, tagged, and swapped
    #? over itself - nothing is tagged where it lies
    again = [gap for gap in plan["gaps"] if gap["state"] == DONE and not gap["tagged"]]
    seen = {}
    try:
        #? whatever an earlier, stopped run staged is made again: the old songs' tags are read now, not then
        clear_staged(directory, plan["job_id"])
        for song in pending:
            seen[song["old"]] = _stage(Path(song["source"]), Path(song["staged"]), song["new_id"], old=directory / song["old"])
        for gap in gaps + again:
            if gap["state"] == DONE:
                seen[gap["target"]] = _identity(gap["target"])
            try:
                _stage(Path(gap["source"]), Path(gap["staged"]), gap["new_id"], release=release, track=gap["track"])
            except Untaggable:
                #? (the second review, N2) nobody's place after all: it stays in slskd's folder, and the rest go on
                plan["gaps"].remove(gap)
                plan["spare"].append(gap["source"])
        gaps, again = ([gap for gap in some if gap in plan["gaps"]] for some in (gaps, again))
        _synced(directory)
    except Exception as e:
        #? nothing of the album has changed in this run, and nothing is left in it
        results["failed"] = (f"the new songs couldn't be put beside the old ones ({type(e).__name__}: {e}), so nothing "
                             f"{'more ' if results['already'] else ''}was replaced")
        _unstage(directory, plan["job_id"])
        return results
    def stopped(why: str) -> dict:
        results["failed"] = (f"stopped after {results['replaced']} of {len(pending)} songs: {why}. What was replaced "
                             f"stays replaced, and nothing else was touched")
        _unstage(directory, plan["job_id"])
        return results

    try:
        #? every song is staged whole: only now does anything of the old copy go, a song at a time - each looked
        #? at again first (review H1), and what goes over it too (N4)
        for song in pending:
            target, staged = directory / song["old"], Path(song["staged"])
            changed = _moved_on(target, song["old_id"], seen[song["old"]]) or _not_the_song(staged, song["new_id"], target.name)
            if changed:
                return stopped(changed)
            _swap(staged, target)
            results["replaced"] += 1
        for gap in gaps:
            target, staged = Path(gap["target"]), Path(gap["staged"])
            #? a name taken since the plan - by a file or by a link, even one to nowhere - is never clobbered
            if target.exists() or target.is_symlink():
                staged.unlink()
                continue
            changed = _not_the_song(staged, gap["new_id"], target.name)
            if changed:
                return stopped(changed)
            _swap(staged, target)
            results["filled"] += 1
        for gap in again:
            target, staged = Path(gap["target"]), Path(gap["staged"])
            #? tagged by someone else meanwhile, or gone: theirs is left
            if _moved_on(target, gap["new_id"], seen[gap["target"]]) or tagged_as(target, release):
                staged.unlink()
                continue
            changed = _not_the_song(staged, gap["new_id"], target.name)
            if changed:
                return stopped(changed)
            _swap(staged, target)
        _synced(directory)
    except Exception as e:
        results["failed"] = (f"stopped after {results['replaced']} of {len(pending)} songs ({type(e).__name__}: {e}) - "
                             f"each song is there once, old or new")
        _unstage(directory, plan["job_id"])
        return results
    #? the download's own files go last, each only once the library holds that very audio - then its folder, as
    #? a filing's does (cleanup_source_dirs: never past music nobody filed)
    try:
        for entry in [(song["source"], directory / song["old"]) for song in plan["songs"]] + \
                     [(gap["source"], Path(gap["target"])) for gap in plan["gaps"]]:
            source = Path(entry[0]) if entry[0] else None
            if source is not None and source.is_file() and not source.is_symlink() and is_within(source, Path(download_root)) \
                    and not in_library(source, Path(library_root)) and not entry[1].is_symlink() \
                    and audio_id(entry[1]) == audio_id(source):
                source.unlink()
        results["removed_dirs"] = cleanup_source_dirs({"source_dirs": plan["source_dirs"]}, download_root, {}, library_root)
    except OSError as e:
        logger.warning(f"the album was replaced, but the download couldn't be cleared from slskd's folder ({e})",
                       extra={"frontend": True, "src": "slskd"})
    return results


async def _to_its_end(work: asyncio.Future) -> asyncio.CancelledError | None:
    """
    Wait for a thread's work however often the waiting is cancelled (review M3): a thread can't be stopped, so
    cancelling its caller only stopped the caller - which then let go of the locks the thread was still writing
    under. The cancellation, if one came, to raise once the thread has ended.
    """
    cancelled = None
    while not work.done():
        try:
            await asyncio.shield(work)
        except asyncio.CancelledError as stop:
            cancelled = stop
        except Exception:
            break
    return cancelled


async def replace(job: dict, replaces: str, old: dict, new: dict, download_root: str, library_root: str,
                  refused: frozenset | set = frozenset()) -> dict:
    """execute_replace on a thread, one at a time: under the release's lock (no download of it starts meanwhile),
    the album's (no apply, no cover) and the lock on its song files (no tag edit, no delete, no re-file), taken in
    that order. The caller must hold none. The album's locks are kept under its path, so a path spelled any other
    way than the library lists it is refused before a lock is taken (review M2) - and all three are kept until
    the thread has ended, whatever cancels the caller (review M3). Afterwards the scan reads the folder afresh."""
    if await asyncio.to_thread(listed_path, library_root, replaces) != replaces:
        plan = {**_nothing_planned(job, replaces, new), "refusal": {"about": ALBUM, "why": None, "words": OTHER_PATH}}
        return {"plan": plan, "refusal": plan["refusal"], "replaced": 0, "filled": 0, "failed": None,
                "removed_dirs": [], "already": 0}
    async with release_lock((job.get("release") or {}).get("release_mbid") or f"job:{job.get('id')}"):
        async with album_lock(replaces):
            #? (the second review) and the lock on the album's song files, which a hand tag edit, a delete and an
            #? artist re-file take - last, and marked as being replaced BEFORE it is waited for (store_index.
            #? replacing), so that whoever comes for it from now on is told at once and never queues behind this;
            #? the mark goes only once the thread has ended
            with replacing(replaces):
                async with songs_lock(replaces):
                    work = asyncio.ensure_future(asyncio.to_thread(execute_replace, job, replaces, old, new,
                                                                   download_root, library_root, refused))
                    cancelled = await _to_its_end(work)
    #? whenever it got as far as writing: a refusal wrote nothing of the album
    if work.exception() is None and work.result()["refusal"] is None:
        forget_cached_album(str(Path(library_root) / replaces))
        note_library_changed()
    if cancelled is not None:
        raise cancelled
    return work.result()


# ================================================================ the replace joined to a download: its row

#? how many copies one ask has refused before it stops by itself ("Try another source" starts a new count)
TRIES = 3
#? what a job's replaces_json `state` says it waits for or ended as (store.py JOB_COLUMNS): these and HELD. CHECK
#? and GO are a listener's answer waiting for the poller's next pass
CHECK, GO, PAUSED, STOPPED, KEPT, ENDED, REPLACED = "check", "replace", "paused", "stopped", "kept", "ended", "replaced"
#? what a check adds to replaces_json, dropped when the job moves to another source
OF_THE_CHECK = ("state", "why", "evidence", "new", "files", "said", "detail", "begun")

#? EVERY SENTENCE A ROW CAN SHOW, in a listener's words. (C's review, L2) /jobs' `replaces.words` is made ONLY of
#? these, counts, the audio check's evidence and a peer's name - kept on the job as `said`. Whatever the plan or
#? an exception said in its own words (a path, a folder's mode, an exception's name) is `detail`, an admin's
#? alone, and in the job's `error` as before.
#? "The copy from glassbeads ..." - a refused copy's lead, by copy_refused's code; its evidence follows in brackets
COPY_WORDS = {
    "same": "is the same copy you have",
    "lossy": "looks lossy",
    "padded": "is 24-bit in name only",
    "upsampled": "looks upsampled",
    "incomplete": "is missing songs",
    "not_flac": "isn't all FLAC",
    "damaged": "was damaged",
}
PASSED_ON = "You passed on the copy from {peer}"
DIDNT_ARRIVE = "The copy from {peer} didn't arrive"
THREE_TRIED = "Three copies were tried and none could replace yours. Your album is unchanged."
WAITING = "This copy is waiting for you"
HELD_WHY = {
    "findings": "{count} of its {songs} songs {look} like a fake FLAC, too few to refuse it",
    "borderline": "{count} of its {songs} songs {cut} off where the best lossy files do, and plenty of real masters",
    "unjudged": "{count} of its {songs} songs couldn't be checked",
}
REPLACED_WORDS = "Replaced {songs} with the copy from {peer}."
ADDED_WORDS = "Replaced {songs} with the copy from {peer}, and added {added} your copy lacked."
KEPT_WORDS = "You kept the copy you have."
NOTHING_REPLACED = "Nothing was replaced"
NOT_YET = "This copy is downloaded, but it couldn't be put in place yet"
NOT_FINISHED = "The replace didn't finish"
NOT_FILING = "this server isn't adding downloads to the library just now"
#? why a copy couldn't be put in place, by the plan's `why` for a refusal that is the server's - None for one
#? nobody expected (an exception, a failure part way)
CANT = {
    "locked": "deadwax can't move files out of the download folder.",
    "overlap": "The download folder and the library overlap.",
    "room": "There isn't enough room beside the album for the new songs.",
    "moved": "The copy's files aren't where they were when it was checked.",
    "filing": "This server isn't adding downloads to the library just now.",
    None: "Something went wrong that deadwax didn't expect.",
}
LACKS = "it lacks {count} of the album's {songs} songs"
HOW_FAR = "{new} of this album's {songs} songs {are} the new copy's and the rest are as they were."
FINISH = "Finish replacing to do the rest."
NOT_AS_ASKED = "This album isn't as it was when you asked."
NOT_AS_BEGUN = "The album isn't as it was when the replace began, so it stops here."
AT_THREE = "three copies have been tried for this album - try another source to start again"
STOPPED_REPLACING = ("deadwax stopped while it was replacing this album's songs. Each song is there once, old or "
                     "new. Finish replacing to do the rest.")


def copy_said(peer: str, why: str, reason: str | None = None) -> str:
    """ "The copy from glassbeads looks lossy (every song has nothing above 16 kHz ...)" - a refused copy's
    sentence, without its full stop: what the row, the log and the move to the next source all start with."""
    said = PASSED_ON.format(peer=peer) if why == "kept" else f"The copy from {peer} {COPY_WORDS[why]}"
    return f"{said} ({reason.rstrip('.')})" if reason else said


def refusal_reason(decision: dict) -> str | None:
    """The evidence a copy was refused on, in the audio check's own sentence (passes()'s `album`) - None for a
    refusal that needed none: the same audio."""
    return ((decision.get("album") or {}).get("evidence") or {}).get(audio_check.ISSUE_OF.get(decision.get("why")))


def held_words(why: str, album: dict | None) -> str:
    """Why a copy waits for its listener, with what was counted (passes()'s `why` and `album`)."""
    album = album or {}
    songs = album.get("flacs") or 0
    count = {"findings": album.get("suspect"), "borderline": album.get("borderline"),
             "unjudged": songs - (album.get("judged") or 0)}.get(why) or 0
    return f"{WAITING}: " + HELD_WHY[why].format(count=count, songs=songs, look="looks" if count == 1 else "look",
                                                cut="cuts" if count == 1 else "cut") + "."


def with_words(lead: str, words: str) -> str:
    """A lead and the plan's own words as one sentence: "Nothing was replaced: 02 - Glass.flac has changed ..."."""
    return f"{lead}: {words}" + ("" if words.endswith(".") else ".")


def songs_new(library_root: str, replaces: str, old: dict, new: dict) -> tuple[int, int]:
    """(C's review, M2) How many of the album's songs are the new copy's audio now, of how many - read from the
    folder (each song's STREAMINFO), so it is right whatever a plan made of it. Reads only."""
    folder = Path(library_root or "") / (replaces or "")
    return (sum(1 for name, was in (old or {}).items()
                if (new or {}).get(name) and new[name] != was and audio_id(folder / name) == new[name]), len(old or {}))


def how_far(new: int, songs: int) -> str:
    return HOW_FAR.format(new=new, songs=songs, are="is" if new == 1 else "are")


def lacking_words(plan: dict) -> str:
    """A copy that isn't whole, in counts (the plan's own words name a file)."""
    return LACKS.format(count=sum(1 for song in plan["songs"] if song["state"] is None), songs=len(plan["songs"]))


def paused_said(why: str | None = None) -> str:
    return f"{NOT_YET}. {CANT.get(why, CANT[None])}"


def stopped_said(new: int, songs: int, why: str | None = None, cause: bool = True) -> str:
    """A replace cut short, for a listener: how many songs are new, why it couldn't go on, and what to do."""
    return " ".join([f"{NOT_FINISHED}.", how_far(new, songs), *([CANT.get(why, CANT[None])] if cause else []), FINISH])


def settled(refusal: dict, new: int, songs: int, begun: bool) -> tuple[str, str, str]:
    """
    (C's review, M2, L1, L2) What a refusal that isn't the copy's makes of the job - pure: (the state, the
    listener's sentence, the job's `error` with the plan's own words). The ALBUM's ends it; the server's pauses
    it - unless the album already holds new songs or the replace had begun (`begun`: it was stopped before),
    when it stays `stopped`, "finish" its only answer: "keep" would call a part-replaced album the copy you
    have. Either way, with songs already new the words count them and never say "nothing was replaced".
    """
    words = refusal["words"] if not new else refusal["words"].replace(", so nothing was replaced", "")
    if refusal["about"] == ALBUM:
        if new:
            return ENDED, f"{how_far(new, songs)} {NOT_AS_BEGUN}", with_words(how_far(new, songs).rstrip("."), words)
        return ENDED, f"{NOTHING_REPLACED}. {NOT_AS_ASKED}", with_words(NOTHING_REPLACED, words)
    if new or begun:
        return (STOPPED, stopped_said(new, songs, refusal.get("why")),
                with_words(f"{NOT_FINISHED}. {how_far(new, songs).rstrip('.')}", words))
    return PAUSED, paused_said(refusal.get("why")), with_words(NOT_YET, words)


def replaced_words(results: dict, peer: str) -> str:
    """What a finished replace says: how many songs are the new copy's, and how many it added."""
    def songs(count: int) -> str:
        return f"{count} song{'' if count == 1 else 's'}"

    done = results["replaced"] + results["already"]
    if results["filled"]:
        return ADDED_WORDS.format(songs=songs(done), peer=peer, added=songs(results["filled"]))
    return REPLACED_WORDS.format(songs=songs(done), peer=peer)


def all_flac(files: list[dict]) -> bool:
    """Whether a candidate's files (each {filename}) are a FLAC copy: some audio, and every audio file a FLAC."""
    kinds = [kind for kind in (file_extension(file.get("filename") or "") for file in files or []) if kind in AUDIO_EXTENSIONS]
    return bool(kinds) and set(kinds) == {"flac"}


def row_state(job: dict) -> str:
    """
    Where a download that replaces a copy stands, for its row - pure, from the job as the store has it:
    `coming` (queued or downloading), `checking`, `replacing`, `replaced`; `held` (the copy waits for its
    listener), `paused` (the server couldn't check or place it - it can be tried again), `stopped` (a replace cut
    short, part done or not), `kept`, `ended` (the album isn't what it was at the ask); `moving` (a copy refused,
    the next source being asked), `failed` (refused or failed, and nothing asked next) and `cancelled`.
    """
    status, kept = job.get("status"), (job.get("replaces") or {}).get("state")
    if status == "organizing":
        return "checking" if job.get("checking") else "replacing"
    if status == "organized":
        return REPLACED
    if status == "failed":
        return "moving" if (job.get("notice") or {}).get("moving") else "failed"
    if status == "complete":
        return kept if kept in (HELD, PAUSED, STOPPED, KEPT, ENDED) else "checking"
    return "cancelled" if status == "cancelled" else "coming"


def answers(job: dict, sources_left: int) -> list[str]:
    """Which answers POST /download/jobs/{id}/replacement takes for this job now - pure. `another` only while a
    source is left that was never tried: it gives up the copy in hand."""
    another = ["another"] if sources_left else []
    return {HELD: ["replace", *another, "keep"], PAUSED: ["replace", *another, "keep"], STOPPED: ["finish"],
            "failed": another, "cancelled": another}.get(row_state(job), [])


def row(job: dict, sources_left: int, admin: bool = False) -> dict:
    """
    What GET /download/jobs says of a download that replaces a copy, beside the row every download has.

    `words` is the replace's own sentence for the state the row is in, always a listener's (`said`): of a copy
    held, paused, stopped, kept, ended or replaced; of a copy refused, while the job is still at that source
    (`failed`, `moving` - the notice is from the job's peer). None otherwise: a download coming, or one that failed
    as any download does, says so the way every row does (`error`, `notice`). `detail` - the plan's or an
    exception's own words, which can name a path - is there for an admin only.
    """
    replaces, state = job.get("replaces") or {}, row_state(job)
    waits = state in (HELD, PAUSED, STOPPED, KEPT, ENDED, REPLACED)
    refused = state in ("failed", "moving") and (job.get("notice") or {}).get("from") == job.get("username")
    return {"path": replaces.get("path"), "state": state, "why": replaces.get("why") if state == HELD else None,
            "evidence": replaces.get("evidence") if state == HELD else None,
            "words": replaces.get("said") if waits or refused else None,
            **({"detail": replaces.get("detail") if waits else None} if admin else {}),
            "answers": answers(job, sources_left), "sources_left": sources_left}
