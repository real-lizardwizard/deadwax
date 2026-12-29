import asyncio
from pathlib import Path
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Request, Response
from pydantic import BaseModel, Field

from src.api.musicbrainz_endpoint import MusicBrainzUnavailable
from src.api.slskd_endpoint import SlskdSearchRefused, build_search_query
from src.artists import former_names
from src.config import Config, search_timeout_seconds
from src.logger import logger
from src.matching import rank_candidates
from src.organizer import remove_incomplete_downloads
from src.poller import (NOT_FILED_PATTERNS, answer_replacement, job_as_source, job_lock_key, job_outcome,
                        retry_next_peer, retry_same_peer, retryable, tidy_cancelled_later, tidy_cancelled_transfers,
                        untried_alternatives)
from src.source_compare import next_source, quality_words, source_facts
from src.store import (CLEARABLE_STATUSES, FINISHED_STATUSES, OPEN_STATUSES, RETRYABLE_STATUSES,
                       index_transfers_by_user, summarize_transfers)
from src.store_index import (FILING_STATUSES, already_have, coming_now, describe_job, filing_folder, folder_coming,
                             folder_in_flight, folder_key, held_copy, in_flight, index_folder, is_whole,
                             library_relative,
                             other_pressings, release_lock)
from src import audio_check_kept, library_ledger, replace_copy
from src.auth import BREAK_GLASS_USER, Explained
from src.pins import album_state
from src.users import can, current_user, is_admin, needs_words, require

router = APIRouter()


async def _everyone(request: Request, user: str | None) -> bool:
    """Whether `user` may see and act on everyone's downloads (Everyone's downloads) - asked in a worker thread:
    for an ordinary person the permissions table may be read from SQLite (once a minute at most, after a failed
    read), which must never hold up the event loop and every stream on it (2.0.0-player.61 review)."""
    return bool(user) and await asyncio.to_thread(can, request, user, "downloads")


class Track(BaseModel):
    #? the RUNNING number across every disc - what the matcher keys on and files are named after
    position: int | None = None
    title: str = ""
    length_ms: int | None = None
    #? Which disc, and where on it. Declared rather than left to ride along because pydantic
    #? drops undeclared fields without a word, and a multi-disc download would then be tagged
    #? 1..20 with no disc numbers - quietly unlike the same album corrected in the editor.
    disc: int | None = None
    disc_position: int | None = None
    #? The track's OWN credit, where it differs from the release's - a split, a compilation, a
    #? guest spot. Declared for the same reason disc is: pydantic drops what it was not told
    #? about without a word, so an undeclared artist would arrive from the browser, vanish
    #? here, and every track of a compilation would be filed under the release's artist with
    #? nothing anywhere saying why.
    artist: str | None = None
    artist_mbids: list[str] = Field(default_factory=list)
    #? The title of this track's DISC - MusicBrainz's medium title, written as DISCSUBTITLE
    #? (v1.1.0). Declared for the same reason again: undeclared, it would vanish here and the
    #? download would file with no disc titles while the editor's apply wrote them.
    disc_title: str | None = None
    #? On a video medium (DVD-Video, Blu-ray) or a video recording: a track that never arrives as
    #? an audio file, so the "already have it" checks leave it out (store_index.audio_tracks).
    #? Declared for the reason everything above is - undeclared, a CD+DVD pressing held whole
    #? could never read as complete.
    video: bool = False


class FindCandidatesRequest(BaseModel):
    #? as CREDITED on this release - the name most shares of it will carry
    artist: str
    #? The artist's CURRENT name, and their ids. Declared because the browser has sent both
    #? since v0.6.18 and pydantic dropped them without a word; the search is now what they are
    #? for. See search_names().
    album_artist: str | None = None
    artist_mbids: list[str] = Field(default_factory=list)
    album: str
    year: str | None = None
    #? the release GROUP's first-release-date, i.e. when the album came out rather than when
    #? this pressing did. Names the folder; see build_album_dirname.
    original_year: str | None = None
    release_mbid: str | None = None
    #? Which ALBUM the pressing belongs to, for "you also have another pressing" (step 2).
    #? Declared because the browser has always sent it and pydantic dropped it without a word -
    #? the trap this file's comments describe four times over.
    release_group_mbid: str | None = None
    #? What names an edition's folder (src/editions.py), declared for the same reason: Find works
    #? out where a download WOULD be filed, to say truthfully whether it fills in a part already
    #? held (store_index.filing_folder), and without these it would work out the wrong folder.
    #? Both Find builders send the first four, as they send them to /enqueue; edition_label is
    #? sent by nothing yet, and is here because EnqueueRelease has it and filing reads it.
    disambiguation: str | None = None
    media_format: str | None = None
    country: str | None = None
    catalog_number: str | None = None
    edition_label: str | None = None
    edition_tags: list[str] = Field(default_factory=list)
    tracks: list[Track] = Field(default_factory=list)
    format_preference: str = "prefer_lossless"
    #? lets the UI re-run a tweaked query when the generated one finds nothing
    query_override: str | None = None
    #? (2.1.37) A MANUAL search - the iPhone and Mac app's Search Soulseek: an artist and an album as typed,
    #? no release behind them - ranked by how closely each folder's name fits the words (matching.name_match).
    #? Declared, as everything here is: pydantic drops an undeclared field without a word, and a manual
    #? question would then be scored as a trackless Get, a wrong album the words found beside the right one.
    manual: bool = False
    #? (F4) Find another copy: the album folder (relative to the library) whose songs a copy picked from this
    #? answer would take the places of. With it the search runs though the pressing is held complete, only
    #? all-FLAC folders are answered, and the people whose copy is known bad are marked and sorted last
    #? (_replacing). Declared: dropped without a word, this would be an ordinary Find, answering "already in
    #? your library" and no candidates.
    replaces: str | None = None


class EnqueueFile(BaseModel):
    filename: str
    size: int


class EnqueueRelease(BaseModel):
    """What the download is *for*. Persisted with the job so organizing it later needs no network."""
    #? as CREDITED - what the Soulseek search and the matcher work from
    artist: str = ""
    #? Who the album is BY, in their current name: the folder it is filed under and the
    #? albumartist tag inside. Declared, not left to ride along, because pydantic drops an
    #? undeclared field without a word - and every album would then be filed by its credit
    #? again, one folder per name an artist ever recorded under. Absent on jobs queued before it
    #? existed, which fall back to `artist` and file exactly as they always would have.
    album_artist: str | None = None
    album: str = ""
    year: str | None = None
    #? the release GROUP's first-release-date, i.e. when the album came out rather than when
    #? this pressing did. Names the folder; see build_album_dirname.
    original_year: str | None = None
    release_mbid: str | None = None
    edition_tags: list[str] = Field(default_factory=list)
    #? who the album is by, in MusicBrainz's terms, so the tags can say so
    artist_mbids: list[str] = Field(default_factory=list)
    tracks: list[Track] = Field(default_factory=list)

    #? Everything below feeds src/editions.py, which works out the folder an edition is filed
    #? into. Stored with the job rather than looked up at organize time on purpose: the same
    #? reason the tracklist is denormalized here, namely that MusicBrainz is regularly
    #? unreachable and filing a finished download must not depend on it.
    release_group_mbid: str | None = None
    #? MusicBrainz's own edition descriptor ("deluxe edition", "2011 remaster"). The single
    #? best source for naming an edition, because it is the field editors use to tell
    #? releases apart in the first place.
    disambiguation: str | None = None
    media_format: str | None = None
    country: str | None = None
    catalog_number: str | None = None
    #? An explicit override that beats every derived source. Nothing sets it yet - it is the
    #? hook for a future metadata manager, so that picking an edition by hand is a matter of
    #? writing this field rather than changing how editions are resolved.
    edition_label: str | None = None
    #? (2.1.38) A MANUAL search's download - the app's Search Soulseek, an artist and album typed, no release
    #? behind them: filed by the files' OWN tags (organizer.own_tags_release), never into a known pressing's
    #? folder. Declared: pydantic drops an undeclared field without a word, and the download would then be
    #? filed by the typed words, written over every file's own album and artists. Stored with the job in
    #? release_json like every other field here, so filing never needs the app again - and only when true,
    #? so every other job's stored release is what it always was.
    manual: bool = False


class Quality(BaseModel):
    """
    What a folder's files are, as its candidate showed them (2.0.0-player.49) - kept with the job
    (store.quality_json) so someone offered to join the download is told what they'd get. Declared,
    every field: pydantic drops what it wasn't told about without a word.
    """
    formats: list[str] = Field(default_factory=list)
    bitrates: list[int | float] = Field(default_factory=list)
    bit_depths: list[int | float] = Field(default_factory=list)
    sample_rates: list[int | float] = Field(default_factory=list)
    variable_bitrate: bool | None = None


class Alternative(BaseModel):
    """A runner-up from the candidates list - somewhere else the same album could come from."""
    username: str
    directory: str = ""
    files: list[EnqueueFile]
    score: float | None = None
    #? (2.0.0-player.49) its quality, which the job takes on if a retry moves it here
    quality: Quality | None = None
    #? (damaged downloads, 27 Nov) the rest of what its card showed - the parts of its score, a free slot, its queue
    #? - so the next source can be told apart from the one before (src/source_compare.py). Declared, every field:
    #? pydantic drops what it wasn't told about without a word. Stored only when sent.
    signals: dict[str, float | None] | None = None
    has_free_slot: bool | None = None
    queue_length: int | None = None


#? (damaged downloads) an Alternative's fields stored only when sent, so a runner-up sent without them is stored
#? as it always was
OPTIONAL_ALTERNATIVE = ("quality", "signals", "has_free_slot", "queue_length")


class EnqueueRequest(BaseModel):
    username: str
    files: list[EnqueueFile]
    directory: str = ""
    release: EnqueueRelease = Field(default_factory=EnqueueRelease)
    #? The rest of the list as it was SHOWN when this was picked (v0.9.12), for "try the next
    #? peer". Declared - pydantic drops an undeclared field without a word, the trap this file
    #? has fallen into four times - and optional, so a caller that sends none still works.
    alternatives: list[Alternative] = Field(default_factory=list)
    #? the picked folder's quality (2.0.0-player.49) - optional, as everything added since is
    quality: Quality | None = None
    #? (damaged downloads) and the rest of what its card showed (store.job_source), for how the next source differs
    score: float | None = None
    signals: dict[str, float | None] | None = None
    has_free_slot: bool | None = None
    queue_length: int | None = None
    #? (F4, Find another copy) the album folder this copy is fetched to REPLACE, relative to the library and
    #? spelled as Find's answer gave it (`replaces.path`). Declared: pydantic drops an undeclared field without
    #? a word, and this would then be an ordinary download - refused as already in your library, at best.
    replaces: str | None = None


def _asker(user) -> str:
    """
    Who is asking: the user FastAPI resolved for the request (current_user, in the route's signature)
    - or, for a route called straight from Python, as the tests call them, whoever current_user says
    with no request at all: `local` with logins off, and a 401 with them on (never a guess).
    """
    return user if isinstance(user, str) else current_user()


#? How long the Soulseek search will wait on MusicBrainz for an artist's former names. It runs
#? ALONGSIDE the first round of searches, which take about as long as their timeout, so within
#? this budget an artist who never renamed - nearly all of them - costs no extra time at all.
FORMER_NAMES_BUDGET_SECONDS = 8.0


def search_names(credit: str, current: str | None, former: list[str] | None = None) -> list[str]:
    """
    Every name an album might be shared under, most likely first.

    What a stranger typed into their folder name is what the album said when they got it - the
    CREDIT - or what they file that artist under now, which is the current name or, for someone
    who never re-filed, a former one. Ye's Donda is credited "Kanye West" and BULLY "Ye", and
    each is shared under both; Soulseek needs every word of a query in a path, so a search under
    one name cannot find a share under the other at all.

    Case-insensitive and in order, so an artist who never renamed is exactly one search.
    """
    names: dict[str, str] = {}
    for name in [credit, current or "", *(former or [])]:
        key = " ".join((name or "").split()).casefold()
        if key and key not in names:
            names[key] = name
    return list(names.values())


def _distinct(queries: list[str]) -> list[str]:
    """Queries in order, each once - two names can boil down to the same search."""
    seen: dict[str, str] = {}
    for query in queries:
        if query and query.casefold() not in seen:
            seen[query.casefold()] = query
    return list(seen.values())


async def _former_names(request: Request, body: "FindCandidatesRequest") -> list[str]:
    """
    Names this release's artist has stopped using, if MusicBrainz says so in time. Never raises.

    Only for a single-artist credit: a collaboration's names multiply (each artist, each name),
    and its credit and current names are already searched. A MusicBrainz that is slow or down
    costs nothing but the former names - the search goes on with what the release carried.
    """
    if len(body.artist_mbids) != 1:
        return []

    client = getattr(request.app.state, "musicbrainz_client", None)
    if client is None:
        return []

    try:
        artist = await asyncio.wait_for(
            client.get_artist_aliases(body.artist_mbids[0]), timeout=FORMER_NAMES_BUDGET_SECONDS
        )
    except (asyncio.TimeoutError, MusicBrainzUnavailable) as e:
        logger.debug(f"no former names for {body.artist}: {e or 'MusicBrainz took too long'}")
        return []
    except Exception as e:
        logger.debug(f"no former names for {body.artist}: {e}")
        return []

    #? request_with_retries answers with an error dict rather than raising when it gives up
    if not isinstance(artist, dict) or "error" in artist:
        return []

    return former_names(artist)


class ClientGone(Exception):
    """The request's client disconnected before the work finished."""


#? how often a long request looks to see whether anybody is still waiting for it
DISCONNECT_CHECK_SECONDS = 0.5


async def unless_abandoned(request: Request, work, check_every: float | None = None):
    """
    Await `work`, cancelling it if the client goes away first (raising ClientGone).

    The browser aborts a Soulseek search the page no longer wants (lib/latest.ts, v0.9.2), but
    uvicorn does not cancel a handler when its client disconnects - so the search ran on in
    slskd to its full timeout, was scored, and was returned into a closed connection. This
    notices the disconnect and cancels the work, which stops the searches (search_all).
    """
    check_every = DISCONNECT_CHECK_SECONDS if check_every is None else check_every
    task = asyncio.ensure_future(work)
    try:
        while True:
            done, _ = await asyncio.wait({task}, timeout=check_every)
            if done:
                return task.result()
            if await request.is_disconnected():
                task.cancel()
                try:
                    await task
                except asyncio.CancelledError:
                    pass
                raise ClientGone()
    finally:
        if not task.done():
            task.cancel()


#? how long Find waits on slskd to say how far an in-flight download has got - the answer is a
#? nicety on a panel that isn't searching, and must not hold it up
PROGRESS_BUDGET_SECONDS = 3.0


async def _files_done(slskd_client, job: dict) -> int | None:
    """How many of an in-flight job's files slskd says have arrived, or None if it won't say."""
    try:
        downloads = await asyncio.wait_for(slskd_client.get_downloads([job["username"]]),
                                           timeout=PROGRESS_BUDGET_SECONDS)
        summary = summarize_transfers(job, index_transfers_by_user(downloads))
        return summary["files_done"] if summary["matched"] else None
    except Exception:
        return None


def _nothing_here() -> dict:
    return {"downloading": None, "downloading_part": None, "held": None, "other_pressings": []}


async def _describe_in_flight(request: Request, job: dict, user: str | None = None) -> dict:
    """describe_job, with how far it has got: slskd's count while it downloads, every file after - and,
    with logins on (2.0.0-player.49), whether it's the asker's own, whether somebody else waits for it
    and what the copy is."""
    requesters = await request.app.state.store.requesters(job["id"]) if Config.logins_on() else None
    described = describe_job(job, user, requesters, everyone=await _everyone(request, user))
    if job["status"] in OPEN_STATUSES:
        done = await _files_done(request.app.state.slskd_client, job)
        if done is not None:
            described["done_files"] = done
    elif job["status"] in FILING_STATUSES:
        #? organizing, or complete and about to be: every file is in
        described["done_files"] = described["files"]
    #? failed, its retry pending (2.0.0-player.49): moving to its next peer - nothing is in from it yet
    return described


async def _store_state(request: Request, body: "FindCandidatesRequest", user: str | None = None,
                       replacing: bool = False) -> dict:
    """
    What the library and the downloads already have of this pressing (step 2), for a Find:
    {"downloading", "downloading_part", "held", "other_pressings"}. Only for a release with an
    id - the card's fallback without a tracklist is searched as it always was. Never raises: a
    check that fails is a check that says nothing, and the search runs.

    `downloading` is a job bringing the WHOLE pressing in (as many files as it has audio tracks),
    which stops the search. A job for part of it - a lone disc folder, a 9-of-10 folder - will
    never bring the rest, so it is `downloading_part`, a note, and the search runs. With logins on
    (2.0.0-player.49) each says whether it is `user`'s own - one somebody else asked for is theirs to
    join - and what its copy is (describe_job). A download fetched to replace a copy (F4) is seen only by a
    Find that looks for another copy itself (`replacing`): to any other, the album is simply held.
    """
    state = _nothing_here()
    if not body.release_mbid:
        return state

    store = getattr(request.app.state, "store", None)
    root = Config.LIBRARY_PATH or ""
    release = body.model_dump()
    try:
        state["other_pressings"] = await other_pressings(store, root, body.release_group_mbid, body.release_mbid)
        #? (2.0.0-player.52) with logins on, whether each is the asker's own: "The store also has another
        #? pressing" for one that isn't - left out when that means the store, or the ledger can't be read
        if state["other_pressings"]:
            yours = await library_ledger.yours_paths(store, root, user)
            if yours is not None:
                for pressing in state["other_pressings"]:
                    pressing["yours"] = pressing["path"] in yours
        job = await in_flight(store, body.release_mbid, release=release, replacing=replacing)
        if job is not None:
            state["downloading"] = await _describe_in_flight(request, job, user)
            return state

        part = await in_flight(store, body.release_mbid, release=release, whole=False, replacing=replacing)
        if part is not None:
            state["downloading_part"] = await _describe_in_flight(request, part, user)
        held = await held_copy(store, root, body.release_mbid, release)
        if held is not None:
            #? (2.0.0-player.51) the store's rows stay here - and, with logins on, say whether the asker
            #? holds it: "Already in your library", or "In the store" with Add to my library
            album_ids = held.pop("album_ids", [])
            if Config.logins_on() and user and user != BREAK_GLASS_USER:
                yours = await store.ledger_holds(user, album_ids)
                #? unread (None) says nothing - the line reads as it always did - never "not yours" on a guess
                if yours is not None:
                    held["yours"] = yours
        if held is not None and not held["complete"]:
            #? a download fills in a part only when filing would put it in that very folder
            held["filed_to"] = await filing_folder(root, release)
            held["fills_gaps"] = held["filed_to"] in held["paths"]
        state["held"] = held
    except Exception as e:
        logger.warning(f"could not check what is already here for {body.album}: {e}")
        return _nothing_here()
    return state


#? (F4) what Find another copy says on a server that can check no file's sound - the check is what decides
#? whether a copy replaces the one held, so without it another copy isn't looked for at all
CANT_CHECK = "This server can't check FLAC files, so it can't look for another copy."


#? (F4) ...and on one that files nothing: a copy that passes is put in the library, which this server never does
CANT_REPLACE = "This server doesn't add downloads to the library, so a copy can't take another's place."
NOT_FILING_WHY = ("SLSKD_DOWNLOAD_PATH and LIBRARY_PATH must both be set for deadwax to check a download and put "
                  "its songs in the library")


async def _replacing(request: Request, replaces: str, release_mbid: str | None, user: str, exact: bool = False) -> dict:
    """
    (F4) A Find that looks for ANOTHER copy of an album already held (`replaces`), or the /enqueue of one: refused
    in words unless the asker also has Look after the library (it ends in songs being deleted - `request` is the
    route's own), the server can check FLACs, and the folder can be asked about (replace_copy.folder_problem).
    Answers the folder and who is left out of its Sources (replace_copy.left_out): {path, known, words, people}.

    `exact` (/enqueue): the path must be spelled as the library lists it - as Find answered it - since it is
    kept with the job and is what the album's locks are held under; and the server must be one that files.
    """
    if not await asyncio.to_thread(can, request, user, "library"):
        raise HTTPException(status_code=403, detail=needs_words("library", user))
    missing = audio_check_kept.missing_libraries()
    if missing is not None:
        raise Explained(503, CANT_CHECK, f"deadwax is running without {missing}, so it can't check what a file's sound holds")
    if exact and not Config.organizing_enabled():
        raise Explained(503, CANT_REPLACE, NOT_FILING_WHY)
    root = Config.LIBRARY_PATH or ""
    path = (library_relative(root, replaces) if root else None) or ""
    if exact and path != replaces:
        raise HTTPException(status_code=400, detail=replace_copy.OTHER_PATH)
    refusal = await asyncio.to_thread(replace_copy.folder_problem, root, path, release_mbid)
    if refusal is not None:
        raise HTTPException(status_code=refusal.status, detail=refusal.words)
    store = getattr(request.app.state, "store", None)
    #? the store's row of the folder - made now if no scan has seen it - is what its sources are kept under
    album_id = await index_folder(store, root, path)
    return {"path": path, **await replace_copy.who_is_left_out(store, album_id, release_mbid)}


#? (2.0.0-player.61) Get albums: what starts a download - search Soulseek, enqueue, join one, the two retries -
#? needs `request` (src/users.py require): on for everyone by default, so an admin can take it away for a
#? listen-only account. The store's state, the list, cancelling and clearing your own need nothing more.
GET_ALBUMS = [Depends(require("request"))]


@router.post("/store_state")
async def store_state(request: Request, body: FindCandidatesRequest, user: str = Depends(current_user)):
    """
    What the library and the downloads already have of this pressing - and NO Soulseek search
    (2.0.0-player.15). The app's album-you-don't-have page asks it before Get, so it can say
    "Already in your library", "Already downloading", "You have 9 of 10 tracks" or "You also have
    another pressing" under the pressing you chose without costing a search: exactly what
    find_candidates answers before it decides whether to search (_store_state), and nothing more.
    The body is a Find's (the release the Get would download), so the same pressing is judged the
    same way by both. Never fails: a check that can't be made says nothing.
    """
    return await _store_state(request, body, _asker(user))


@router.post("/find_candidates", dependencies=GET_ALBUMS)
async def find_candidates(request: Request, body: FindCandidatesRequest, user: str = Depends(current_user)):
    """
    Search Soulseek for the release the user picked and rank what comes back against it.

    The ranking is the whole point - see src/matching.py. Candidates that don't match the
    requested edition are ranked down but deliberately still returned, since Soulseek folder
    names often omit edition text entirely and filtering would hide real results.

    Asks first whether it is needed at all (step 2): a pressing already downloading whole, or
    already in the library complete, isn't searched for - the answer says which, with no
    candidates. One held in part is searched as usual, with a note saying how much is held and
    whether a download would fill in that folder or be filed separately (store_index.
    filing_folder); a download of part of it already running, and other pressings of the album
    held, are notes too.

    With `replaces` (F4, Find another copy - _replacing) the pressing held complete IS searched for: only
    folders that are all FLAC are answered, each person whose copy is known bad carries `left_out` and is
    sorted last, and the answer's `replaces` says who they are - or that nobody knows who the copy came from.
    """
    lookup = None

    try:
        slskd_client = request.app.state.slskd_client

        #? (2.1.37) a manual search is scored against the words, so it needs both; the app never sends one without
        if body.manual and not (body.artist.strip() and body.album.strip()):
            raise HTTPException(status_code=400, detail="Type an artist and an album.")

        #? before any search starts - a few indexed reads, and per folder held a listing and each
        #? audio file's tags (existing_tracks), in a thread
        #? (F4) another copy of an album already held: refused here, before anything is searched
        replacing = (await _replacing(request, body.replaces, body.release_mbid, _asker(user))
                     if body.replaces else None)
        store_state = await _store_state(request, body, _asker(user), replacing is not None)
        if replacing is not None and store_state["held"]:
            refusal = replace_copy.folders_problem(store_state["held"]["paths"])
            if refusal is not None:
                raise HTTPException(status_code=refusal.status, detail=refusal.words)
        if store_state["downloading"] or (replacing is None and store_state["held"] and store_state["held"]["complete"]):
            what = "downloading" if store_state["downloading"] else "in your library"
            logger.info(f"not searching for {body.artist} - {body.album}: it is already {what}",
                        extra={"frontend": True, "src": "slskd"})
            return {**store_state, "query": "", "queries": [], "response_count": 0, "candidates": []}

        if body.query_override:
            #? typed by hand - searched exactly as typed, and only that
            queries = [body.query_override]
        else:
            queries = _distinct([
                build_search_query(name, body.album)
                for name in search_names(body.artist, body.album_artist)
            ])
            lookup = asyncio.create_task(_former_names(request, body))

        if not queries:
            raise HTTPException(status_code=400, detail="Could not build a search query")

        async def search():
            #? SLSKD_SEARCH_TIMEOUT (v0.9.16); max_wait covers slskd's own bookkeeping past it
            timeout = search_timeout_seconds()
            responses = await slskd_client.search_all(queries, search_timeout_ms=timeout * 1000,
                                                      max_wait=timeout + 17)

            if lookup is not None:
                #? Usually long finished - it had the whole first round to answer. A former
                #? name the release itself did not carry is a second round, and the only case
                #? that costs a second search's worth of waiting.
                extra = [
                    query for query in _distinct([
                        build_search_query(name, body.album) for name in await lookup
                    ])
                    if query.casefold() not in {q.casefold() for q in queries}
                ]
                if extra:
                    responses += await slskd_client.search_all(extra, search_timeout_ms=timeout * 1000,
                                                                max_wait=timeout + 17)
                    queries.extend(extra)

            return responses

        try:
            responses = await unless_abandoned(request, search())
        except ClientGone:
            #? nobody to answer - the page moved on, and the searches have been stopped
            return Response(status_code=204)

        expected = {
            "artist": body.artist,
            "album": body.album,
            "year": body.year,
            "edition_tags": body.edition_tags,
            "tracks": [t.model_dump() for t in body.tracks],
            #? (2.1.37) scored by the folder's name first (matching.score_candidate); False scores as ever
            "manual": body.manual,
        }

        #? in a thread: scoring every folder a search returns is plain CPU, and done on the event
        #? loop it held up every other request - the downloads poll included - while it ran
        #? (F4) another copy is a FLAC one: the check that decides whether it replaces judges nothing else
        candidates = await asyncio.to_thread(rank_candidates, responses, expected, body.format_preference,
                                             **({"flac_only": True} if replacing is not None else {}))

        if not candidates:
            logger.warning(
                f"no usable candidates for: {' / '.join(queries)}",
                extra={"frontend": True, "src": "slskd"},
            )

        else:
            logger.info(
                f"ranked {len(candidates)} candidates, best score {candidates[0]['score']}",
                extra={"frontend": True, "src": "slskd"},
            )

        serialized = [_serialize_candidate(c) for c in candidates]
        await _attach_measured_speeds(request, serialized)
        if replacing is not None:
            serialized = replace_copy.mark(serialized, replacing["people"])

        return {
            #? the first is what goes in the panel's query box, for editing
            "query": queries[0],
            #? every name it was searched under, so the panel can say so
            "queries": queries,
            "response_count": len(responses),
            "candidates": serialized,
            #? part of it held (a note that downloading fills the gaps), and other pressings
            **store_state,
            #? (2.1.38) a manual question echoed - the app's word that this server files a manual download by its
            #? own tags, so it offers Get only then; left out otherwise, every other answer as it always was
            **({"manual": True} if body.manual else {}),
            #? (F4) the folder another copy would replace, and who is left out of these candidates
            **({"replaces": replacing} if replacing is not None else {}),
        }

    except HTTPException:
        raise

    except SlskdSearchRefused as e:
        #? slskd would not start the search, and has already said why in the log. 502 rather
        #? than 500: nothing here is broken, the service we depend on declined - and the detail
        #? is a sentence about slskd, so it renders on its own without a prefix explaining that
        #? something went wrong searching slskd.
        raise HTTPException(status_code=502, detail=str(e))

    except Exception as e:
        logger.error(f"Exception in /find_candidates endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error searching slskd: {e}")

    finally:
        #? however the search ended - a refusal, a failure, or an early 400 - the MusicBrainz
        #? lookup running beside it has nobody left to answer
        if lookup is not None and not lookup.done():
            lookup.cancel()


async def _attach_measured_speeds(request: Request, candidates: list[dict]) -> None:
    """
    Add what we have actually measured from each peer, where we have measured anything.

    Separate from _serialize_candidate because that one is pure and this one reads the
    database, and because it is one query for the whole list rather than one per candidate.

    Failure here is silent by design. Most peers have never been downloaded from, so a
    candidate with no measurement is the ordinary case and already renders correctly - which
    means a degraded read looks exactly like a peer nobody has met, rather than like an error.
    The advertised figure and the slot/queue chips are all still there.
    """
    if not candidates:
        return

    try:
        measured = await request.app.state.store.peer_speeds(
            [c["username"] for c in candidates]
        )

    except Exception as e:
        logger.debug(f"could not read measured peer speeds: {e}")
        return

    for candidate in candidates:
        row = measured.get(candidate["username"])
        if not row:
            continue

        candidate["measured_speed"] = row["avg_bytes_sec"]
        #? How many transfers that average stands on, so the UI can distinguish "one lucky
        #? download" from a settled figure instead of presenting both as equally certain.
        candidate["measured_samples"] = row["samples"]
        candidate["measured_at"] = row["last_seen"]


def _serialize_candidate(candidate: dict) -> dict:
    """
    Strip the bits the UI doesn't need. `track_mapping` in particular holds whole file dicts
    and gets big; it's recomputed server-side when the organizer needs it (phase 3). What the
    page wants of it - which tracks nothing in the folder was paired with - was worked out
    before it was dropped (matching.missing_tracks): every one of them, in tracklist order, and
    how many (2.1.64 - the iPhone and Mac app's cards list them all on a tap; the web's still
    names three and counts the rest, as `max(missing_count, names)`, so a longer list changes
    nothing there). No cap: `files` already sends every file the folder has, so files and
    missing together come to about the release's track count.
    """
    missing = candidate.get("missing_tracks") or []
    return {
        "username": candidate["username"],
        "directory": candidate["directory"],
        "directory_name": candidate["directory_name"],
        "score": candidate["score"],
        "signals": candidate["signals"],
        "matched_tracks": candidate["matched_tracks"],
        "expected_tracks": candidate["expected_tracks"],
        "audio_file_count": candidate["audio_file_count"],
        "detected_edition_tags": candidate["detected_edition_tags"],
        "disc_folders": candidate.get("disc_folders", []),
        "formats": candidate["formats"],
        "upload_speed": candidate["upload_speed"],
        "queue_length": candidate["queue_length"],
        "has_free_slot": candidate["has_free_slot"],
        "total_size": candidate["total_size"],
        "bitrates": candidate["bitrates"],
        "bit_depths": candidate.get("bit_depths", []),
        "sample_rates": candidate.get("sample_rates", []),
        "variable_bitrate": candidate.get("variable_bitrate", False),
        "missing_tracks": missing,
        "missing_count": len(missing),
        #? the release's audio tracks (matching.audio_tracks) - a card's Tracks is "held of these"
        "audio_expected": candidate.get("audio_expected", candidate["expected_tracks"]),
        "files": [
            {"filename": f["filename"], "size": f.get("size", 0)}
            for f in candidate["files"]
        ],
    }


@router.post("/enqueue", dependencies=GET_ALBUMS)
async def enqueue(request: Request, body: EnqueueRequest, user: str = Depends(current_user)):
    """
    Queue a download with slskd, and record the job - and who asked for it (2.0.0-player.49).

    Refused with 409 when the whole release is already downloading, or already in the library
    complete (step 2) - Find says so first, so this is the race it can't see: a second tab, a
    double click, a panel left open while the album was filed. A job for part of it (a lone disc
    folder) refuses nothing: it will never bring the rest. The check, slskd's enqueue and the
    job's row are all under the release's lock, so of two at once only one reaches slskd; the
    other finds its job. A release with no id is neither checked nor locked - but a manual search's (3.0.21),
    which is known by its peer and its folder: the very same folder already coming from that peer is refused
    the same way, under a lock of its own (store_index.folder_coming, folder_key) - or, coming for SOMEBODY
    ELSE with logins on, joined as a pressing's is (3.0.23, _join_folder).

    Per person (2.0.0-player.49), with logins on: the whole release already on its way for SOMEBODY
    ELSE is joined rather than refused - a request on that job, nothing asked of slskd (`joined`, and
    its `job_id`). Only one already waiting for it is refused, as before. With logins off there is one
    user, and every download already on its way is refused, as it always was - even one somebody asked
    for while logins were on.

    With `replaces` (F4, Find another copy) the copy is fetched to take the place of the album at that path: it
    needs Look after the library too, and is refused as a Find for another copy is (_replacing), and for a path
    spelled any other way than the library lists it. Only "already in your library" is waived; a download of
    the release already under way still refuses, and it never joins one - nor is it ever joined. The folder's
    songs as they are now (replace_copy.snapshot) are kept with the job, with who is left out of the picking;
    of the runners-up sent, only FLAC folders are kept. When it has downloaded it is checked, never filed
    (poller._check_replacement).
    """
    user = _asker(user)
    try:
        slskd_client = request.app.state.slskd_client
        store = getattr(request.app.state, "store", None)
        files = [f.model_dump() for f in body.files]
        #? `manual` stored only when true (2.1.38): every other job's release_json is byte for byte as before
        release = body.release.model_dump(exclude=None if body.release.manual else {"manual"})
        replacing = (await _replacing(request, body.replaces, release.get("release_mbid"), user, exact=True)
                     if body.replaces else None)

        #? (3.0.21) a manual search's Get has no release id to be checked or locked by: its peer and folder stand
        #? in, so the same Get sent twice - the app's first answer lost on the way - is refused, not started twice
        by_folder = bool(body.release.manual) and not (release.get("release_mbid") or "").strip()

        async with release_lock(release.get("release_mbid")
                                or (folder_key(body.username, body.directory) if by_folder else None)):
            #? the whole pressing already coming for someone else: join it, under the same lock (logins on)
            coming = (await in_flight(store, release.get("release_mbid"), release=release)
                      if Config.logins_on() and replacing is None else None)
            if coming is not None and user not in await store.requesters(coming["id"]):
                #? 'waiting', 'gone' (cleared since) or None fall through: already_have says what's true now
                if await store.request_job(coming["id"], user) == "joined":
                    logger.info(f"{user} joined the download of {coming.get('artist')} - {coming.get('album')} "
                                f"from {coming.get('username')}", extra={"frontend": True, "src": "slskd"})
                    return {"status": "ok", "queued": 0, "job_id": coming["id"], "joined": True}

            problem = await already_have(store, release, replacing=replacing is not None)
            if problem is None and by_folder:
                #? (3.0.23) the very same files of it already coming for someone else: join it, as a pressing's is
                joined = await _join_folder(store, body.username, body.directory, files, user)
                if joined is not None:
                    return {"status": "ok", "queued": 0, "job_id": joined, "joined": True}
                problem = await folder_coming(store, body.username, body.directory)
            if problem:
                #? the downloads panel shows this on the row you just asked for, as "refused: ..."
                raise HTTPException(status_code=409, detail=problem)

            replaces = None
            if replacing is not None:
                root = Config.LIBRARY_PATH or ""
                held = await held_copy(store, root, release.get("release_mbid"), release)
                refusal = replace_copy.folders_problem(held["paths"]) if held else None
                if refusal is not None:
                    raise HTTPException(status_code=refusal.status, detail=refusal.words)
                #? the album as it is at the ask: a replace compares the folder against this, song by song
                replaces = {"path": replacing["path"], "tries": 0,
                            "old": await asyncio.to_thread(replace_copy.snapshot, Path(root) / replacing["path"]),
                            "left_out": {person["username"]: person["reason"] for person in replacing["people"]}}

            ok, reason = await slskd_client.enqueue(body.username, files)

            if not ok:
                #? slskd's own words where it gave any - "bob is offline" is an answer, "refused"
                #? is a shrug. The downloads panel shows this on the row you just asked for.
                raise HTTPException(status_code=502, detail=reason or "slskd refused the download")

            #? record only after slskd accepts, so a rejected download never leaves a phantom job
            job_id = await request.app.state.store.create_job(
                username=body.username,
                directory=body.directory,
                files=files,
                release=release,
                #? a runner-up sent without a quality (or the rest of its card) is stored as it always was
                alternatives=[a.model_dump(exclude={k for k in OPTIONAL_ALTERNATIVE if getattr(a, k) is None} or None)
                              for a in body.alternatives
                              #? (F4) only a FLAC folder can ever take a FLAC album's place
                              if replaces is None or replace_copy.all_flac([f.model_dump() for f in a.files])],
                user=user,
                quality=body.quality.model_dump() if body.quality else None,
                source={"score": body.score, "signals": body.signals, "has_free_slot": body.has_free_slot,
                        "queue_length": body.queue_length},
                **({"replaces": replaces} if replaces is not None else {}),
            )

        return {"status": "ok", "queued": len(files), "job_id": job_id}

    except HTTPException:
        raise

    except Exception as e:
        logger.error(f"Exception in /enqueue endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error queueing download: {e}")


async def _join_folder(store, username: str, directory: str, files: list[dict], user: str) -> int | None:
    """
    A manual search's Get of a folder somebody ELSE is already bringing in from the same peer (3.0.23, logins on):
    a request on that download, nothing asked of slskd - its id, or None to go on to the refusal. Until this the
    second person was refused ("already downloading from ...") and had no way to have it: a manual download has
    no release id for Find's Join or the album page's Add to go by.

    Only the very same files - a manual Get of other files of the folder would not be brought by it - and never
    one fetched to replace a copy. Decided again under the job's own lock (job_lock_key, `job:<id>` here), as
    the join route decides, so it never lands between the last request leaving and the download being cancelled;
    taken inside the folder's lock, which nothing takes the other way round. One already waiting for it is not
    joined: the refusal says what is true for them.
    """
    if not Config.logins_on():
        return None
    coming = await folder_in_flight(store, username, directory)
    if coming is None or coming.get("replaces"):
        return None
    if {f.get("filename") for f in coming.get("files") or []} != {f.get("filename") for f in files}:
        return None

    async with release_lock(job_lock_key(coming)):
        job = await store.get_job(coming["id"])
        if job is None or not coming_now(job) or job.get("replaces") or user in await store.requesters(job["id"]):
            return None
        if await store.request_job(job["id"], user) != "joined":
            return None

    logger.info(f"{user} joined the download of {job.get('artist')} - {job.get('album')} from {job.get('username')}",
                extra={"frontend": True, "src": "slskd"})
    return job["id"]


def _per_person(job: dict, user: str, admin: bool) -> dict:
    """
    What a row says about who asked for it, with logins on (2.0.0-player.49): `mine` (the asker's
    request on it is active - always, in a user's own list), `shared` (somebody else's is too: a
    cancel there only withdraws yours, or - an admin's - cancels it for them as well) and, for an
    admin, `requested_by`: the OTHER people waiting for it, in the order they asked - "you and
    ethan". Nothing with logins off: one user, and the rows as they always were.
    """
    if not Config.logins_on():
        return {}
    requesters = job.get("requesters") or []
    others = [name for name in requesters if name != user]
    return {"mine": user in requesters, "shared": bool(others), **({"requested_by": others} if admin else {})}


@router.get("/jobs")
async def jobs(request: Request, user: str = Depends(current_user)):
    """
    Tracked download jobs, merged with live progress from slskd.

    Progress is computed per request rather than stored - slskd is the source of truth for
    it and it changes every second, so persisting it would be churn for no benefit.

    Per person (2.0.0-player.49): a user's own - the downloads they're waiting for, joined ones too
    - and an admin's everyone's, but those they cleared, each saying who asked (_per_person). With
    logins off the one user is `local`, the admin, and every download is theirs.
    """
    user = _asker(user)
    #? (2.0.0-player.61) everyone's downloads: an admin's, or anyone an admin gave Everyone's downloads
    admin = await _everyone(request, user)
    logins = Config.logins_on()
    try:
        store = request.app.state.store
        #? with logins off, every download, as it always was
        #? (2.0.0-player.51) with them on, the runners-up of a download nothing of could be filed are read too
        stored = await (store.list_jobs(user=user, everyone=admin, not_filed=NOT_FILED_PATTERNS) if logins
                        else store.list_jobs())

        if not stored:
            return {"jobs": [], "tracking_enabled": store.available}

        transfers_by_user = {}
        if any(j["status"] in OPEN_STATUSES for j in stored):
            downloads = await request.app.state.slskd_client.get_downloads(
                j["username"] for j in stored if j["status"] in OPEN_STATUSES
            )
            transfers_by_user = index_transfers_by_user(downloads)

        summaries = [
            summarize_transfers(job, transfers_by_user)
            if job["status"] in OPEN_STATUSES
            else {"progress": 100.0 if job["status"] != "failed" else 0.0,
                  "state": None, "speed": 0, "bytes_transferred": 0,
                  "files_done": len(job["files"]) if job["status"] != "failed" else 0,
                  "files_total": len(job["files"]), "matched": False}
            for job in stored
        ]

        #? Only for jobs actually sat in a queue, and only the first file - slskd answers this
        #? one transfer at a time, so asking for every file every poll would hammer it for
        #? information that's identical across the folder anyway. Asked side by side (v0.9.9):
        #? one after another, every queued job added a round trip to every poll of the panel.
        async def position(job, summary):
            if job["status"] == "queued" and summary.get("matched"):
                return await _first_queue_position(request.app.state.slskd_client, job, transfers_by_user)
            return None

        positions = await asyncio.gather(*(position(j, sm) for j, sm in zip(stored, summaries)))
        #? (2.1.40) what each manual search's download was filed as, its store row's names
        filed = await _filed_as(store, stored)
        #? (damaged downloads) where "try the next peer" would move each failed one, and how it differs
        upcoming = await _next_sources(store, stored, logins)

        merged = []
        for job, summary, queue_position in zip(stored, summaries, positions):
            merged.append({
                "attempt": max(1, len(job.get("tried") or [])),
                "id": job["id"],
                "artist": job["artist"],
                "album": job["album"],
                "year": job["year"],
                "username": job["username"],
                "directory": job["directory"],
                "status": job["status"],
                "error": job["error"],
                "created_at": job["created_at"],
                #? for the app's Requests tab (2.0.0-player.12): the cover and the "12 minutes ago"
                #? (list_jobs reads them, the group and edition by SQLite out of the stored release)
                "updated_at": job.get("updated_at"),
                "release_mbid": job.get("release_mbid"),
                "release_group_mbid": job.get("release_group_mbid"),
                "edition": job.get("edition"),
                #? (2.1.38) a manual search's download, read by SQLite like the edition - only when true, so
                #? every other row is as it was
                **({"manual": True} if job.get("manual") else {}),
                #? (2.1.40) and, once filed, what it was filed as - the artist and album its own tags gave
                #? it, which are the Done row's title (not the words typed to find it)
                **({"filed_as": filed[job["album_id"]]} if job.get("manual") and job.get("album_id") in filed
                   else {}),
                #? how it ended, from the status and poller.py's named messages - None while going (and,
                #? with logins on, 2.0.0-player.51, `not_filed` for one nothing of could be filed)
                "outcome": job_outcome(job["status"], job["error"], not_filed=logins),
                "queue_position": queue_position,
                **summary,
                #? how many other peers "try next peer" could still move it to - only where it can
                #? (list_jobs reads the runners-up for no other job: failed, cancelled, and with logins on
                #? one nothing of could be filed), and 0 hides the button
                **({"alternatives_left": len(untried_alternatives(job))}
                   if retryable(job, logins) else {}),
                #? (damaged downloads, 27 Nov) the copy being fetched: its quality as kept from its card, in words
                #? too, and its size; who it came from before (`tried`, the peers that sent nothing left out); and
                #? what happened that the status can't say - a damaged copy refused and where it comes from now
                "quality": {**(job.get("quality") or {}), "words": quality_words(job.get("quality") or {}, job["files"])},
                "total_size": sum(int(f.get("size") or 0) for f in job["files"]),
                "earlier_sources": earlier_sources(job),
                **({"notice": job["notice"]} if job.get("notice") else {}),
                #? the source "try the next peer" would move it to, against this one (source_compare.next_source)
                **({"next_source": upcoming[job["id"]]} if job["id"] in upcoming else {}),
                **_per_person(job, user, admin),
                #? (2.0.0-player.51) what its filing gave those who asked - 'added', 'incomplete', 'flagged'
                #? or None - with logins on only (off, the one library isn't shown)
                **({"library": job.get("library_grant")} if logins else {}),
                #? (F4) a download fetched to replace a copy: where it stands, in what words, on what evidence,
                #? and which answers POST .../replacement takes now (replace_copy.row) - its `detail`, the plan's
                #? own words, for an admin alone
                **({"replaces": replace_copy.row(job, len(untried_alternatives(job)), is_admin(user))}
                   if job.get("replaces") else {}),
            })

        return {"jobs": merged, "tracking_enabled": store.available}

    except Exception as e:
        logger.error(f"Exception in /jobs endpoint: {e}")
        raise HTTPException(status_code=500, detail=f"Error fetching download jobs: {e}")


def earlier_sources(job: dict) -> list[dict]:
    """
    (Damaged downloads) Who a download came from before the source it is on - its `tried` list, oldest first, less
    the current source and the peers asked who refused to send anything (`declined`) - each {username, directory}
    and, for a copy refused as damaged, `damaged`: why, in a listener's words. (F4) One refused as a replacement
    carries `refused`: copy_refused's code.
    """
    tried = [t for t in job.get("tried") or [] if isinstance(t, dict)]
    current = next((i for i in range(len(tried) - 1, -1, -1) if tried[i].get("username") == job.get("username")), None)
    return [{"username": t.get("username"), "directory": t.get("directory") or "",
             **({"damaged": t["damaged"]} if t.get("damaged") else {}),
             **({"refused": t["refused"]} if t.get("refused") else {})}
            for i, t in enumerate(tried) if i != current and not t.get("declined")]


#? (damaged downloads) next_source answers already worked out, keyed on what they are made from - /jobs is polled
#? twice a second while a Requests page is open, and a failed row changes rarely
_NEXT_SOURCES: dict[tuple, dict] = {}
NEXT_SOURCES_KEPT = 256


async def _next_sources(store, jobs: list[dict], logins: bool) -> dict[int, dict]:
    """
    (Damaged downloads) For each job "try the next peer" could move on - failed, cancelled, or (logins on) nothing
    of it filed - with a runner-up left: that runner-up described against the job's own source
    (source_compare.next_source), keyed on the job's id. Never raises: a row without it is a row as it was.
    """
    wanted = []
    for job in jobs:
        if not retryable(job, logins):
            continue
        untried = untried_alternatives(job)
        if untried:
            index = next(i for i, a in enumerate(job.get("alternatives") or []) if a is untried[0])
            wanted.append((job, index, untried[0].get("username")))
    if not wanted:
        return {}
    try:
        speeds = await store.peer_speeds([name for job, _, other in wanted for name in (job["username"], other)])
    except Exception:
        speeds = {}

    def rate(name):
        return (speeds.get(name) or {}).get("avg_bytes_sec")

    async def one(job, index, other):
        #? (review) one row that can't be described is a row without it - never every row's
        try:
            key = next_source_key(store, job, index, rate(job["username"]), rate(other))
            if key in _NEXT_SOURCES:
                return job["id"], _NEXT_SOURCES[key]
            inputs = await store.next_source_inputs(job["id"], index)
            if not inputs:
                return job["id"], None
            #? both scored by deadwax against the job's release (source_compare.match_score), never a client's score
            release = inputs["release"]
            described = next_source(source_facts(inputs["alternative"], release, rate(other)),
                                    source_facts(job_as_source(job), release, rate(job["username"])))
        except Exception as e:
            logger.debug(f"couldn't describe job {job.get('id')}'s next source: {e}")
            return job.get("id"), None
        if len(_NEXT_SOURCES) >= NEXT_SOURCES_KEPT:
            _NEXT_SOURCES.clear()
        _NEXT_SOURCES[key] = described
        return job["id"], described

    answers = await asyncio.gather(*(one(job, index, other) for job, index, other in wanted))
    return {job_id: described for job_id, described in answers if described}


def next_source_key(store, job: dict, index: int, rate: float | None, other_rate: float | None) -> tuple:
    """
    (damaged downloads) What a next_source answer is made from, as its cache key: the store's file (a second store -
    a test's - numbers its jobs from 1 again), the job, when its row last moved, its peer and the runner-up's place
    - a move changes the peer and the place in the same second updated_at can't tell apart - and both measured
    speeds.
    """
    return (getattr(store, "path", None), job["id"], job.get("updated_at"), job["username"], index, rate, other_rate)


async def _filed_as(store, jobs: list[dict]) -> dict[int, dict]:
    """
    (2.1.40) The artist and album each manual search's download was filed as, keyed on its job's album_id
    (store.set_job_album): the names of the store index row it leads to, merges followed - ONE index_follow
    for every such row, and none when there are none. Only a live row in this library counts (pins'
    album_state): an album deleted, gone missing or of another library root says nothing - and with no
    LIBRARY_PATH nothing is live (album_state would count every row; the id bridge answers nothing then
    too). A read that fails says nothing either - the rows are answered without it, never a 500.
    """
    root = Config.LIBRARY_PATH or ""
    ids = [job["album_id"] for job in jobs if job.get("manual") and job.get("album_id")]
    if not ids or not root:
        return {}
    try:
        followed = await store.index_follow(ids)
    except Exception as e:
        logger.warning(f"could not read what the manual downloads were filed as: {e}")
        return {}
    return {
        album_id: {"artist": row.get("artist") or "", "album": row.get("album") or ""}
        for album_id, row in (followed or {}).items()
        if album_state(row, root) == "present"
    }


async def _first_queue_position(slskd_client, job: dict, transfers_by_user: dict) -> int | None:
    wanted = {f["filename"] for f in job["files"]}

    for transfer in transfers_by_user.get(job["username"], []):
        if transfer.get("filename") in wanted and transfer.get("id"):
            return await slskd_client.queue_position(job["username"], transfer["id"])

    return None


async def _job_for(request: Request, job_id: int, user: str) -> dict:
    """
    The download, if `user` may act on it - with Everyone's downloads (an admin's, or given -
    2.0.0-player.61) any, anyone else one they're waiting for (2.0.0-player.49) - else 404, as for no
    download at all: somebody else's isn't theirs to see.
    """
    store = request.app.state.store
    job = await store.get_job(job_id)
    if job is None or not (await _everyone(request, user) or user in await store.requesters(job_id)):
        raise HTTPException(status_code=404, detail="No such download job")
    return job


#? (2.1.45) the cancel route's refusal of a download that has finished
ALREADY_FINISHED = "This download has finished and is being added to your library, or already is: there's nothing to cancel."


@router.post("/jobs/{job_id}/cancel")
async def cancel_job(request: Request, job_id: int, user: str = Depends(current_user)):
    """
    Stop a download and mark the job cancelled.

    Cancels every transfer slskd currently holds for this job.

    Anything already filed into the library stays. The half-finished file in slskd's INCOMPLETE
    folder is removed only when SLSKD_INCOMPLETE_PATH says where that folder is - slskd keeps
    partials deliberately so a retried download can resume from them, so pointing deadwax at
    it is the explicit "no, a cancelled download is finished with" signal.

    Cancel means LEAVE (2.0.0-player.49): a user's cancel withdraws their request (`left`), and the
    download carries on for whoever else is waiting for it; slskd is cancelled, and the partials
    removed, only when the last one waiting leaves - or an admin cancels, which is for everyone.
    Decided under the job's lock (poller.job_lock_key), so a join or a retry is never half-way
    through as the last request goes. With logins off the one user is the admin: as it always was.

    A download that has finished - being filed, or filed - is never cancelled (2.1.45): a 409, decided on the
    job as it is now, and again in the status's own write, since the poller starts a filing without this lock.
    The apps never offer a cancel then; this keeps a cancel asked a moment earlier (a confirmation left open
    while the last file arrived) from cancelling a filing half-way or calling a filed album cancelled.
    """
    user = _asker(user)
    try:
        store = request.app.state.store
        job = await _job_for(request, job_id, user)

        async with release_lock(job_lock_key(job)):
            job = await store.get_job(job_id) or job
            if job.get("status") in FINISHED_STATUSES:
                raise HTTPException(status_code=409, detail=ALREADY_FINISHED)
            if not await _everyone(request, user):
                outcome = await store.leave_job(job_id, user)
                if outcome == "none":
                    raise HTTPException(status_code=404, detail="No such download job")
                if outcome == "left":
                    logger.info(f"{user} left {job['artist']} - {job['album']}; it carries on for whoever else asked",
                                extra={"frontend": True, "src": "slskd"})
                    return {"status": "ok", "left": True, "cancelled": 0, "partials_removed": 0,
                            "partials_problem": None}
            #? the last request, or an admin: the download itself, as it is now
            job = await store.get_job(job_id) or job
            return await _cancel_download(request, job)

    except HTTPException:
        raise

    except Exception as e:
        logger.error(f"Exception in /jobs/{job_id}/cancel: {e}")
        raise HTTPException(status_code=500, detail=f"Error cancelling download: {e}")


async def _cancel_download(request: Request, job: dict) -> dict:
    """The download itself cancelled: slskd's transfers, the status, the tidy, the partials."""
    store = request.app.state.store
    job_id = job["id"]
    slskd_client = request.app.state.slskd_client
    downloads = await slskd_client.get_downloads([job["username"]])
    transfers_by_user = index_transfers_by_user(downloads)

    wanted = {f["filename"] for f in job["files"]}
    cancelled = 0

    for transfer in transfers_by_user.get(job["username"], []):
        if transfer.get("filename") in wanted and transfer.get("id"):
            if await slskd_client.cancel_download(job["username"], transfer["id"]):
                cancelled += 1

    if not await store.update_status(job_id, "cancelled", "cancelled from deadwax", unless=FINISHED_STATUSES):
        #? it finished while slskd was being asked - every file had arrived, so the cancels touched nothing it needs
        logger.info(f"{job['artist']} - {job['album']} finished as it was cancelled; it is being added to the library",
                    extra={"frontend": True, "src": "slskd"})
        raise HTTPException(status_code=409, detail=ALREADY_FINISHED)

    #? slskd removes a transfer from its list only once the cancel has SETTLED, which is a
    #? moment after this - so the removal is asked for again when it has (see poller.py)
    tidy_cancelled_later(slskd_client, job)

    #? After the transfers are cancelled, never before: slskd holds the file open while a
    #? transfer is live, and deleting it underneath would be a race with slskd's own writer.
    removed = await asyncio.to_thread(
        remove_incomplete_downloads,
        Config.SLSKD_INCOMPLETE_PATH or "",
        job["files"],
        job.get("directory", ""),
    )

    logger.info(
        f"cancelled {job['artist']} - {job['album']} ({cancelled} transfer(s))"
        + (f", removed {len(removed['removed'])} partial file(s)" if removed["removed"] else ""),
        extra={"frontend": True, "src": "slskd"},
    )

    for skipped in removed["skipped"]:
        logger.warning(
            f"left a partial file in place: {skipped}",
            extra={"frontend": True, "src": "slskd"},
        )

    return {
        "status": "ok",
        #? (2.0.0-player.49) the download itself was cancelled - not only a request withdrawn
        "left": False,
        "cancelled": cancelled,
        "partials_removed": len(removed["removed"]),
        #? surfaced rather than swallowed so "why is my incomplete folder still full" has
        #? an answer in the response as well as the log
        "partials_problem": removed["problem"],
    }


async def _may_replace(request: Request, job: dict, user: str) -> None:
    """(F4) Starting a download that replaces a copy again needs Look after the library, as starting it did: it
    ends in songs being deleted. 403 in words without it; nothing asked of any other download."""
    if job.get("replaces") and not await asyncio.to_thread(can, request, user, "library"):
        raise HTTPException(status_code=403, detail=needs_words("library", user))


@router.post("/jobs/{job_id}/retry", dependencies=GET_ALBUMS)
async def retry_job(request: Request, job_id: int, user: str = Depends(current_user)):
    """
    Move a failed or cancelled download to the next peer from the list it was picked from
    (v0.9.12). Answers 200 either way: `moved` false with a `problem` - every peer refused, or
    none left to try - is an outcome to show on the row, not a server error. Open to anyone
    waiting for it, and an admin (2.0.0-player.49): the one download moves, and everyone waiting
    moves with it.
    """
    store = request.app.state.store
    job = await _job_for(request, job_id, _asker(user))
    await _may_replace(request, job, _asker(user))

    #? (2.0.0-player.51) with logins on, also one downloaded that nothing of could be filed (poller.retryable)
    if not retryable(job):
        raise HTTPException(status_code=409, detail=f"this download is {job['status']}, not failed or cancelled")

    try:
        return await retry_next_peer(request.app.state.slskd_client, store, job)
    except Exception as e:
        logger.error(f"Exception in /jobs/{job_id}/retry: {e}")
        raise HTTPException(status_code=500, detail=f"Error trying the next peer: {e}")


@router.post("/jobs/{job_id}/retry_same", dependencies=GET_ALBUMS)
async def retry_job_same_peer(request: Request, job_id: int, user: str = Depends(current_user)):
    """
    Ask the same peer for a failed or cancelled download again (v1.0.7), for the files that
    didn't arrive. 200 either way, as /retry: `retried` false with a `problem` - the peer
    refused, or slskd is still stopping the last attempt - is shown on the row. Open to anyone
    waiting for it, and an admin, as /retry is (2.0.0-player.49).
    """
    store = request.app.state.store
    job = await _job_for(request, job_id, _asker(user))
    await _may_replace(request, job, _asker(user))

    if job["status"] not in RETRYABLE_STATUSES:
        raise HTTPException(status_code=409, detail=f"this download is {job['status']}, not failed or cancelled")

    try:
        return await retry_same_peer(request.app.state.slskd_client, store, job)
    except Exception as e:
        logger.error(f"Exception in /jobs/{job_id}/retry_same: {e}")
        raise HTTPException(status_code=500, detail=f"Error asking the peer again: {e}")


@router.post("/jobs/clear")
async def clear_jobs(request: Request, user: str = Depends(current_user)):
    """
    Forget finished jobs. Anything still moving is deliberately left alone.

    Per person (2.0.0-player.49), with logins on: "Clear finished" HIDES them from the asker's list -
    an admin's, so everyone's in it - and a download goes for good once everyone who asked has cleared
    it (or left it): store.hide_finished. `removed` is how many left the asker's list. With logins off
    there is one user: every finished job is deleted, as it always was - one somebody asked for while
    logins were on too.
    """
    user = _asker(user)
    #? (2.0.0-player.61) everyone's downloads: an admin's, or anyone an admin gave Everyone's downloads
    admin = await _everyone(request, user)
    logins = Config.logins_on()
    try:
        store = request.app.state.store

        #? the last chance to take a cancelled job's transfers out of slskd's list - once its
        #? row is gone nothing can match them to it. Best effort: failing it clears anyway. With
        #? logins on, only the jobs this clear will really delete: the rest are still somebody's.
        try:
            cancelled = ([job for job in await store.jobs_to_forget(user, admin) if job["status"] == "cancelled"]
                         if logins else await store.jobs_with_status(("cancelled",)))
            if cancelled:
                await tidy_cancelled_transfers(request.app.state.slskd_client, cancelled)
        except Exception as e:
            logger.error(f"couldn't tidy cancelled transfers before clearing: {e}")

        if not logins:
            return {"status": "ok", "removed": await store.delete_jobs(CLEARABLE_STATUSES)}
        cleared = await store.hide_finished(user, admin)
        return {"status": "ok", "removed": cleared[0] if cleared else 0}

    except Exception as e:
        logger.error(f"Exception in /jobs/clear: {e}")
        raise HTTPException(status_code=500, detail=f"Error clearing jobs: {e}")


#? the join route's 409 for a download deleted since the page asked
CLEARED_SINCE = "that download has been cleared from the list since - get it again"
#? (F4) ...and for one fetched to replace a copy: it files nothing, so there is nothing of it to be given
NOT_JOINED = "That download is replacing a copy already in the library, so it can't be joined."


@router.post("/jobs/{job_id}/join", dependencies=GET_ALBUMS)
async def join_job(request: Request, job_id: int, user: str = Depends(current_user)):
    """
    Join a download somebody else asked for (2.0.0-player.49): the whole pressing already on its
    way - Find's "Already downloading", the album page's line - becomes yours too, a request on the
    one download rather than a second copy fetched. `joined` false: you were already waiting for it.

    Only a download still coming (store.still_coming: queued, downloading, being filed, or failed
    with its retry pending) and bringing the whole pressing; anything else is a 409 in words - it has
    landed, stopped, or been cleared since the page asked. Under the job's lock, so it never lands
    between a last request leaving and the download being cancelled.
    """
    user = _asker(user)
    store = request.app.state.store
    job = await store.get_job(job_id)
    if job is None:
        #? the usual way a Join meets no download: the last who asked cleared it from their list after
        #? the page drew its line. Said in words, not "No such download job" - joining somebody else's
        #? download is this route's point, so there is no id to hide (cancel and retry 404 instead)
        raise HTTPException(status_code=409, detail=CLEARED_SINCE)

    async with release_lock(job_lock_key(job)):
        job = await store.get_job(job_id)
        if job is None:
            raise HTTPException(status_code=409, detail=CLEARED_SINCE)
        if not coming_now(job):
            ended = {"organized": "has been filed into the library", "complete": "has finished",
                     "failed": "has failed", "cancelled": "has been cancelled"}.get(job["status"], f"is {job['status']}")
            raise HTTPException(status_code=409, detail=f"that download {ended} since - get it again to see where it stands")
        if not is_whole(job):
            raise HTTPException(status_code=409, detail="that download brings only part of this pressing, so it can't be joined")
        if job.get("replaces"):
            raise HTTPException(status_code=409, detail=NOT_JOINED)
        outcome = await store.request_job(job_id, user)

    if outcome is None:
        raise HTTPException(status_code=503, detail="deadwax couldn't write to its database, so you couldn't join it")
    if outcome == "gone":
        #? a clear (it takes no release lock) deleted it between the look above and the write
        raise HTTPException(status_code=409, detail=CLEARED_SINCE)
    if outcome == "joined":
        logger.info(f"{user} joined the download of {job.get('artist')} - {job.get('album')} from {job.get('username')}",
                    extra={"frontend": True, "src": "slskd"})
    return {"status": "ok", "job_id": job_id, "joined": outcome == "joined"}


#? (F4) the replacement route's refusals
NOT_REPLACING = "That download isn't replacing a copy, so there is nothing to answer."
NOT_OPEN = "That answer isn't open for this download as it stands now. Look at it again."
#? ...and an answer pressed on a row that no longer shows what the download is (the apps' review, after 3.0.17): another copy in
#? hand, or the same one somewhere else. Its own sentence, not NOT_OPEN: the same buttons may well still be
#? open, and whoever pressed one should know why nothing happened
CHANGED_SINCE = "This download has changed since you looked. Look again, then answer."


class ReplacementAnswer(BaseModel):
    answer: Literal["replace", "another", "keep", "finish"]
    #? What the row the answer was pressed on SHOWED: its `replaces.state` and the job's `username`. An answer
    #? names no copy, and each ends in an album's songs being replaced or not with no undo - so a "Replace
    #? anyway" asked over one peer's held copy must not be taken for the next peer's, nor a paused copy's "Try
    #? again" (the same `replace`) for a copy that has since been checked and held. Both optional, and declared
    #? (pydantic drops what isn't): a page or an app from before sends neither and is answered as it was.
    state: str | None = None
    peer: str | None = None


@router.post("/jobs/{job_id}/replacement", dependencies=[Depends(require("library"))])
async def replacement(request: Request, job_id: int, body: ReplacementAnswer, user: str = Depends(current_user)):
    """
    (F4, Find another copy) A listener's answer to a download fetched to replace a copy - Look after the
    library's, since each ends in an album's songs being replaced or not. Open to whoever asked for the download
    and to Everyone's downloads (_job_for); which answers are open now is /jobs' `replaces.answers`
    (replace_copy.answers), and any other is a 409:

    - `replace`: a copy held for you replaces anyway; one the server couldn't check or place is tried again.
    - `another`: the copy in hand is given up and the next source asked, three more at most - so it also needs
      Get albums, as every route that starts a download does.
    - `keep`: you keep the copy you have; the peer is remembered and the download never filed.
    - `finish`: a replace that stopped part done goes on from where it is.

    `state` and `peer`, when sent, are what the row the answer was pressed on showed (/jobs' `replaces.state` and
    `username`): if the job - read again under the lock - no longer stands there, or is at another source, the
    answer is for a copy nobody was shown and is a 409 in words of its own (CHANGED_SINCE), said before whether
    the answer is open. Left out, nothing is compared.

    Only recorded here, under the release's lock: the poller's next pass acts on it (poller.answer_replacement).
    """
    user = _asker(user)
    job = await _job_for(request, job_id, user)
    if body.answer == "another" and not await asyncio.to_thread(can, request, user, "request"):
        raise HTTPException(status_code=403, detail=needs_words("request", user))
    store = request.app.state.store
    async with release_lock(job_lock_key(job)):
        job = await store.get_job(job_id) or job
        if not job.get("replaces"):
            raise HTTPException(status_code=409, detail=NOT_REPLACING)
        if ((body.state is not None and body.state != replace_copy.row_state(job))
                or (body.peer is not None and body.peer != (job.get("username") or ""))):
            raise HTTPException(status_code=409, detail=CHANGED_SINCE)
        if body.answer not in replace_copy.answers(job, len(untried_alternatives(job))):
            raise HTTPException(status_code=409, detail=NOT_OPEN)
        if body.answer in ("replace", "finish") and not Config.organizing_enabled():
            raise Explained(503, CANT_REPLACE, NOT_FILING_WHY)
        await answer_replacement(store, request.app.state.slskd_client, job, body.answer)
    logger.info(f"{user} answered '{body.answer}' to the copy of {job.get('artist')} - {job.get('album')} "
                f"from {job.get('username')}", extra={"frontend": True, "src": "slskd"})
    return {"status": "ok", "answer": body.answer}
