"""
What the player at /player/ may ask Navidrome, and nothing else.

Each route is one Subsonic call with its own parameters, rather than a proxy that passes on
whatever it is sent - see src/api/navidrome_endpoint.py for why that line matters. Adding a
call means adding a route here, on purpose. (The Library's Shuffle, 2.0.0-player.57, makes several:
search3 and getAlbumList2 as the asker, deadwax's own order of what they list - see near the end. The
playlists, 2.0.0-player.58, a fixed call or two each with declared, bounded input - see the end. The Library's
whole album list, 2.0.0-player.59's /album_index, getAlbumList2 a page at a time as the asker, its one parameter the
scope, which picks the list type - see after /albums. Resume what was playing, 2.0.0-player.64's /queue and
/queue/at: getPlayQueueByIndex and savePlayQueueByIndex as the asker, with deadwax's own record beside them - see the
very end. The iPhone app's Normalization, 2.1.1's /loudness/album/{album_id}: deadwax's own answer of what it has
measured, after one getAlbum as the asker - see after /level/album. Lyrics, 2.1.5's /lyrics/{song_id}:
getLyricsBySongId as the asker with the id alone, shaped by src/lyrics.py song_lyrics() - see after /songs. What
each album's files are, 3.0.6's /album_files: deadwax's own summing up (src/album_files.py) of the songs the Shuffle
reads, as the asker, its one parameter the scope - see after /album_index.)
"""

import asyncio
import random
import secrets
import time
from collections import OrderedDict
from dataclasses import dataclass
from typing import Annotated, Literal

import httpx
from fastapi import APIRouter, Depends, HTTPException, Query, Request
from fastapi import Path as PathParam
from fastapi.responses import JSONResponse, Response, StreamingResponse
from pydantic import BaseModel, ConfigDict, Field, StringConstraints, field_validator, model_validator
from starlette.background import BackgroundTask

from src import auth, index_keep, library_ledger, lyrics, native_key, player_cache
from src import album_files as file_rules
from src import play_queue as queue_rules
from src import queue_changes
from src import playlists as playlist_rules
from src.api.json_etag import answer_packed, json_with_etag, pack
from src.api.picture_body import read_picture
from src.api.navidrome_endpoint import (CLIENT_NAME, NOT_CONFIGURED, NavidromeError, SignedOut, UserClient, asks_as_shared,
                                        client_for)
from src.config import Config
from src.logger import logger
from src.auth import Explained
from src.retag import picture_type
from src.routes.download import ClientGone, unless_abandoned
from src.routes.people import Refused
from src.users import current_user

router = APIRouter()

#? Subsonic's own album list orders - the ones that need no further parameter.
AlbumList = Literal[
    "newest", "recent", "frequent", "random", "starred", "highest",
    "alphabeticalByName", "alphabeticalByArtist",
]

#? What is passed back from a stream or a cover as Navidrome sent it. Content-Range and
#? Accept-Ranges are the ones that matter: Safari will not play audio from a server that can't
#? answer a byte range, and it asks for the first two bytes before anything else to find out.
#? The type and the cache policy are decided below instead of copied.
PASSED_HEADERS = (
    "content-length", "content-range", "accept-ranges", "content-encoding", "last-modified", "etag",
)

#? The only types a cover goes out as. Navidrome sets no type on a cover - Go guesses one from the
#? first bytes - and a picture it can't decode is served as the bytes it was given, so an audio
#? file's embedded "picture" that is really a web page would come back as text/html and run as a
#? page on deadwax's own address, where it can use everything the page can. Never SVG either,
#? which carries script of its own.
COVER_TYPES = frozenset({"image/jpeg", "image/png", "image/gif", "image/webp", "image/avif", "image/bmp"})

#? What anything else goes out as: bytes nothing will render.
UNKNOWN_TYPE = "application/octet-stream"

#? A cover whose answer carries no policy of its own. Navidrome's usually does (never for a
#? placeholder, a year for an id carrying the picture's hash, revalidate otherwise), and it is
#? passed on as it is; this is only for something that sent none.
COVER_CACHE = "private, max-age=86400"

#? The request headers the page may send on. Navidrome answers each of them - Go's ServeContent
#? for a file, its own ETag check for a cover - so a cover the phone already holds comes back as a
#? 304 with no body, and If-Range stops a seek splicing two versions of a file that a retag
#? rewrote in place between one range and the next.
COVER_CONDITIONS = ("if-none-match", "if-modified-since")
STREAM_CONDITIONS = ("range", "if-range", "if-none-match", "if-modified-since")


#? How much of Navidrome's estimate a transcode has to have sent for its connection closing to be
#? its ordinary end (1.0.3 review). The estimate runs a few per cent over for a constant bit rate
#? MP3; a transcode that stops further short than this - or sends nothing - has failed.
TRANSCODE_END_SHARE = 0.9


def _whole(value: str | None) -> int | None:
    """A Content-Length as a number, or None when it isn't one."""
    try:
        return int(value)
    except (TypeError, ValueError):
        return None


def _media_type(value: str | None) -> str:
    return (value or "").split(";")[0].strip().lower()


def cover_type(value: str | None) -> str:
    media = _media_type(value)
    return media if media in COVER_TYPES else UNKNOWN_TYPE


def audio_type(value: str | None) -> str:
    media = _media_type(value)
    return media if media.startswith("audio/") or media == "application/ogg" else UNKNOWN_TYPE


def _fail(error: NavidromeError) -> HTTPException:
    return HTTPException(status_code=error.status, detail=str(error), headers=error.headers)


#? (2.0.0-player.52) How long Navidrome's word that a user may have a song - getSong answered AS THEM - is
#? believed before the stream cache hands them its copy again without asking: five minutes, the same few
#? minutes the re-check takes to end a session whose password changed (auth.RECHECK_SECONDS). A song is
#? asked for many times while it plays - Safari's probe and every seek, the gapless stream's fragments by
#? range, the turntable's windows - and asking each time would put a round trip in front of every seek;
#? longer would let access Navidrome took away (a library its admin closed to them) outlast the re-check.
#? Only a yes is kept: a song Navidrome hasn't scanned yet is asked about afresh.
ACCESS_SECONDS = 300
#? ...for this many (user, song) pairs at most, the least recently asked going first
ACCESS_KEPT = 4096

_access: "OrderedDict[tuple[str, str], float]" = OrderedDict()


def forget_access() -> None:
    """Every user's access forgotten (the tests; a start)."""
    _access.clear()


async def _theirs(request: Request, song_id: str) -> None:
    """
    Before the stream cache answers - a cached MP4 or fragmented MP4, a turntable window cut from one - the
    song is confirmed to be one Navidrome would give THIS user (2.0.0-player.52): the cache fetches a file
    once for every phone, as the shared account (navidrome_endpoint.SHARED_ACCOUNT_USES), so with one library
    everyone sees everything - and a Navidrome giving users their own libraries must not leak through
    deadwax's cache. One getSong as them, kept ACCESS_SECONDS per user and song. Nothing for the shared
    account itself (logins off, the break-glass admin), which is what the cache asks as. Raises NavidromeError
    as the song itself would: 404 for a song that isn't theirs, 401 for a login Navidrome refused.
    """
    client = client_for(request)
    if asks_as_shared(client):
        return
    who = getattr(getattr(client, "login", None), "user", None)
    key = (who, song_id) if who else None
    now = time.monotonic()
    if key is not None:
        at = _access.get(key)
        if at is not None and now - at < ACCESS_SECONDS:
            _access.move_to_end(key)
            return
    await client.call("getSong", {"id": song_id})
    if key is not None:
        _access[key] = now
        _access.move_to_end(key)
        while len(_access) > ACCESS_KEPT:
            _access.popitem(last=False)


def _conditions(request: Request, names: tuple[str, ...]) -> dict[str, str]:
    return {name: request.headers[name] for name in names if name in request.headers}


class Relayed(StreamingResponse):
    """
    A Navidrome answer streamed on as it arrives, closed however the client leaves - and left
    UNFINISHED when Navidrome stops sending part-way.

    Finishing it would tell the phone the song ended there. With a Content-Length it can't be
    finished anyway: h11 refuses to end a body short of its declared length, and uvicorn prints
    that refusal as a traceback. A connection closed early is how the phone learns the body was
    cut, and it is what Navidrome itself does when a transcode fails part-way. So the break is
    logged once in words, and uvicorn adds its own one line about the unfinished answer.
    """

    def __init__(self, upstream: httpx.Response, what: str, headers: dict[str, str]):
        self.upstream = upstream
        self.what = what
        self.cut = False
        super().__init__(
            self._body(),
            status_code=upstream.status_code,
            headers=headers,
            #? a client that leaves before the first chunk never starts the generator, so its
            #? finally never runs - this closes the connection to Navidrome in that case too
            background=BackgroundTask(upstream.aclose),
        )

    async def _body(self):
        sent = 0
        try:
            #? raw, so the bytes and the Content-Length passed on describe the same thing
            async for chunk in self.upstream.aiter_raw():
                sent += len(chunk)
                yield chunk
        except httpx.TransportError as e:
            self.cut = True
            self._report(sent, e)
        finally:
            await self.upstream.aclose()

    def _report(self, sent: int, error: httpx.TransportError) -> None:
        declared = self.upstream.headers.get("content-length")
        estimated = bool(declared) and self.upstream.headers.get("accept-ranges") == "none"
        estimate = _whole(declared) if estimated else None
        if estimate and sent >= estimate * TRANSCODE_END_SHARE:
            #? A transcode's length is Navidrome's ESTIMATE (duration x bit rate, a few per cent
            #? over for an MP3), and Navidrome closes the connection where the transcode really
            #? ends - so this is how a transcode ordinarily finishes, not a failure.
            logger.info(f"player: the transcode of {self.what} ended at {sent} of the {declared} "
                        f"bytes Navidrome estimated, and its connection was closed there")
            return
        #? Further short than an estimate is ever out by - 0 bytes included, which is ffmpeg
        #? producing nothing (Navidrome logs that as an error of its own) - is a failure
        amount = (f"{sent} of the {declared} bytes Navidrome estimated" if estimated
                  else f"{sent} of {declared} bytes" if declared else f"{sent} bytes")
        logger.warning(f"player: Navidrome stopped sending {self.what} after {amount} "
                       f"({str(error) or type(error).__name__}); the phone's connection was closed there too")

    async def stream_response(self, send) -> None:
        #? Starlette's own, except that the closing message isn't sent after a break
        await send({"type": "http.response.start", "status": self.status_code, "headers": self.raw_headers})
        async for chunk in self.body_iterator:
            await send({"type": "http.response.body", "body": chunk, "more_body": True})
        if not self.cut:
            await send({"type": "http.response.body", "body": b"", "more_body": False})


def _relay(upstream: httpx.Response, what: str, content_type: str, cache_control: str) -> Relayed:
    """Navidrome's answer on its way to the phone, with the type and cache policy given."""
    headers = {name: upstream.headers[name] for name in PASSED_HEADERS if name in upstream.headers}
    #? a 304 has no body, so it names no type
    if upstream.status_code != 304:
        headers["content-type"] = content_type
    headers["cache-control"] = cache_control
    return Relayed(upstream, what, headers)


@router.get("/status")
async def status(request: Request):
    """Whether the player has a Navidrome to play from, and if not, why not."""
    if not Config.navidrome_configured():
        return {"configured": False, "ok": False, "server": None, "problem": NOT_CONFIGURED}

    try:
        body = await client_for(request).call("ping")
    except SignedOut:
        #? (2.0.0-player.52) the asker's login refused: their session has ended - a 401, never "not set up"
        raise
    except NavidromeError as e:
        return {"configured": True, "ok": False, "server": None, "problem": str(e)}

    name = "Navidrome" if body.get("type") == "navidrome" else (body.get("type") or "Subsonic")
    version = body.get("serverVersion")
    return {
        "configured": True,
        "ok": True,
        "server": f"{name} {version}" if version else name,
        "problem": None,
    }


@router.get("/albums")
async def albums(
    request: Request,
    order: AlbumList = "newest",
    size: int = Query(60, ge=1, le=500),
    offset: int = Query(0, ge=0),
):
    """A page of albums. 500 is Subsonic's own ceiling on one page."""
    try:
        body = await client_for(request).call(
            "getAlbumList2", {"type": order, "size": size, "offset": offset}
        )
    except NavidromeError as e:
        raise _fail(e)

    return {"albums": (body.get("albumList2") or {}).get("album") or []}


#? (2.0.0-player.59) The Library's whole album list in one answer (see notes/app-library.md "A better Library"):
#? Navidrome's pages of 500 read one after another here, on deadwax's side of the network, rather than from the
#? phone - one round trip over WireGuard where there were six - trimmed to what the Library reads
INDEX_PAGE = 500          # Navidrome's own ceiling on one page (album_lists.go: min(size, 500))
INDEX_MAX = 10000         # twenty pages; beyond, the answer says `truncated` (the app's YOURS_MAX until now)
INDEX_FIELDS = ("id", "name", "artist", "artistId", "coverArt", "year", "genre", "created", "played",
                "playCount", "starred", "musicBrainzId", "songCount", "duration")
AlbumScope = Literal["yours", "store"]
#? yours: the asker's starred albums (getAlbumList2 `starred` - "your library"); the store: every album, newest
#? first - an album filed while the pages are read pushes the rest one along, which repeats one (left out, by id)
#? and never skips one, as an alphabetical list read by offset could
SCOPE_LIST = {"yours": "starred", "store": "newest"}

#? (2.1.49) How many of Navidrome's pages are asked for at once, after the first - by /album_index, and by the
#? Library's Shuffle's read of every song (_shuffle_songs). One after another, a library of 5,000 albums was eleven
#? round trips in a row; four at a time it is three rounds. Bounded: Navidrome answers these from one SQLite
#? file, and the player's own calls must still get a turn. A list that ends inside a round has asked for up to
#? three pages past its end - each an empty answer.
PAGES_AT_ONCE = 4


async def _pages_at(ask, offsets: list[int]) -> list:
    """
    `ask(offset)` for each of `offsets`, all under way at once - their answers in the offsets' own order, and in
    place of one that failed its exception: whoever reads the pages reads them in order, stops at the list's end
    exactly as a page-by-page read does, and raises a failure only if it reaches it - a page past the end failing
    is nothing.
    """
    return await asyncio.gather(*(ask(offset) for offset in offsets), return_exceptions=True)


async def _read_album_index(client, scope: str) -> tuple[list[dict], bool]:
    """
    Every album of `scope` as `client`'s account sees it, and whether the reading stopped at INDEX_MAX with the
    last page still full: getAlbumList2 an INDEX_PAGE at a time - the first page alone (most libraries end in
    it), then PAGES_AT_ONCE at a time - read in order to the first short page. Raises the NavidromeError of the
    first page it needed that failed.
    """
    albums: list[dict] = []
    seen: set[str] = set()

    async def ask(offset: int) -> list:
        body = await client.call("getAlbumList2", {"type": SCOPE_LIST[scope], "size": INDEX_PAGE, "offset": offset})
        return (body.get("albumList2") or {}).get("album") or []

    full = True
    offset = 0
    while full and offset < INDEX_MAX:
        ahead = 1 if offset == 0 else PAGES_AT_ONCE
        offsets = list(range(offset, min(offset + ahead * INDEX_PAGE, INDEX_MAX), INDEX_PAGE))
        for page in await _pages_at(ask, offsets):
            if isinstance(page, BaseException):
                raise page
            for entry in page:
                if not isinstance(entry, dict) or not isinstance(entry.get("id"), str) or entry["id"] in seen:
                    continue
                seen.add(entry["id"])
                albums.append({name: entry[name] for name in INDEX_FIELDS if name in entry})
            full = len(page) >= INDEX_PAGE
            if not full:
                break
        offset = offsets[-1] + INDEX_PAGE
    return albums, full


@router.get("/album_index")
async def album_index(request: Request, scope: AlbumScope = Query(...), user: str = Depends(current_user)):
    """
    Every album of `scope` in one answer (2.0.0-player.59, the Library): `yours` the asker's starred albums, `store`
    every album Navidrome has - getAlbumList2, the one Subsonic call it makes (already on the list for /albums), read
    INDEX_PAGE at a time as the asker until a short page or INDEX_MAX. Each album once (by id - a page boundary can
    repeat one), trimmed to INDEX_FIELDS, the values as Navidrome sent them, in Navidrome's order (starred_at desc,
    created_at desc). `truncated` when the last page read was still full. Sent with an ETag, so an
    unchanged list is a 304. Nothing the page sends is passed on but the scope, which picks the list type; a page
    that fails fails the whole answer (never a partial list), as _fail says it.

    (2.1.49) The pages after the first are asked for PAGES_AT_ONCE at a time (_read_album_index), and the answer
    is KEPT, encoded, for index_keep.INDEX_KEEP_S - so the asks that follow one (another device, the page opened
    again) cost Navidrome nothing. Kept per asker AND per Navidrome account that answers for them: the key is
    who asks (the session's user; `local` with logins off), which account their client asks as, the Navidrome
    it is, and the scope - one person's list is never another's, and an asker with no login to ask as is never
    answered from what was kept. What drops it before its time, and when nothing is kept at all, is
    src/index_keep.py's to say.
    """
    client = client_for(request)
    #? the account that will answer: the asker's own (a UserClient's), or the shared one - logins off, break-glass
    account = ("user", client.username) if isinstance(client, UserClient) else (
        ("shared", Config.NAVIDROME_USER or "") if asks_as_shared(client) else None)
    key = (user, account, Config.NAVIDROME_URL or "", scope)
    held = index_keep.kept(key) if account is not None else None
    if held is not None:
        return await answer_packed(request, *held)

    began = index_keep.epoch(user)
    try:
        albums, truncated = await _read_album_index(client, scope)
    except NavidromeError as e:
        raise _fail(e)
    #? encoded in a worker thread: ten thousand albums is megabytes of JSON, hashed and gzipped
    etag, packed = await asyncio.to_thread(pack, {"albums": albums, "truncated": truncated})
    if account is not None:
        index_keep.keep(key, etag, packed, began)
    return await answer_packed(request, etag, packed)


#? (3.0.6) What each album's FILES are - their format, their bit depth and sampling rate (or bit rate), their size
#? together - for the Mac app's Albums list, whose Format, Quality and Size columns are optional. A route of its
#? own, never more fields on /album_index:
#?   - getAlbumList2, which the index is read from, says nothing of files; an album's files are known only from its
#?     SONGS. Every song of a scope is a second, far bigger read (search3 a SCAN_PAGE at a time - the Library's
#?     Shuffle's own, _shuffle_songs), and the Library's first draw must not wait for it;
#?   - the app asks only when one of those columns is ticked, so nobody who hasn't ticked one pays for the read -
#?     and no app older than the columns asks at all: /album_index answers exactly what it always did.
def _packed_files(songs: list[dict]) -> tuple[str, bytes]:
    """The answer made and encoded - a worker thread's: tens of thousands of songs summed up, then JSON, a hash
    and gzip."""
    return pack({"albums": file_rules.album_files(songs)})


@router.get("/album_files")
async def album_files(request: Request, scope: AlbumScope = Query(...), user: str = Depends(current_user)):
    """
    What the files of each album of `scope` are (3.0.6): `{"albums": {<album id>: {"kinds": [...], "size": n,
    "songs": n}}}`, as src/album_files.py sums up the scope's songs - each kind {suffix, bitDepth?, samplingRate?,
    bitRate?, songs}, most songs first. The ids are Navidrome's album ids, /album_index's own.

    The songs are the Library's Shuffle's list (songs_of: search3's empty query as the asker, kept
    SHUFFLE_LIST_TTL_S per asker and scope, one build at a time), so a shuffle or a radio made in the last ten
    minutes has already paid for the read - and an album filed in those minutes isn't in the answer yet. Its
    scope rule is the Shuffle's too (shuffle_scope): `yours` the songs of the albums the asker starred with
    logins on; with logins off, or for the break-glass admin, the store's - MORE albums than /album_index's
    `yours` lists then, never fewer: the app reads the answer by the ids it lists, and the rest go unread.

    Nothing the app sends reaches Navidrome but the scope, which picks the calls. Sent with an ETag, as
    /album_index is, so an unchanged answer is a 304; made again on every ask from the kept songs (nothing
    more is kept: the songs are the megabytes). A Navidrome failure fails the whole answer as _fail says it -
    a refused login the 401 that ends the session - and a library past SHUFFLE_MAX is the Shuffle's own 413.
    """
    try:
        songs = await songs_of(request, user, scope)
    except NavidromeError as e:
        raise _fail(e)
    #? the song dicts are the table's own (_shuffle_songs_by_id), handed to a thread: a build never changes one
    #? in place - a song that changed is a new dict (_kept_song) - so reading them off the event loop is safe
    etag, packed = await asyncio.to_thread(_packed_files, songs)
    return await answer_packed(request, etag, packed)


@router.get("/albums/{album_id}")
async def album(album_id: str, request: Request):
    """One album with its songs, in Navidrome's order - disc, then track."""
    try:
        body = await client_for(request).call("getAlbum", {"id": album_id})
    except NavidromeError as e:
        raise _fail(e)

    return body.get("album") or {}


#? The most of each the Search tab may ask for in one go: a screenful of artists and albums, and
#? songs enough to page through. Subsonic's own default is 20 of each.
SEARCH_MAX_ARTISTS = 50
SEARCH_MAX_ALBUMS = 50
SEARCH_MAX_SONGS = 500


@router.get("/search")
async def search(
    request: Request,
    #? DECLARED, every one: what isn't declared is never passed on (a forged `u`, a `musicFolderId`,
    #? `f=xml`) - the call is built from these alone, and the login laid over them last
    q: str = Query(..., max_length=200),
    artist_count: int = Query(20, alias="artistCount", ge=0, le=SEARCH_MAX_ARTISTS),
    artist_offset: int = Query(0, alias="artistOffset", ge=0),
    album_count: int = Query(20, alias="albumCount", ge=0, le=SEARCH_MAX_ALBUMS),
    album_offset: int = Query(0, alias="albumOffset", ge=0),
    song_count: int = Query(20, alias="songCount", ge=0, le=SEARCH_MAX_SONGS),
    song_offset: int = Query(0, alias="songOffset", ge=0),
):
    """
    Artists, albums and songs in the library matching `q` - Subsonic's search3, for the app's
    Search tab (2.0.0-player.13), which shows what you have before what MusicBrainz has.

    Safe to hand the page for the reason the other routes are: it READS the library the account
    can see, as every Subsonic app does, and changes nothing - and only these parameters reach it,
    each bounded. Navidrome's answer is passed on as it is (the page reads what it needs and plays
    a song from its album's own answer). An empty `q` is allowed: Navidrome answers it with
    everything, a page at a time, which a later slice's Songs list wants.
    """
    try:
        body = await client_for(request).call("search3", {
            "query": q,
            "artistCount": artist_count, "artistOffset": artist_offset,
            "albumCount": album_count, "albumOffset": album_offset,
            "songCount": song_count, "songOffset": song_offset,
        })
    except NavidromeError as e:
        raise _fail(e)

    found = body.get("searchResult3") or {}
    return {
        "artists": found.get("artist") or [],
        "albums": found.get("album") or [],
        "songs": found.get("song") or [],
    }


#? The longest id the three by-id routes below pass on. Navidrome's are 22-character ids (or 32 hex
#? from an older scan); anything far longer is no id of Navidrome's, and is refused (422) rather
#? than sent.
ID_MAX = 256


@router.get("/artists")
async def artists(request: Request):
    """
    Every artist in the library, in Navidrome's own order (by name, a leading "The" ignored) -
    Subsonic's getArtists, for the app's Library > Artists (2.0.0-player.17).

    Takes NOTHING: getArtists' one parameter, a music folder, is never passed on - the call is the
    same whoever asks, and the login is laid over it as for every route. Navidrome answers an index
    by initial ({index: [{name: "P", artist: [...]}]}); it is flattened into one list, in that order,
    each artist as Navidrome sent it (id, name, albumCount, coverArt, musicBrainzId - the album
    artist's MusicBrainz id, which is how the artist page finds the artist's discography).
    """
    try:
        body = await client_for(request).call("getArtists")
    except NavidromeError as e:
        raise _fail(e)

    index = (body.get("artists") or {}).get("index") or []
    return {"artists": [artist for initial in index if isinstance(initial, dict)
                        for artist in (initial.get("artist") or []) if isinstance(artist, dict)]}


@router.get("/artists/{artist_id}")
async def artist(request: Request, artist_id: str = PathParam(..., min_length=1, max_length=ID_MAX)):
    """
    One artist and their albums - Subsonic's getArtist, for the app's artist page (2.0.0-player.17):
    the albums you have of theirs, which its Play and Shuffle play, and their MusicBrainz id, which
    its discography is browsed by. Only the id is passed on (Navidrome's `id` parameter, never part
    of a path), and Navidrome's answer goes back as it is.
    """
    try:
        body = await client_for(request).call("getArtist", {"id": artist_id})
    except NavidromeError as e:
        raise _fail(e)

    return body.get("artist") or {}


@router.get("/songs/{song_id}")
async def song(request: Request, song_id: str = PathParam(..., min_length=1, max_length=ID_MAX)):
    """
    One song, as Navidrome has it NOW - Subsonic's getSong, for Info > About (2.0.0-player.17): how
    many times it has been played and who wrote it, which the album answer a queue was played from
    holds only as they were at the tap. Only the id is passed on, and the answer goes back as it is.
    """
    try:
        body = await client_for(request).call("getSong", {"id": song_id})
    except NavidromeError as e:
        raise _fail(e)

    return body.get("song") or {}


@router.get("/lyrics/{song_id}")
async def lyrics_of_song(request: Request, song_id: str = PathParam(..., min_length=1, max_length=ID_MAX)):
    """
    (2.1.5) A song's lyrics, for Now Playing: OpenSubsonic's getLyricsBySongId AS THE ASKER, with the id alone -
    no `enhanced`, nothing else the page sends. Navidrome reads the song's `.lrc` (or another sidecar, by its
    LyricsPriority) from disk on every ask, so lyrics deadwax has just fetched or re-timed show at once; else the
    file's own tags from its scan. A song the asker may not have is its "not found" (a 404).

    deadwax's own answer, not a relay: src/lyrics.py song_lyrics() shapes it - `{synced, lines}`, none a 200 with
    no lines. No cache here (one would show old lyrics after a Get lyrics, the one moment someone is looking); an
    ETag instead, so an unchanged answer is a 304 with no body. Writes nothing, asks LRCLIB nothing.
    """
    try:
        body = await client_for(request).call("getLyricsBySongId", {"id": song_id})
    except NavidromeError as e:
        raise _fail(e)

    return json_with_etag(request, lyrics.song_lyrics(body))


@router.get("/cover/{cover_id}")
async def cover(cover_id: str, request: Request, size: int | None = Query(None, ge=16, le=2000)):
    """
    A cover, at a size Navidrome resizes to and keeps.

    Cached as Navidrome says. It never caches a placeholder (what it shows for an album whose art
    it hasn't resolved yet, which a fixed day's caching would pin on the phone long after the
    real cover arrived), keeps a cover whose id carries the picture's hash for a year, and has
    the rest revalidated - which the ETag and the conditions passed on make a 304 with no body.
    So a phone scrolling a grid of hundreds still doesn't fetch each of them again.
    """
    try:
        upstream = await client_for(request).open(
            "getCoverArt", {"id": cover_id, "size": size}, _conditions(request, COVER_CONDITIONS)
        )
    except NavidromeError as e:
        raise _fail(e)

    return _relay(upstream, f"cover {cover_id}", cover_type(upstream.headers.get("content-type")),
                  upstream.headers.get("cache-control") or COVER_CACHE)


@router.get("/stream/{song_id}")
async def stream(
    song_id: str,
    request: Request,
    format: str | None = Query(None, pattern=r"^[a-z0-9]{1,10}$"),
    max_bitrate: int | None = Query(None, ge=0, le=3200),
    wrap: Literal["mp4", "fmp4"] | None = None,
    #? a string, converted below: FastAPI won't take the query's "48000" for the number 48000, and
    #? a Literal[48000] refuses every request. DECLARED, like everything the page sends - a
    #? parameter left out is ignored without a word, and the song would come back as it is
    max_rate: Literal["48000"] | None = None,
    #? (2.0.0-player.62) the player's Normalization: DECLARED, like max_rate - left out, it would be dropped
    #? without a word and the song come back as it is
    level: Literal["album", "track"] | None = None,
):
    """
    A song's audio, with the page's byte range and conditions passed through.

    `wrap=mp4`, with `format=raw`, asks for a FLAC song inside an MP4 of the very same frames -
    lossless, and the one form of it whose seeks Safari lands where they were asked (see
    src/player_cache.py, and src/flac_mp4.py for why). The page asks for it only from WebKit, and
    only for a FLAC. It is made once per version of the file and served from a cache, with byte
    ranges; anything that isn't a FLAC it can repackage is sent exactly as it would be without it.
    One URL stays on one container: a range carrying on from an MP4 that can't be had just now is
    a 503, never the FLAC's bytes under another length.

    `wrap=fmp4`, with `format=raw` only (anything else is a 400), asks for the same frames as a
    FRAGMENTED MP4, which the gapless player feeds to one MediaSource stream across songs. It is
    cached like the MP4 but apart from it, and always answered by deadwax itself - never relayed,
    since the stream can't take the FLAC: the fragments with byte ranges, a 415 saying why when the
    song can't be repackaged, or a 503 saying whether to ask again (`scope`: song or server).

    `max_rate=48000`, with `format=raw` and a `wrap` only (anything else is a 400), is the player's
    "Up to 48 kHz": a FLAC song above 48 kHz - 88.2 to 384 kHz, at a whole ratio, 16- or 24-bit - is
    resampled by deadwax to 48 kHz or 44.1 kHz, as 24-bit FLAC in either container, so the gapless
    stream can take it; its answers say `X-Deadwax-Resampled: <from>-<to>`. Nothing below 20 kHz
    changes (src/resample.py says how that is kept), and the songs of an album still join exactly,
    each resampled with its neighbours' samples on one grid (src/album_context.py). Any other song is
    answered exactly as without it - the same bytes, the same ETag. It is a variant of its own: the
    same song asked for without it is another file, answered on its own.

    `level=album` or `level=track` (2.0.0-player.62), with `format=raw` and a `wrap` only, as for
    `max_rate`: the player's Normalization - a FLAC song levelled by deadwax to its album's loudness or its
    own, in the copy it makes, 24-bit, never clipped (src/levels.py, src/loudness.py), its answers saying
    `X-Deadwax-Level: album -7.42`. A song that can't be levelled is answered exactly as without it.

    `format=raw` is the file as it is, which is the only kind Navidrome can answer a byte range
    for, and the player asks for it for every file the phone can play. It is asked for by name
    because Navidrome answers `raw` before it looks at anything set for this client on its
    Players page, where leaving the format out lets a setting there turn every song into a
    transcode. Another format is asked for only when the phone can't play the file (see the
    player's canPlayType check). A transcode is produced as it plays, so it can't be sought by
    range until Navidrome has cached it, and its length is only an estimate.

    Never cached without asking: a retag rewrites a file in place under the same URL.
    """
    rate = int(max_rate) if max_rate else None
    if rate is not None and (format != "raw" or wrap is None):
        #? a transcode has no FLAC to resample, and the FLAC relayed as it is can't be either
        raise HTTPException(status_code=400, detail="max_rate needs format=raw and wrap=mp4 or wrap=fmp4: only "
                                                    "the file as it is, repackaged by deadwax, can be resampled")
    if level is not None and (format != "raw" or wrap is None):
        raise HTTPException(status_code=400, detail="level needs format=raw and wrap=mp4 or wrap=fmp4: only a copy "
                                                    "deadwax makes can be levelled")

    if wrap == "fmp4":
        if format != "raw":
            #? a transcode has no FLAC frames to put in fragments, and relaying one would feed the
            #? stream something it can't take
            raise HTTPException(status_code=400, detail="wrap=fmp4 needs format=raw: only the file as it is "
                                                        "can be repackaged")
        try:
            #? (2.0.0-player.52) the cache's copy only for a user Navidrome would give the song to
            await _theirs(request, song_id)
            #? as for the MP4: the phone hanging up is looked for, and cancels the answer
            return await unless_abandoned(request, player_cache.cache.answer_fragmented(song_id, request, rate, level))
        except ClientGone:
            return Response(status_code=204)
        except NavidromeError as e:
            raise _fail(e)

    if wrap == "mp4" and format == "raw":
        try:
            await _theirs(request, song_id)
            #? uvicorn never cancels a handler whose phone has gone, so this looks every half second
            #? and cancels the answer itself - which takes the request off the MP4 it waits for, and a
            #? make nobody waits for stops, its download from Navidrome included
            wrapped = await unless_abandoned(request, player_cache.cache.answer(song_id, request, rate, level))
        except ClientGone:
            return Response(status_code=204)
        except NavidromeError as e:
            raise _fail(e)
        if wrapped is not None:
            return wrapped

    params = {"id": song_id, "format": format, "maxBitRate": max_bitrate}
    #? For anything but the file as it is, have Navidrome send a Content-Length - its estimate,
    #? from the duration and bit rate. It reads this only for a transcode, which otherwise goes
    #? out with no length at all (core/stream/media_streamer.go), and no format at all can still
    #? become one, through the Players page.
    if format != "raw":
        params["estimateContentLength"] = "true"

    try:
        upstream = await client_for(request).open("stream", params, _conditions(request, STREAM_CONDITIONS))
    except NavidromeError as e:
        raise _fail(e)

    return _relay(upstream, f"song {song_id}", audio_type(upstream.headers.get("content-type")), "no-cache")


#? The turntable's windows (2.0.0-player.14): from 0 to a day into a song, 1 to 60 seconds long.
SCRUB_MAX_AT = 86400.0
SCRUB_SECONDS = 30.0
SCRUB_MIN_SECONDS = 1.0
SCRUB_MAX_SECONDS = 60.0
#? the only parameters it takes - anything else is refused, not ignored (`level` since 2.0.0-player.62)
SCRUB_PARAMETERS = frozenset({"at", "seconds", "max_rate", "level"})


@router.get("/scrub/{song_id}")
async def scrub(
    song_id: str,
    request: Request,
    at: float = Query(..., ge=0, le=SCRUB_MAX_AT),
    seconds: float = Query(SCRUB_SECONDS, ge=SCRUB_MIN_SECONDS, le=SCRUB_MAX_SECONDS),
    max_rate: Literal["48000"] | None = None,
    level: Literal["album", "track"] | None = None,
):
    """
    A stretch of a FLAC song - from `at` seconds, for `seconds` - as a FLAC file of its own, which the
    phone's turntable decodes and plays while a hand turns the record, a flick coasts or a pause winds
    it down (2.0.0-player.14). Its sound is its own, apart from the player's: nothing here touches
    what the song is playing on.

    Cut by deadwax from the MP4 its cache keeps of the song (src/player_cache.py, src/flac_window.py),
    which needs nothing from Navidrome but the version check every MP4 answer makes - or, with no MP4
    kept of the song as it is (a page playing the FLAC as it is), straight from the FLAC on Navidrome,
    a few byte ranges of `stream` with `format=raw` - its head, the frames that cover the stretch -
    with nothing made or kept (2.0.0-player.23, src/flac_ranges.py; the plain MP4 made as before only
    where that can't be done): the frames that cover the stretch, untouched, renumbered from 0 under a
    STREAMINFO of their own, the same bytes either way. Nothing the page sends is passed on.
    `max_rate=48000`, as the stream route takes it, when the page plays the song resampled: the window
    is cut from that very copy, so it sounds as the song does - its rate, its level. And `level`
    (2.0.0-player.62), as the stream route takes it, when the page plays the song levelled: cut from
    the levelled copy, so the record sounds at the level the song plays at. The answer says exactly
    where in the song it sits, `X-Deadwax-Window: <first sample>/<samples>/<rate>`, since it starts on a frame (or a fragment of about a second) at or before `at` and a hi-res song's window
    is shorter than asked (WINDOW_MAX_BYTES). A song that isn't a FLAC is a 415 saying so - the
    turntable is silent for it - a start past the end a 416, Navidrome breaking off a 503, and a cache
    that can't be used a 503 when the window can't be cut from the FLAC either.

    Only `at`, `seconds`, `max_rate` and `level`: anything else is refused (422), as everything out of
    their bounds is, any cap but 48000 and any level but album and track.
    """
    unknown = set(request.query_params) - SCRUB_PARAMETERS
    if unknown:
        raise HTTPException(status_code=422, detail="the turntable's window takes only at, seconds, max_rate and level")
    try:
        rate = int(max_rate) if max_rate else None
        #? (2.0.0-player.52) cut from the cache's copy, or from the FLAC as the shared account - only for a
        #? user Navidrome would give the song to
        await _theirs(request, song_id)
        return await unless_abandoned(request, player_cache.cache.answer_window(song_id, at, seconds, rate, level))
    except ClientGone:
        return Response(status_code=204)
    except NavidromeError as e:
        raise _fail(e)


@router.get("/level/{song_id}")
async def level_of(
    request: Request,
    song_id: str = PathParam(..., min_length=1, max_length=ID_MAX),
    level: Literal["album", "track"] = Query(...),
    max_rate: Literal["48000"] | None = None,
):
    """
    (2.0.0-player.62) What deadwax would level this song at, asked at `level` under that cap - Info's
    Normalization row: from what it has measured already, at once, never measuring and never making
    anything (src/levels.py describe()). `state` is measured, measuring, unmeasured, plain (answered as it
    is this time, its level not to be had in time) or not_levelled (with `why`); measured carries the gain and
    what it came from. deadwax's own answer, not a relay - for a song Navidrome would give this user (as the
    stream's copy is). The cap is dropped where the stream drops it (without the resample's libraries).
    """
    try:
        await _theirs(request, song_id)
        cap = int(max_rate) if max_rate and player_cache.cache._resampling() else None
        return await player_cache.cache.levels.describe(song_id, level, cap)
    except NavidromeError as e:
        raise _fail(e)
    except httpx.TransportError:
        raise HTTPException(status_code=503, detail="Navidrome broke off saying which file it has")


@router.post("/level/album/{album_id}", status_code=202)
async def level_album(request: Request, album_id: str = PathParam(..., min_length=1, max_length=ID_MAX)):
    """
    (2.0.0-player.62) "This album is about to be played" - its album page opened: deadwax measures its
    songs not yet measured, in the background (not waited for), unless it is measuring another album, and
    then this is dropped (`busy`): a play measures on demand anyway. The album is looked up AS THE ASKER
    (Navidrome answers only for an album that user may see), then measured as the shared account, as every
    other read the player cache makes.
    """
    cache = player_cache.cache
    if not cache.levels.levelling() or await cache._folder() is None:
        return {"state": "not_levelled"}
    try:
        await client_for(request).call("getAlbum", {"id": album_id})
    except NavidromeError as e:
        raise _fail(e)
    return {"state": cache.levels.warm(album_id)}


@router.get("/loudness/album/{album_id}")
async def loudness_of_album(request: Request, album_id: str = PathParam(..., min_length=1, max_length=ID_MAX)):
    """
    (2.1.1) What deadwax has measured of an album, for the iPhone app's Normalization: each song's loudness and
    peak and the album's pooled, unrounded - the phone works the gain out itself, with no resample's room, as it
    plays the file as it is - never measuring or making anything (src/levels.py album_loudness()). The album is
    looked up AS THE ASKER first (Navidrome answers only for an album that user may see), then read as the
    shared account, as every other read the player cache makes. deadwax's own answer, not a relay.
    """
    try:
        await client_for(request).call("getAlbum", {"id": album_id})
    except NavidromeError as e:
        raise _fail(e)
    return await player_cache.cache.levels.album_loudness(album_id)


# ---------------------------------------------------------------- a play counted once (2.1.4)

#? how many plays sent with their `time` are remembered as counted - weeks of anyone's listening
PLAYS_KEPT = 20_000
#? (user, song, time) -> True once Navidrome took that play, or the Future of its send while one is on its way
_plays_counted: "OrderedDict[tuple[str, str, int], asyncio.Future | bool]" = OrderedDict()


def forget_plays_counted() -> None:
    """Every play forgotten (the tests)."""
    _plays_counted.clear()


async def _counted_once(play: tuple[str, str, int], send) -> bool:
    """
    (2.1.4) `send()` a play unless this one was counted already: True if it went to Navidrome now, False if it had.

    The iPhone app keeps a play it couldn't send and sends it again once deadwax answers - so a play whose answer was
    lost on the way back (the tunnel dropping as the 200 left) arrives twice, and Navidrome, given the same song at
    the same time twice, counts it twice and passes both on to Last.fm. A play carrying the moment its listen began
    is the same play however often it comes. One still on its way is waited for: taken, the second is answered as
    taken; refused, the second is sent itself - so a resend can never be answered for a play nobody counted.

    In memory, the oldest forgotten past PLAYS_KEPT: a restart between a play and its resend counts it twice, as it
    always did. One loop's sends only, as _queue_lock is (another loop's in flight are a test's leftovers).
    """
    loop = asyncio.get_running_loop()
    while True:
        known = _plays_counted.get(play)
        if known is True:
            _plays_counted.move_to_end(play)
            return False
        if isinstance(known, asyncio.Future) and not known.done() and known.get_loop() is loop:
            await asyncio.shield(known)
            continue
        break
    mine = loop.create_future()
    _plays_counted[play] = mine
    _plays_counted.move_to_end(play)
    while len(_plays_counted) > PLAYS_KEPT:
        _plays_counted.popitem(last=False)
    try:
        await send()
    except BaseException:
        if _plays_counted.get(play) is mine:
            del _plays_counted[play]
        raise
    finally:
        if not mine.done():
            mine.set_result(None)
    if _plays_counted.get(play) is mine:
        _plays_counted[play] = True
    return True


async def _mark_counted(request: Request, user: str, song_id: str, time_ms: int) -> None:
    """(2.1.14) The start a counted play is of, marked counted in play_history - see scrobble()."""
    store = _queue_store(request)
    if store is None:
        return
    try:
        await asyncio.to_thread(store.mark_counted, user, song_id, time_ms)
    except Exception as e:
        logger.error(f"couldn't mark {user}'s play counted in their history ({e})")


@router.post("/scrobble/{song_id}")
async def scrobble(song_id: str, request: Request, submission: bool = False, time: int | None = Query(None, ge=0),
                   user: str = Depends(current_user)):
    """
    Tell Navidrome what is playing (`submission=false`) or that it was played (`true`).

    The second is what counts a play in Navidrome and passes it on to Last.fm or ListenBrainz
    if they are set up there; the first is what shows under "now playing". A play sent again with the same
    `time` - the iPhone app's, its first answer lost - is counted once (2.1.4, _counted_once); one with no
    `time` is always sent, as two listens can't be told from one sent twice without it.

    (2.1.14) A play with its `time` also marks the start it is of `counted` in deadwax's own history (the start's
    moment IS that time) - first, and whatever Navidrome answers: it is a fact about listening, not about
    Navidrome. Never in the way: a database that can't is logged, and the scrobble goes on.
    """
    if submission and time is not None:
        await _mark_counted(request, user, song_id, time)

    async def send() -> None:
        await client_for(request).call("scrobble", {
            "id": song_id, "submission": "true" if submission else "false", "time": time,
        })

    try:
        if submission and time is not None:
            await _counted_once((user, song_id, time), send)
        else:
            await send()
    except NavidromeError as e:
        raise _fail(e)

    if submission:
        #? (2.1.53, the review) a play counted: the album's `played` and `playCount` just moved in Navidrome, and
        #? the Library's Recently played and Most played sort by them - this listener's kept album lists
        #? (src/index_keep.py) are from before it. Theirs alone, and never for a now-playing call
        index_keep.forget(user)
    return {"ok": True}


# ---------------------------------------------------------------- the Library's Shuffle (2.0.0-player.57, Part B)

#? A page of a shuffle's order, as the app asks for it - about 70 KB of JSON a page (15 KB gzipped); 3.0.6's two
#? more keys a song (SHUFFLE_FIELDS) add about 7 KB to that by arithmetic, not measured.
SHUFFLE_PAGE = 200
#? search3's songs a call while a list is built: Navidrome's empty query pages them by rowid, and songCount has no cap
SCAN_PAGE = 2000
#? getAlbumList2's own ceiling, a page of your starred albums
STARRED_PAGE = 500
#? the most songs a shuffle reads - past it the route says so (413): far beyond a home server
SHUFFLE_MAX = 200_000
#? how long the songs of a scope are kept per user before the next order builds the list again - so a song added
#? since is in the next shuffle
SHUFFLE_LIST_TTL_S = 600
#? how long an order is kept after it was last asked for: it slides, so a shuffle that plays for a week is kept
SHUFFLE_ORDER_TTL_S = 24 * 3600
#? per user and scope: orders never handed to the player - what each visit to the list asks for ahead, kept a few so
#? one device's visit never takes the order another device's list holds for its tap (one person on a phone and a
#? desktop, or everyone as `local` with logins off) - and, per user, the ones claimed most recently (handed to the
#? player: paged, named as `playing`, or made with `claim`)
SHUFFLE_UNCLAIMED_KEPT = 4
SHUFFLE_CLAIMED_KEPT = 2
#? (2.0.0-player.65) how often the lifespan's sweep forgets what has aged out - orders a day untouched, lists past
#? their ten minutes, and every song no list or order names any more - so an idle deadwax lets them go too
SHUFFLE_SWEEP_S = 600
#? a token as secrets.token_urlsafe(16) makes it (22 characters), bounded like an id
SHUFFLE_TOKEN = r"^[A-Za-z0-9_-]{1,64}$"
#? what the queue takes of each song, in Navidrome's own names, so the page's toQueueTrack reads it as it is - and
#? (3.0.6) `size` (bytes) and `bitRate` (kbps), which the queue doesn't read: /album_files sums them up per album
#? (src/album_files.py). They ride on every song this list is trimmed to - a shuffle's page, a radio's songs, the
#? play queue's tracks - as two more of Navidrome's own keys: the web page reads neither there, and the apps' Song
#? (ios Models.swift) already decodes both, optional, as it does from getAlbum's songs
SHUFFLE_FIELDS = ("id", "title", "artist", "album", "albumId", "coverArt", "duration", "contentType", "suffix",
                  "samplingRate", "bitDepth", "channelCount", "track", "discNumber", "size", "bitRate")
SHUFFLE_TOO_BIG = "Your library is too big to shuffle here"


@dataclass
class ShuffleOrder:
    """One order of a scope's songs, as their ids in that order: whose it is, the scope it was asked for under, when it
    was last asked for, and whether it has been handed to the player (claimed) - a visit to the list makes one it may
    never play. (2.0.0-player.65) Ids only - each the one string _shuffle_songs_by_id keys the song under - so an order
    costs a pointer a song (160 KB at 20,000), never a copy of the songs."""

    user: str
    scope: str
    ids: tuple[str, ...]
    used: float
    claimed: bool = False


#? (user, scope) -> (when built, its songs' ids); one build at a time per (user, scope); token -> its order
_shuffle_lists: dict[tuple[str, str], tuple[float, tuple[str, ...]]] = {}
_shuffle_builds: dict[tuple[str, str], asyncio.Lock] = {}
_shuffle_orders: dict[str, ShuffleOrder] = {}
#? (2.0.0-player.65, the 2.0.0 release review) each song a list or order names, once, as the newest build read it: what
#? a page answers. Before, every order held the list it was made from, and the list was built again every ten minutes -
#? about 20 MB a copy at 20,000 songs, ten orders a person, kept for a day while idle. One table, whoever's lists: the
#? fields kept (SHUFFLE_FIELDS) are the song's own, the same whoever asks - and each order names only songs its own
#? user's build read
_shuffle_songs_by_id: dict[str, dict] = {}


def forget_shuffles() -> None:
    """Every list and order forgotten (the tests; a start)."""
    _shuffle_lists.clear()
    _shuffle_builds.clear()
    _shuffle_orders.clear()
    _shuffle_songs_by_id.clear()


def _kept_song(song: dict) -> str:
    """The song in the table - the dict already there when it is the same, so a list built again shares it - and the
    id string the table keys it under, for the list to hold."""
    entry = {name: song[name] for name in SHUFFLE_FIELDS if name in song}
    held = _shuffle_songs_by_id.get(entry["id"])
    if held is not None and held == entry:
        return held["id"]
    _shuffle_songs_by_id[entry["id"]] = entry
    return entry["id"]


def _sweep_shuffles(now: float) -> None:
    """What has aged out forgotten: orders SHUFFLE_ORDER_TTL_S untouched, lists past SHUFFLE_LIST_TTL_S, and then every
    song no list or order left names. The lifespan's, every SHUFFLE_SWEEP_S (a shuffle and a page forget old orders
    themselves, as they always did); between sweeps the table only grows by songs a build read that differ from
    the ones it holds, since an unchanged song's dict is shared."""
    _forget_old_orders(now)
    for key, (built, _) in list(_shuffle_lists.items()):
        if now - built >= SHUFFLE_LIST_TTL_S:
            del _shuffle_lists[key]
    named: set[str] = set()
    for _, ids in _shuffle_lists.values():
        named.update(ids)
    for held in _shuffle_orders.values():
        named.update(held.ids)
    for song_id in [song_id for song_id in _shuffle_songs_by_id if song_id not in named]:
        del _shuffle_songs_by_id[song_id]


async def run_shuffle_sweeps(every: float = SHUFFLE_SWEEP_S) -> None:
    """The lifespan's sweep (2.0.0-player.65): an idle deadwax forgets old orders too, not only at the next shuffle."""
    while True:
        await asyncio.sleep(every)
        try:
            _sweep_shuffles(time.monotonic())
        except Exception as e:  # noqa: BLE001 - a sweep that fails is tried again next time; nothing else stops
            logger.warning(f"the Library's Shuffle couldn't forget what it holds: {e}")


async def _shuffle_songs(request: Request, user: str, scope: str) -> tuple[str, ...]:
    """
    Every song of `scope` - their ids, the songs themselves kept once in _shuffle_songs_by_id - as the asker sees them: `store` all of Navidrome's, read with search3's empty query a
    SCAN_PAGE at a time (in Navidrome's natural order, by rowid - persistence/sql_search.go, read at 0.64.2), each
    song once (a scan between pages can move a rowid); `yours` only those of the albums the asker starred
    (getAlbumList2 starred, STARRED_PAGE at a time). Kept SHUFFLE_LIST_TTL_S per (user, scope); one build at a time.

    (2.1.50) The song pages after the first are asked for PAGES_AT_ONCE at a time (_pages_at, as /album_index's
    are) and READ IN ORDER, each by the rules a page-by-page read applies - a song once, the 413 past SHUFFLE_MAX,
    the end at a short page or at a full one that brought nothing new - so the list is the one a page-by-page read
    makes, song for song and in the same order; only the waiting is shared. A list that ends inside a round has
    asked for up to three pages past its end. `yours` is still every song read and kept by its album: asking each
    starred album for its own songs would be fewer calls for a small library of a large store, but whether
    getAlbum's songs are exactly search3's for that album (a file Navidrome has marked missing, their order) is
    not something read from its source here, and Last.fm's radio matches against this list in this order.
    """
    key = (user, scope)
    lock = _shuffle_builds.setdefault(key, asyncio.Lock())
    async with lock:
        now = time.monotonic()
        for held_key, (built, _) in list(_shuffle_lists.items()):
            if now - built >= SHUFFLE_LIST_TTL_S:
                del _shuffle_lists[held_key]
        held = _shuffle_lists.get(key)
        if held is not None:
            return held[1]
        client = client_for(request)
        albums: set[str] | None = None
        if scope == "yours":
            albums = set()
            offset = 0
            while True:
                body = await client.call("getAlbumList2", {"type": "starred", "size": STARRED_PAGE, "offset": offset})
                page = (body.get("albumList2") or {}).get("album") or []
                albums.update(album["id"] for album in page if isinstance(album, dict) and isinstance(album.get("id"), str))
                if len(page) < STARRED_PAGE:
                    break
                offset += STARRED_PAGE
        #? the songs as read, kept here until the end: the table takes them in the same step the list is stored, with
        #? nothing awaited between, so a sweep between two pages - which keeps only what a list or order names - never
        #? drops a song this build has read and its list will name
        songs: list[dict] = []
        seen: set[str] = set()

        async def ask(offset: int) -> list:
            body = await client.call("search3", {
                "query": "", "artistCount": 0, "albumCount": 0, "songCount": SCAN_PAGE, "songOffset": offset,
            })
            return (body.get("searchResult3") or {}).get("song") or []

        offset = 0
        more = True
        while more:
            #? the first page alone (a small library ends in it), then PAGES_AT_ONCE under way together
            offsets = [offset + n * SCAN_PAGE for n in range(1 if offset == 0 else PAGES_AT_ONCE)]
            for page in await _pages_at(ask, offsets):
                if isinstance(page, BaseException):
                    raise page
                before = len(seen)
                for song in page:
                    if not isinstance(song, dict) or not isinstance(song.get("id"), str) or song["id"] in seen:
                        continue
                    seen.add(song["id"])
                    if albums is None or song.get("albumId") in albums:
                        songs.append({name: song[name] for name in SHUFFLE_FIELDS if name in song})
                if len(seen) > SHUFFLE_MAX:
                    raise HTTPException(status_code=413, detail=SHUFFLE_TOO_BIG)
                #? a short page is the end - and so is a full one that brought nothing new (a server that ignores
                #? the offset); the pages of this round past it are not read
                if len(page) < SCAN_PAGE or len(seen) == before:
                    more = False
                    break
            offset = offsets[-1] + SCAN_PAGE
        ids = tuple(_kept_song(song) for song in songs)
        _shuffle_lists[key] = (time.monotonic(), ids)
        return ids


def shuffle_scope(user: str, scope: str) -> str:
    """The scope a shuffle of `scope` reads for `user`: `yours` is the asker's library with logins on - with logins off,
    or for the break-glass admin (who has no library), the store, which is the library then."""
    return scope if scope == "store" or (Config.logins_on() and library_ledger.has_library(user)) else "store"


async def songs_of(request: Request, user: str, scope: str) -> list[dict]:
    """
    (2.1.44) Every song of `scope` as the asker sees them - the Library's Shuffle's own list (_shuffle_songs, its
    SHUFFLE_LIST_TTL_S keep and its scope rule, shuffle_scope), each song in SHUFFLE_FIELDS, in Navidrome's order:
    what Last.fm's radio (src/routes/lastfm.py) is matched against. Raises what _shuffle_songs raises - a
    NavidromeError (SignedOut among them), or SHUFFLE_TOO_BIG's 413.
    """
    ids = await _shuffle_songs(request, user, shuffle_scope(user, scope))
    #? the songs read from the table at once, nothing awaited between: a sweep keeps only what a list or order names,
    #? and a list reused from a while ago may be past its time by the next await
    return [_shuffle_songs_by_id[song_id] for song_id in ids if song_id in _shuffle_songs_by_id]


def _keep_orders(user: str, claimed: bool, kept: int, scope: str | None = None) -> None:
    """The user's orders of one kind (and of one `scope`, if named), the most recently asked-for `kept` of them kept,
    the oldest going first."""
    theirs = sorted((held.used, token) for token, held in _shuffle_orders.items()
                    if held.user == user and held.claimed == claimed and (scope is None or held.scope == scope))
    for _, token in theirs[:max(0, len(theirs) - kept)]:
        del _shuffle_orders[token]


def _forget_old_orders(now: float) -> None:
    for token, held in list(_shuffle_orders.items()):
        if now - held.used >= SHUFFLE_ORDER_TTL_S:
            del _shuffle_orders[token]


def _shuffle_page(held: ShuffleOrder, offset: int) -> list[dict]:
    #? every id an order names is in the table: only a sweep removes one, and only once nothing names it - and a build
    #? puts its songs in the table only as its list is stored, so no sweep lands between the two
    return [_shuffle_songs_by_id[song_id] for song_id in held.ids[offset:offset + SHUFFLE_PAGE]
            if song_id in _shuffle_songs_by_id]


def _claim(held: ShuffleOrder, now: float) -> None:
    """An order handed to the player: kept among the user's SHUFFLE_CLAIMED_KEPT claimed most recently."""
    held.used = now
    held.claimed = True
    _keep_orders(held.user, claimed=True, kept=SHUFFLE_CLAIMED_KEPT)


@router.get("/shuffle")
async def shuffle(
    request: Request,
    scope: Literal["yours", "store"] = Query(...),
    playing: str | None = Query(None, pattern=SHUFFLE_TOKEN),
    claim: bool = False,
    user: str = Depends(current_user),
):
    """
    A new order of every song of `scope` (2.0.0-player.57, Part B: the Library's Shuffle) - each once, in a random
    order deadwax makes (random.SystemRandom over the list), held under a new token for the asker. `yours`: the songs
    of your starred albums - with logins off, or for the break-glass admin (who has no library), the store, which is
    the library then. Answers the token, how many songs the order has, and its first SHUFFLE_PAGE; the app asks for
    the rest as it plays (/shuffle/{token}). Nothing the page sends reaches Navidrome but the scope, which picks the
    calls. A user keeps SHUFFLE_UNCLAIMED_KEPT orders per scope never handed to the player (each visit to the list
    asks for one ahead, on whichever device; the oldest goes when there are more - 2.0.0-player.57's second review: at
    one, a phone's visit took the order a desktop's list held, and its tap's shuffle "started over"). `playing`: the token of the order the list's Shuffle just played - claimed
    here, before that replacing, since the list asks for the next tap's order straight after the tap, long before the
    order playing is paged (2.0.0-player.57's review: it went, and its second page was a 404). `claim`: the order
    made now is to play at once (the feed's fresh order), so claimed as it is made.
    """
    try:
        songs = await _shuffle_songs(request, user, shuffle_scope(user, scope))
    except NavidromeError as e:
        raise _fail(e)
    order = list(songs)
    random.SystemRandom().shuffle(order)
    now = time.monotonic()
    _forget_old_orders(now)
    played = _shuffle_orders.get(playing) if playing is not None else None
    if played is not None and played.user == user:
        _claim(played, now)
    token = secrets.token_urlsafe(16)
    held = ShuffleOrder(user=user, scope=scope, ids=tuple(order), used=now)
    _shuffle_orders[token] = held
    if claim:
        _claim(held, now)
    else:
        _keep_orders(user, claimed=False, kept=SHUFFLE_UNCLAIMED_KEPT, scope=scope)
    return {"token": token, "total": len(held.ids), "songs": _shuffle_page(held, 0)}


@router.get("/shuffle/{token}")
async def shuffle_more(
    token: str = PathParam(..., pattern=SHUFFLE_TOKEN),
    offset: int = Query(..., ge=0, le=SHUFFLE_MAX),
    user: str = Depends(current_user),
):
    """
    The next page of an order, from `offset` - claiming it: a user keeps the SHUFFLE_CLAIMED_KEPT orders most recently
    claimed (paged, or claimed by /shuffle), each SHUFFLE_ORDER_TTL_S after it was last asked for, so opening the list again and again never pushes out
    the order that is playing. Another user's token, or one deadwax no longer holds (it restarted, or a day passed
    untouched), is a 404 saying "gone" - the app's feed then starts a fresh order. Asks Navidrome nothing.
    """
    now = time.monotonic()
    _forget_old_orders(now)
    held = _shuffle_orders.get(token)
    if held is None or held.user != user:
        raise HTTPException(status_code=404, detail="gone")
    _claim(held, now)
    return {"total": len(held.ids), "songs": _shuffle_page(held, offset)}


# ---------------------------------------------------------------- playlists (2.0.0-player.58)
#
# Navidrome's own playlists, AS THE ASKER (client_for): six routes, five Subsonic calls - getPlaylists,
# getPlaylist, createPlaylist, updatePlaylist, deletePlaylist - every parameter declared and bounded, never a
# pass-through. Each write checks the owner FIRST (src/playlists.py), so a shared admin account - logins off, or
# the break-glass admin - can't change anybody else's playlist through deadwax, and nobody's private playlist is
# ever listed or opened but its owner's. Every write goes as a form POST (NavidromeClient.call's `form`); every
# read stays a GET. notes/playlists.md has the reasoning, the replace's above all.

SongId = Annotated[str, StringConstraints(min_length=1, max_length=ID_MAX)]
PlaylistIdPath = Annotated[str, PathParam(min_length=1, max_length=ID_MAX)]


#? (2.1.17) a playlist id -> (the event loop, its lock): one write at a time per playlist. Every write here reads the
#? playlist and then writes from what it read - add's duplicates question, edit's `base` check - so two at once (two
#? apps, a phone's picker opened twice) both read it before either wrote: two adds of the same songs both found them
#? absent and both appended, the question never asked. Held across the read and the write; made afresh for another
#? loop, as _queue_lock's are. deadwax serves from one process (src/main.py), so one lock per id is the whole guard.
_playlist_locks: "OrderedDict[str, tuple[asyncio.AbstractEventLoop, asyncio.Lock]]" = OrderedDict()
PLAYLIST_LOCKS_KEPT = 1000


def forget_playlist_locks() -> None:
    """Every playlist's lock forgotten (the tests)."""
    _playlist_locks.clear()


def _playlist_lock(playlist_id: str) -> asyncio.Lock:
    loop = asyncio.get_running_loop()
    held = _playlist_locks.get(playlist_id)
    if held is None or held[0] is not loop:
        held = (loop, asyncio.Lock())
        _playlist_locks[playlist_id] = held
    _playlist_locks.move_to_end(playlist_id)
    while len(_playlist_locks) > PLAYLIST_LOCKS_KEPT:
        #? the oldest let go - only ever one that isn't held, so a write in flight keeps its guard
        oldest = next((key for key, (_, lock) in _playlist_locks.items() if not lock.locked()), None)
        if oldest is None:
            break
        del _playlist_locks[oldest]
    return held[1]


def _named(text: str) -> str:
    name = playlist_rules.clean_name(text)
    if name is None:
        raise ValueError(playlist_rules.BLANK_NAME if not text.strip() else playlist_rules.CONTROL_NAME)
    if len(name) > playlist_rules.PLAYLIST_NAME_MAX:
        raise ValueError(playlist_rules.NAME_TOO_LONG)
    return name


#? (review) The limits are the models' own validators, never Field's max_length, so each refusal is a ValueError in
#? deadwax's words - which validation_words() hands the page as a plain `detail` (Field's own would be pydantic's
#? "List should have at most 2000 items", and the page would say only "POST ... failed").
def _at_most(words: str):
    def check(cls, value: list[str] | None) -> list[str] | None:
        if value is not None and len(value) > playlist_rules.PLAYLIST_SONGS_MAX:
            raise ValueError(words)
        return value
    return check


def validation_words(path: str, errors) -> str | None:
    """A refusal of a playlist route's body in deadwax's words: the first of the models' own (a ValueError raised by
    a validator here), for a path under /deadwax/navidrome/playlists - else None, and FastAPI answers as it always
    does. src/api/app.py's handler asks it. (2.0.0-player.64) The play queue's too, and for one of its bodies always
    words - never FastAPI's list, which echoes the `input`: a queue's account of Up Next can be 256 KB."""
    queue = path.startswith("/deadwax/navidrome/queue")
    if not queue and not path.startswith("/deadwax/navidrome/playlists"):
        return None
    for error in errors:
        if error.get("type") == "value_error":
            raised = (error.get("ctx") or {}).get("error")
            if raised is not None and str(raised):
                return str(raised)
    return queue_rules.QUEUE_FORM if queue else None


class NewPlaylist(BaseModel):
    """POST /playlists: a name (trimmed; blank or a control character refused), and the songs to start it with."""

    model_config = ConfigDict(extra="forbid")
    name: str
    song_ids: list[SongId] = Field(default_factory=list)

    @field_validator("name")
    @classmethod
    def _name(cls, value: str) -> str:
        return _named(value)

    songs_bounded = field_validator("song_ids")(_at_most(playlist_rules.SONGS_TOO_MANY))


class PlaylistAdd(BaseModel):
    """POST /playlists/{id}/add: the songs, and what to do with ones the playlist has already."""

    model_config = ConfigDict(extra="forbid")
    song_ids: list[SongId] = Field(..., min_length=1)
    duplicates: Literal["ask", "add", "skip"] = "ask"

    songs_bounded = field_validator("song_ids")(_at_most(playlist_rules.SONGS_TOO_MANY))


class PlaylistEdit(BaseModel):
    """POST /playlists/{id}/edit: the songs as the page drew them when Edit began (`base`), the songs now, and only
    the metadata that changed - None is unchanged; a blank name refused; '' clears the description. `tried` (review):
    the songs a Done that FAILED sent, since Navidrome may have taken them before failing - the page sends it on the
    next Done, so a retry isn't taken for a change made in another app."""

    model_config = ConfigDict(extra="forbid")
    base: list[SongId]
    song_ids: list[SongId]
    tried: list[SongId] | None = None
    name: str | None = None
    comment: str | None = None
    public: bool | None = None

    songs_bounded = field_validator("base", "song_ids", "tried")(_at_most(playlist_rules.TOO_LONG))

    @field_validator("name")
    @classmethod
    def _name(cls, value: str | None) -> str | None:
        return None if value is None else _named(value)

    @field_validator("comment")
    @classmethod
    def _comment(cls, value: str | None) -> str | None:
        if value is None:
            return None
        comment = playlist_rules.clean_comment(value)
        if comment is None:
            raise ValueError(playlist_rules.CONTROL_COMMENT)
        if len(comment) > playlist_rules.PLAYLIST_COMMENT_MAX:
            raise ValueError(playlist_rules.COMMENT_TOO_LONG)
        return comment


def asked_as(client) -> str:
    """The Navidrome account a call through `client` is made as: the signed-in user's name with logins on, else the
    shared NAVIDROME_USER (logins off, the break-glass admin) - whose playlists are "mine"."""
    if isinstance(client, UserClient):
        return client.username or ""
    return Config.NAVIDROME_USER or ""


def _playlist_fail(error: NavidromeError) -> Exception:
    """A Navidrome error in a playlist route's words: a session ended stays itself (the 401 that brings the sign-in
    up), Navidrome's "not found" is GONE, its "not allowed" (not the owner, or songs that can't be edited - Navidrome
    answers both with 50) the owner's, anything else as _fail says it."""
    if isinstance(error, SignedOut) or error.status == 401:
        return error
    if error.code == 70:
        return HTTPException(status_code=404, detail=playlist_rules.GONE)
    if error.code == 50:
        return HTTPException(status_code=403, detail=playlist_rules.NOT_THE_OWNER)
    return _fail(error)


async def _read_playlist(client, playlist_id: str) -> dict:
    """getPlaylist's playlist, or a 404 GONE."""
    try:
        body = await client.call("getPlaylist", {"id": playlist_id})
    except NavidromeError as e:
        raise _playlist_fail(e)
    found = body.get("playlist")
    if not isinstance(found, dict):
        raise HTTPException(status_code=404, detail=playlist_rules.GONE)
    return found


def _listed_playlists(body: dict) -> list[dict]:
    """getPlaylists' playlists - none at all when Navidrome leaves the key out (it does with none yet)."""
    found = (body.get("playlists") or {}).get("playlist") or []
    return [playlist for playlist in found if isinstance(playlist, dict)]


async def _read_with_counter(client, playlist_id: str) -> tuple[dict, int | None]:
    """getPlaylist and getPlaylists together: the playlist, and its stored counter from the list (None when the list
    lacks it)."""
    async def listing():
        try:
            return await client.call("getPlaylists")
        except NavidromeError as e:
            raise _playlist_fail(e)

    found, listed = await asyncio.gather(_read_playlist(client, playlist_id), listing())
    entry = next((playlist for playlist in _listed_playlists(listed) if str(playlist.get("id")) == playlist_id), None)
    return found, (None if entry is None else entry.get("songCount"))


def _answer(found: dict, counter: int | None, asker: str) -> dict:
    """A PlaylistWithSongs: `hidden` the counter less the songs listed for an EDITABLE playlist, 0 for any other
    (getPlaylist re-evaluates a smart playlist as it answers, and the counter read beside it may be the old one)."""
    listed = len(playlist_rules.songs_of(found))
    hidden = playlist_rules.hidden_count(counter, listed) if counter is not None and playlist_rules.is_editable(found, asker) else 0
    return playlist_rules.with_songs(found, asker, hidden)


def _writable(found: dict, asker: str) -> None:
    """Raise unless the asker may write it: never listed is GONE, somebody else's NOT_YOURS, mine but read-only
    FROM_FILE - nothing written in any of them."""
    if not playlist_rules.is_listed(found, asker):
        raise HTTPException(status_code=404, detail=playlist_rules.GONE)
    if not playlist_rules.is_mine(found, asker):
        owner = found.get("owner") if isinstance(found.get("owner"), str) and found.get("owner") else "somebody else"
        raise HTTPException(status_code=403, detail=playlist_rules.NOT_YOURS.format(owner=owner))
    if not playlist_rules.is_editable(found, asker):
        raise HTTPException(status_code=403, detail=playlist_rules.FROM_FILE)


async def _write(client, endpoint: str, params: dict) -> dict:
    try:
        return await client.call(endpoint, params, form=True)
    except NavidromeError as e:
        raise _playlist_fail(e)


@router.get("/playlists")
async def playlists(request: Request):
    """
    The asker's playlists and everyone's shared ones - getPlaylists, in Navidrome's order (by name). Somebody else's
    private playlist is left out, even when the account asked as is an admin and Navidrome lists it. Takes nothing.
    """
    client = client_for(request)
    try:
        body = await client.call("getPlaylists")
    except NavidromeError as e:
        raise _playlist_fail(e)
    asker = asked_as(client)
    return {"playlists": [playlist_rules.summary(playlist, asker) for playlist in _listed_playlists(body)
                          if playlist_rules.is_listed(playlist, asker)]}


@router.post("/playlists")
async def create_playlist(made: NewPlaylist, request: Request):
    """A new playlist of the asker's, with the songs given in their order (a song twice kept twice) - createPlaylist,
    which answers the whole new playlist. Private, as Navidrome makes one."""
    client = client_for(request)
    body = await _write(client, "createPlaylist", {"name": made.name, "songId": list(made.song_ids) or None})
    found = body.get("playlist")
    if not isinstance(found, dict):
        raise HTTPException(status_code=502, detail="Navidrome made the playlist but didn't say which it was")
    return playlist_rules.with_songs(found, asked_as(client), 0)


@router.get("/playlists/{playlist_id}")
async def playlist(playlist_id: PlaylistIdPath, request: Request):
    """One playlist with its songs - getPlaylist, and getPlaylists beside it for its stored counter (`hidden`, the
    songs of it Navidrome isn't listing just now). Not the asker's and not shared: 404, as Navidrome's own "not
    found"."""
    client = client_for(request)
    asker = asked_as(client)
    found, counter = await _read_with_counter(client, playlist_id)
    if not playlist_rules.is_listed(found, asker):
        raise HTTPException(status_code=404, detail=playlist_rules.GONE)
    return _answer(found, counter, asker)


@router.post("/playlists/{playlist_id}/add")
async def add_to_playlist(playlist_id: PlaylistIdPath, adding: PlaylistAdd, request: Request):
    """
    Songs added at the end - updatePlaylist's songIdToAdd, after every row Navidrome has, hidden ones included, so
    nothing already there moves. Read first, as it is at the tap: some of the songs in it already, and `ask` (the
    default) writes nothing and says how many (`done: false`); `skip` adds only the others, `add` every one.
    """
    async with _playlist_lock(playlist_id):
        client = client_for(request)
        asker = asked_as(client)
        found = await _read_playlist(client, playlist_id)
        _writable(found, asker)
        present = [str(song.get("id")) for song in playlist_rules.songs_of(found)]
        asked = list(adding.song_ids)
        to_add, already = playlist_rules.split_duplicates(present, asked, adding.duplicates)
        if adding.duplicates == "ask" and already > 0:
            return {"done": False, "already": already, "asked": len(asked)}
        if not to_add:
            return {"done": True, "added": 0, "already": already}
        await _write(client, "updatePlaylist", {"playlistId": playlist_id, "songIdToAdd": to_add})
        return {"done": True, "added": len(to_add), "already": already}


@router.post("/playlists/{playlist_id}/edit")
async def edit_playlist(playlist_id: PlaylistIdPath, edit: PlaylistEdit, request: Request):
    """
    Edit's Done: the songs removed and reordered, and the name, description and sharing - only what changed.

    The songs are written as Navidrome's REPLACE (createPlaylist with the playlist's id and every song in the new
    order), never by `songIndexToRemove`: Navidrome numbers a playlist's rows counting the ones whose file is missing,
    which getPlaylist doesn't list, so removing by the place the page sees removes the wrong song once one is hidden.
    The replace is exact; it drops the hidden rows, which the page says before Done. Emptying it is a replace with
    one song (createPlaylist with no songId leaves the songs as they are), then that one removed.

    `base` - the songs as drawn when Edit began - must be the songs as they are now, or nothing is written (409:
    changed in another app meanwhile) - or, after a Done that failed (`tried`), where that one may have left them: the
    songs it sent, or, emptying, the one song its first step leaves (any one of base's: the list that emptying began
    from may itself have been left by a Done that failed before it). The new list must only remove and reorder the
    songs as they are now (422). Everything written and only the read after it failing is a 502 saying it was saved.
    """
    async with _playlist_lock(playlist_id):
        client = client_for(request)
        asker = asked_as(client)
        found, _ = await _read_with_counter(client, playlist_id)
        _writable(found, asker)
        current = [str(song.get("id")) for song in playlist_rules.songs_of(found)]
        if len(current) > playlist_rules.PLAYLIST_SONGS_MAX:
            raise HTTPException(status_code=409, detail=playlist_rules.TOO_LONG)
        base, wanted = list(edit.base), list(edit.song_ids)
        #? (review) a Done that failed may have written its songs first: a retry finds them there, not base - which is
        #? no change made in another app, and answering CHANGED would say the user's own save wasn't saved
        left = [base]
        if edit.tried is not None:
            left.append(list(edit.tried))
        #? emptying, after a Done that failed: its first step leaves one song of the list IT began from - which, every
        #? list here being base with songs removed and reordered, is one of base's - so any one of base's is where an
        #? emptying may have stopped, however many Dones failed before (review: base[:1] alone made a third Done a 409)
        stopped_emptying = edit.tried == [] and len(current) == 1 and current[0] in base
        if current not in left and not stopped_emptying:
            raise HTTPException(status_code=409, detail=playlist_rules.CHANGED)
        if not playlist_rules.is_rearrangement(current, wanted):
            raise HTTPException(status_code=422, detail=playlist_rules.ONLY_REARRANGES)

        songs_written = False
        if wanted != current:
            if wanted:
                await _write(client, "createPlaylist", {"playlistId": playlist_id, "songId": wanted})
            else:
                #? current isn't empty here (an empty list and an empty playlist are equal): replaced by its first song -
                #? every row deleted, hidden and orphaned ones too - then that one removed
                await _write(client, "createPlaylist", {"playlistId": playlist_id, "songId": [current[0]]})
                await _write(client, "updatePlaylist", {"playlistId": playlist_id, "songIndexToRemove": 0})
            songs_written = True

        said = playlist_rules.summary(found, asker)
        changes = {}
        if edit.name is not None and edit.name != said["name"]:
            changes["name"] = edit.name
        if edit.comment is not None and edit.comment != said["comment"]:
            changes["comment"] = edit.comment
        if edit.public is not None and edit.public != said["public"]:
            changes["public"] = "true" if edit.public else "false"
        if changes:
            try:
                await client.call("updatePlaylist", {"playlistId": playlist_id, **changes}, form=True)
            except NavidromeError as e:
                if songs_written and not (isinstance(e, SignedOut) or e.status == 401):
                    raise Explained(502, playlist_rules.PART_SAVED, str(e))
                raise _playlist_fail(e)

        try:
            found, counter = await _read_with_counter(client, playlist_id)
        except HTTPException as e:
            #? (review) written, and only the read after failing: said so - never a bare 502 the page takes for nothing saved
            if (songs_written or changes) and e.status_code != 404:
                raise Explained(502, playlist_rules.SAVED_UNREAD, str(e.detail))
            raise
        return _answer(found, counter, asker)


@router.post("/playlists/{playlist_id}/delete")
async def delete_playlist(playlist_id: PlaylistIdPath, request: Request):
    """
    The asker's playlist deleted - deletePlaylist, after it is read and found theirs. One Navidrome made from a file
    is refused (FROM_FILE): it would come back at Navidrome's next scan of that folder, and the page offers no Delete
    for it. There is no undo - Navidrome has none; the page's confirmation is the net.
    """
    async with _playlist_lock(playlist_id):
        client = client_for(request)
        found = await _read_playlist(client, playlist_id)
        _writable(found, asked_as(client))
        await _write(client, "deletePlaylist", {"id": playlist_id})
        return {"deleted": True}


# ---------------------------------------------------------------- a playlist's picture (3.0.1)
#
# A picture of your own on a playlist of yours, kept IN NAVIDROME (so every app that shows playlists shows it), set
# through its native API with the key deadwax keeps for each signed-in person (src/native_key.py) - Subsonic has no
# upload. Three routes, their order every playlist write's: the body judged, then - under the playlist's lock - the
# playlist read AS THE ASKER and found theirs to change (_writable, the same refusals in the same words), and only
# then the one native call. Nothing the app sends becomes a path, a method or a file name: the id is the checked path
# parameter, the type what the first bytes say. notes/playlists.md "A playlist's picture".

#? deadwax's cap, counted as the picture arrives: Navidrome's default bound (MaxImageUploadSize, "10MB" = 10,000,000
#? bytes since 0.61.2; 10 MiB at 0.61.0) is on the WHOLE form it is sent in, so the picture gets that less the form's
#? own lines (some 200 bytes - tests/test_playlist_pictures.py holds httpx's to the room)
PICTURE_MAX_BYTES = 10_000_000 - 1024
PICTURE_TOO_LARGE = "That picture is too large - a playlist's picture has to be under 10 MB."
PICTURE_EMPTY = "No picture arrived - send the picture as the request's body."
PICTURE_NOT_ONE = "That isn't a JPEG, a PNG, a WebP or a GIF, the four kinds of picture a playlist takes."
PICTURE_LOGINS_OFF = ("Logins are off, so there is no Navidrome account of your own to change a playlist's picture "
                      "as - set it in Navidrome.")
PICTURE_BREAK_GLASS = ("The break-glass sign-in has no Navidrome account, so it can't change a playlist's picture - "
                       "set it in Navidrome.")
#? the mark the apps act on - `kind: needs_password`: ask for the password once, POST it to /deadwax/me/navidrome_key,
#? send the picture again
PICTURE_NEEDS_PASSWORD = "Type your password once more, and deadwax can change this playlist's picture."
PICTURE_UPLOAD_OFF = "Navidrome is set to let only its admins change pictures."
PICTURE_UPLOAD_OFF_WHY = "EnableArtworkUpload is off in Navidrome - turn it on to let everyone set a playlist's picture."
PICTURE_TOO_OLD = "This Navidrome is too old to keep a playlist's picture."
PICTURE_TOO_OLD_WHY = "Navidrome has no address for a playlist's picture - it needs Navidrome 0.61 or later."
PICTURE_TOO_LARGE_THERE = "Navidrome says that picture is too large for it."
PICTURE_TOO_LARGE_WHY = ("Navidrome's MaxImageUploadSize is set under 10 MB, or a proxy in front of Navidrome takes "
                         "less.")
PICTURE_UNREADABLE = "Navidrome couldn't read that picture - it may be damaged. Try another, or save it again as a JPEG."
PICTURE_UNREACHABLE = "Navidrome isn't answering, so the picture can't be changed right now - nothing changed."
PICTURE_TIMED_OUT = ("Navidrome didn't answer in time, so deadwax can't tell whether the picture changed - look at "
                     "the playlist, and try again if it didn't.")
PICTURE_UNKNOWN = "Navidrome answered in a way deadwax doesn't know, so it can't tell whether the picture changed."


def _own_account(request: Request) -> str:
    """Who the asker is in Navidrome, as themselves - or 409 in words: logins off and the break-glass sign-in have
    no Navidrome account of their own to do it as (nothing is read or sent)."""
    if not Config.logins_on():
        raise Refused(409, PICTURE_LOGINS_OFF, "off")
    login = getattr(request.state, auth.LOGIN_STATE, None)
    if not isinstance(login, auth.PlayerLogin):
        raise Refused(409, PICTURE_BREAK_GLASS, "break_glass")
    return login.user


def _picture_fail(error: Exception) -> Exception:
    """What stopped a picture call, as this route's refusal - each its own status, and never Navidrome's words."""
    if isinstance(error, native_key.NeedsPassword):
        return Refused(409, PICTURE_NEEDS_PASSWORD, "needs_password")
    if isinstance(error, native_key.NoDatabase):
        return auth.no_database()
    kind = getattr(error, "kind", None)
    if kind == "upload_off":
        return Explained(403, PICTURE_UPLOAD_OFF, PICTURE_UPLOAD_OFF_WHY)
    if kind == "not_owner":
        return HTTPException(status_code=403, detail=playlist_rules.NOT_THE_OWNER)
    if kind == "not_found":
        return HTTPException(status_code=404, detail=playlist_rules.GONE)
    if kind == "no_images":
        return Explained(501, PICTURE_TOO_OLD, PICTURE_TOO_OLD_WHY)
    if kind == "too_large":
        return Explained(413, PICTURE_TOO_LARGE_THERE, PICTURE_TOO_LARGE_WHY)
    if kind == "not_image":
        return HTTPException(status_code=415, detail=PICTURE_UNREADABLE)
    if kind == "unreachable":
        return HTTPException(status_code=503, detail=PICTURE_UNREACHABLE)
    if kind == "timed_out":
        #? sent, and then no answer: it may have landed - never "nothing changed"
        return HTTPException(status_code=504, detail=PICTURE_TIMED_OUT)
    return Explained(502, PICTURE_UNKNOWN, str(error))


async def _change_picture(request: Request, playlist_id: str, change, has: bool) -> dict:
    """One change to a playlist's picture, as every playlist write goes: under its lock, read as the asker and found
    theirs to change, then `change(store, user)` - the one native call. Answers the playlist as it now reads, with
    `has_picture` and `picture_rev`: Navidrome's cover id for it may not have changed yet (0.64 and later name it by
    a hash made behind the answer; 0.61-0.63 by the second), so `picture_rev`, new with every change, is what an app
    keys the picture it shows on."""
    user = _own_account(request)
    store = request.app.state.store
    async with _playlist_lock(playlist_id):
        client = client_for(request)
        asker = asked_as(client)
        _writable(await _read_playlist(client, playlist_id), asker)
        try:
            await change(store, user)
        except (native_key.NeedsPassword, native_key.NoDatabase, native_key.NativeError) as e:
            raise _picture_fail(e) from None
        try:
            found, counter = await _read_with_counter(client, playlist_id)
        except HTTPException as e:
            if e.status_code == 404 or isinstance(e, Explained):
                raise
            raise Explained(502, playlist_rules.SAVED_UNREAD, str(e.detail))
        return {**_answer(found, counter, asker), "has_picture": has, "picture_rev": secrets.token_hex(8)}


@router.post("/playlists/{playlist_id}/picture")
async def set_playlist_picture(playlist_id: PlaylistIdPath, request: Request):
    """
    A picture of your own on a playlist of yours. The request's BODY is the picture, as it is - a JPEG, a PNG, a WebP
    or a GIF by its first bytes (never by a Content-Type or a name sent with it), under PICTURE_MAX_BYTES counted as
    it arrives - passed to Navidrome byte for byte. Judged before the playlist's lock is taken, so a slow phone holds
    nobody's.
    """
    _own_account(request)
    data = await read_picture(request, PICTURE_MAX_BYTES, PICTURE_TOO_LARGE)
    if not data:
        raise HTTPException(status_code=400, detail=PICTURE_EMPTY)
    mime = picture_type(data)
    if mime is None:
        raise HTTPException(status_code=415, detail=PICTURE_NOT_ONE)
    return await _change_picture(
        request, playlist_id, lambda store, user: native_key.set_picture(store, user, playlist_id, data, mime), True)


@router.post("/playlists/{playlist_id}/picture/remove")
async def remove_playlist_picture(playlist_id: PlaylistIdPath, request: Request):
    """The playlist's own picture taken away - it shows its albums' covers again. One with none is no error."""
    return await _change_picture(
        request, playlist_id, lambda store, user: native_key.remove_picture(store, user, playlist_id), False)


@router.get("/playlists/{playlist_id}/picture")
async def playlist_picture(playlist_id: PlaylistIdPath, request: Request):
    """
    Whether a playlist of yours has a picture of its own: {"has_picture": true | false | null} - asked as the app's
    Edit opens, since nothing Subsonic answers says. null when deadwax can't tell, and (3.0.3) `unknown` beside it
    says which way: "needs_password" (no key kept for you - the app asks for your password BEFORE it sends a
    picture, not after), "too_old" (Navidrome's record of the playlist names no picture: older than 0.61) or
    "no_answer" (Navidrome didn't answer that one question). Nothing but a null carries it.
    """
    user = _own_account(request)
    client = client_for(request)
    _writable(await _read_playlist(client, playlist_id), asked_as(client))
    unknown = None
    try:
        has = await native_key.has_picture(request.app.state.store, user, playlist_id)
        if has is None:
            unknown = "too_old"
    except native_key.NeedsPassword:
        has, unknown = None, "needs_password"
    except native_key.NoDatabase as e:
        raise _picture_fail(e) from None
    except native_key.NativeError as e:
        if e.kind == "not_found":
            raise HTTPException(status_code=404, detail=playlist_rules.GONE) from None
        logger.info(f"could not ask Navidrome whether a playlist has a picture of its own ({e.kind})")
        has, unknown = None, "no_answer"
    answer = {"has_picture": has} if unknown is None else {"has_picture": has, "unknown": unknown}
    return JSONResponse(answer, headers={"Cache-Control": "no-store"})


# ---------------------------------------------------------------- resume what was playing (2.0.0-player.64)
#
# Navidrome's play queue, AS THE ASKER (client_for), and deadwax's record of it beside it (store.py play_queue): three
# routes, two Subsonic calls - getPlayQueueByIndex and savePlayQueueByIndex (never savePlayQueue, which finds the song
# playing by the FIRST copy of its id: deadwax's queue holds a song more than once by design) - their parameters
# built from declared, bounded fields: the ids, the index and the position, nothing else the page sends. Every answer
# `Cache-Control: no-store`. The break-glass admin keeps no queue: it has no Navidrome account of its own (it plays as
# the shared one, which may be a person's), so it is asked nothing and nothing is written. src/play_queue.py and
# notes/app.md "Resume what was playing" have the rest.

class QueueSave(BaseModel):
    """POST /queue: a full save - the ids in order (duplicates kept), the song playing's index, how far into it, the
    device and its label, and the page's account of Up Next (`snapshot`, opaque to deadwax but checked to be one)."""

    model_config = ConfigDict(extra="forbid")
    ids: list[SongId] = Field(..., min_length=1, max_length=queue_rules.RESUME_MAX)
    index: int = Field(..., ge=0)
    position: float = Field(..., ge=0, le=queue_rules.POSITION_MAX, allow_inf_nan=False)
    device: str = Field(..., pattern=queue_rules.DEVICE_PATTERN)
    label: str = Field(..., pattern=queue_rules.LABEL_PATTERN)
    snapshot: str | None = Field(None, max_length=queue_rules.SNAPSHOT_MAX)

    @field_validator("snapshot")
    @classmethod
    def _snapshot(cls, value: str | None) -> str | None:
        problem = queue_rules.snapshot_problem(value)
        if problem:
            raise ValueError(problem)
        return value

    @model_validator(mode="after")
    def _index_inside(self):
        if self.index >= len(self.ids):
            raise ValueError("The song playing isn't in the queue sent")
        return self


class QueueAt(BaseModel):
    """POST /queue/at: a position save - which song of the last full save's ids (`ids_rev` names that save) and how
    far into it, from which device."""

    model_config = ConfigDict(extra="forbid")
    ids_rev: int = Field(..., ge=1)
    index: int = Field(..., ge=0)
    position: float = Field(..., ge=0, le=queue_rules.POSITION_MAX, allow_inf_nan=False)
    device: str = Field(..., pattern=queue_rules.DEVICE_PATTERN)
    label: str = Field(..., pattern=queue_rules.LABEL_PATTERN)


#? a user -> (the event loop, its lock): one save at a time per user, so a beacon and a full save can't interleave their
#? Navidrome write and their record's, and GET /queue reads only between saves - made afresh for another loop, as
#? navidrome_endpoint._gate makes its locks
_queue_locks: "OrderedDict[str, tuple[asyncio.AbstractEventLoop, asyncio.Lock]]" = OrderedDict()
QUEUE_LOCKS_KEPT = 1000
#? a failed Navidrome write is said once per user in this long - not once for every 30 s save
QUEUE_WARN_SECONDS = 600
_queue_warned: dict[str, float] = {}


def forget_queue_locks() -> None:
    """Every lock and warning forgotten (the tests)."""
    _queue_locks.clear()
    _queue_warned.clear()


def _queue_lock(user: str) -> asyncio.Lock:
    loop = asyncio.get_running_loop()
    held = _queue_locks.get(user)
    if held is None or held[0] is not loop:
        held = (loop, asyncio.Lock())
        _queue_locks[user] = held
    _queue_locks.move_to_end(user)
    while len(_queue_locks) > QUEUE_LOCKS_KEPT:
        _queue_locks.popitem(last=False)
    return held[1]


def _warn_queue(user: str, error: NavidromeError) -> None:
    """The server's log only (never the page's): Navidrome didn't take a save - once per user per QUEUE_WARN_SECONDS."""
    if isinstance(error, SignedOut) or error.status == 401:
        return
    now = time.monotonic()
    if now - _queue_warned.get(user, -QUEUE_WARN_SECONDS) < QUEUE_WARN_SECONDS:
        return
    _queue_warned[user] = now
    logger.warning(f"Navidrome didn't keep {user}'s play queue ({error}) - the player tries again as it plays")


def _keeps_no_queue(request: Request) -> bool:
    """The break-glass admin: logins on, and asking as the shared account - it has no Navidrome account of its own."""
    return Config.logins_on() and asks_as_shared(client_for(request))


def _no_store(body: dict) -> JSONResponse:
    return JSONResponse(body, headers={"Cache-Control": "no-store"})


def _queue_store(request: Request):
    store = getattr(request.app.state, "store", None)
    return store if store is not None and getattr(store, "available", False) else None


@router.get("/queue")
async def queue(request: Request, user: str = Depends(current_user)):
    """
    What was playing, to put back paused (2.0.0-player.64): Navidrome's play queue as the asker
    (getPlayQueueByIndex) - its songs (SHUFFLE_FIELDS), the index it says, the position in seconds, who saved it
    (`changed_by`) - with logins off `shared` (one queue for everyone), and deadwax's record as `kept` only when
    deadwax saved last. The break-glass admin: an empty queue, Navidrome asked nothing. Read under the person's save
    lock: a reload's ask waits for the save its page sent as it went away, and never reads between a save's two
    writes - Navidrome's new queue beside the old record would come back a plain list.
    """
    shared = not Config.logins_on()
    if _keeps_no_queue(request):
        return _no_store({"tracks": [], "index": None, "position": 0, "changed_by": "", "shared": shared, "kept": None})
    store = _queue_store(request)
    record = None
    async with _queue_lock(user):
        try:
            body = await client_for(request).call("getPlayQueueByIndex")
        except NavidromeError as e:
            raise _fail(e)
        if store is not None:
            try:
                record = await asyncio.to_thread(store.play_queue, user)
            except Exception as e:
                #? the record is the extra: without it the queue still comes back, as a plain list
                logger.error(f"couldn't read {user}'s play queue from the database ({e})")
    held = body.get("playQueueByIndex") if isinstance(body.get("playQueueByIndex"), dict) else {}
    return _no_store(queue_rules.answer(held, record, shared, SHUFFLE_FIELDS, CLIENT_NAME))


@router.post("/queue")
async def save_queue(saving: QueueSave, request: Request, user: str = Depends(current_user)):
    """
    A full save: savePlayQueueByIndex AS THE ASKER (as a form: the ids in order, `currentIndex`, the position in ms),
    then - only once Navidrome took it - deadwax's record (rev one more, ids_rev = rev). A Navidrome failure leaves the
    record as it was. -> {rev, ids_rev}; the break-glass admin {rev: null, ids_rev: null}, nothing asked or written.
    """
    if _keeps_no_queue(request):
        return _no_store({"rev": None, "ids_rev": None})
    store = _queue_store(request)
    if store is None:
        raise HTTPException(status_code=503, detail=queue_rules.NO_RECORD)
    async with _queue_lock(user):
        try:
            await client_for(request).call(
                "savePlayQueueByIndex", queue_rules.save_params(saving.ids, saving.index, saving.position), form=True)
        except NavidromeError as e:
            _warn_queue(user, e)
            raise _fail(e)
        try:
            rev, ids_rev = await asyncio.to_thread(store.put_play_queue, user, saving.ids, saving.index, saving.position,
                                                   saving.snapshot, saving.device, saving.label)
        except Exception as e:
            logger.error(f"couldn't keep {user}'s play queue in the database ({e})")
            raise HTTPException(status_code=503, detail=queue_rules.NO_RECORD)
        #? (3.0.30) their other devices, open and paused, are told to ask again - see routes/queue_changes.py
        queue_changes.publish(user, rev, saving.device)
    return _no_store({"rev": rev, "ids_rev": ids_rev})


@router.post("/queue/at")
async def save_queue_at(at: QueueAt, request: Request, user: str = Depends(current_user)):
    """
    A position save: the song and the second, against the ids of the full save `ids_rev` names - no record, or ids
    another device or app replaced since, is a 409 (the page then saves in full); an index past those ids a 422. Then
    savePlayQueueByIndex with the record's ids, and the record moved. -> {rev, ids_rev}; the break-glass admin
    {rev: null, ids_rev: null}.
    """
    if _keeps_no_queue(request):
        return _no_store({"rev": None, "ids_rev": None})
    store = _queue_store(request)
    if store is None:
        raise HTTPException(status_code=503, detail=queue_rules.NO_RECORD)
    async with _queue_lock(user):
        try:
            record = await asyncio.to_thread(store.play_queue, user)
        except Exception as e:
            logger.error(f"couldn't read {user}'s play queue from the database ({e})")
            raise HTTPException(status_code=503, detail=queue_rules.NO_RECORD)
        if record is None or record["ids_rev"] != at.ids_rev:
            raise HTTPException(status_code=409, detail=queue_rules.QUEUE_CHANGED)
        if at.index >= len(record["ids"]):
            raise HTTPException(status_code=422, detail=queue_rules.NOT_IN_QUEUE)
        try:
            await client_for(request).call(
                "savePlayQueueByIndex", queue_rules.save_params(record["ids"], at.index, at.position), form=True)
        except NavidromeError as e:
            _warn_queue(user, e)
            raise _fail(e)
        try:
            moved = await asyncio.to_thread(store.move_play_queue, user, at.ids_rev, at.index, at.position, at.device,
                                            at.label)
        except Exception as e:
            logger.error(f"couldn't keep {user}'s play queue in the database ({e})")
            raise HTTPException(status_code=503, detail=queue_rules.NO_RECORD)
    if moved is None:
        raise HTTPException(status_code=409, detail=queue_rules.QUEUE_CHANGED)
    rev, ids_rev = moved
    queue_changes.publish(user, rev, at.device)
    return _no_store({"rev": rev, "ids_rev": ids_rev})
