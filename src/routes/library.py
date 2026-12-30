import asyncio
from contextlib import AsyncExitStack
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from pydantic import BaseModel, Field

from src.config import Config
from src.artist_art import artist_folder, execute_artist_art, plan_artist_art
from src.artist_refile import execute_artist_refile, plan_artist_refile
from src.artists import (ARTIST_ART_KINDS, KIND_LABELS, artist_facts, artist_match,
                         best_per_kind)
from src.api.artist_images_endpoint import (PICTURE_URL_MAX, ArtistImagesClient, PictureHostDown, PictureHostSlow,
                                            PictureRefused, PicturesBusy, artist_pictures, host_of, picture_address,
                                            sources_away)
from src.api.musicbrainz_endpoint import MusicBrainzUnavailable
from src.config import COVER_ART_SIZES, rename_wait_seconds
from src.disc_art import (choose_from_caa, choose_from_fanarttv, disc_art_filename, disc_face, plan_disc_art,
                          save_disc_art)
from src.library import generation as scan_generation
from src.library import holds_albums
from src.library import (MIME_BY_EXTENSION, SCAN_FORMAT, albums_without_tracks, compact_for_wire, delete_album,
                         drain_cache_changes, embedded_pictures, find_artist_art, find_disc_art, library_is_behind,
                         forget_cached_album, load_album_art, load_artist_art,
                         read_album_details, read_artist_mbid, scan_library, seed_cache,
                         snapshot_library, summarize_for_deletion)
from src.logger import logger
from src.metadata_health import ISSUE_TYPES, attach_issues, decorations, settings_read
from src.navidrome_listing import LISTING_FRESH_SECONDS, LISTING_STALE_SECONDS, navidrome_listing
from src.matching import AUDIO_EXTENSIONS, file_extension
from src.organizer import is_within
from src.api.coverart_endpoint import CoverArtClient
from src.api.lrclib_endpoint import lrclib
from src.lyrics import fetch_album_lyrics, read_track_lyrics
from src.retag import (NOT_A_PICTURE, changes_player_ids, execute_retag, hold_back_rename, move_retagged,
                       plan_cover_art, plan_cover_upload, plan_retag, save_cover_art, uploaded_picture_type)
from src.api.json_etag import answer_packed, json_with_etag, pack
from src.api.picture_body import read_picture
from src.api.navidrome_endpoint import NavidromeClient, NavidromeError, SignedOut, client_for, navidrome
from src.routes.download import ClientGone, unless_abandoned
from src.scan_wait import (SCAN_CALL_TIMEOUT_SECONDS, SCAN_MAX_POLLS, SCAN_POLL_SECONDS,
                           SCAN_WAIT_CAP_SECONDS, ScanStatus, WaitState, begin, read_status,
                           scanned_since_hold, step)
from src.store_index import (BEING_REPLACED, album_lock, being_replaced, index_folder, mark_deleted, reconcile_scan,
                             reindex_merged, reindex_moved, songs_lock)
from src.track_tags import execute_tag_edits, plan_tag_edits
from src.users import LOCAL_USER, current_user, require
from src import audio_check, audio_check_kept, index_keep, library_ledger

#? One client for the process, closed with the app in src/api/app.py. Cover art is fetched
#? rarely and one at a time, so there is nothing to gain from per-request clients and a
#? little to lose - each would open a fresh TLS connection to archive.org.
coverart_client = CoverArtClient()

#? Same reasoning as above, and the same lifespan closes it. Artist images come from two hosts
#? that know nothing of each other, neither of them MusicBrainz.
artist_images_client = ArtistImagesClient()

router = APIRouter()

#? (2.0.0-player.48) The routes here an admin alone could use until 2.0.0-player.61, now each by its
#? permission (src/users.py require - an admin has every one, and can give either to an ordinary person in
#? People): EDIT - Edit albums - everything that rewrites an album's files and nothing that removes or moves
#? one: apply a release, edit tags, covers, lyrics, CD art, an artist's pictures and the artist search the
#? main page's picker asks; LIBRARY - Look after the library - deleting, re-filing an artist, a rescan, and
#? the review queue (Needs a look, the new-imports count). Without it, 403 in words; reading the library
#? stays everyone's. The whole router is checked for a session in src/api/app.py; tests/test_logins.py
#? names every route's permission.
EDIT = [Depends(require("edit"))]
LIBRARY = [Depends(require("library"))]


def _store(request: Request):
    """
    The SQLite store, or None.

    Looked up defensively rather than assumed: the store is attached by the app's lifespan, so
    a route imported into a test or the dev harness without one must still answer. Every
    caller below treats None as "nothing is remembered", which is the same shape as the store
    having failed to open - so there is one degraded path, not two.
    """
    return getattr(request.app.state, "store", None)


#? Which LIBRARY_PATH's saved scan has been loaded into memory. Once per root per process:
#? after that the in-memory cache is the fresher of the two, and re-seeding would be waste.
_cache_loaded_for: str | None = None
_cache_load_lock = asyncio.Lock()


async def _ensure_cache_loaded(request: Request) -> None:
    """
    Load the saved scan into memory, the first time the library is asked for.

    Lazily rather than at startup, for the same reason the library isn't scanned until its tab
    is opened: people who never look at it shouldn't pay for it. It is one indexed read, and
    it is the difference between the first visit after a restart re-reading every tag in the
    library and merely statting every folder.
    """
    await _load_saved_scan(_store(request))


async def _load_saved_scan(store) -> None:
    """_ensure_cache_loaded's work, given the store - the start-up scan has no request (2.0.0-player.65)."""
    global _cache_loaded_for
    root = Config.LIBRARY_PATH or ""

    if not root or _cache_loaded_for == root:
        return

    async with _cache_load_lock:
        if _cache_loaded_for == root:
            return

        if store is not None:
            taken = seed_cache(await store.load_library_cache(root, SCAN_FORMAT))
            if taken:
                logger.info(f"library: loaded {taken} album(s) from the saved scan")

        _cache_loaded_for = root


async def _persist_cache(request: Request, scan: dict | None = None, walked: str | None = None) -> None:
    """
    Save what the scan cache learned, so a restart picks up from it instead of from nothing.

    Called after every real scan AND after every forget. The forget matters as much as the
    scan: an in-place retag doesn't move the folder's mtime, so a saved row left behind would
    load the pre-edit tags straight back in on the next restart and they would match.

    After a real scan it also brings the store index in line (step 2 - src/store_index.py):
    every album recorded, and what the scan no longer found marked missing. `scan` is only ever
    a real scan - a snapshot never comes through here, and must not: it is the last scan, not
    the disk. `walked` is the root that scan walked.
    """
    await _save_scan(_store(request), scan, walked)


async def _save_scan(store, scan: dict | None = None, walked: str | None = None) -> bool:
    """_persist_cache's work, given the store - the start-up scan has no request (2.0.0-player.65).

    `walked`, the root a scan walked: when LIBRARY_PATH has changed since (saved in the settings tab while the walk
    ran - minutes, on a big library's first start after an upgrade), nothing of it is saved. Saved under the new
    root, the old library's paths would have been its index, its real albums marked missing, and the new root
    counted as scanned (the 2.0.0-player.65 review). False when it is set aside so."""
    upserts, removals = drain_cache_changes()

    if store is None:
        return True

    root = Config.LIBRARY_PATH or ""

    if walked is not None and walked != root:
        logger.info("library: LIBRARY_PATH changed while the library was being read - that scan is set aside",
                    extra={"frontend": True})
        return False

    if upserts or removals:
        await store.save_library_cache(root, upserts, removals, SCAN_FORMAT)

    if scan is not None and not scan.get("problem"):
        await store.record_library_scan(
            root, scan["scanned_at"], scan["scan_seconds"], scan["album_count"]
        )
        #? from when the walk began: a writer's update since is newer than anything it saw
        began = (scan.get("scanned_at") or 0) - (scan.get("scan_seconds") or 0)
        await reconcile_scan(store, root, scan["albums"], since=began if began > 0 else None)
    return True


async def scan_at_start(store) -> None:
    """
    (2.0.0-player.65, the 2.0.0 release review) The library walked once, in the background, as deadwax starts - when
    the store index has never been filled from a scan of LIBRARY_PATH (store_index_scanned). An upgrade whose saved
    scan is of an older SCAN_FORMAT seeds nothing from it (seed_from_saved_scan), so until something scanned, album
    pages couldn't offer Add, Find couldn't see the library, and the first admin's library waited. Through the same
    machinery as every scan - scan_library (its lock: never two walks at once; a request's scan meanwhile waits for
    this one and reads it from the cache) and _save_scan (the saved scan, the index, store_index_scanned) - once per
    start, from the lifespan. Never raises: a scan that fails here is the next request's to make.
    """
    root = Config.LIBRARY_PATH or ""
    if not root or store is None or not getattr(store, "available", False) or await store.index_scanned(root):
        return
    logger.info("library: deadwax hasn't scanned LIBRARY_PATH since this version's first start, so it is reading "
                "every album's tags once now, in the background", extra={"frontend": True})
    try:
        await _load_saved_scan(store)
        result = await asyncio.to_thread(scan_library, root, False)
        saved = await _save_scan(store, result, root)
    except Exception as e:
        logger.error(f"library: the scan at start-up failed ({e}) - the library's next scan tries again",
                     extra={"frontend": True})
        return
    if not saved:
        return
    if result.get("problem"):
        logger.warning(f"library scan: {result['problem']}", extra={"frontend": True})
    else:
        logger.info(f"library: {result['album_count']} album(s) by {result['artist_count']} artist(s) scanned at "
                    f"start-up in {result['scan_seconds']}s", extra={"frontend": True})


def _follow_verdict(source: str, target: str) -> None:
    """A folder deadwax moved, by absolute paths: its "Not in Navidrome" verdict goes with it."""
    root = Path(Config.LIBRARY_PATH or "")
    try:
        navidrome_listing.follow(str(Path(source).relative_to(root)), str(Path(target).relative_to(root)))
    except ValueError:
        pass


async def _scan_with_queue(request: Request, force: bool, snapshot: bool = False) -> dict:
    """
    Scan the library, then say what still needs attention and why.

    The issues are derived here, on every response, rather than stored: metadata_health.py is
    pure, so recomputing costs nothing measurable next to the scan it decorates, and an album
    that has just been fixed drops out of the queue without anything having to remember to
    clear a flag. The only persisted state is what the user chose to ignore.

    Albums are also enrolled for review as a side effect, which is what gives `first_seen` a
    meaning. It is `INSERT OR IGNORE`, so a scan can never overwrite the fact that an album
    arrived as a download rather than being found sitting there.

    `snapshot` answers from the cache without touching the disk, when there is a cache to
    answer from - see library.snapshot_library. It falls through to a real scan when there
    isn't, so asking for one never returns an empty library that is merely unscanned.

    Which folders Navidrome lists (2.0.0-player.46 - "Not in Navidrome", src/navidrome_listing.py):
    judged by the answer in hand. A real scan asks Navidrome again, behind it, when that answer is
    older than LISTING_FRESH_SECONDS - waiting only for Navidrome's very first answer, or a Rescan's
    (which always asks), beside the disk's walk; a snapshot asks nothing. `navidrome_check` says how
    the check stands, taken with the verdicts, for the queue to say once.
    """
    root = Config.LIBRARY_PATH or ""
    store = _store(request)

    await _ensure_cache_loaded(request)

    result = await asyncio.to_thread(snapshot_library, root) if snapshot else None

    if result is not None:
        #? when the disk was last actually looked at, so the interface can say how old this is
        info = await store.library_scan_info(root) if store else None
        result["scanned_at"] = info["scanned_at"] if info else None
        await navidrome_listing.ask(None)
    else:
        result, _ = await asyncio.gather(
            asyncio.to_thread(scan_library, root, force),
            navidrome_listing.ask(0 if force else LISTING_FRESH_SECONDS, rescan=force),
        )
        await _persist_cache(request, result, root)

    reviews = await store.album_reviews() if store else {}
    #? (3.0.8) every checked song's verdict (src/audio_check_kept.py): from memory, but for the first ask
    checks = await audio_check_kept.verdicts(store)

    #? a real scan prunes the verdicts of folders it didn't find (unlisted() keeps them when it found
    #? none); a snapshot never does - it lacks a folder a writer has just forgotten
    unlisted = navidrome_listing.unlisted(result["albums"], prune=not result["stale"] and not result["problem"])
    #? whether the albums could be checked against Navidrome, read in the same moment as the verdicts
    #? (a refresh can land while the walk or the reviews are awaited - or, since 2.1.47, while the
    #? issues are worked out) - no time in it, so an unchanged library is still an unchanged body
    #? (the ETag's 304)
    check = navidrome_listing.check()
    #? in a worker thread (2.1.47): every album inspected is tens of milliseconds on a thousand albums,
    #? and on the event loop that was every other request - the audio's byte ranges too - standing still.
    #? The albums are this request's own copies (library.py), so nothing else reads them meanwhile.
    result["queue"], result["audio_check"] = await asyncio.to_thread(
        _decorate, result["albums"], reviews, unlisted, checks)
    result["issue_types"] = ISSUE_TYPES
    result["navidrome_check"] = check
    #? so the interface can say "your ignores aren't being saved" rather than silently
    #? forgetting them, exactly as the downloads panel does for job tracking
    result["review_tracking_enabled"] = bool(store and store.available)

    #? Neither of these runs on a snapshot. Enrolling from one would be harmless, but pruning
    #? from one would not: an album filed since the snapshot was taken is absent from it, and
    #? its brand-new import row would be deleted as an orphan before anyone had seen it.
    if store and not result["stale"]:
        await store.record_albums_seen(result["albums"])

        #? Only after a scan that found something. An orphaned row - one whose folder was
        #? renamed or removed outside deadwax - is counted by the tab badge but has no album
        #? in this list to put a chip on and no queue entry to step through, so it reports an
        #? album needing attention that it cannot name or clear. Guarded on the scan being
        #? trustworthy because an empty library is far more often an unmounted volume than a
        #? deleted collection.
        if not result["problem"] and result["albums"]:
            await store.forget_missing_albums({a["path"] for a in result["albums"]})

    return result


def _decorate(albums: list[dict], reviews: dict[str, dict], unlisted: set[str], checks: dict) -> tuple[dict, dict]:
    """
    A scan's albums given their issues (attach_issues) - and (3.0.8) what Library care's "fake FLAC" run is
    drawn from, counted over them: whether this server can check at all (`available`; `missing` names the
    libraries it lacks), the measurement's `shape`, and audio_check.library_summary()'s counts - how many
    album folders hold a FLAC not yet checked, how many songs that is, how many are flagged. Each album
    carries its own `audio_check` beside its issues. A worker thread's work. (`unchecked_albums` may never
    reach 0 - a damaged file keeps nothing and is unchecked for good; see library_summary - so nothing may
    loop on it.)
    """
    queue = attach_issues(albums, reviews, unlisted, checks)
    return queue, {"available": audio_check_kept.available(), "missing": audio_check_kept.missing_libraries(),
                   "shape": audio_check.SHAPE, **audio_check.library_summary(albums)}


#? The parts of a scan that change on EVERY scan whatever the library holds - when it was read,
#? how long it took, how much came from cache, whether it's the saved copy - sent as headers so
#? the body only changes when the library does, and an unchanged library is a 304 (v0.9.20).
#? ui/src/api/library.ts reads them back into the same fields.
_SCAN_HEADERS = {"scanned_at": "X-Scanned-At", "scan_seconds": "X-Scan-Seconds",
                 "cached": "X-Scan-Cached", "stale": "X-Scan-Stale"}


#? What a scan's result carries that is no part of its body: the headers above, and which generation
#? of the scan cache its albums are (library.generation - what the kept answer below is kept by).
_NOT_IN_BODY = (*_SCAN_HEADERS, "generation")

#? The scan's answer as it was last encoded (2.1.47), one per form it is asked in - (the saved scan or
#? a real one, with tracks or without) -> (what it is the answer TO, its ETag, its body gzipped). See
#? _library_response.
_kept_answers: dict[tuple[bool, bool], tuple[tuple, str, bytes]] = {}


def _pack_scan(result: dict, tracks: bool) -> tuple[str, bytes]:
    """A scan's body - compact tracks, or none - encoded, hashed and gzipped. A worker thread's work."""
    body = {k: v for k, v in result.items() if k not in _NOT_IN_BODY}
    body["albums"] = compact_for_wire(result["albums"]) if tracks else albums_without_tracks(result["albums"])
    return pack(body)


async def _library_response(request: Request, result: dict, tracks: bool = True) -> Response:
    """
    A scan as the interface is sent it: compact tracks, the volatile fields as headers.

    `tracks=False` (2.1.28) leaves each album's tracks and track_defaults out and changes nothing
    else - the scan, the queue, the headers - so its ETag is of a different body and the two forms
    never answer each other's If-None-Match.

    (2.1.47) The body is encoded in a worker thread, and KEPT until the scan it answers is another
    one. Building it - the tracks compacted, megabytes of JSON, its hash, gzip - with the albums'
    issues before it held the event loop 82 ms on a thousand albums to answer a 304, and 102 ms for
    a 200 (measured; notes/performance.md "The scan's answer, kept"), on every visit to the library,
    paid even to say "nothing changed": every other request waited behind it, a playing song's next
    byte range among them.

    What the kept answer is kept BY is everything the body is made of, and no clock:
     - `generation`: which scan cache these albums are (src/library.py) - it moves when a folder is
       read afresh, dropped, or forgotten by a writer (a retag, an art fetch, a delete, a move), so
       an edit is never answered from before it. A result that can't say (None) keeps nothing;
     - the form: the answers with and without tracks are two, and a saved scan's and a real one's
       are kept apart so that neither pushes the other out where their albums tie-break in another
       order (they are nearly always the same bytes, held once);
     - metadata_health.decorations(): the albums' paths in their order, and what THIS request's
       attach_issues said of each, by value - so a review ignored, an import looked at, Navidrome's
       listing or a folder template changing each make another answer without anything having to
       remember to say so;
     - everything else in the body (the queue's counts, the Navidrome check, the path, the problem),
       by value.
    """
    def header(key: str) -> str:
        value = result.get(key)
        if value is None:
            return ""
        return str(int(value)) if key == "stale" else str(value)

    headers = {name: header(key) for key, name in _SCAN_HEADERS.items()}

    form = (bool(result.get("stale")), bool(tracks))
    answers = None
    if result.get("generation") is not None:
        rest = {k: v for k, v in result.items() if k not in _NOT_IN_BODY and k not in ("albums", "artists")}
        answers = (result["generation"], decorations(result["albums"]), rest)

    kept = _kept_answers.get(form)
    if answers is not None and kept is not None and kept[0] == answers:
        _, etag, packed = kept
    else:
        etag, packed = await asyncio.to_thread(_pack_scan, result, tracks)
        if answers is not None:
            #? the saved scan and the real one are nearly always the same bytes: hold them once
            for _, other_etag, other_packed in _kept_answers.values():
                if other_etag == etag:
                    packed = other_packed
                    break
            _kept_answers[form] = (answers, etag, packed)

    return await answer_packed(request, etag, packed, headers)


@router.get("/albums")
async def albums(request: Request, snapshot: bool = False, tracks: bool = True):
    """
    Everything currently in LIBRARY_PATH, and what's wrong with it.

    Scanning touches the filesystem and reads tags, so it runs in a thread rather than
    blocking the event loop - a first scan of a large library takes seconds, and the download
    poller must keep running while it does.

    A missing or unset LIBRARY_PATH is reported in `problem` rather than raised: the library
    view is perfectly capable of rendering "you haven't configured this yet", and a 500 here
    would look like a broken app instead of an unfinished setup.

    `?snapshot=true` answers from the saved scan without touching the disk, marked `stale`.
    The interface draws that at once and then asks again without it - see useLibrary.

    `?tracks=false` (2.1.28) is the same answer without each album's tracks - for the iPhone app's
    album editor, which reads only album-level fields. The web never sends it.
    """
    try:
        result = await _scan_with_queue(request, False, snapshot)

        if result["stale"]:
            #? debug, not the event log: every visit to the tab now makes two requests, and
            #? the real scan right behind this one reports the figure worth reading
            logger.debug(f"library: {result['album_count']} album(s) from the saved scan")
        elif result["problem"]:
            logger.warning(f"library scan: {result['problem']}", extra={"frontend": True})
        else:
            queue = result["queue"]
            waiting = f", {queue['total']} needing metadata" if queue["total"] else ""
            logger.info(
                f"library: {result['album_count']} album(s) by {result['artist_count']} "
                f"artist(s) in {result['scan_seconds']}s "
                f"({result['cached']} unchanged){waiting}",
                extra={"frontend": True},
            )

        return await _library_response(request, result, tracks)

    except Exception as e:
        logger.error(f"Exception in /albums endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error scanning library: {e}")


#? What the search view needs to mark an album as held - and nothing else. The full scan
#? carries every track of every album, which is far more than "do I have this" wants.
#? `albumartist_mbids` (2.0.0-player.17): WHO each album is by, as MusicBrainz ids - what the app's
#? artist page finds an artist's discography by when Navidrome doesn't say, and the Navidrome artist
#? for an artist opened from MusicBrainz.
OWNED_FIELDS = ("path", "artist", "album", "year", "edition", "release_mbid",
                "release_group_mbid", "formats", "track_count", "albumartist_mbids")


@router.get("/owned")
async def owned(request: Request, user: str = Depends(current_user)):
    """
    Every album in the library, reduced to what says WHICH album and edition it is.

    For the search view, which marks the release groups and the pressings you already hold
    (v0.9.1, asked for: "a way to see which editions are already in my library when I'm
    searching for new ones"). The matching is done there, in ui/src/lib/owned.ts
    (the main page's owned.mjs until it retired in 2.0.0-player.66).

    (2.0.0-player.52) With logins on, each album also says whether it is in the asker's OWN library -
    `yours`, from their ledger (library_ledger.yours_paths) - so the app says "in your library" of what is
    theirs and "in the store" of the rest. Left out with logins off, for the break-glass admin, and when the
    ledger can't be read: the store is then what "in your library" means, as it always was.

    Answers from the saved scan when nothing has changed since the last full walk, and walks
    the library otherwise - after a retag, an art fetch, a delete, or an album the poller
    filed (library_is_behind). Searching must not stat every folder on a spun-down array each
    time; it also must not tell you a record you downloaded ten minutes ago isn't here.
    """
    root = Config.LIBRARY_PATH or ""
    if not root:
        return json_with_etag(request, {"albums": [], "problem": "LIBRARY_PATH is not set"})

    await _ensure_cache_loaded(request)

    result = None if library_is_behind() else await asyncio.to_thread(snapshot_library, root)
    if result is None:
        result = await asyncio.to_thread(scan_library, root, False)
        await _persist_cache(request, result, root)

    albums = [{field: album.get(field) for field in OWNED_FIELDS} for album in result["albums"]]
    yours = await library_ledger.yours_paths(_store(request), root, user)
    if yours is not None:
        for album in albums:
            album["yours"] = album.get("path") in yours
    return json_with_etag(request, {
        "albums": albums,
        #? no `stale`: nothing reads it, and it differed between a scan and a snapshot of the
        #? same albums, which made identical answers carry different ETags
        "problem": result.get("problem"),
    })


@router.post("/rescan", dependencies=LIBRARY)
async def rescan(request: Request, tracks: bool = True):
    """
    Drop the per-folder cache and read everything again.

    The cache keys on directory mtime, which catches tracks being added or removed but not a
    file being re-tagged in place on some filesystems. This is the manual escape hatch for
    that, and for when you simply don't trust what you're looking at.

    `?tracks=false` answers as /albums' does (2.1.28).
    """
    try:
        #? (2.1.49) a Rescan is "show me what is really there": the Library's kept album lists go too
        index_keep.forget()
        return await _library_response(request, await _scan_with_queue(request, True), tracks)

    except Exception as e:
        logger.error(f"Exception in /rescan endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error rescanning library: {e}")


#? The picture types these routes will name. A picture embedded in an audio file carries its own
#? MIME type, typed by whoever made the file - a stranger on Soulseek, for a download - and
#? handing that string to the browser as the Content-Type let a FLAC whose picture said
#? `text/html` serve a page, script and all, from deadwax's own address (found in the 1.0.3
#? audit). SVG is left out on purpose: it is a document that can carry script too.
SERVED_IMAGE_TYPES = frozenset({"image/jpeg", "image/png", "image/gif", "image/webp", "image/bmp"})

#? what files commonly say instead of the registered name
_IMAGE_TYPE_ALIASES = {"image/jpg": "image/jpeg", "image/pjpeg": "image/jpeg", "image/x-png": "image/png",
                       "image/x-ms-bmp": "image/bmp", "image/x-bmp": "image/bmp"}


def served_image_type(declared: str | None, data: bytes) -> str:
    """
    The Content-Type to serve an image's bytes with: the declared type when it is one of
    SERVED_IMAGE_TYPES, else whatever the bytes' own signature says, else
    application/octet-stream - which no browser renders as a page.

    The signature is the fallback rather than the rule, so a picture labelled correctly is served
    exactly as before, and one labelled oddly ("PNG", "image/x-png") still shows.
    """
    kind = (declared or "").split(";", 1)[0].strip().lower()
    kind = _IMAGE_TYPE_ALIASES.get(kind, kind)
    if kind in SERVED_IMAGE_TYPES:
        return kind

    head = bytes(data[:12])
    if head.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if head.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if head[:6] in (b"GIF87a", b"GIF89a"):
        return "image/gif"
    if head[:4] == b"RIFF" and head[8:12] == b"WEBP":
        return "image/webp"
    if head.startswith(b"BM"):
        return "image/bmp"
    return "application/octet-stream"


@router.get("/art")
async def art(album: str):
    """
    An album's cover, from a file beside the tracks or from inside the audio itself.

    `album` is a path RELATIVE to LIBRARY_PATH, exactly as the scan reports it. That makes
    this the only endpoint in deadwax that turns user input into a filesystem read, so it
    is checked before it is used:

      - the resolved directory must sit inside LIBRARY_PATH. `is_within` resolves both sides
        first, so neither a "../.." nor a symlink pointing out of the library gets through.
      - an empty path is refused rather than quietly resolving to the library root.

    Without that, `?album=../../../../etc` would happily read anything the container user
    can. The check is the point of the endpoint existing at all rather than serving
    LIBRARY_PATH as static files.
    """
    root_path = Config.LIBRARY_PATH or ""

    if not root_path or not album:
        raise HTTPException(status_code=404, detail="no such album")

    root = Path(root_path)
    directory = root / album

    if not is_within(directory, root) or not directory.is_dir():
        #? deliberately the same 404 as a missing album: a traversal attempt learns nothing
        #? about what does or doesn't exist outside the library
        logger.warning(f"refused library art request outside the library: {album!r}")
        raise HTTPException(status_code=404, detail="no such album")

    result = await asyncio.to_thread(load_album_art, directory)

    if result is None:
        raise HTTPException(status_code=404, detail="no art for this album")

    data, mime = result

    return Response(
        content=data,
        #? a picture from inside the audio carries its own type, written by whoever made the file
        media_type=served_image_type(mime, data),
        #? Art changes rarely but not never - replacing cover.jpg should show up without a
        #? hard refresh. Five minutes keeps scrolling a large library cheap while still
        #? letting an edit appear on its own.
        headers={"Cache-Control": "private, max-age=300"},
    )


@router.get("/tracks")
async def tracks(album: str):
    """
    Every tag on every file in one album, read from the files right now. For the track viewer.

    Read live rather than served from the scan, because the viewer's job is to show what is on
    disk: the scan is cached on the folder's mtime, and a retag by any other tool doesn't move
    that. It is also far more than the scan carries - thirty-odd named tags, the audio
    properties and every raw tag - which the library-wide payload has no business holding.

    Takes a path relative to LIBRARY_PATH, so it copies /art's guard exactly: containment is
    checked before anything is read, and every refusal is the same 404 as a missing album.
    """
    root_path = Config.LIBRARY_PATH or ""

    if not root_path or not album:
        raise HTTPException(status_code=404, detail="no such album")

    root = Path(root_path)
    directory = root / album

    if not is_within(directory, root) or not directory.is_dir():
        logger.warning(f"refused library tracks request outside the library: {album!r}")
        raise HTTPException(status_code=404, detail="no such album")

    return {"album": album, "files": await asyncio.to_thread(read_album_details, directory)}


class RetagRelease(BaseModel):
    """
    The release to apply. Same shape the download path stores with a job, so an album
    corrected by hand ends up carrying exactly the tags one downloaded fresh would have.
    """
    artist: str = ""
    #? the name the album is filed under, when it differs from `artist` - see EnqueueRelease.
    #? The editor sends none: its artist field is the album artist already, and is seeded with
    #? the current name when a release is picked.
    album_artist: str | None = None
    #? every artist id in the release's credit, in the order credited
    artist_mbids: list[str] = Field(default_factory=list)
    album: str = ""
    year: str | None = None
    #? the album's original release year, which is what the folder is named after
    original_year: str | None = None
    release_mbid: str | None = None
    release_group_mbid: str | None = None
    disambiguation: str | None = None
    media_format: str | None = None
    country: str | None = None
    catalog_number: str | None = None
    edition_label: str | None = None
    edition_tags: list[str] = Field(default_factory=list)
    tracks: list[dict] = Field(default_factory=list)


class RetagRequest(BaseModel):
    #? relative to LIBRARY_PATH, as the scan reports it
    album_path: str
    release: RetagRelease
    #? off unless asked. Fetching art is a network round trip and replaces - deletes - a cover the
    #? user chose themselves (the plan's art.removes), so it is never a side effect of correcting tags.
    fetch_art: bool = False


@router.post("/retag/preview", dependencies=EDIT)
async def retag_preview(body: RetagRequest):
    """
    What applying this release would change. Writes nothing.

    Separate from apply on purpose rather than an `apply=false` flag: this is the endpoint
    the interface calls while you're still choosing, so it must be impossible for it to
    modify anything by accident.
    """
    if not Config.LIBRARY_PATH:
        raise HTTPException(status_code=400, detail="LIBRARY_PATH is not set")

    try:
        plan = await asyncio.to_thread(
            plan_retag, body.album_path, body.release.model_dump(),
            Config.LIBRARY_PATH, body.fetch_art, Config.COVER_ART_SIZE,
        )

        #? which size a cover would be fetched at, so the editor can say so. Laid on here rather
        #? than planned: plan_retag is the pure half, and this is configuration, not a decision.
        plan["art"]["size"] = Config.COVER_ART_SIZE
        #? whether and how the apply will pause between tags and rename, so the editor can say so
        #? up front rather than leave Apply looking stuck (v1.0.1): a fixed number of seconds, or
        #? until Navidrome has scanned, with the cap as the number (v1.0.3)
        seconds, by = _rename_pause(plan, body.release.model_dump())
        plan["rename_wait"] = _reported_wait(seconds, by)
        plan["rename_by"] = by
        return plan

    except Exception as e:
        logger.error(f"Exception in /retag/preview endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error planning the retag: {e}")


@router.post("/retag/apply", dependencies=EDIT)
async def retag_apply(request: Request, body: RetagRequest):
    """
    Write the tags and re-file the folder.

    The plan is recomputed here rather than accepted from the client: a plan is a list of
    file operations, and taking one over the wire would let anyone hand us arbitrary paths
    to write to. Recomputing costs a directory read and keeps every guard in plan_retag on
    the only path that can actually write.
    """
    if not Config.LIBRARY_PATH:
        raise HTTPException(status_code=400, detail="LIBRARY_PATH is not set")

    #? One apply per album at a time (v1.0.2). With the pause before a rename, a second apply of
    #? the same folder could otherwise plan against it mid-way; queued behind the first, it plans
    #? against what the first left - and is refused plainly if the folder has moved.
    async with album_lock(body.album_path):
        #? (2.0.0-player.51) while it runs, a star Navidrome loses on this album - between the new tags'
        #? scan and the rename - is never read back as its holders unstarring it (src/stars.py)
        retagging = library_ledger.retag_started(body.album_path)
        try:
            return await _retag_apply(request, body)
        finally:
            library_ledger.retag_finished(retagging)


async def _retag_apply(request: Request, body: "RetagRequest"):
    release = body.release.model_dump()

    try:
        plan = await asyncio.to_thread(
            plan_retag, body.album_path, release, Config.LIBRARY_PATH, body.fetch_art, Config.COVER_ART_SIZE
        )

        if plan["source"] is None:
            raise HTTPException(status_code=400, detail="; ".join(plan["problems"]))

        #? Fetched here rather than inside execute_retag: that module writes to the user's
        #? filesystem and nothing else, and giving it a network dependency would make it
        #? untestable without one. A failure is not fatal - the tags are the point.
        art = None
        if plan["art"]["action"]:
            art = await coverart_client.fetch_front(release.get("release_mbid") or "")

        #? Tags first, then a pause, then the rename, when this apply changes both an id tag and
        #? the folder (v1.0.1). In one step Navidrome sees new tags at a new path in a single scan,
        #? can't pair the album with what it had, and every user's plays, ratings and favourites
        #? on it go missing. Given a moment between, its watcher sees the new tags where the
        #? album already is, carries everything across, and then follows the rename as a move.
        #? With Navidrome set up, the pause lasts until it has actually scanned (v1.0.3), and a
        #? rename it held back stays held until it has (see HeldRename).
        key = _held_key(plan)
        held = _HELD_RENAMES.get(key)
        seconds, by = _rename_pause(plan, release)
        results = await asyncio.to_thread(execute_retag, plan, release, "apply", art, seconds == 0)
        if seconds:
            #? What a later apply measures against if this one is held back too: when these id
            #? tags were written - or, when this apply wrote none because it is following up a
            #? hold, when the earlier one wrote them. Taken with the tags on disk.
            writes_ids = changes_player_ids(plan, release)
            written = datetime.now(timezone.utc) if writes_ids or held is None else held.written
            #? the tags are on disk now: forget and save before the pause, so a container stopped
            #? during it (Docker's grace is 10s) doesn't restart onto a saved scan of the OLD tags
            forget_cached_album(plan["source"])
            await _persist_cache(request)
            #? ...and the store index learns the new release now, where the album still is - for
            #? the whole pause, up to 90s with Navidrome, Find and /enqueue would otherwise let the
            #? pressing just applied be downloaded again (step 2 review). The move or merge after
            #? the pause then carries this same row on.
            await index_folder(_store(request), Config.LIBRARY_PATH or "", plan["source"])
            pause = _Pause(by, rename=True)
            if not results["failed"]:
                #? a hold is carried on from only when these are the tags it held - new id tags
                #? written now need a scan of their own, whatever Navidrome did since
                pause = await _pause_before_rename(
                    Path(plan["source"]).name, seconds, by, None if writes_ids else held)
            by = pause.by
            if pause.rename:
                #? also on a failure: it is what records "left the folder in place"
                await asyncio.to_thread(move_retagged, plan, results)
            else:
                hold_back_rename(results, unreachable=pause.unreachable)
                _HELD_RENAMES[key] = HeldRename(state=pause.state, written=written)
        #? a hold ends when the folder is renamed, or when applying the album no longer moves it
        if results.get("moved_to") or not plan.get("moves"):
            _HELD_RENAMES.pop(key, None)
        results["rename_wait"] = _reported_wait(seconds, by)
        results["rename_by"] = by

        #? The cache keys on the folder's mtime, which a retag does not move - so without
        #? this the interface would keep showing the old tags and the edit would look like
        #? it had failed. Both the old and new locations go, since a move leaves the source
        #? key pointing at a folder that no longer exists.
        forget_cached_album(plan["source"])
        if results.get("moved_to"):
            forget_cached_album(results["moved_to"])
            #? a folder flagged "Not in Navidrome" stays flagged at its new path until Navidrome has
            #? looked (2.0.0-player.46) - a merge's folder keeps its own verdict
            _follow_verdict(plan["source"], results["moved_to"])
        await _persist_cache(request)

        #? The store index follows the album (step 2), keeping its row - and so its id - through
        #? a rename; a disc folder merged into its release's becomes a tombstone pointing there.
        #? Re-read either way: the release id is usually what the apply just changed.
        store = _store(request)
        root = Config.LIBRARY_PATH or ""
        if results.get("merged"):
            album_id = await reindex_merged(store, root, plan["source"], results["moved_to"])
        elif results.get("moved_to"):
            album_id = await reindex_moved(store, root, plan["source"], results["moved_to"])
        else:
            album_id = await index_folder(store, root, plan["source"])
        #? (2.0.0-player.51) the backstop: the two-step apply above is what lets a star follow the album,
        #? and whatever Navidrome did with it, everyone who holds it has it starred again - asked now
        if store is not None and album_id is not None and await store.ledger_restar(album_id):
            library_ledger.kick()

        #? Applying a release IS reviewing the album, so this clears it from the new-import
        #? prompt without a second click. It follows the rename because album_review is keyed
        #? on the path: leaving the row behind would orphan the history of an album that is
        #? still very much there, and re-enrol it as brand new on the next scan. A merge lands
        #? in a folder that was already there, whose own row is kept instead (v1.1.4).
        if store is not None:
            await store.mark_album_reviewed(
                body.album_path,
                plan["target_path"] if results.get("moved_to") else None,
                merged=bool(results.get("merged")),
            )

        logger.info(
            f"retagged {results['tagged']} file(s) in {body.album_path}"
            + (f", re-filed as {Path(results['moved_to']).name}" if results.get("moved_to") else ""),
            extra={"frontend": True},
        )

        return {"plan": plan, "results": results}

    except HTTPException:
        raise

    except Exception as e:
        logger.error(f"Exception in /retag/apply endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error applying the retag: {e}")


@dataclass(frozen=True)
class HeldRename:
    """
    A rename held back for Navidrome, remembered so the next apply of the album asks Navidrome
    again rather than renaming at once (1.0.3 review). By then the id tags on disk match, so
    changes_player_ids() is false and nothing else would stop a one-step rename - a second click
    straight away, or an apply that was queued on the album's lock during the wait, would rename
    before Navidrome had scanned anything.
    """
    #? the wait's state when it gave up; None when Navidrome couldn't be read at all
    state: WaitState | None
    #? when the id tags were written, in UTC - the bar when there is no state
    written: datetime


#? Held renames, keyed on the album's folder relative to LIBRARY_PATH - the folder left in place.
#? In memory only, so a restart forgets them: an album held back before one and applied again
#? after renames in one step, as every apply did before 1.0.3. A hold lasts until Navidrome's
#? next scan, which is seconds or minutes, not the lifetime of a container.
_HELD_RENAMES: dict[str, HeldRename] = {}


def _held_key(plan: dict) -> str:
    """The album's folder as the holds are keyed: its path in the library, spelled one way."""
    return Path(plan.get("album_path") or "").as_posix()


def _rename_pause(plan: dict, release: dict) -> tuple[int, str | None]:
    """
    Whether this apply pauses between its tags and its rename, and how.

    (RETAG_RENAME_WAIT, "navidrome") when Navidrome can be asked, (RETAG_RENAME_WAIT, "timer")
    when it can't, and (0, None) for an apply done in one step - one that doesn't change both, or
    RETAG_RENAME_WAIT at 0, which still means "rename at once" whatever Navidrome says.

    An album whose rename was held back asks Navidrome again even though its tags match now
    (1.0.3 review). Without Navidrome to ask any more it renames in one step, as it would have
    before there was anything to ask.
    """
    seconds = rename_wait_seconds()
    if not seconds:
        return 0, None
    if changes_player_ids(plan, release):
        return seconds, "navidrome" if Config.navidrome_usable() else "timer"
    if plan.get("moves") and plan.get("target") and Config.navidrome_usable() and _held_key(plan) in _HELD_RENAMES:
        return seconds, "navidrome"
    return 0, None


def _reported_wait(seconds: int, by: str | None) -> int:
    """The number the editor is given: the fixed pause, or the most a wait on Navidrome can take."""
    return SCAN_WAIT_CAP_SECONDS if by == "navidrome" else seconds


@dataclass(frozen=True)
class _Pause:
    """How the pause before a rename ended."""
    #? how it waited in the end: "navidrome", or "timer" when it fell back on the fixed wait
    by: str
    #? whether to rename now
    rename: bool
    #? on a hold, the wait's state, for the next apply to carry on from (see HeldRename)
    state: WaitState | None = None
    #? the hold was Navidrome not being there at all, rather than answering and not scanning
    unreachable: bool = False


async def _pause_before_rename(name: str, seconds: int, by: str, since: HeldRename | None = None) -> _Pause:
    """
    Wait until the folder can be renamed without Navidrome losing the album's plays.

    It renames once Navidrome has scanned the new tags; when Navidrome isn't set up, after the
    fixed wait; and when Navidrome answered but not in a way that could be read (a refused login,
    a lastScan that isn't a time), after the fixed wait or as it would have. It holds the rename
    back in two cases. Navidrome answered throughout and finished no scan within the cap: renaming
    then would be the one-step apply this exists to avoid, and a scan that never came is better
    said than hidden behind a rename. Or Navidrome couldn't be reached at all - refused, no such
    host, no answer in time (1.0.3 review): one that isn't answering may be restarting, and the
    scan it starts with (Navidrome scans on start-up by default) would see the rename and the new
    tags together.

    `since` is a hold from an earlier apply of this album, whose tags are on disk already: the
    wait carries on from it, and a scan finished since the hold lets the rename go at once.
    """
    if by == "navidrome":
        logger.info(
            (f"tags written in {name}; waiting for Navidrome to scan them before renaming the folder"
             if since is None else
             f"the rename of {name} was held back for Navidrome; asking it whether it has scanned "
             f"the new tags since"),
            extra={"frontend": True},
        )
        outcome, detail, state = await _wait_for_navidrome_scan(since)

        if outcome == "scanned":
            logger.info(
                f"Navidrome has scanned the new tags in {name}{f' ({detail})' if detail else ''} - renaming",
                extra={"frontend": True},
            )
            return _Pause("navidrome", rename=True)

        if outcome == "held":
            logger.warning(
                f"Navidrome finished no scan in the {SCAN_WAIT_CAP_SECONDS}s deadwax waited after the "
                f"new tags in {name}, so the folder was left in place",
                extra={"frontend": True},
            )
            return _Pause("navidrome", rename=False, state=state)

        if outcome == "unreachable":
            logger.warning(
                f"couldn't ask Navidrome whether it has scanned {name} ({detail}), and it may be "
                f"restarting, so the folder was left in place - apply it again once Navidrome is back "
                f"and has scanned",
                extra={"frontend": True},
            )
            return _Pause("navidrome", rename=False, state=state, unreachable=True)

        if outcome == "unanswered":
            #? Navidrome answered every poll after the baseline, but never in a way that could be
            #? read - no evidence either way, which is where the fixed wait always stood
            logger.warning(
                f"Navidrome stopped answering usably while deadwax waited for it to scan {name} ({detail}), "
                f"so the folder is renamed now, as a fixed wait would have",
                extra={"frontend": True},
            )
            return _Pause("navidrome", rename=True)

        #? no baseline, so nothing Navidrome said later could be judged against one
        logger.warning(
            f"couldn't ask Navidrome whether it has scanned {name} ({detail}), so waiting "
            f"{seconds}s instead before renaming",
            extra={"frontend": True},
        )
    else:
        logger.info(
            f"tags written in {name}; waiting {seconds}s for Navidrome to see them before renaming the folder",
            extra={"frontend": True},
        )

    await asyncio.sleep(seconds)
    return _Pause("timer", rename=True)


async def _navidrome_scan_status() -> tuple[ScanStatus | None, str | None, bool]:
    """
    One getScanStatus answer - or None, why not, and whether that was Navidrome not being there
    at all (refused, no such host, no answer in time) rather than an answer that couldn't be used.
    Bounded, and never raises: the tags are on disk by the time this is asked, and nothing
    Navidrome does may turn that into a failed apply.

    Through the client's plain call() - getScanStatus is for the rename, not the player, so it is
    not one of the player's routes and must never become one.
    """
    try:
        body = await asyncio.wait_for(navidrome.call("getScanStatus"), SCAN_CALL_TIMEOUT_SECONDS)
    except TimeoutError:
        return None, f"no answer within {SCAN_CALL_TIMEOUT_SECONDS}s", True
    except NavidromeError as e:
        return None, str(e) or type(e).__name__, e.unreachable
    except Exception as e:
        return None, str(e) or type(e).__name__, False

    status = read_status(body)
    if status is None:
        return None, "its answer carried no scan status deadwax could read", False
    return status, None, False


async def _wait_for_navidrome_scan(since: HeldRename | None = None) -> tuple[str, str | None, WaitState | None]:
    """
    Ask Navidrome until a scan that began after the tags were written has finished.

    Returns (outcome, detail, state). The outcome is "scanned", with the scan's type; "held" when
    Navidrome answered but finished no such scan within the cap; "unreachable" when it couldn't be
    reached at all - at the baseline, or at any poll after it when none was answered; "unanswered"
    when every poll after the baseline got an answer that couldn't be used; and "unreadable" when
    the baseline couldn't be read for that reason. Each failure carries Navidrome's reason. The
    state is what a hold records, for the next apply to carry on from; with no baseline, a hold
    carried over keeps its own. The rules for what an answer proves are src/scan_wait.py's.
    """
    first, problem, unreachable = await _navidrome_scan_status()
    second = None
    if first is not None:
        second, problem, unreachable = await _navidrome_scan_status()

    state = begin(first, second)
    if state is None:
        return ("unreachable" if unreachable else "unreadable"), problem, since.state if since else None

    #? following up a hold: a scan finished since then is the proof, whatever is running now
    if since is not None and scanned_since_hold(since.state, since.written, second):
        return "scanned", second.scan_type, None

    #? stopped by the clock or by the number of polls, whichever comes first - the clock is what
    #? matters live, the count is what lets a test that makes sleeping instant still finish
    loop = asyncio.get_running_loop()
    deadline = loop.time() + SCAN_WAIT_CAP_SECONDS
    answered = False
    went_away = False

    for _ in range(SCAN_MAX_POLLS):
        await asyncio.sleep(SCAN_POLL_SECONDS)
        status, problem, unreachable = await _navidrome_scan_status()
        answered = answered or status is not None
        went_away = went_away or unreachable

        state, confirmed = step(state, status)
        if confirmed:
            return "scanned", status.scan_type, None
        if loop.time() >= deadline:
            break

    if answered:
        return "held", None, state
    #? Navidrome went away at some point and never came back with an answer: it may be
    #? restarting, so the rename waits for the scan it starts with, like any other
    return ("unreachable" if went_away else "unanswered"), problem, state


class CoverArtRequest(BaseModel):
    #? relative to LIBRARY_PATH, as the scan reports it
    album_path: str
    #? off by default. Somebody's hand-picked sleeve is not ours to overwrite because the
    #? Archive happens to have one too - the same instinct as execute_plan refusing to clobber.
    #? On, the cover file there is deleted once the new one is saved (cover removal, 27 Nov).
    replace: bool = False
    #? Optional. Absent, the release comes from the album's own tags, which is what makes the
    #? plain path require no decision. The editor sends one because it is showing you that
    #? release's cover at the time, so the choice is deliberate and visible rather than implied.
    release_mbid: str | None = None


@router.post("/art/fetch", dependencies=EDIT)
async def fetch_cover_art(request: Request, body: CoverArtRequest):
    """
    Put a cover in an album's folder. Changes nothing else about it.

    The narrow counterpart to /retag/apply. Applying a release rewrites every file's tags and
    can rename the folder, which is a lot to agree to when the only thing missing is the
    picture - and an album whose tags are already correct shouldn't have to be re-tagged to
    gain a sleeve.

    Nothing is chosen here. The release comes from the album's own tags, so this asks the Cover
    Art Archive for art belonging to the release the album already claims to be. That is what
    makes it safe to fire without a preview: there is no judgement to get wrong.
    """
    if not Config.LIBRARY_PATH:
        raise HTTPException(status_code=400, detail="LIBRARY_PATH is not set")

    #? (cover removal, 27 Nov) one at a time per album, under the lock an Apply of it takes: a replace deletes a
    #? file, and two at once - two of these, or one beside an Apply's cover - would each plan against a folder the
    #? other is changing
    async with album_lock(body.album_path):
        return await _save_cover_alone(request, body)


async def _save_cover_alone(request: Request, body: "CoverArtRequest"):
    try:
        plan = await asyncio.to_thread(
            plan_cover_art, body.album_path, Config.LIBRARY_PATH, body.replace, body.release_mbid,
            Config.COVER_ART_SIZE,
        )

        if plan["problem"]:
            raise HTTPException(status_code=400, detail=plan["problem"])

        art, why = await coverart_client.fetch_front_why(plan["release_mbid"] or "")

        #? a 404 only for a release the Archive has no cover for - a fact about the release, which
        #? a bulk run counts apart; an Archive that couldn't be reached or answered badly is worth
        #? trying again, and says so (2.0.0-player.42, as /disc_art/fetch already did)
        if art is None and why == "missing":
            raise HTTPException(
                status_code=404,
                detail="the Cover Art Archive has no front cover for that release",
            )
        if art is None:
            raise HTTPException(
                status_code=502,
                detail="the Cover Art Archive couldn't be reached - try again" if why == "unreachable"
                else "the cover couldn't be downloaded from the Cover Art Archive - try again",
            )

        #? (cover removal, 27 Nov) the cover a replace deletes once the new one is written is the plan's own,
        #? made just above from the folder - never a name from the request
        results = await asyncio.to_thread(
            save_cover_art, body.album_path, Config.LIBRARY_PATH, art, plan
        )

        if results["problem"]:
            raise HTTPException(status_code=500, detail=results["problem"])

        #? the folder's mtime doesn't move when a cover REPLACES one of the same name, so
        #? without this the scan would keep serving the old art_mtime and the interface would
        #? go on showing the previous cover - see read_album_dir
        forget_cached_album(str(Path(Config.LIBRARY_PATH) / body.album_path))
        await _persist_cache(request)

        #? `removed`: the old cover file deleted, or None (a same-named one is overwritten instead); `problems`:
        #? what the save that worked has to say about the old cover - one left in place, or one still shown first
        return {"written": results["written"], "replaced": plan["existing"],
                "removed": results["removed"], "problems": results["problems"]}

    except HTTPException:
        raise

    except Exception as e:
        logger.error(f"Exception in /art/fetch endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error fetching the cover art: {e}")


#? The most a picture of your own may be (2.1.81): a full-size scan of a sleeve fits. Counted as the body arrives,
#? since a Content-Length is only what the sender says - see _read_picture.
COVER_UPLOAD_MAX_BYTES = 25 * 1024 * 1024
#? in megabytes for the words, worked out from the number so the two can't disagree
COVER_UPLOAD_TOO_LARGE = "that picture is larger than {megabytes} MB, the most deadwax takes"
COVER_UPLOAD_EMPTY = "no picture was sent"


@router.post("/art/upload", dependencies=EDIT)
async def upload_cover_art(request: Request, album_path: str = Query(...), replace: bool = Query(False)):
    """
    Save a picture of your own as an album's cover. Changes nothing else about it. (2.1.81)

    /art/fetch's other source: that one asks the Cover Art Archive for the cover of the release the album says it
    is, and this takes the picture the request carries - a sleeve you scanned, or one the Archive doesn't have.
    For the iPhone and Mac apps' Edit album > Artwork (their button comes in a later build); the web app has none.

    THE PICTURE IS THE REQUEST'S BODY, as it is: deadwax's image has no form parser, and none is added for this.
    So `album_path` (relative to LIBRARY_PATH, as the scan reports it) and `replace` are query parameters -
    declared here, since nothing reads an undeclared one. `replace` is off unless sent, as /art/fetch's is: a
    cover already there is refused in the same words, and replaced only when asked (the old file then deleted
    once the new one is on disk - save_cover_art, remove_replaced_cover).

    A JPEG or a PNG, told by its first bytes (uploaded_picture_type) - never by the Content-Type, or any name:
    the type names a file written into the library. At most COVER_UPLOAD_MAX_BYTES. It is saved byte for byte as
    cover.jpg or cover.png: nothing here can resize or re-encode a picture, and nothing should.

    The same conditions as /art/fetch otherwise: Edit albums, the same-origin guard in front of it as of every
    write (src/api/same_origin.py - the apps send no Origin, a web page elsewhere does), and the album's apply
    lock around the plan and the write.
    """
    if not Config.LIBRARY_PATH:
        raise HTTPException(status_code=400, detail="LIBRARY_PATH is not set")

    #? read before the lock is taken, so an album isn't held from an Apply for as long as a phone takes to send
    #? 25 MB - and judged before anything is looked at on disk
    data = await _read_picture(request, COVER_UPLOAD_MAX_BYTES)
    if not data:
        raise HTTPException(status_code=400, detail=COVER_UPLOAD_EMPTY)
    mime = uploaded_picture_type(data)
    if mime is None:
        raise HTTPException(status_code=415, detail=NOT_A_PICTURE)

    #? one at a time per album, under the lock an Apply and /art/fetch take: a replace deletes a file
    async with album_lock(album_path):
        return await _save_uploaded_cover(request, album_path, replace, (data, mime))


async def _read_picture(request: Request, most: int) -> bytes:
    """The request's body, read with a running cap of `most` bytes - src/api/picture_body.py's read_picture
    (3.0.1: a playlist's picture is read by it too), with this route's words for one past it."""
    return await read_picture(request, most, COVER_UPLOAD_TOO_LARGE.format(megabytes=most // (1024 * 1024)))


async def _save_uploaded_cover(request: Request, album_path: str, replace: bool, art: tuple[bytes, str]):
    try:
        #? the plan is made here, from the folder and the picture's own bytes - nothing of one comes over the wire
        plan = await asyncio.to_thread(plan_cover_upload, album_path, Config.LIBRARY_PATH, replace, art[1])

        if plan["problem"]:
            raise HTTPException(status_code=400, detail=plan["problem"])

        results = await asyncio.to_thread(save_cover_art, album_path, Config.LIBRARY_PATH, art, plan)

        if results["problem"]:
            raise HTTPException(status_code=500, detail=results["problem"])

        #? as _save_cover_alone: a cover replacing one of the same name doesn't move the folder's mtime
        forget_cached_album(str(Path(Config.LIBRARY_PATH) / album_path))
        await _persist_cache(request)

        #? /art/fetch's own shape, so the apps read one answer for a cover saved either way
        return {"written": results["written"], "replaced": plan["existing"],
                "removed": results["removed"], "problems": results["problems"]}

    except HTTPException:
        raise

    except Exception as e:
        logger.error(f"Exception in /art/upload endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error saving the cover: {e}")


class LyricsRequest(BaseModel):
    #? relative to LIBRARY_PATH, as the scan reports it
    album_path: str
    #? off by default, like `replace` on a cover: a .lrc already there may have been corrected
    #? by hand, or come from somewhere better than LRCLIB
    replace: bool = False
    #? re-time the .lrc files already there to LYRICS_LEAD_MS instead of fetching missing ones -
    #? only those still exactly LRCLIB's lyrics, see lyrics.timing_delta()
    retime: bool = False


@router.post("/lyrics/fetch", dependencies=EDIT)
async def fetch_lyrics(request: Request, body: LyricsRequest):
    """
    Look up lyrics on LRCLIB for every track of one album, and write each as a `.lrc` beside it.

    Like /art/fetch it chooses nothing and so needs no preview: it asks about each file by the
    tags the file already carries, only ADDS files, and leaves any `.lrc` already there alone.
    A track LRCLIB has nothing for is reported, not failed - see fetch_album_lyrics().
    """
    if not Config.LIBRARY_PATH:
        raise HTTPException(status_code=400, detail="LIBRARY_PATH is not set")

    summary = await fetch_album_lyrics(
        body.album_path, Config.LIBRARY_PATH, lrclib, body.replace,
        lead_ms=Config.lyrics_lead_ms(), retime=body.retime,
    )

    if summary["problem"]:
        raise HTTPException(status_code=400, detail=summary["problem"])

    #? a new .lrc changes the folder's mtime, which the scan would notice on its own - but a
    #? REPLACED one doesn't, and the scan's lyrics count is worth keeping exact either way
    if summary["written"] or summary["replaced"] or summary["retimed"]:
        forget_cached_album(str(Path(Config.LIBRARY_PATH) / body.album_path))
        await _persist_cache(request)

    return summary


@router.get("/lyrics")
async def track_lyrics(album: str, file: str):
    """
    One track's lyrics, from the `.lrc` beside it or else the file's own tags. For the track viewer.

    Copies /art's guard for the album, and the tag editor's for the file: `file` has to be an
    audio file in the album's own listing, and every refusal is the same 404.
    """
    lyrics = await asyncio.to_thread(read_track_lyrics, album, Config.LIBRARY_PATH or "", file)

    if lyrics is None:
        logger.debug(f"no such track for lyrics: {album!r} / {file!r}")
        raise HTTPException(status_code=404, detail="no such track")

    return lyrics


def _album_dir_or_404(album: str, what: str) -> Path:
    """/art's guard, for the endpoints that serve a picture: inside the library, or the same 404."""
    root_path = Config.LIBRARY_PATH or ""
    if not root_path or not album:
        raise HTTPException(status_code=404, detail="no such album")

    root = Path(root_path)
    directory = root / album
    if not is_within(directory, root) or not directory.is_dir():
        logger.warning(f"refused library {what} request outside the library: {album!r}")
        raise HTTPException(status_code=404, detail="no such album")
    return directory


def _listed(directory: Path, name: str) -> Path | None:
    """`name` as an entry of the folder's own listing - never joined onto a path before matching."""
    try:
        return next((entry for entry in directory.iterdir() if entry.is_file() and entry.name == name), None)
    except OSError:
        return None


@router.get("/tracks/picture")
async def track_picture(album: str, file: str, index: int = 0):
    """
    One picture embedded in one track, for the track view.

    A player shows a song's OWN picture over its album's cover, so this is how you see which
    songs carry one - and what it is. The file must be an audio file in the album's listing.
    """
    directory = _album_dir_or_404(album, "picture")
    entry = _listed(directory, file)
    if entry is None or file_extension(entry.name) not in AUDIO_EXTENSIONS:
        raise HTTPException(status_code=404, detail="no such track")

    pictures = await asyncio.to_thread(embedded_pictures, entry)
    if not 0 <= index < len(pictures):
        raise HTTPException(status_code=404, detail="no such picture")

    picture = pictures[index]
    return Response(content=picture["data"], media_type=served_image_type(picture["mime"], picture["data"]),
                    headers={"Cache-Control": "private, max-age=300"})


async def _disc_art_answer(entry: Path) -> Response:
    """A CD art file as the two disc art routes serve it: typed by its extension, kept 5 minutes."""
    mime = MIME_BY_EXTENSION.get(file_extension(entry.name), "image/jpeg")
    return Response(content=await asyncio.to_thread(entry.read_bytes), media_type=mime,
                    headers={"Cache-Control": "private, max-age=300"})


@router.get("/disc_art")
async def disc_art(album: str, file: str):
    """
    One CD art image beside an album's tracks - only names the scan counts as disc art.

    The listing's `is_file()` follows a symlink, so a `disc.jpg` that is a link out of the folder
    would pass on its name and serve whatever it points at. The file itself must resolve inside
    its folder, and one that doesn't is the same 404 as a file that isn't there.
    """
    directory = _album_dir_or_404(album, "disc art")
    entry = _listed(directory, file)
    if entry is None or entry.name not in find_disc_art([entry]):
        raise HTTPException(status_code=404, detail="no such image")
    if not is_within(entry, directory):
        logger.warning(f"refused disc art resolving outside its album: {album!r} / {file!r}")
        raise HTTPException(status_code=404, detail="no such image")

    return await _disc_art_answer(entry)


async def _navidrome_release(album_id: str, client: NavidromeClient) -> str | None:
    """
    The release a Navidrome album is, by Navidrome's own reading of its files: getAlbum's
    `musicBrainzId` (the `musicbrainz_albumid` tag). None when Navidrome can't be asked, doesn't
    know the album, or has no release id for it - the turntable then draws its plain record.

    An internal call, as album_context.py makes one: nothing of Navidrome's answer goes back to
    the page, and the id is never joined onto a path - it is only ever Navidrome's `id` parameter.
    Asked through the client for the request's user (client_for, 2.0.0-player.13): it reads that
    user's library.
    """
    try:
        body = await client.call("getAlbum", {"id": album_id})
    except SignedOut:
        #? (2.0.0-player.52) the asker's login refused: their session has ended - a 401, not a plain record
        raise
    except NavidromeError as e:
        logger.debug(f"no release for Navidrome album {album_id!r}: {e}")
        return None
    album = body.get("album")
    release = album.get("musicBrainzId") if isinstance(album, dict) else None
    return release.strip() if isinstance(release, str) and release.strip() else None


def _disc_face_entry(root: str, paths: list[str], disc: int) -> tuple[Path | None, list[str]]:
    """
    The record's face for one disc among the release's folders (disc_face), as an entry of its
    folder's own listing - or None - and the indexed folders that have GONE. Every guard
    /disc_art has: each folder inside the library (resolved, so a symlink out of it is refused),
    and only names find_disc_art counts as disc art, found in the listing and never joined from
    anything a caller sent. One more, for a route the phone reaches: the file itself must resolve
    inside its folder.

    A folder that simply isn't there any more - renamed or deleted outside deadwax, before a scan
    has noticed - is not a refusal: the paths are deadwax's own index, never the caller's, and
    warning of one "outside the library" sent whoever read the log hunting for a traversal that
    wasn't there. It is returned as gone, for the route to mark `missing` as held_copy does.
    """
    library = Path(root)
    folders: list[tuple[Path, list[Path]]] = []
    gone: list[str] = []
    for relative in paths:
        directory = library / relative
        if not is_within(directory, library):
            logger.warning(f"refused the turntable's disc art outside the library: {relative!r}")
            continue
        if not directory.is_dir():
            logger.debug(f"the turntable's disc art: {relative!r} is indexed but gone")
            gone.append(relative)
            continue
        try:
            entries = [entry for entry in directory.iterdir() if entry.is_file()]
        except OSError:
            continue
        folders.append((directory, entries))

    chosen = disc_face([find_disc_art(entries) for _, entries in folders], disc)
    if chosen is None:
        return None, gone
    directory, entries = folders[chosen[0]]
    entry = next(entry for entry in entries if entry.name == chosen[1])
    return (entry if is_within(entry, directory) else None), gone


@router.get("/disc_art/navidrome")
async def navidrome_disc_art(request: Request, album: str = Query(..., min_length=1, max_length=256),
                             disc: int = Query(1, ge=0, le=999)):
    """
    The player's turntable (2.0.0-player.11): the CD art that is the record's face, for the
    Navidrome album playing and its disc. NOT a Navidrome relay - the page asks deadwax for a
    file in the library, and deadwax finds it: the album's release id from Navidrome (getAlbum,
    internally), its folder from the store index, the picture from that folder's listing
    (`disc<N>.*`, then `disc.*` - see disc_face).

    404 whenever there is no such picture - no LIBRARY_PATH, Navidrome unset or down or not
    knowing the album, no release id, no folder in the index, no CD art in it - and the page draws
    its plain black record with the cover as the label. Served as /disc_art serves one: a media
    answer (GuardMedia's headers, never gzipped - MEDIA_PATHS in app.py), kept 5 minutes.
    """
    root = Config.LIBRARY_PATH or ""
    release = await _navidrome_release(album, client_for(request)) if root else None
    store = _store(request)
    rows = await store.index_present(root, release) if release and store is not None else []
    entry, gone = await asyncio.to_thread(_disc_face_entry, root, [row["path"] for row in rows], disc) if rows else (None, [])
    #? a folder that has gone becomes a `missing` tombstone, as held_copy marks one - the next scan
    #? (or the folder coming back) revives it
    for path in gone:
        await store.index_gone(root, path, "missing")
    if entry is None:
        raise HTTPException(status_code=404, detail="no CD art for that album")

    return await _disc_art_answer(entry)


class DiscArtRequest(BaseModel):
    #? relative to LIBRARY_PATH, as the scan reports it
    album_path: str


@router.post("/disc_art/fetch", dependencies=EDIT)
async def fetch_disc_art(request: Request, body: DiscArtRequest):
    """
    Save a picture of the disc beside an album's tracks, as `disc.<ext>` or `disc<N>.<ext>`.

    Like /art/fetch it chooses nothing, so it needs no preview: the release comes from the
    album's own tags. The Cover Art Archive's "Medium" images for that exact release first,
    then fanart.tv's disc art for its release group when a key is set - see src/disc_art.py.
    Refused when the album already has deadwax's own disc art, so nothing is ever overwritten.
    """
    if not Config.LIBRARY_PATH:
        raise HTTPException(status_code=400, detail="LIBRARY_PATH is not set")

    plan = await asyncio.to_thread(plan_disc_art, body.album_path, Config.LIBRARY_PATH)
    if plan["problem"]:
        raise HTTPException(status_code=400, detail=plan["problem"])
    if plan["existing"]:
        raise HTTPException(status_code=400, detail=f"this album already has CD art: {', '.join(plan['existing'])}")
    if not plan["release_mbid"]:
        raise HTTPException(status_code=400, detail="not tagged with a MusicBrainz release - match it to one first")

    size = Config.COVER_ART_SIZE if Config.COVER_ART_SIZE in COVER_ART_SIZES else "500"
    images = await coverart_client.release_images(plan["release_mbid"])
    chosen = choose_from_caa(images or [], plan["discs"], size)
    source, fetch = "the Cover Art Archive", coverart_client.fetch_image

    if not chosen:
        cdart = await artist_images_client.fanarttv_cdart(plan["release_group_mbid"] or "")
        chosen = choose_from_fanarttv(cdart or [], plan["discs"])
        source, fetch = "fanart.tv", artist_images_client.fetch

    if not chosen:
        if images is None:
            raise HTTPException(status_code=502, detail="the Cover Art Archive couldn't be reached - try again")
        raise HTTPException(
            status_code=404,
            detail="no CD art on the Cover Art Archive for this release"
                   + (", or on fanart.tv for the album" if (Config.FANARTTV_KEY or "").strip()
                      else " - a fanart.tv key in Server settings adds another source"),
        )

    files = []
    for disc, url in chosen.items():
        got = await fetch(url)
        if got:
            files.append((disc_art_filename(disc, got[1]), got[0]))

    if not files:
        raise HTTPException(status_code=502, detail=f"the CD art couldn't be downloaded from {source} - try again")

    results = await asyncio.to_thread(save_disc_art, body.album_path, Config.LIBRARY_PATH, files)
    if not results["written"]:
        raise HTTPException(status_code=500, detail="; ".join(results["problems"]) or "nothing was written")

    forget_cached_album(str(Path(Config.LIBRARY_PATH) / body.album_path))
    await _persist_cache(request)

    return {"written": results["written"], "source": source}


def _unless_being_replaced(album_path: str) -> None:
    """(F4) 409 at once, in words, while another copy's songs are taking this album's places (replace_copy.replace):
    asked just before songs_lock is taken, with nothing awaited between, so nothing ever waits behind a replace."""
    if being_replaced(album_path):
        raise HTTPException(status_code=409, detail=BEING_REPLACED)


class TagEdit(BaseModel):
    #? a bare filename in the album's own folder - anything else is refused, see track_tags
    filename: str
    #? a value of null or "" removes that tag; a tag left out is not touched at all
    tags: dict[str, str | None] = Field(default_factory=dict)


class TagEditRequest(BaseModel):
    #? relative to LIBRARY_PATH, as the scan reports it
    album_path: str
    edits: list[TagEdit] = Field(default_factory=list)


@router.post("/tags/preview", dependencies=EDIT)
async def tags_preview(body: TagEditRequest):
    """
    What editing these tracks' tags by hand would change. Writes nothing.

    Its own endpoint rather than a flag on apply, for the retag preview's reason: it runs while
    you are still typing, so it must be impossible for it to write anything by accident.
    """
    if not Config.LIBRARY_PATH:
        raise HTTPException(status_code=400, detail="LIBRARY_PATH is not set")

    try:
        return await asyncio.to_thread(
            plan_tag_edits, body.album_path, [edit.model_dump() for edit in body.edits],
            Config.LIBRARY_PATH,
        )

    except Exception as e:
        logger.error(f"Exception in /tags/preview endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error planning the edit: {e}")


@router.post("/tags/apply", dependencies=EDIT)
async def tags_apply(request: Request, body: TagEditRequest):
    """
    Write the edited tags, and nothing else: no file is renamed and no folder moves.

    The plan is recomputed here rather than accepted from the client - a plan names files to
    write, and taking one over the wire would let a caller name any file it liked. The whole
    batch is refused if any part of it is invalid, since half an edit is worse than none.
    """
    if not Config.LIBRARY_PATH:
        raise HTTPException(status_code=400, detail="LIBRARY_PATH is not set")

    try:
        #? (F4, review H1) under the lock on the album's song files (songs_lock), which a replace holds too: an
        #? edit loads a song, changes its tags and saves the file whole, and a replace renaming another song over
        #? it between the two would be left with the old file's header on the new one's audio. Not album_lock: an
        #? Apply holds that through its wait for Navidrome's scan, and an edit made straight after one hung for it.
        #? And never queued behind a replace - asked first, answered at once
        _unless_being_replaced(body.album_path)
        async with songs_lock(body.album_path):
            plan = await asyncio.to_thread(
                plan_tag_edits, body.album_path, [edit.model_dump() for edit in body.edits],
                Config.LIBRARY_PATH,
            )

            if plan["source"] is None or plan["problems"]:
                raise HTTPException(status_code=400, detail="; ".join(plan["problems"]))

            results = await asyncio.to_thread(execute_tag_edits, plan, "apply")

        #? An in-place tag edit doesn't move the folder's mtime, so without this the library
        #? would go on showing the old values and the edit would look like it had failed - and
        #? the saved scan would load them straight back in on the next restart.
        forget_cached_album(plan["source"])
        await _persist_cache(request)

        #? the store index holds the album's name and artist, which an edit can change (step 2)
        store = _store(request)
        await index_folder(store, Config.LIBRARY_PATH or "", plan["source"])

        #? Editing an album's tracks is looking at it, as applying a release is, so it stops
        #? being a new import you haven't seen. Its issues stand - see /queue/reviewed.
        if store is not None:
            await store.mark_album_reviewed(body.album_path)

        logger.info(
            f"edited the tags of {results['written']} file(s) in {body.album_path}",
            extra={"frontend": True},
        )

        return {"plan": plan, "results": results}

    except HTTPException:
        raise

    except Exception as e:
        logger.error(f"Exception in /tags/apply endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error editing the tags: {e}")


class QueueRequest(BaseModel):
    #? relative to LIBRARY_PATH, as the scan reports it - and what album_review is keyed on
    album_path: str
    #? which issues you're accepting. Sent by the client so it can only ever ignore the
    #? problems it actually showed you: an empty list would silently mute nothing, and
    #? ignoring "everything wrong with this album" computed server-side could mute a problem
    #? that appeared between the page loading and the button being pressed.
    issues: list[str] = Field(default_factory=list)


@router.get("/queue/new_imports", dependencies=LIBRARY)
async def new_imports(request: Request):
    """
    Albums deadwax has filed that you haven't looked at yet.

    Answerable without touching the filesystem, which is the entire point of it: the library is
    deliberately not scanned until you open its tab, so a "you have new albums" prompt that
    needed a scan would either be missing when it mattered or would tax every page load. This
    reads one indexed table.
    """
    store = _store(request)

    if store is None:
        return {"count": 0, "albums": [], "tracking_enabled": False}

    return await store.new_import_summary()


#? The Needs-a-look count as it was last worked out (2.1.48): (what it is the count OF, the counts) - see
#? queue_summary.
_kept_summary: tuple[tuple, dict] | None = None


def _count_queue(albums: list[dict], reviews: dict[str, dict], unlisted: set[str], checks: dict | None = None) -> dict:
    """queue_summary's counts over a saved scan's albums - every album inspected, so a worker thread's work."""
    queue = attach_issues(albums, reviews, unlisted, checks)
    listed = sum(1 for album in albums if album["needs_attention"] or (album["imported"] and not album["reviewed"]))
    held = {album["path"] for album in albums}
    #? the same rule attach_issues reads an import by: filed by deadwax, not looked at
    unscanned = sum(1 for path, review in reviews.items()
                    if path not in held and review.get("source") == "import" and not review.get("reviewed_at"))
    return {"known": True, "needs_attention": queue["total"],
            "new_imports": queue["new_imports"] + unscanned, "total": listed + unscanned,
            "unscanned_imports": unscanned}


@router.get("/queue/summary", dependencies=LIBRARY)
async def queue_summary(request: Request):
    """
    How many albums need a look - the app's count beside "Needs a look" (2.0.0-player.25).

    The count the app's queue page lists, BY CONSTRUCTION: `total` is the albums
    ui/src/lib/metadataQueue.ts queueAlbums(albums, null) lists over this same saved scan - an
    outstanding issue, or filed by deadwax and not yet looked at - decorated exactly as
    /albums?snapshot=true decorates it (attach_issues with the review rows). And it NEVER walks the
    disk: the badge is asked as the desktop frame shows and after every change, and a scan per ask
    is exactly the cost the saved scan exists to hide. So it reads the saved scan alone.

    Two things the saved scan can't see, and what it does about each:
     - an album filed since the last scan (the poller writes its import row as it files, but the
       scan cache learns the folder only from the next scan): such an import row is counted too
       (`unscanned_imports`), as the page lists it once it has scanned - the badge is told of a new
       album at import time, as the main page's always was ("The new-import prompt is recorded at
       import time");
     - no saved scan at all (`known` false): the new imports alone, store.new_import_summary's
       count. It does not fall through to a real scan, as _scan_with_queue does.

    "Not in Navidrome" (2.0.0-player.46) is counted from the listing in hand, as the page's /albums is
    judged by it - Navidrome is asked only when there is no listing yet (its first answer waited for a
    bounded while, so the count shown as the app starts is right too) or it is older than
    LISTING_STALE_SECONDS (then behind the answer, for the next count).

    No LIBRARY_PATH, or no store: zeros, `known` false - still a 200.

    (2.1.48) The count is KEPT until what it is the count of changes, and worked out in a worker thread when
    it must be. It was every album inspected on the event loop on every ask - 22 ms of every other request
    standing still on a thousand albums (measured; notes/performance.md "The Needs-a-look count, kept"), as
    the app opens and after every filing. What it is kept by is everything it is made from, and no clock:
    the scan cache's generation (library.generation - a retag, a delete, a scan that read a folder afresh),
    the review rows BY VALUE (read from SQLite on every ask, in the store's own thread: an ignore, a look,
    an import enrolled each make another count with no writer having to say so), Navidrome's listing and
    its verdicts (navidrome_listing.stamp), the settings an issue is judged by
    (metadata_health.settings_read), and (3.0.8) the songs' audio checks (audio_check_kept.stamp - a check
    kept at filing or by Library care's run makes another count). A saved scan that can't say which
    generation it is keeps nothing.
    """
    global _kept_summary
    root = Config.LIBRARY_PATH or ""
    store = _store(request)
    tracking = bool(store and store.available)
    answer = {"known": False, "needs_attention": 0, "new_imports": 0, "total": 0,
              "unscanned_imports": 0, "tracking_enabled": tracking}

    if not root or store is None:
        return answer

    async def imports_alone() -> dict:
        imports = await store.new_import_summary()
        count = int(imports.get("count") or 0)
        return {**answer, "new_imports": count, "total": count, "unscanned_imports": count}

    await _ensure_cache_loaded(request)
    #? (2.1.53, the review) no saved scan: the new imports alone, at once - looked for BEFORE Navidrome is asked,
    #? as it was until 2.1.48, which read the reviews and asked Navidrome first: on a fresh install with a slow
    #? Navidrome the badge then waited up to LISTING_WAIT_SECONDS for a count that never needed its answer
    if not holds_albums(root):
        return await imports_alone()
    reviews = await store.album_reviews()
    #? Navidrome's listing as the page's /albums judged by it: the one in hand - asked for only when
    #? there is none yet (the first answer waited for, a bounded while) or it is past
    #? LISTING_STALE_SECONDS (behind this count, for the next)
    await navidrome_listing.ask(LISTING_STALE_SECONDS)
    #? (3.0.8) the songs' audio checks, as /albums judges by them - and which they are, read in the same
    #? turn of the loop: the mapping is never changed (a newer one takes its place), so a check kept while
    #? this count is worked out leaves it a count of these, kept under their stamp
    checks = await audio_check_kept.verdicts(store)
    checked_by = audio_check_kept.stamp()

    #? read together, with nothing awaited between them and the look for a kept count
    kept = _kept_summary
    if kept is not None and kept[0] == (root, scan_generation(), navidrome_listing.stamp(), settings_read(),
                                        checked_by, reviews):
        return {**answer, **kept[1]}

    snapshot = await asyncio.to_thread(snapshot_library, root)

    #? (the saved scan gone since it was looked for - LIBRARY_PATH changed meanwhile)
    if snapshot is None:
        return await imports_alone()

    albums = snapshot["albums"]
    #? the verdicts, and what they were judged by, in one turn of the loop - then the inspecting, off it
    unlisted = navidrome_listing.unlisted(albums)
    judged_by = (navidrome_listing.stamp(), settings_read(), checked_by)
    counts = await asyncio.to_thread(_count_queue, albums, reviews, unlisted, checks)
    if snapshot.get("generation") is not None:
        _kept_summary = ((root, snapshot["generation"], *judged_by, reviews), counts)

    return {**answer, **counts}


@router.post("/queue/ignore", dependencies=LIBRARY)
async def ignore_issues(request: Request, body: QueueRequest):
    """
    Accept an album as it is, so it stops appearing in the queue.

    Stored per issue rather than as one "ignored" flag, so agreeing that a bootleg will never
    be in MusicBrainz doesn't also silence the day its cover art goes missing - the album comes
    back on its own if something new is wrong with it.
    """
    store = _store(request)

    if store is None or not store.available:
        raise HTTPException(status_code=503, detail="ignores can't be saved, the job store isn't available")

    if not await store.ignore_album_issues(body.album_path, body.issues):
        raise HTTPException(status_code=500, detail="could not save that")

    logger.info(
        f"ignoring {len(body.issues)} metadata issue(s) on {body.album_path}",
        extra={"frontend": True},
    )

    return {"ignored": True, "album_path": body.album_path, "issues": sorted(set(body.issues))}


@router.post("/queue/unignore", dependencies=LIBRARY)
async def unignore(request: Request, body: QueueRequest):
    """Put an album back in the queue after it was ignored."""
    store = _store(request)

    if store is None or not store.available:
        raise HTTPException(status_code=503, detail="the job store isn't available")

    await store.unignore_album(body.album_path)
    return {"ignored": False, "album_path": body.album_path}


@router.post("/queue/reviewed", dependencies=LIBRARY)
async def reviewed(request: Request, body: QueueRequest):
    """
    Note that you've looked at an album, which is what clears it from the new-import prompt.

    Deliberately NOT the same thing as ignoring it. Reviewing says "I've seen this"; the album
    keeps whatever issues it has and stays in the queue, because a queue that empties when you
    glance at things is a queue that lies. This exists so the prompt for a freshly imported
    album can stop being a prompt.
    """
    store = _store(request)

    if store is None or not store.available:
        raise HTTPException(status_code=503, detail="the job store isn't available")

    await store.mark_album_reviewed(body.album_path)
    return {"reviewed": True, "album_path": body.album_path}


class AudioCheckRequest(BaseModel):
    #? relative to LIBRARY_PATH, as the scan reports it
    album_path: str
    #? measure every FLAC of the folder again, whatever is kept of it - off by default: a run reads only
    #? what is new
    again: bool = False
    #? measure nothing: answer what is kept of each song, and "unchecked" for the rest - an album's detail
    kept_only: bool = False


@router.post("/audio_check", dependencies=LIBRARY)
async def check_audio(request: Request, body: AudioCheckRequest):
    """
    (3.0.8) One album folder's FLAC songs checked for being "fake" - a lossy copy saved as FLAC, a 24-bit file
    padded out, a hi-res file upsampled (src/audio_check.py; notes/audio-check.md) - and every song's verdict
    answered, with the album's.

    Library care's run, one album a call: the run is driven from the client, an album at a time, like the
    other bulk runs (notes/decisions.md) - never a loop of its own on the server. Only the songs with no
    kept measurement of the shape as it is now are read (every one with `again`), on a low-priority thread,
    one song at a time in the whole process; the rest are answered from what is kept. The songs are the
    scan's own - library.read_album_dir()'s tracks that carry an audio key, in the album's order - so `album`
    in the answer is the scan's `audio_check` for the folder. It reads files and
    writes only deadwax's database: nothing in the library is written, moved or deleted, so this is the
    `library` permission's for what it costs the disk, not for what it changes.

    A client that goes away STOPS it (unless_abandoned - uvicorn cancels no handler by itself): the measuring
    ends at its next stretch, what was already measured stays kept, the song being read is not kept, and the
    answer is a 204 nobody reads. That is what a run's Stop can rest on.

    The folder is checked as /deletion_summary checks its own: inside LIBRARY_PATH (resolved, so a `..` or a
    link out of it is refused) and a folder - a 400 in words otherwise. A server without numpy and
    soundfile answers 503: it can check nothing (the scan's `audio_check.available` says so beforehand).

    `kept_only` measures nothing and answers what is kept of each song ("unchecked" for the rest) - an
    album's detail, which a server without the libraries can still answer.

    The answer: {album_path, shape, measured (how many songs this call read), songs: [{file, state
    ("checked", "unreadable" - a depth deadwax can't read; kept, not tried again - "failed" - not kept, tried
    again next run - or, kept only, "unchecked"), fresh, verdict ("lossy", "borderline", "padded",
    "upsampled", "nothing", "unreadable" or null), findings, borderline, khz, fall_db, over_db, rate, bits,
    bits_used, words, why}], album: the summary the scan carries for it}.
    """
    root_path = Config.LIBRARY_PATH or ""

    if not root_path:
        raise HTTPException(status_code=400, detail="LIBRARY_PATH is not set")
    if not body.album_path:
        raise HTTPException(status_code=400, detail="no album given")

    root = Path(root_path)
    directory = root / body.album_path

    if not is_within(directory, root) or not directory.is_dir():
        raise HTTPException(status_code=400, detail="that album is not inside the library")

    missing = audio_check_kept.missing_libraries()
    if missing is not None and not body.kept_only:
        raise HTTPException(status_code=503,
                            detail=f"deadwax is running without {missing}, so it can't check what a file's sound holds")

    try:
        answer = await unless_abandoned(request, audio_check_kept.check_album(
            _store(request), root_path, body.album_path, body.again, body.kept_only))
    except ClientGone:
        #? nobody to answer, and the measuring has been stopped
        return Response(status_code=204)
    except Exception as e:
        logger.error(f"Exception in /audio_check endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error checking the album's files: {e}")

    if answer["measured"]:
        album = answer["album"]
        found = ", ".join(f"{album[kind]} {kind}" for kind in ("lossy", "padded", "upsampled", "borderline", "unreadable")
                          if album[kind]) or "nothing found"
        #? in the event log only when there is something to see: a run over a library is a line an album
        logger.info(f"checked {answer['measured']} song(s) of {body.album_path} for lossy, padded and upsampled "
                    f"copies: {found}", extra={"frontend": True} if album["flagged"] or album["unreadable"] else None)

    return answer


class DeleteRequest(BaseModel):
    #? relative to LIBRARY_PATH, as the scan reports it
    album_path: str


@router.post("/delete", dependencies=LIBRARY)
async def delete(request: Request, body: DeleteRequest, user: str = Depends(require("library"))):
    """
    Remove an album folder and everything in it. Permanent.

    A POST rather than a DELETE verb only because the body carries a path; the guards are in
    src/library.py::delete_album, which is where they belong - this endpoint deliberately
    adds no judgement of its own beyond refusing when LIBRARY_PATH isn't set.

    Refusals come back as 400 with a reason rather than as a 404, because unlike the art
    endpoint there is nothing to hide here: you are deleting your own library, and being told
    "that folder holds no audio" is more useful than silence.
    """
    if not Config.LIBRARY_PATH:
        raise HTTPException(status_code=400, detail="LIBRARY_PATH is not set")

    try:
        #? (F4, review H1) under the lock on the album's song files: a replace of this album is never part way
        #? through its songs when they are removed - it would have put its new ones back into a folder that had
        #? just been deleted. As a tag edit: not album_lock, and refused at once while a replace is at it
        _unless_being_replaced(body.album_path)
        async with songs_lock(body.album_path):
            result = await asyncio.to_thread(delete_album, Config.LIBRARY_PATH, body.album_path)

        if not result["deleted"]:
            raise HTTPException(status_code=400, detail=result["problem"])

        #? delete_album forgot the folder; this makes the saved scan forget it too, or a restart
        #? would draw a deleted album until the next scan noticed it was gone
        await _persist_cache(request)

        store = _store(request)
        #? its store index row stays, as a `deleted` tombstone - step 5's history keys on the id - and
        #? (2.0.0-player.51) every holder's library entry becomes "removed by the admin", but the deleting
        #? admin's own, which is put away at once: they chose it
        await mark_deleted(store, Config.LIBRARY_PATH or "", body.album_path, by=user)
        #? and its review row, which the next full scan would prune - until then an unreviewed
        #? import was counted by the new-imports badge while naming nothing (v1.1.5)
        if store is not None:
            await store.forget_album_review(body.album_path)

        return result

    except HTTPException:
        raise

    except Exception as e:
        logger.error(f"Exception in /delete endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error deleting the album: {e}")


@router.get("/deletion_summary", dependencies=LIBRARY)
async def deletion_summary(request: Request, album: str, user: str = Depends(require("library"))):
    """
    What deleting this album would remove. Touches nothing.

    Read live rather than from the scan so the confirmation describes the folder as it is
    now, and so it can count files the scan ignores - a rip log or a cue sheet in there is
    worth knowing about before it goes.

    With logins on (2.0.0-player.51) also who holds it, so the dialog can name them: deleting it takes it
    out of their libraries ("removed by the admin") - `holders`, everyone ELSE who holds it, in the order
    they got it, and `yours`, whether the admin asking does (their own entry is put away as they delete
    it: nobody tells themselves "request it again"). When deadwax can't read who holds it, neither is
    sent but `holders_unknown`: the dialog of the one action with no undo never says "nobody has it" on a
    guess (review).
    """
    root_path = Config.LIBRARY_PATH or ""

    if not root_path or not album:
        raise HTTPException(status_code=400, detail="no album given")

    root = Path(root_path)
    directory = root / album

    if not is_within(directory, root) or not directory.is_dir():
        raise HTTPException(status_code=400, detail="that album is not inside the library")

    summary = await asyncio.to_thread(summarize_for_deletion, directory)
    if Config.logins_on():
        store = _store(request)
        holders = await store.ledger_holders(root_path, album) if store is not None else None
        if holders is None:
            summary["holders_unknown"] = True
        else:
            #? `local` - logins-off's - is nobody to name: its entries are the first admin's to take over;
            #? nor the break-glass admin, who has no library
            named = [holder for holder in holders if holder != LOCAL_USER and library_ledger.has_library(holder)]
            summary["yours"] = user in named
            summary["holders"] = [holder for holder in named if holder != user]
    return summary


# ==================== artists ====================
#
# An artist has no row of its own in the scan - the library is read album by album - so
# everything here is derived: which albums are theirs, which folder those share, and what is
# already sitting in it. See src/artists.py for where artist images come from, which is nowhere
# near as obvious as album covers, and src/artist_art.py for the writing.


class ArtistSearchRequest(BaseModel):
    """A name to look up in MusicBrainz, when the one on the folder isn't finding the right act."""
    query: str


class ArtistImagesRequest(BaseModel):
    artist: str
    #? Skips the lookup when the caller already knows it - the page does, having been told by
    #? the preview, so applying doesn't search MusicBrainz for an artist a second time.
    artist_mbid: str | None = None
    #? kind -> the URL chosen for it, which must be one this artist's sources actually offered.
    choices: dict[str, str] = Field(default_factory=dict)
    replace: bool = False


def _artist_albums(scan: dict, name: str) -> list[dict]:
    return [album for album in scan.get("albums", []) if album.get("artist") == name]


def _artist_summary(name: str, albums: list[dict]) -> dict:
    folder = artist_folder([album["path"] for album in albums])
    years = sorted({album["year"] for album in albums if album.get("year")})

    return {
        "artist": name,
        "path": folder["path"],
        "folder_problem": folder["problem"],
        "album_count": len(albums),
        "track_count": sum(album.get("track_count") or 0 for album in albums),
        "total_size": sum(album.get("total_size") or 0 for album in albums),
        "first_year": years[0] if years else "",
        "last_year": years[-1] if years else "",
        "albums": [
            {
                "key": album.get("key"),
                "album": album.get("album"),
                "year": album.get("year"),
                "path": album.get("path"),
                "edition": album.get("edition"),
                "track_count": album.get("track_count"),
                "total_size": album.get("total_size"),
                "release_mbid": album.get("release_mbid"),
            }
            for album in sorted(albums, key=lambda a: (a.get("year") or "9999", a.get("album") or ""))
        ],
    }


#? (3.0.22) _resolve_artist_mbid's `source` when the name search got no answer from MusicBrainz: nobody was
#? found because nobody could be asked, which is not "this artist isn't in MusicBrainz"
UNREACHED = "unreached"
MUSICBRAINZ_AWAY = "MusicBrainz could not be reached just now"
NOT_IN_MUSICBRAINZ = "this artist isn't in MusicBrainz under that name, and the files don't say who they are"
#? (3.0.26) MusicBrainz ANSWERED, with nobody at the id asked about - a tag it no longer has. Not "away":
#? asking again gets the same answer, so the way on is to say who this is.
NO_ARTIST_AT_ID = "MusicBrainz has no artist under the id these files give for them"
NO_ARTIST_AT_GIVEN = "MusicBrainz has no artist under that id"


def _no_artist_at(source: str | None) -> str:
    """The sentence for an id MusicBrainz has nobody at: the files' own, or one a page sent."""
    return NO_ARTIST_AT_GIVEN if source == "given" else NO_ARTIST_AT_ID


def _nobody_there(found) -> bool:
    """MusicBrainz's answer to a lookup by id was that nothing is at it (request_with_retries' 404)."""
    return isinstance(found, dict) and found.get("code") == 404


async def _resolve_artist_mbid(request: Request, name: str, albums: list[dict], given: str | None):
    """
    Which MusicBrainz artist this is, and how sure we are.

    The tags are the exact answer and cost one file read; a name search is a guess and is only
    believed when it is unambiguous, because the consequence of getting it wrong is another
    band's photograph written into this band's folder, where nothing would ever flag it.

    Answers (mbid, source, matches). With no id, `source` is None when MusicBrainz answered and
    nobody could be settled on, and UNREACHED when it didn't answer at all.
    """
    if given:
        return given, "given", []

    #? the scan has read the album-artist ids since v0.9.14 - an album by this artist alone
    #? answers without opening a file
    for album in albums:
        ids = album.get("albumartist_mbids") or []
        if len(ids) == 1:
            return ids[0], "tags", []

    root = Path(Config.LIBRARY_PATH or "")
    for album in albums[:3]:
        mbid = await asyncio.to_thread(read_artist_mbid, root / album["path"])
        if mbid:
            return mbid, "tags", []

    try:
        client = request.app.state.musicbrainz_client
        found = await client.search_artists(name, limit=5)
    except (AttributeError, MusicBrainzUnavailable):
        return None, UNREACHED, []

    #? request_with_retries answers a failure with an error dict rather than raising: read as an
    #? empty list of artists, it said "this artist isn't in MusicBrainz" of everyone while it was away
    if not isinstance(found, dict) or "error" in found:
        return None, UNREACHED, []

    matches = [artist_match(a, name) for a in (found.get("artists") or [])[:5] if a.get("id")]

    #? Believed only when one artist answers to this name exactly and carries MusicBrainz's own
    #? top score. Two bands sharing a name is common, and the wrong one writing its picture into
    #? your folder is silent - so anything less certain goes back to the page as a choice.
    #?
    #? The comparison is against every name they go by, not just their current one: the name on
    #? disk is the one the release was CREDITED under, and for anyone who has renamed that is now
    #? an alias. Judging on the current name alone meant Ye could never be matched from a library
    #? full of albums by Kanye West. Matching more names makes this refuse MORE often rather than
    #? less - a second artist answering to the same name fails the len() == 1 test, as before.
    exact = [m for m in matches if m["matched_as"]]
    if len(exact) == 1 and (exact[0]["score"] or 0) >= 90:
        return exact[0]["mbid"], "search", matches

    return None, None, matches


@router.get("/artist")
async def artist(request: Request, name: str):
    """
    One artist, as the library knows them. Touches no network.

    Drawn immediately by the artist page, which then asks for the MusicBrainz half separately -
    the same split as the library tab's snapshot: what is already known appears at once, and
    what needs a stranger's server to answer arrives when it arrives.
    """
    if not name:
        raise HTTPException(status_code=404, detail="no such artist")

    scan = await _scan_with_queue(request, force=False, snapshot=True)
    albums = _artist_albums(scan, name)

    if not albums:
        raise HTTPException(status_code=404, detail="no such artist")

    summary = _artist_summary(name, albums)

    if summary["path"]:
        directory = Path(Config.LIBRARY_PATH or "") / summary["path"]
        summary["art"] = await asyncio.to_thread(find_artist_art, directory)
    else:
        summary["art"] = {}

    return summary


@router.get("/artist/art")
async def artist_art(artist: str, kind: str = "thumb"):
    """
    One artist image off disk.

    `artist` is a path relative to LIBRARY_PATH, and gets the same containment check as
    /library/art for the same reason - it is user input turned into a filesystem read, and
    without it `?artist=../../..` reads anything this container can.
    """
    root_path = Config.LIBRARY_PATH or ""

    if not root_path or not artist or kind not in ARTIST_ART_KINDS:
        raise HTTPException(status_code=404, detail="no such image")

    root = Path(root_path)
    directory = root / artist

    if not is_within(directory, root) or not directory.is_dir():
        logger.warning(f"refused artist art request outside the library: {artist!r}")
        raise HTTPException(status_code=404, detail="no such image")

    result = await asyncio.to_thread(load_artist_art, directory, kind)

    if result is None:
        raise HTTPException(status_code=404, detail="no such image")

    data, mime = result
    return Response(content=data, media_type=mime, headers={"Cache-Control": "private, max-age=300"})


@router.post("/artist/images/preview", dependencies=EDIT)
async def artist_images_preview(request: Request, body: ArtistImagesRequest):
    """
    Everything that could be written for this artist, and what writing it would do.

    Fetches no image bytes - only the small JSON payloads that say which pictures exist. That is
    the same split cover art uses: previewing runs on every click, and downloading a megabyte to
    describe it would be slow and rude to a stranger's server.
    """
    scan = await _scan_with_queue(request, force=False, snapshot=True)
    albums = _artist_albums(scan, body.artist)

    if not albums:
        raise HTTPException(status_code=404, detail="no such artist")

    summary = _artist_summary(body.artist, albums)

    #? what is already in the folder, so the picker can say "that one is on disk" rather than
    #? offering to fetch a picture that is plainly there
    if summary["path"]:
        directory = Path(Config.LIBRARY_PATH or "") / summary["path"]
        summary["art"] = await asyncio.to_thread(find_artist_art, directory)
    else:
        summary["art"] = {}

    mbid, source, matches = await _resolve_artist_mbid(request, body.artist, albums, body.artist_mbid)
    unreached, source = source == UNREACHED, None if source == UNREACHED else source

    facts, candidates, problems = None, [], []
    away: list[str] = []
    gone = False

    if summary["folder_problem"]:
        problems.append(summary["folder_problem"])

    if mbid:
        try:
            client = request.app.state.musicbrainz_client
            found = await client.get_artist(mbid)
            if _nobody_there(found):
                gone = True
            elif "error" in found:
                unreached = True
            else:
                facts = artist_facts(found)
                candidates, away = await artist_images_client.offered(found)
        except (AttributeError, MusicBrainzUnavailable):
            unreached = True
    elif matches:
        problems.append("more than one artist in MusicBrainz goes by this name")
    elif not unreached:
        problems.append(NOT_IN_MUSICBRAINZ)
    if gone:
        #? (3.0.26) the id is no artist's: said, and the answer carries no id, so a page asks who this is -
        #? with whoever goes by the name offered, none of them taken for granted. The search is the look's
        #? second MusicBrainz request, as a name's search and its lookup are: no longer a worst case.
        problems.append(_no_artist_at(source))
        _, source, matches = await _resolve_artist_mbid(request, body.artist, [], None)
        mbid, unreached, source = None, source == UNREACHED, None
    if unreached:
        problems.append(MUSICBRAINZ_AWAY)
    if away:
        #? (3.0.25) a picture source that didn't answer: its pictures are missing from this look, not from it
        problems.append(sources_away(away))

    best = best_per_kind(candidates)
    plan = (plan_artist_art(summary["path"], list(best), Config.LIBRARY_PATH or "", body.replace)
            if summary["path"] and best else None)

    if not candidates and mbid and not problems:
        missing = not (Config.THEAUDIODB_KEY or Config.FANARTTV_KEY)
        problems.append("no pictures of this artist in any of the sources"
                        + (" - a fanart.tv or TheAudioDB key would add banners and logos" if missing else ""))

    return {
        **summary,
        "mbid": mbid,
        "mbid_source": source,
        "matches": matches,
        "facts": facts,
        "candidates": candidates,
        "best": best,
        "kinds": [{"kind": k, "label": KIND_LABELS[k]} for k in ARTIST_ART_KINDS],
        "plan": plan,
        #? which artwork sources are configured, so the dialog can say what is missing rather
        #? than only that something is
        "sources": {
            "fanarttv": bool(Config.FANARTTV_KEY),
            "theaudiodb": bool(Config.THEAUDIODB_KEY),
        },
        "has_key": bool(Config.THEAUDIODB_KEY or Config.FANARTTV_KEY),
        "problems": problems,
        #? (3.0.24) MusicBrainz didn't answer this look - the name's search, or the artist's own facts: what is
        #? here says nothing of the artist, and a page keeps what it had rather than reading "nobody" into it
        "musicbrainz_away": unreached,
        #? (3.0.25) the picture sources that didn't answer this look, by name - [] when all did
        "sources_away": away,
    }


@router.post("/artist/images/apply", dependencies=EDIT)
async def artist_images_apply(request: Request, body: ArtistImagesRequest):
    """
    Write the chosen images into the artist's folder.

    The plan is recomputed here rather than accepted from the caller, and so is the candidate
    LIST: a choice is only honoured when its URL is one this artist's own sources just offered.
    Without that check the endpoint would fetch any URL it was handed, from inside the network
    this container sits in, and write the result into the library - which is a far larger hole
    than the path traversal the art endpoints already guard against.
    """
    scan = await _scan_with_queue(request, force=False, snapshot=True)
    albums = _artist_albums(scan, body.artist)

    if not albums:
        raise HTTPException(status_code=404, detail="no such artist")

    summary = _artist_summary(body.artist, albums)
    if not summary["path"]:
        raise HTTPException(status_code=400, detail=summary["folder_problem"] or "no folder for this artist")

    mbid, source, _ = await _resolve_artist_mbid(request, body.artist, albums, body.artist_mbid)
    if not mbid and source == UNREACHED:
        #? before anything is planned or written, as the 503s below
        raise HTTPException(status_code=503, detail="MusicBrainz could not be reached")
    if not mbid:
        raise HTTPException(status_code=400, detail="which artist this is in MusicBrainz isn't settled")

    try:
        client = request.app.state.musicbrainz_client
        found = await client.get_artist(mbid)
    except (AttributeError, MusicBrainzUnavailable):
        raise HTTPException(status_code=503, detail="MusicBrainz could not be reached")

    if _nobody_there(found):
        #? (3.0.26) an answer, not an outage: a 400 with the reason, and nothing planned or written
        raise HTTPException(status_code=400, detail=_no_artist_at(source))
    if "error" in found:
        raise HTTPException(status_code=503, detail="MusicBrainz could not be reached")

    candidates, away = await artist_images_client.offered(found)
    offered = {c["url"] for c in candidates}
    chosen = body.choices or {kind: c["url"] for kind, c in best_per_kind(candidates).items()}

    #? (3.0.25) with a picture source not answering, a choice that isn't offered may well be that source's own:
    #? it couldn't be checked, which is not the same as not being this artist's
    wanted, refused, unchecked = {}, [], False
    for kind, url in chosen.items():
        if kind not in ARTIST_ART_KINDS:
            refused.append(f"{kind} is not an artist image deadwax writes")
        elif url not in offered and away:
            unchecked = True
            refused.append(f"the {kind} chosen couldn't be checked")
        elif url not in offered:
            refused.append(f"the {kind} chosen is not one of this artist's own pictures")
        else:
            wanted[kind] = url

    if unchecked:
        refused.append(sources_away(away))

    #? Said before planning, or a request whose choices were ALL refused comes back as "no
    #? images asked for" - which is true of the plan and a lie about what happened. A 503 when a source was
    #? away, as MusicBrainz away above: nothing was written, and asking again later may be answered.
    if refused and not wanted:
        raise HTTPException(status_code=503 if unchecked else 400, detail="; ".join(refused))
    if away and not chosen:
        raise HTTPException(status_code=503, detail=sources_away(away))

    plan = plan_artist_art(summary["path"], list(wanted), Config.LIBRARY_PATH or "", body.replace)

    if plan["problems"]:
        raise HTTPException(status_code=400, detail="; ".join(plan["problems"]))

    images = {}
    for entry in plan["files"]:
        if entry["action"] == "keep":
            continue
        fetched = await artist_images_client.fetch(wanted[entry["kind"]])
        if fetched:
            images[entry["kind"]] = fetched
        else:
            refused.append(f"the {entry['kind']} could not be fetched")

    results = execute_artist_art(plan, images, mode="apply")
    results["problems"] = list(results.get("problems") or []) + refused

    directory = Path(Config.LIBRARY_PATH or "") / summary["path"]
    return {
        "artist": body.artist,
        "path": summary["path"],
        "results": results,
        "art": await asyncio.to_thread(find_artist_art, directory),
    }


#? (2.1.32) The candidates' previews for the iPhone app (GET /artist/picture). A preview's address names a picture
#? that doesn't change under it (fanart.tv's and TheAudioDB's carry the upload's own id, Commons' the file's title):
#? a week, then asked again. Never `public`: it is behind a sign-in.
PICTURE_CACHE = "private, max-age=604800"
#? Nothing about a refusal or a failure is kept by anyone
PICTURE_FAILED_CACHE = "no-store"

PICTURE_WORDS = {
    400: "That isn't a picture address deadwax passes on.",
    404: "That picture isn't there any more.",
    #? the host away or in trouble, or a fault in deadwax: worth asking again
    502: "deadwax couldn't get that picture just now.",
    503: "deadwax is fetching too many pictures just now.",
    504: "The picture's site took too long to answer.",
}
#? (the review's) A 502 for good - PictureRefused: the site refused it (403, Wikimedia's robot policy), sent it
#? elsewhere, or sent something deadwax won't pass on (not an image, too big). Asking again gets the same.
PICTURE_REFUSED_WORDS = "That picture's site won't let deadwax pass it on."


def _picture_refusal(status: int, words: str | None = None) -> HTTPException:
    return HTTPException(status_code=status, detail=words or PICTURE_WORDS[status],
                         headers={"Cache-Control": PICTURE_FAILED_CACHE})


@router.get("/artist/picture", dependencies=EDIT)
async def artist_picture(url: str = Query(..., max_length=PICTURE_URL_MAX)):
    """
    (2.1.32) One artist picture's preview - a candidate's `preview` from /artist/images/preview - passed on to the
    iPhone app, which talks only to deadwax (Phase 8's server change B). Edit albums', like the preview that names
    these addresses.

    NOT A GENERAL PROXY (src/api/artist_images_endpoint.py ArtistPictures): `url` must be https on exactly one of
    PICTURE_HOSTS - Commons and the two Wikimedia hosts it redirects to, TheAudioDB's and fanart.tv's image hosts -
    with no user and no port, or it is a 400 and nothing is asked; a redirect is followed only within them. Nothing
    is kept on disk. Answers: 200 with the picture as served_image_type() names it (an image type, or refused) and
    PICTURE_CACHE; 404 when its host has no such picture (404 or 410); 502 when it couldn't be had - in words for now
    when the host is away or in trouble, in PICTURE_REFUSED_WORDS when it refused it (403), sent it elsewhere or sent
    something deadwax won't pass on; 503 when PICTURES_PENDING_MAX asks are under way already, nothing asked; 504 when
    the host was too slow. Every refusal no-store, its `detail` PICTURE_WORDS'. Under GuardMedia's headers and never
    gzipped (src/api/app.py MEDIA_PATHS).
    """
    address = picture_address(url)
    if address is None:
        logger.debug(f"artist picture: refused an address that isn't one deadwax passes on ({url[:200]!r})")
        raise _picture_refusal(400)

    try:
        got = await artist_pictures.picture(address)
    except PicturesBusy as e:
        logger.debug(f"artist picture: {e}")
        raise _picture_refusal(503)
    except PictureHostSlow as e:
        logger.debug(f"artist picture: {e}")
        raise _picture_refusal(504)
    except PictureHostDown as e:
        logger.debug(f"artist picture: {e}")
        raise _picture_refusal(502)
    except PictureRefused as e:
        logger.debug(f"artist picture: {e}")
        raise _picture_refusal(502, PICTURE_REFUSED_WORDS)
    except Exception:
        #? a fault in deadwax while fetching: the phone draws the words either way, and the log has the traceback
        logger.exception("artist picture: the fetch failed")
        raise _picture_refusal(502)

    if got is None:
        raise _picture_refusal(404)

    data, declared = got
    #? the declared type when it is one deadwax serves pictures as, else what the bytes say - and nothing that is
    #? neither (an SVG, which can carry script; something that only calls itself an image)
    kind = served_image_type(declared, data)
    if kind not in SERVED_IMAGE_TYPES:
        logger.debug(f"artist picture: {host_of(address)} answered as {declared}, which deadwax doesn't pass on")
        raise _picture_refusal(502, PICTURE_REFUSED_WORDS)

    return Response(content=data, media_type=kind, headers={"Cache-Control": PICTURE_CACHE})


class ArtistRefileRequest(BaseModel):
    artist: str
    #? as with the images, the page passes the id it was shown so applying doesn't look again
    artist_mbid: str | None = None


async def _refile_plan(request: Request, body: ArtistRefileRequest) -> tuple[dict, list[str]]:
    """The re-filing plan for an artist, computed afresh - by preview and by apply alike."""
    scan = await _scan_with_queue(request, force=False, snapshot=True)
    albums = _artist_albums(scan, body.artist)
    if not albums:
        raise HTTPException(status_code=404, detail="no such artist")

    mbid, source, matches = await _resolve_artist_mbid(request, body.artist, albums, body.artist_mbid)
    if not mbid:
        problem = ("more than one artist in MusicBrainz goes by this name - pick one with "
                   "'Use another picture' first" if matches else
                   MUSICBRAINZ_AWAY if source == UNREACHED else NOT_IN_MUSICBRAINZ)
        return plan_artist_refile(Config.LIBRARY_PATH or "", [], "", None), [problem]

    try:
        found = await request.app.state.musicbrainz_client.get_artist(mbid)
    except (AttributeError, MusicBrainzUnavailable):
        found = {"error": True}
    if "error" in found:
        return (plan_artist_refile(Config.LIBRARY_PATH or "", [], "", None),
                [_no_artist_at(source) if _nobody_there(found) else MUSICBRAINZ_AWAY])

    current = artist_facts(found).get("name") or ""
    return await asyncio.to_thread(plan_artist_refile, Config.LIBRARY_PATH or "", albums, current, mbid), []


@router.post("/artist/refile/preview", dependencies=LIBRARY)
async def artist_refile_preview(request: Request, body: ArtistRefileRequest):
    """
    Which of this artist's albums would move under the name MusicBrainz uses now, and which
    can't (v0.9.14). Reads tags, writes nothing. See src/artist_refile.py.
    """
    plan, problems = await _refile_plan(request, body)
    return {**plan, "problems": plan["problems"] + problems}


@router.post("/artist/refile/apply", dependencies=LIBRARY)
async def artist_refile_apply(request: Request, body: ArtistRefileRequest):
    """
    Move them. The plan is recomputed here, never taken back from the page - a plan is a list of
    folders to move, and accepting one over the wire would let a caller name any path.
    """
    plan, problems = await _refile_plan(request, body)
    if problems or plan["problems"]:
        raise HTTPException(status_code=400, detail="; ".join(problems + plan["problems"]))
    if plan["empty"]:
        return {"plan": plan, "results": {"moved": [], "failed": [], "pictures_moved": [], "removed_folders": []}}

    root = Config.LIBRARY_PATH or ""
    #? (F4, the second review) each album it moves is held as a tag edit or a delete holds one (songs_lock), in
    #? sorted order - a replace part way through an album's songs would see its folder go, and what it had put
    #? beside them go with it - and refused at once, whole, while any of them is being replaced: asked as each
    #? lock is taken (one before it may have been waited for), and whatever was taken is let go
    async with AsyncExitStack() as held:
        for path in sorted({move["path"] for move in plan["moves"]}):
            _unless_being_replaced(path)
            await held.enter_async_context(songs_lock(path))
        results = await asyncio.to_thread(execute_artist_refile, plan, root)

    #? every folder that moved is gone from where the cache has it, and has new tags where it
    #? is now - as with a retag, both keys go, and each review row follows its album
    store = _store(request)
    for moved in results["moved"]:
        forget_cached_album(str(Path(root) / moved["from"]))
        forget_cached_album(str(Path(root) / moved["to"]))
        #? its "Not in Navidrome" verdict too, until Navidrome has looked (2.0.0-player.46)
        navidrome_listing.follow(moved["from"], moved["to"])
        if store is not None:
            await store.mark_album_reviewed(moved["from"], moved["to"])
    await _persist_cache(request)
    #? each album's store index row moves with it, id and all, and learns its new album artist
    for moved in results["moved"]:
        await reindex_moved(store, root, moved["from"], moved["to"])

    logger.info(
        f"moved {len(results['moved'])} album(s) of {body.artist} under {plan['to_folder']}",
        extra={"frontend": True},
    )
    return {"plan": plan, "results": results}


@router.post("/artist/search", dependencies=EDIT)
async def artist_search(request: Request, body: ArtistSearchRequest):
    """
    Artists in MusicBrainz going by this name.

    The way out of two dead ends the automatic match cannot solve on its own: files with no
    MusicBrainz ids whose folder is named something MusicBrainz doesn't recognise, and the
    several bands that genuinely share a name - where guessing is refused on purpose, because
    the consequence is another band's photograph in this band's folder.

    Picking one of these hands its id to the preview, which is the same path the tags take when
    they do know. Nothing is written by searching.
    """
    query = (body.query or "").strip()
    if not query:
        return {"query": "", "matches": []}

    try:
        client = request.app.state.musicbrainz_client
        found = await client.search_artists(query, limit=8)
    except (AttributeError, MusicBrainzUnavailable):
        raise HTTPException(status_code=503, detail="MusicBrainz could not be reached")

    if "error" in found:
        raise HTTPException(status_code=503, detail="MusicBrainz could not be reached")

    return {
        "query": query,
        "matches": [artist_match(a, query) for a in (found.get("artists") or [])[:8] if a.get("id")],
    }
