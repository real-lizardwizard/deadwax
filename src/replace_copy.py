"""
Find another copy (F4; notes/audio-check.md "F4 - Find another copy"): an album Needs a look flags as a fake
FLAC is asked of Soulseek again, the people whose copy is known bad left out of the picking.

This is the ask's half, and it only reads: whether an album folder can be asked about at all (folder_problem),
and who is left out of its Sources and why (left_out, mark - pure; who_is_left_out reads the store). The
replace itself - the ninth writer to the library, plan/execute - is added to this module by the commit after.
"""

import asyncio
from datetime import datetime
from pathlib import Path

from src.matching import AUDIO_EXTENSIONS, file_extension
from src.organizer import is_within, read_album_mbid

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
}
UNKNOWN_WHY = "Their copy was refused"
UNKNOWN_SOURCE = "deadwax doesn't know who this copy came from, so nobody is left out."
UNKNOWN_SOURCE_BUT = "deadwax doesn't know who this copy came from, so only people whose copy was refused before are left out."

NOT_IN_LIBRARY = "that album is not inside the library"
NO_AUDIO = "that folder holds no audio, so it isn't an album"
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
    not its root, and hold audio directly (delete's own guards - library.delete_album); every song of it a FLAC
    (a new FLAC takes an old song's exact name, which no MP3's can be); and matched to the release asked for
    (Sources needs the tracklist). Reads the folder's listing and tags: a thread's work.
    """
    directory = Path(root) / replaces if root and replaces else None
    if directory is None or not is_within(directory, Path(root)) or directory.resolve() == Path(root).resolve() \
            or not directory.is_dir():
        return Refused(400, NOT_IN_LIBRARY)
    kinds = [file_extension(entry.name) for entry in directory.iterdir() if entry.is_file()]
    songs = [kind for kind in kinds if kind in AUDIO_EXTENSIONS]
    if not songs:
        return Refused(400, NO_AUDIO)
    others = [kind for kind in songs if kind != "flac"]
    if others:
        return Refused(409, f"This album isn't all FLAC ({len(others)} of its {len(songs)} songs "
                            f"{'is' if len(others) == 1 else 'are'} {' and '.join(sorted({k.upper() for k in others}))}), "
                            f"so another copy can't take its songs' places one for one.")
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
