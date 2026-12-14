"""
The audio check's measurements, kept and judged - and the two times a song is checked (3.0.8,
notes/audio-check.md).

src/audio_check.py measures a FLAC and judges what was measured; this is the part between it and the rest
of deadwax, as src/levels.py is for src/loudness.py:

  - WHAT IS KEPT (store.py's `audio_check`, by audio key) is read once into memory and JUDGED there
    (verdicts()): a mapping of key -> audio_check.Verdict that the queue reads on every request without
    touching SQLite or a file. A check kept (keep()) replaces the mapping rather than changing it, so a
    reader in a worker thread holds one that never moves under it. stamp() says which mapping is in hand -
    what the Needs-a-look count is kept by, beside the scan's generation.
  - AT FILING (check_filed(), the poller's task after measure_filed()): each FLAC a download just filed is
    checked from its local file and kept, on the same low-priority thread of its own a filed song's
    loudness is measured on (levels._quietly). Never raises, never holds up the poller.
  - LIBRARY CARE'S RUN (check_album(), POST /deadwax/library/audio_check): one album folder a call - the
    run is driven from the client, an album at a time (notes/decisions.md) - checking its FLACs that have no
    kept row of the shape as it is now, and answering every song's verdict and the album's.

One song is measured at a time in the whole process (_one_at_a_time): the run and a filing never read two
files at once from a disk that is also playing music.

Reads files and writes only deadwax's database: nothing here writes to, moves or deletes anything in the
library, so it is not a ninth writer.
"""

import asyncio
import os
import threading
from pathlib import Path

from src import audio_check, library
from src.levels import _quietly, missing_libraries, streaminfo_of
from src.logger import logger
from src.organizer import is_within

#? What the route's answer says of a song that couldn't be opened just now (an OSError - the file gone, the
#? disk away): nothing is kept of it, so the next run tries it again.
READ_FAILED = "it couldn't be read just now"
#? ...and of a .flac file with no STREAMINFO to key it by: not a FLAC inside. (A damaged file's reason is
#? libsndfile's own.)
NOT_FLAC = "it isn't a FLAC file inside"
#? ...and of a song the scan lists that is a link leading out of the library: the scan reads its tags, as it
#? does every file's; its sound is never read from here.
OUTSIDE = "it is a link that leads out of the library, so it isn't read"

#? The verdicts in memory: the store they are of (its path - "" for none, None before any was asked for),
#? whether that store's rows have all been read, the mapping, and a number that moves with every change.
_of: str | None = None
_whole = False
_verdicts: dict[str, audio_check.Verdict] = {}
_stamp = 0

#? One measurement at a time, process-wide. A threading lock taken IN the measuring thread, not an asyncio
#? one: the waiting is done by a low-priority thread, and nothing is bound to an event loop.
_one_at_a_time = threading.Lock()


def available() -> bool:
    """Whether songs can be checked on this server at all: numpy and soundfile importable."""
    return missing_libraries() is None


def _place(store) -> str:
    return str(getattr(store, "path", "")) if store is not None and getattr(store, "available", False) else ""


def _judged(rows: list[dict]) -> dict[str, audio_check.Verdict]:
    """Every kept row of this shape, judged. A worker thread's work on a big library."""
    found = {}
    for row in rows:
        verdict = audio_check.verdict_of(row)
        if verdict is not None:
            found[row["audio_key"]] = verdict
    return found


async def verdicts(store) -> dict[str, audio_check.Verdict]:
    """
    Every checked song's verdict, by audio key - read from the store and judged the first time it is asked
    for (and again for another store), from memory after that. The mapping returned is never changed: a
    newer one takes its place. With no store, what this process has checked. A read that fails answers what
    this process has checked and is tried again on the next ask.
    """
    global _of, _whole, _verdicts, _stamp
    place = _place(store)
    if _whole and _of == place:
        return _verdicts
    rows = await store.audio_check_all(audio_check.SHAPE) if place else []
    if rows is None:
        return _verdicts if _of == place else {}
    judged = await asyncio.to_thread(_judged, rows)
    #? nothing is awaited from here. Another ask may have read them meanwhile; and a check kept for this
    #? store while its rows were being judged is the newer word on its song
    if not (_whole and _of == place):
        _verdicts = {**judged, **(_verdicts if _of == place else {})}
        _of, _whole = place, True
        _stamp += 1
    return _verdicts


def stamp() -> tuple:
    """Which verdicts are in hand, as a value: it moves when any verdict does, or the store they are of."""
    return (_of, _stamp)


def forget() -> None:
    """Drop what is in memory, so the next ask reads the store again (the tests')."""
    global _of, _whole, _verdicts, _stamp
    _of, _whole, _verdicts = None, False, {}
    _stamp += 1


async def keep(store, row: dict) -> audio_check.Verdict | None:
    """A check kept - in the database (a failure there is logged by the store, and costs only the next
    start measuring the song again) and in memory - and its verdict. None for a row that can't be judged."""
    global _of, _whole, _verdicts, _stamp
    verdict = audio_check.verdict_of(row)
    if verdict is None:
        return None
    await verdicts(store)
    place = _place(store)
    if place:
        await store.audio_check_put(row)
    #? nothing awaited from here
    if _of != place:
        _of, _whole, _verdicts = place, False, {}
    _verdicts = {**_verdicts, row["audio_key"]: verdict}
    _stamp += 1
    return verdict


# ---------------------------------------------------------------- one file

class NotChecked(Exception):
    """This file couldn't be checked this time, and nothing is kept of it: it couldn't be opened just now,
    it isn't a FLAC inside, or it is damaged. `why` is the reason in words."""

    def __init__(self, why: str):
        super().__init__(why)
        self.why = why


def streaminfo_of_file(path) -> bytes | None:
    """
    The STREAMINFO of the FLAC at `path`, read from the file: as src/levels.py reads it - what its loudness
    is keyed by - or, for a file that reader won't take (an ID3 tag longer than it reads in front of the
    stream), as mutagen reads it, which is how the scan reads every file's. So the scan and a check always
    key a file the same way. None for a file that can't be read or isn't a FLAC.
    """
    raw = streaminfo_of(path)
    if raw is None:
        try:
            from mutagen.flac import FLAC
            raw = audio_check.tagged_streaminfo(FLAC(str(path)))
        except Exception:
            raw = None
    return raw


def identify(path) -> tuple[str | None, int | None, bool]:
    """
    The FLAC at `path` as a check knows it, read from the file: the key it is checked under
    (audio_check.file_key - the key the scan gives its track; None for a file that can't be read or isn't a
    FLAC), the depth its STREAMINFO gives, and whether the file is there at all. A thread's work.
    """
    try:
        info = os.stat(path)
    except OSError:
        return None, None, False
    raw = streaminfo_of_file(path)
    return audio_check.file_key(raw, info.st_size, info.st_mtime_ns), audio_check.depth_of(raw), True


def _measure(path, stop):
    with _one_at_a_time:
        return audio_check.measure_file(path, stop)


async def check_file(store, path, again: bool = False, stop=None) -> tuple[audio_check.Verdict, bool]:
    """
    One FLAC file's verdict, and whether this call measured it: the kept one when there is one of the shape
    as it is now (unless `again`), else measured on a low-priority thread and kept.

    WHAT IS KEPT OF A FILE THAT CAN'T BE READ: a FLAC of a depth libsndfile can't open (20- or 32-bit) is
    kept as `unreadable` - that is its audio's own, and trying again changes nothing. Anything else that
    stops the check - the file couldn't be opened just now, it isn't a FLAC inside, it is damaged or cut
    short - raises NotChecked and keeps NOTHING: the key is the audio's, and a good copy of the same audio
    (the same file fetched again, whole) must not inherit a damaged copy's "couldn't be read". Such a file
    is tried again on the next run. Raises audio_check.Stopped when `stop` was set.
    """
    key, depth, there = await asyncio.to_thread(identify, path)
    if key is None:
        raise NotChecked(NOT_FLAC if there else READ_FAILED)
    kept = (await verdicts(store)).get(key)
    if kept is not None and not again:
        return kept, False
    try:
        measured = await _quietly(lambda: _measure(path, stop))
    except audio_check.CannotCheck as e:
        if depth in audio_check.CHECKED_DEPTHS.values():
            raise NotChecked(str(e)) from e
        why = f"it is a {depth}-bit FLAC, which deadwax can't read"
        verdict = await keep(store, audio_check.unreadable_row(key, why))
        return verdict or audio_check.unreadable(why), True
    except OSError as e:
        raise NotChecked(READ_FAILED) from e
    #? kept in the database AND in memory, or in neither: a request cancelled between the two (its client
    #? gone) would leave a row the mapping doesn't know, and the song measured again on the next run
    verdict = await asyncio.shield(keep(store, audio_check.row_of(key, measured)))
    return verdict or audio_check.judge(measured), True


# ---------------------------------------------------------------- at filing

async def check_filed(store, paths) -> int:
    """
    The FLAC songs a download just filed, checked from their local files and kept - so a download that
    looks like a lossy copy, a padded 24-bit or an upsampled file is in Needs a look once the library is
    next read. Reads only, and writes only deadwax's database: not a writer to the library. A song checked
    already (the same audio, wherever it was) is passed over. Never raises. How many were measured.
    """
    if store is None or not getattr(store, "available", False) or not available():
        return 0
    measured = 0
    #? each folder's songs' verdicts (a download is one folder; nothing here assumes so)
    folders: dict[str, list] = {}
    for path in paths:
        try:
            verdict, fresh = await check_file(store, path)
            measured += 1 if fresh else 0
            folders.setdefault(str(Path(path).parent), []).append(verdict)
        except NotChecked as e:
            logger.info(f"filed song {path} isn't checked for being a lossy or padded copy ({e.why})")
        except Exception as e:
            logger.warning(f"checking filed song {path} failed ({type(e).__name__}: {e})")
    try:
        for folder, found in folders.items():
            album = audio_check.album_verdict(found)
            if album.flagged:
                #? said in the event log as it is found: nothing else tells the page before its next read
                where = Path(folder)
                logger.warning(f"{where.parent.name} - {where.name}: "
                               f"{' '.join(album.evidence[code] for code in album.issues)} Needs a look will list it.",
                               extra={"frontend": True})
    except Exception as e:
        logger.warning(f"summing up the filed songs' checks failed ({type(e).__name__}: {e})")
    if measured:
        logger.info(f"checked {measured} filed song(s) for lossy, padded and upsampled copies")
    return measured


# ---------------------------------------------------------------- Library care's run: one album

def _flacs_in(directory: Path, root: Path) -> list[tuple[Path, str, bool]]:
    """
    An album folder's FLAC songs AS THE SCAN LISTS THEM - library.read_album_dir(), the scan's own reading
    of a folder, so the run's summary of an album and the scan's are of the same songs: a file is a song when
    the scan makes a track of it (not a macOS `._` companion, not a file mutagen can't open), a FLAC when
    that track carries an audio key, and in the album's own track order. Each as (its path, the key the scan
    gives it, whether it resolves inside the library - a link out of it is listed, as the scan lists it, and
    never read from here). A thread's work: it reads each file's tags, as a scan of the folder does.
    """
    album = library.read_album_dir(directory, root)
    found = []
    for track in (album or {}).get("tracks") or []:
        key = track.get("audio_key")
        if key:
            path = directory / track["filename"]
            found.append((path, key, is_within(path, root)))
    return found


def song_answer(name: str, verdict: audio_check.Verdict, fresh: bool) -> dict:
    """One song of the run's answer: a file checked, or kept as one that can't be read."""
    state = "unreadable" if verdict.kind == audio_check.UNREADABLE else "checked"
    return {"file": name, "state": state, "fresh": fresh, **verdict.as_json()}


def _no_verdict(name: str, state: str, words: str, why: str | None) -> dict:
    return {"file": name, "state": state, "fresh": False, "verdict": None, "findings": [], "borderline": False,
            "khz": None, "fall_db": None, "over_db": None, "rate": None, "bits": None, "bits_used": None,
            "words": words, "why": why}


def failed_answer(name: str, why: str) -> dict:
    """...and a file nothing could be said or kept of this time: the same fields, no verdict."""
    return _no_verdict(name, "failed", f"Couldn't be checked: {why}.", why)


def unchecked_answer(name: str) -> dict:
    """...and, asked only for what is kept, a file not checked yet."""
    return _no_verdict(name, "unchecked", "Not checked yet.", None)


async def check_album(store, root: str, album_path: str, again: bool = False, kept_only: bool = False) -> dict:
    """
    One album folder's FLAC songs checked - those with no kept row of the shape as it is now, or every one
    with `again` - and every song's verdict answered with the album's (audio_check.album_verdict). The
    caller has made sure the folder is inside the library. The songs are the scan's own (_flacs_in), so
    `album` here is the summary the scan carries for the folder.

    STOPPING: this stops when it is CANCELLED, and only then - the `finally` sets the stop event, and the
    measuring thread ends at its next stretch. uvicorn cancels no handler when its client goes, so the route
    runs this under unless_abandoned(), which does (src/routes/library.py check_audio). What was measured
    before the stop stays kept; the song being read when it lands is not kept.

    With `kept_only` nothing is measured: each song answers what is kept of it, or `state` "unchecked" - an
    album's detail, read without a file's sound being read.

    Each song: `state` "checked" (judged: `verdict` lossy, borderline, padded, upsampled or nothing),
    "unreadable" (a depth libsndfile can't open; kept, so not tried again) or "failed" (it couldn't be read
    just now, is damaged, or is a link out of the library; nothing kept, `verdict` null, tried again next
    run - see check_file) - and `fresh`, whether this call measured it. A link out of the library is never
    read: it answers what is kept under the scan's key for it (the same audio checked elsewhere), as the
    scan counts it, or "failed".
    """
    directory = Path(root) / album_path
    files = await asyncio.to_thread(_flacs_in, directory, Path(root))
    stop = threading.Event()
    songs, judged = [], []
    try:
        for path, key, inside in files:
            if kept_only or not inside:
                verdict = (await verdicts(store)).get(key)
                if verdict is not None:
                    judged.append(verdict)
                    songs.append(song_answer(path.name, verdict, False))
                elif kept_only:
                    songs.append(unchecked_answer(path.name))
                else:
                    songs.append(failed_answer(path.name, OUTSIDE))
                continue
            try:
                verdict, fresh = await check_file(store, path, again, stop)
            except NotChecked as e:
                logger.info(f"{path} couldn't be checked ({e.why})")
                songs.append(failed_answer(path.name, e.why))
                continue
            judged.append(verdict)
            songs.append(song_answer(path.name, verdict, fresh))
    finally:
        #? cancelled (whoever asked has gone), or it is over: a measurement still under way stops at its
        #? next stretch
        stop.set()
    #? a song that failed (or, kept only, isn't checked yet) is a FLAC of the album with no verdict: it
    #? counts among its songs, unjudged
    album = audio_check.album_verdict(judged + [None] * (len(songs) - len(judged)))
    return {"album_path": album_path, "shape": audio_check.SHAPE, "measured": sum(1 for song in songs if song["fresh"]),
            "songs": songs, "album": album.summary()}
