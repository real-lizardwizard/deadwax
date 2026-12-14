"""
Reading what's already on disk.

The library view answers a different question from the search view: not "what exists" but
"what do I have, and which version of it". That second half is the whole point - the reason
for leaving Lidarr was that a chosen edition couldn't survive the round trip, and a library
that can't show you the deluxe next to the standard has the same blind spot.

Two rules shape everything here:

  Identity comes from tags, not folder names. Two folders are the same edition when they
  share a musicbrainz_albumid, however they happen to be named, so renaming a folder by hand
  doesn't split an album in two.

  A folder we can't identify is its own album, not a match. Libraries that predate deadwax
  have no MBIDs at all, and guessing that two untagged folders are "really" the same release
  would merge things the user deliberately keeps apart.

Scanning is per-directory and cached on the folder's mtime, because reading tags is the
expensive part and most of a library doesn't change between two visits to the page.
"""

import os
import re
import threading
import time
from contextlib import contextmanager
from pathlib import Path

from src import audio_check, index_keep
from src.logger import logger
from src.artists import ARTIST_ART_STEMS
from src.matching import AUDIO_EXTENSIONS, file_extension
from src.organizer import is_within
from src.lyrics import has_lyrics_file, lyrics_filename
from src.tagkeys import easy_file

#? The shape of what read_album_dir() returns, as a number. BUMP IT whenever that dict gains,
#? loses or changes a field. The cache below is persisted to SQLite and outlives the process,
#? so an entry written by an older version would otherwise be served forever - the folder's
#? mtime hasn't moved, so nothing would ever re-read it - and the new field would simply be
#? missing from every album nobody has touched since the upgrade.
#?   1  the original shape
#?   2  tracks carry `disc`, albums carry `disc_count`
#?   3  albums carry `lyrics_count`
#?   4  albums carry `disc_art`
#?   5  albums carry `release_group_mbid`
#?   6  albums carry `discs`, the disc numbers their files are tagged with
#?   7  albums carry `albumartist_mbids` - WHO the album is by, as MusicBrainz ids
#?   8  tracks carry `disc_title`, albums `disc_titles` - each disc's own title
#?   9  albums carry `changed_at` - the folder's mtime or its ctime, the later - and, once deadwax
#?      has written the folder, `written_at` (2.0.0-player.46, "Not in Navidrome")
#?  10  FLAC tracks carry `audio_key` - what the song's audio check is kept under (3.0.8, src/audio_check.py)
SCAN_FORMAT = 10

#? path -> (mtime, album dict). Reading tags costs milliseconds per file and a real library
#? is thousands of files, so a rescan re-reads only the folders that actually changed. The
#? walk itself is cheap; opening files is not.
#?
#? The dicts in here are never handed out directly - every scan returns shallow copies. The
#? response is decorated in place further down the line (_mark_multi_edition, attach_issues),
#? and decorating the cached dict itself is how an album used to go on calling itself
#? "Standard" after its only sibling was deleted.
_album_cache: dict[str, tuple[float, dict]] = {}

#? Cache keys changed since the route last persisted them: read fresh, or dropped. Kept here
#? rather than diffed by the caller because only the scan knows which folders it actually
#? re-read - comparing two whole caches would cost more than the save it decides on.
_dirty: set[str] = set()
_removed: set[str] = set()

#? Whether something has changed the library since the last full walk, so the cache can no
#? longer answer for it on its own: a folder forgotten after a retag, art fetch or delete, or an
#? album the poller just filed. Starts True - the disk may have changed while the container was
#? down. `/library/owned` reads it to decide between the saved scan and a real one; the library
#? tab doesn't need it, because it always scans for real underneath its snapshot.
_behind = True


#? When deadwax last wrote each folder (2.0.0-player.46), by cache key - every writer goes through
#? forget_cached_album() once its files are written. What tells "Not in Navidrome" that Navidrome may
#? not have scanned a folder since deadwax changed it: a retag leaves the folder's own mtime and ctime
#? where they were, so `changed_at` can't say so (src/navidrome_listing.py). The next scan to read the
#? folder stamps it onto the album as `written_at` (_walk), so it is SAVED with the scan cache and
#? comes back with it after a restart (seed_cache) - whether a folder is flagged must not hang on
#? whether deadwax restarted in between.
_written_at: dict[str, float] = {}


def note_library_changed() -> None:
    """Say the library changed behind the cache's back - the poller calls this as it files."""
    global _behind
    _behind = True
    #? (2.1.49) and Navidrome's album list is about to: nothing of it is kept until it has had time to scan
    index_keep.unsettle()


def written_at(directory: str) -> float | None:
    """When deadwax last wrote this folder (its cache key - an absolute path), None if it hasn't."""
    return _written_at.get(directory)


def library_is_behind() -> bool:
    return _behind

#? The scan cache's GENERATION (2.1.47): a number that moves every time _album_cache's contents do - a
#? folder read afresh or dropped by a walk, forgotten by a writer, seeded from the saved scan, the whole
#? cache cleared. A scan and a snapshot each say which generation their albums are (`generation` on the
#? result, None when they can't be sure - see _walk and snapshot_library), so the route can keep the
#? answer it encoded for as long as the albums are the very same, and answer an unchanged library
#? without encoding it again (routes/library.py _library_response). Never a clock: a retag moves it
#? at once (forget_cached_album), and nothing else does.
#?
#? Moved BEFORE a change and again AFTER it (2.1.53, the review: moved only after, a reader that copied
#? the cache between the write and the move held the new contents under the old number, and was answered
#? from before the change), with a count of the changes under way beside it. While one is under way the
#? cache is of NO generation - generation() says None - so a reader can stamp what it copied only when
#? no change was under way as it began and the number is the same when it has finished: a change that
#? began meanwhile moved the number first, and one already begun was counted. Under a lock of its own
#? (`+= 1` is a read and a write, and a writer's thread and the scan's can both be here).
_generation = 0
_changes_under_way = 0
_generation_lock = threading.Lock()


@contextmanager
def _changing():
    """Around every change to _album_cache's contents: the generation moved before it and after it."""
    global _generation, _changes_under_way
    with _generation_lock:
        _generation += 1
        _changes_under_way += 1
    try:
        yield
    finally:
        with _generation_lock:
            _generation += 1
            _changes_under_way -= 1


def generation() -> int | None:
    """The scan cache's generation - None while a change to it is under way, when it is of none. See
    _generation."""
    with _generation_lock:
        return None if _changes_under_way else _generation


#? Serialises scans. Two at once would both re-read every changed folder, and the tidy-up
#? loop at the end of one iterates the cache while the other mutates it. Snapshots do NOT take
#? it: they exist to answer while a slow scan is running, and dict.copy() is atomic.
_scan_lock = threading.Lock()

#? Conventional cover filenames, in preference order. These are what the organizer carries
#? across as companion files and what every other music tool writes.
COVER_BASENAMES = ("cover", "folder", "front", "album", "albumart", "albumartsmall", "thumb")

IMAGE_EXTENSIONS = {"jpg", "jpeg", "png", "webp", "gif", "bmp"}

#? Filenames that say outright "this is not the front cover". Anchored and optionally
#? numbered ("disc", "disc2", "cd 1"), NOT substring-matched - "Discovery.jpg" is a real
#? cover and a substring check would throw it away.
#? Deliberately NOT including "scan": a lone "scan001.jpg" is usually the front, because
#? that's the sheet people scan first. Everything listed here names a specific part of the
#? packaging that is definitively not the front.
NON_COVER_PATTERN = re.compile(
    r"(disc|disk|cd|dvd|vinyl|back|rear|inlay|booklet|matrix|label|media|tray|obi|insert|"
    r"inside|sleeve\s*back)[\s._-]*\d*"
)

MIME_BY_EXTENSION = {
    "jpg": "image/jpeg", "jpeg": "image/jpeg", "png": "image/png",
    "webp": "image/webp", "gif": "image/gif", "bmp": "image/bmp",
}


def _looks_like_a_non_cover(stem: str) -> bool:
    """
    True for images that are demonstrably NOT the front cover.

    Matched as whole names rather than substrings, optionally numbered, so "disc2.jpg" is
    caught while "Discovery.jpg" and "Cdiscover.png" are left alone - a substring check here
    would reject real covers.
    """
    return bool(NON_COVER_PATTERN.fullmatch(stem.strip().lower()))


def find_cover_file(entries: list[Path]) -> Path | None:
    """
    A cover image sitting beside the tracks.

    Preferred over embedded art because it's free to serve - no audio file to open and no
    picture block to decode - and because it's what the organizer already copies across when
    it files a download.
    """
    images = [e for e in entries if file_extension(e.name) in IMAGE_EXTENSIONS]
    if not images:
        return None

    for wanted in COVER_BASENAMES:
        for image in images:
            if image.stem.lower() == wanted:
                return image

    #? No conventionally-named file. A folder holding exactly one image is almost certainly
    #? holding its cover - unless that image is plainly a disc or a back scan, which is how
    #? albums ended up illustrated with a picture of a CD.
    if len(images) == 1 and not _looks_like_a_non_cover(images[0].stem):
        return images[0]

    return None


#? Embedded pictures carry a type, and a file very often holds several. Rips from EAC and
#? dBpoweramp routinely embed the front cover AND a scan of the disc, in no guaranteed order,
#? so taking whichever came first showed people a picture of a CD instead of their album.
#? Lower is better; anything unlisted sits in the middle.
PICTURE_TYPE_PREFERENCE = {
    3: 0,   # COVER_FRONT  - the album art, what we're actually after
    0: 1,   # OTHER        - untyped. Very common, and usually the front in practice.
    5: 3,   # LEAFLET_PAGE
    4: 4,   # COVER_BACK
    6: 5,   # MEDIA        - the label side of the disc. Legible, but not the cover.
    1: 9,   # FILE_ICON    - 32x32 PNGs; never what anyone wants to look at
    2: 9,   # OTHER_FILE_ICON
}
UNRANKED_PICTURE_PREFERENCE = 2


#? What each picture type IS, in the words the track view shows. The numbers are ID3's APIC
#? types, which FLAC and Ogg pictures reuse; MP4 has no types at all.
PICTURE_TYPE_LABELS = {
    0: "Other", 1: "File icon", 2: "Other file icon", 3: "Front cover", 4: "Back cover",
    5: "Leaflet page", 6: "Media (the disc itself)", 7: "Lead artist", 8: "Artist",
    9: "Conductor", 10: "Band", 11: "Composer", 12: "Lyricist", 13: "Recording location",
    14: "During recording", 15: "During performance", 16: "Video capture", 17: "A bright fish",
    18: "Illustration", 19: "Band logo", 20: "Publisher logo",
}


def embedded_pictures(path: Path) -> list[dict]:
    """
    Every picture stored inside one audio file: `{data, mime, type, description}`, in file order.

    Every container does this differently, and mutagen's `easy` interface deliberately exposes
    none of it, so the file is opened again without it. `type` is None for MP4, which has no
    picture types.
    """
    import mutagen

    try:
        audio = mutagen.File(str(path))
    except Exception:
        return []

    if audio is None:
        return []

    found: list[dict] = []

    def add(data, mime, kind, description=""):
        if data:
            found.append({"data": bytes(data), "mime": mime or "image/jpeg",
                          "type": kind, "description": str(description or "")})

    #? FLAC: a list of picture blocks
    for picture in list(getattr(audio, "pictures", None) or []):
        add(picture.data, picture.mime, picture.type, picture.desc)

    tags = getattr(audio, "tags", None)
    if tags is None:
        return found

    #? Ogg Vorbis and Opus: the same FLAC picture block, base64'd into a comment
    try:
        if not found and "metadata_block_picture" in tags:
            import base64
            from mutagen.flac import Picture
            for encoded in tags["metadata_block_picture"]:
                try:
                    picture = Picture(base64.b64decode(encoded))
                    add(picture.data, picture.mime, picture.type, picture.desc)
                except Exception:
                    continue
    except Exception:
        pass

    #? MP3: APIC frames, keyed as APIC:description so an exact lookup misses them - and a file
    #? with both a cover and a disc scan has two of them
    try:
        for key in list(tags.keys()):
            if str(key).startswith("APIC"):
                frame = tags[key]
                add(frame.data, getattr(frame, "mime", None), getattr(frame, "type", 0),
                    getattr(frame, "desc", ""))
    except Exception:
        pass

    #? MP4/M4A: 'covr' atoms, whose format is a flag on the value rather than a mime type
    try:
        for cover in tags.get("covr") or []:
            fmt = getattr(cover, "imageformat", None)
            add(bytes(cover), "image/png" if fmt == 14 else "image/jpeg", None)
    except Exception:
        pass

    return found


def read_embedded_art(path: Path) -> tuple[bytes, str] | None:
    """
    Cover art stored inside the audio file itself.

    Picks by picture TYPE rather than by order - see PICTURE_TYPE_PREFERENCE. A file with no
    types (MP4) gives its first.
    """
    pictures = embedded_pictures(path)
    if not pictures:
        return None

    best = min(pictures, key=lambda p: PICTURE_TYPE_PREFERENCE.get(
        p["type"] if p["type"] is not None else 0, UNRANKED_PICTURE_PREFERENCE))
    return best["data"], best["mime"]


def describe_pictures(path: Path) -> list[dict]:
    """The pictures in a file as the track view lists them - everything but the bytes."""
    return [
        {
            "index": index,
            "type": picture["type"],
            "label": (PICTURE_TYPE_LABELS.get(picture["type"], f"Type {picture['type']}")
                      if picture["type"] is not None else "Cover"),
            "mime": picture["mime"],
            "size": len(picture["data"]),
            "description": picture["description"],
        }
        for index, picture in enumerate(embedded_pictures(path))
    ]


#? Image files a player takes for a DISC's picture rather than the album's: Navidrome's
#? DiscArtPriority default is "disc*.*, cd*.*, cover.*, ...", Kodi and Jellyfin read disc.*.
#? Anchored and optionally numbered, like NON_COVER_PATTERN, so "Discovery.jpg" isn't one.
DISC_ART_PATTERN = re.compile(r"(disc|cd)[\s._-]*\d*")


def find_disc_art(entries: list[Path]) -> list[str]:
    """The disc images in a folder listing, by name - deadwax's own `disc*` and a download's `cd*`."""
    return sorted(
        entry.name for entry in entries
        if file_extension(entry.name) in IMAGE_EXTENSIONS
        and DISC_ART_PATTERN.fullmatch(entry.stem.strip().lower())
    )


def find_artist_art(directory: Path) -> dict:
    """
    Which artist images are already in this folder, as {kind: filename}.

    Matched on the STEM with any image extension, the way every reader of these files works -
    Navidrome's ArtistArtPriority is literally `artist.*`. So a folder holding artist.png is
    already served, and deadwax must not offer to "add" a picture that is plainly there.
    """
    try:
        entries = sorted(p for p in directory.iterdir() if p.is_file())
    except OSError:
        return {}

    by_stem = {stem: kind for kind, stem in ARTIST_ART_STEMS.items()}
    found = {}

    for entry in entries:
        if file_extension(entry.name) not in IMAGE_EXTENSIONS:
            continue
        kind = by_stem.get(entry.stem.lower())
        if kind and kind not in found:
            found[kind] = entry.name

    return found


def load_artist_art(directory: Path, kind: str) -> tuple[bytes, str] | None:
    """One artist image off disk, for the endpoint that serves them."""
    name = find_artist_art(directory).get(kind)
    if not name:
        return None

    #? (2.0.0-player.65, the 2.0.0 release review) the listing's is_file() follows a symlink, so an artist.jpg
    #? that is a link out of the folder would serve whatever it points at: the file itself must resolve inside its
    #? folder, as /disc_art's must
    if not is_within(directory / name, directory):
        logger.warning(f"refused an artist image resolving outside its folder: {directory.name!r} / {name!r}")
        return None

    try:
        mime = MIME_BY_EXTENSION.get(file_extension(name), "image/jpeg")
        return (directory / name).read_bytes(), mime
    except OSError:
        return None


def read_artist_mbid(directory: Path) -> str | None:
    """
    The artist's MusicBrainz id, from the tags of a track in one of their albums.

    Cheaper and far more exact than searching MusicBrainz by name, which cannot tell three
    bands called Nirvana apart. Anything deadwax filed carries the id; a library that predates
    it may not, and then there is nothing here to find and the caller falls back to a search.
    """
    import mutagen

    try:
        entries = sorted(p for p in directory.iterdir() if p.is_file())
    except OSError:
        return None

    for entry in entries:
        if file_extension(entry.name) not in AUDIO_EXTENSIONS:
            continue
        try:
            audio = mutagen.File(str(entry), easy=True)
        except Exception:
            continue
        if audio is None:
            continue
        for key in ("musicbrainz_albumartistid", "musicbrainz_artistid"):
            value = _first(audio, key)
            if value:
                return value.strip()

    return None


def load_album_art(directory: Path) -> tuple[bytes, str] | None:
    """
    The album's cover, from wherever it actually lives. Cheapest source first.

    Used by the art endpoint. Kept separate from the scan so a scan never has to hold image
    bytes for the whole library in memory at once.
    """
    try:
        entries = sorted(p for p in directory.iterdir() if p.is_file())
    except OSError:
        return None

    cover = find_cover_file(entries)
    #? (2.0.0-player.65, the 2.0.0 release review) a cover.jpg that is a symlink out of the album is passed over -
    #? the embedded art then answers - rather than serving whatever it points at, as /disc_art refuses one
    if cover is not None and not is_within(cover, directory):
        logger.warning(f"refused a cover resolving outside its album: {directory.name!r} / {cover.name!r}")
        cover = None
    if cover is not None:
        try:
            mime = MIME_BY_EXTENSION.get(file_extension(cover.name), "image/jpeg")
            return cover.read_bytes(), mime
        except OSError:
            pass

    for entry in entries:
        if file_extension(entry.name) in AUDIO_EXTENSIONS:
            return read_embedded_art(entry)

    return None


def _all(audio, key: str) -> list[str]:
    """Every value of a tag, stripped, empties dropped - [] when absent."""
    try:
        values = audio.get(key) or []
    except Exception:
        return []
    return [text for text in (str(v).strip() for v in values) if text]


def _first(audio, key: str) -> str:
    """mutagen's easy interface returns lists. Take the first value, or ''."""
    try:
        values = audio.get(key) or []
    except Exception:
        return ""
    return str(values[0]).strip() if values else ""


def _track_number(raw: str) -> int | None:
    """Track numbers arrive as '4', '04' or '4/12' depending on who tagged the file."""
    if not raw:
        return None
    head = raw.split("/")[0].strip()
    try:
        return int(head)
    except ValueError:
        return None


def read_track(path: Path) -> dict | None:
    """One audio file's tags, or None if it isn't readable audio."""
    try:
        audio = easy_file(path)
    except Exception as e:
        logger.debug(f"could not read {path.name}: {e}")
        return None

    if audio is None:
        return None

    try:
        length = float(getattr(audio.info, "length", 0) or 0)
    except Exception:
        length = 0.0

    try:
        status = path.stat()
        size, modified_ns = status.st_size, status.st_mtime_ns
    except OSError:
        size = modified_ns = 0

    #? Recorded separately because the fallback below is invisible afterwards: an untitled
    #? file shows its filename stem, which for anything ripped by a normal tool is very close
    #? to what a real title looks like. Without this the interface cannot tell "titled" from
    #? "named after the file it happens to live in".
    tagged_title = _first(audio, "title")

    return {
        "filename": path.name,
        "title": tagged_title or path.stem,
        "has_title_tag": bool(tagged_title),
        "position": _track_number(_first(audio, "tracknumber")),
        #? None for the overwhelming majority of files, which carry no disc tag - and that is
        #? read as disc 1 for ordering rather than as a problem. It matters only for multi-disc
        #? sets, where track numbers restart on every disc and ordering on them alone deals
        #? the two discs out alternately.
        "disc": _track_number(_first(audio, "discnumber")),
        #? the disc's own title (DISCSUBTITLE, v1.1.0) - rolled up per disc in read_album_dir
        "disc_title": _first(audio, "discsubtitle"),
        "length": round(length, 1),
        "size": size,
        "format": file_extension(path.name),
        #? kept per-track because a folder can disagree with itself - a mis-tagged file is
        #? exactly the kind of thing this view should make visible rather than average away
        "artist": _first(audio, "artist"),
        "album": _first(audio, "album"),
        "albumartist": _first(audio, "albumartist"),
        "date": _first(audio, "date"),
        "originaldate": _first(audio, "originaldate"),
        "release_mbid": _first(audio, "musicbrainz_albumid"),
        #? which ALBUM this is, whichever pressing - what the search view marks a whole
        #? release-group card as held by. Easy MP4 has no name for it; see read_album_dir
        "release_group_mbid": _first(audio, "musicbrainz_releasegroupid"),
        #? who the album is BY, as ids - every one of them, a collaboration carries several.
        #? What notices one artist filed under two names (v0.9.14): the names differ, the id
        #? doesn't. Written by deadwax since v0.6.15 and by Picard, absent from older rips.
        "albumartist_mbids": _all(audio, "musicbrainz_albumartistid"),
        #? (3.0.8) what a FLAC's audio check is kept under - the key of its AUDIO, the one its loudness is
        #? kept under (src/audio_check.py file_key) - so the queue knows each song's verdict without opening
        #? a file. From the STREAMINFO mutagen has already parsed: no second open, no read. '' for anything
        #? that isn't a FLAC by both its name and its contents.
        "audio_key": _audio_key(audio, path, size, modified_ns),
    }


def _audio_key(audio, path: Path, size: int, modified_ns: int) -> str:
    """A FLAC track's audio key, '' for any other file - see read_track."""
    if file_extension(path.name) != "flac":
        return ""
    return audio_check.file_key(audio_check.tagged_streaminfo(audio), size, modified_ns) or ""


#? Where Picard writes the release-group id in an MP4 file. mutagen's easy MP4 layer has no
#? name for it, so it is read raw - once per ALBUM, not per track, and only for an m4a album
#? whose easy read found nothing.
MP4_RELEASE_GROUP_ATOM = "----:com.apple.iTunes:MusicBrainz Release Group Id"


def _mp4_release_group(entries: list[Path]) -> str:
    first = next((e for e in entries if file_extension(e.name) in {"m4a", "alac", "aac"}), None)
    if first is None:
        return ""
    try:
        from mutagen.mp4 import MP4
        values = (MP4(str(first)).tags or {}).get(MP4_RELEASE_GROUP_ATOM) or []
        return bytes(values[0]).decode("utf-8", "replace").strip() if values else ""
    except Exception:
        return ""


def track_order(track: dict) -> tuple:
    """
    Running order: disc, then track number, then filename.

    Disc first because a multi-disc set restarts its numbering on every disc - sorting on the
    number alone interleaves them, 1, 1, 2, 2, 3, 3. An untagged disc counts as disc 1, so the
    ordinary single-disc album sorts exactly as it always has. Unnumbered tracks go last
    within their disc rather than first as a 0 would.
    """
    position = track.get("position")
    return (track.get("disc") or 1, position is None, position or 0, track.get("filename") or "")


def _commonest(values: list[str], fallback: str = "") -> str:
    """The most frequent non-empty value. Ties break toward the first seen, which is fine."""
    counts: dict[str, int] = {}
    for value in values:
        if value:
            counts[value] = counts.get(value, 0) + 1
    if not counts:
        return fallback
    return max(counts, key=lambda k: counts[k])


def edition_from_dirname(name: str) -> str:
    """
    Pull the `[...]` suffix back out of a folder the organizer created.

    build_album_dirname() writes the edition there, so for anything deadwax filed this is
    the label the user already sees on disk, and reusing it keeps the UI and the filesystem
    telling the same story. Folders from elsewhere simply have no suffix.

    Public because metadata_health.py needs the folder's *own* edition to work out whether a
    folder still matches its tags - `album["edition"]` is not a substitute, since the scan
    rewrites it to "Standard" further down.
    """
    #? read through the same template that named it (v0.9.17) - under the default this is the
    #? trailing `[...]` it has always been, and under one that moved the edition, that's where
    #? it is looked for instead
    from src.naming import edition_from_folder
    from src.organizer import album_folder_template

    return edition_from_folder(album_folder_template(), name)


def read_album_dir(directory: Path, library_root: Path) -> dict | None:
    """Everything in one folder, treated as a single album. None if it holds no audio."""
    try:
        entries = sorted(p for p in directory.iterdir() if p.is_file())
    except OSError as e:
        logger.warning(f"could not list {directory}: {e}")
        return None

    tracks = []
    for entry in entries:
        if file_extension(entry.name) not in AUDIO_EXTENSIONS:
            continue
        track = read_track(entry)
        if track:
            tracks.append(track)

    if not tracks:
        return None

    tracks.sort(key=track_order)

    #? tracks with a .lrc beside them, from the listing already in hand - no file is opened. Only
    #? sidecars count: lyrics embedded by some other tool aren't seen here, which at worst offers
    #? to fetch a .lrc for an album that has words already, and never the other way round.
    names = {entry.name.lower() for entry in entries}
    lyrics_count = sum(1 for t in tracks if has_lyrics_file(t["filename"], names))

    #? Recorded during the scan so the interface knows whether asking for art is worth a
    #? request at all. The embedded check costs one extra file open per album, which is
    #? cheap beside the per-track opens above and is cached with the rest of the album.
    cover_file = find_cover_file(entries)
    first_audio = next((e for e in entries if file_extension(e.name) in AUDIO_EXTENSIONS), None)

    if cover_file is not None:
        art = "file"
        art_source = cover_file
    else:
        art = "embedded" if first_audio and read_embedded_art(first_audio) else ""
        art_source = first_audio if art else None

    #? When the art last changed, used by the interface to bust its own cache.
    #?
    #? The ART's mtime, deliberately, not the album's. Replacing cover.jpg in place does not
    #? touch the DIRECTORY's mtime - only adding, removing or renaming entries does - so
    #? `modified_at` sits perfectly still through exactly the operation that needs to be
    #? noticed. The file itself is the only thing that always moves.
    try:
        art_mtime = round(art_source.stat().st_mtime) if art_source is not None else 0
    except OSError:
        art_mtime = 0

    #? the album artist is what groups a library; falling back to the track artist keeps
    #? compilations and badly-tagged folders visible instead of dropping them
    artist = (_commonest([t["albumartist"] for t in tracks])
              or _commonest([t["artist"] for t in tracks])
              or directory.parent.name
              or "Unknown Artist")

    album = _commonest([t["album"] for t in tracks]) or directory.name
    date = _commonest([t["date"] for t in tracks])
    original_date = _commonest([t["originaldate"] for t in tracks])
    release_mbid = _commonest([t["release_mbid"] for t in tracks])
    release_group_mbid = (_commonest([t.get("release_group_mbid", "") for t in tracks])
                          or _mp4_release_group(entries))
    #? the commonest SET of ids, kept as a list - a collaboration is several ids at once
    albumartist_mbids = _commonest(["\n".join(t.get("albumartist_mbids") or []) for t in tracks])

    #? Each disc's title, where its files carry one (v1.1.0): what turns "Disc 4" into "Disc 4 ·
    #? Live at Wembley 1974" in the tree and the track table, which draw their disc headings from
    #? the scan and would otherwise have to wait for every file's details. Keyed by the disc as a
    #? STRING: the cache is saved as JSON, which hands number keys back as strings after a restart.
    disc_titles = {}
    for disc in sorted({t["disc"] or 1 for t in tracks}):
        title = _commonest([t.get("disc_title", "") for t in tracks if (t["disc"] or 1) == disc])
        if title:
            disc_titles[str(disc)] = title

    try:
        relative = str(directory.relative_to(library_root))
    except ValueError:
        relative = str(directory)

    return {
        #? identity first, path second. Two folders sharing an MBID are one edition even if
        #? someone renamed one of them; a folder without an MBID can only be itself.
        "key": release_mbid or f"path:{relative}",
        "artist": artist,
        "album": album,
        "year": date[:4] if date else "",
        #? empty for anything not tagged with one, which is most libraries
        "original_year": original_date[:4] if original_date else "",
        "edition": edition_from_dirname(directory.name),
        "release_mbid": release_mbid,
        "release_group_mbid": release_group_mbid,
        #? '' means no art on disk. The interface falls back to the Cover Art Archive when
        #? there's a release MBID, exactly as the search view already does.
        "art": art,
        #? changes whenever the cover does, which is what lets the interface ask for the new
        #? one instead of being handed the cached old one
        "art_mtime": art_mtime,
        "path": relative,
        "track_count": len(tracks),
        #? distinct disc numbers the files are TAGGED with, so 0 for an untagged album rather
        #? than a guessed 1. Above 1 is a multi-disc set, which the viewer splits by disc.
        "disc_count": len({t["disc"] for t in tracks if t["disc"]}),
        #? WHICH discs - what tells "disc 2 of this release, in a folder of its own" from a
        #? second copy of the same release (v0.9.13; see _mark_multi_edition)
        "discs": sorted({t["disc"] for t in tracks if t["disc"]}),
        "disc_titles": disc_titles,
        "albumartist_mbids": albumartist_mbids.split("\n") if albumartist_mbids else [],
        "lyrics_count": lyrics_count,
        #? disc images beside the tracks - what a player shows for a song with a disc number
        "disc_art": find_disc_art(entries),
        "total_size": sum(t["size"] for t in tracks),
        "duration": round(sum(t["length"] for t in tracks), 1),
        "formats": sorted({t["format"] for t in tracks if t["format"]}),
        #? rolled up here rather than left for the caller to count, so it survives in the
        #? per-folder cache alongside everything else the scan worked out
        "untitled_tracks": sum(1 for t in tracks if not t["has_title_tag"]),
        "tracks": tracks,
        "modified_at": directory.stat().st_mtime if directory.exists() else 0,
        #? when the folder ITSELF last changed, for "Not in Navidrome" (2.0.0-player.46): its mtime,
        #? or its ctime when that is later - a folder moved or copied in (mv, cp -a, rsync -a, an
        #? unzip) keeps the mtime it had, but its ctime is when it arrived, and nothing outside the
        #? kernel can set a ctime back
        "changed_at": _changed_at(directory),
        #? surfaced rather than hidden: a folder whose files disagree about the album name is
        #? usually a real tagging problem the user wants to know about
        "mixed_tags": len({t["album"] for t in tracks if t["album"]}) > 1,
    }


def _changed_at(directory: Path) -> float:
    """The later of a folder's mtime and ctime, epoch seconds - 0 when it can't be read."""
    try:
        info = directory.stat()
    except OSError:
        return 0
    return max(info.st_mtime, info.st_ctime)


def clear_scan_cache() -> None:
    """
    Drop the whole scan cache.

    Used when LIBRARY_PATH itself changes. Every entry is keyed on a directory under the OLD
    root and validated against that folder's mtime, so after a root change the cache is not
    merely stale - its keys refer to paths that are no longer part of the library at all.

    Only the in-memory copy. Persisted rows are keyed on their root as well as their path, so
    the old root's rows simply stop being loaded - and come back if the path is changed back.
    """
    with _changing():
        _album_cache.clear()
        _dirty.clear()
        _removed.clear()
        _written_at.clear()


def forget_cached_album(directory: str) -> None:
    """
    Drop a folder from the scan cache so the next scan re-reads it.

    Necessary because the cache keys on the DIRECTORY's mtime, and rewriting a file's tags
    does not change that - only adding, removing or renaming entries does. Measured, not
    assumed. Without this, retagging an album in place is invisible to the scanner and the
    interface keeps showing the old values until someone forces a full rescan, which reads
    exactly like the edit silently failed.

    Recorded as removed, so the persisted copy goes too. Forgetting only the memory would be
    undone by the next restart, which would load the pre-edit tags straight back in from disk
    against a folder mtime that still matches them.
    """
    with _changing():
        _album_cache.pop(directory, None)
        _dirty.discard(directory)
        _removed.add(directory)
        _written_at[directory] = time.time()
    note_library_changed()


def seed_cache(entries: list[tuple[str, float, dict]]) -> int:
    """
    Fill the in-memory cache from persisted entries. Returns how many were taken.

    Never overwrites an entry already in memory: anything there was read in this process and is
    at least as fresh as a row saved by an earlier one. Seeding is not a scan - nothing is
    marked dirty, since these rows are by definition what is already saved.
    """
    #? nothing to take: nothing changes, and the generation stands
    if all(path in _album_cache for path, _, _ in entries):
        return 0
    taken = 0
    with _changing():
        for path, mtime, album in entries:
            if path not in _album_cache:
                _album_cache[path] = (mtime, album)
                taken += 1
                #? when deadwax last wrote it, saved with it - kept for the next read of the folder to stamp
                #? again (a Rescan reads every folder afresh)
                wrote = album.get("written_at")
                if isinstance(wrote, (int, float)) and wrote > _written_at.get(path, 0):
                    _written_at[path] = float(wrote)
    return taken


def cached_album(library_root: str, album_path: str) -> dict | None:
    """
    One album folder as the scan cache last read it - a shallow copy, never the cached dict - or None.

    WITHOUT touching the disk, like snapshot_library, and for one folder: what the id bridge's rows
    carry of the scan (2.0.0-player.44 - an album page's Properties: the folder's size, its original
    year). `album_path` is relative to the root, as the scan reports it; the cache keys on the folder's
    absolute path as os.walk spelled it, which joining onto the root reproduces.
    """
    if not library_root or not album_path:
        return None
    entry = _album_cache.get(str(Path(library_root) / album_path))
    return dict(entry[1]) if entry else None


def drain_cache_changes() -> tuple[list[tuple[str, float, dict]], list[str]]:
    """
    What has changed since the last call: entries to save, and cache keys to delete.

    Called by the route after every scan and every forget, so what is persisted tracks what is
    in memory. Draining without the scan lock is deliberate - `list(a_set)` is atomic under the
    GIL, and a change landing between the copy and the clear is simply picked up next time.
    """
    dirty = list(_dirty)
    _dirty.difference_update(dirty)
    removed = list(_removed)
    _removed.difference_update(removed)

    upserts = []
    for path in dirty:
        entry = _album_cache.get(path)
        if entry is not None:
            upserts.append((path, entry[0], entry[1]))

    return upserts, removed


def _unreadable(library_root: str, problem: str) -> dict:
    return {"albums": [], "artists": [], "library_path": library_root, "problem": problem,
            "scanned_at": time.time(), "album_count": 0, "artist_count": 0,
            "scan_seconds": 0.0, "cached": 0, "stale": False}


def _assemble(albums: list[dict], library_root: str, **extra) -> dict:
    """The response shape shared by a real scan and a snapshot, so the two cannot drift."""
    _mark_multi_edition(albums)
    _mark_artist_under_two_names(albums)
    albums.sort(key=lambda a: (a["artist"].lower(), a["album"].lower(), a["edition"].lower()))

    return {
        "albums": albums,
        "artists": _summarize_artists(albums),
        "library_path": library_root,
        "problem": None,
        "album_count": len(albums),
        "artist_count": len({a["artist"] for a in albums}),
        **extra,
    }


def holds_albums(library_root: str) -> bool:
    """
    Whether the scan cache holds any album under this root - whether snapshot_library() would have a
    library to answer with - said without putting one together (2.1.53: the Needs-a-look count asks
    it before it asks anything else).
    """
    if not library_root:
        return False
    root = str(Path(library_root))
    prefix = root.rstrip(os.sep) + os.sep
    #? copied first, as snapshot_library does: a scan may be changing the dict in another thread
    return any(path == root or path.startswith(prefix) for path in list(_album_cache))


def snapshot_library(library_root: str) -> dict | None:
    """
    The library as the cache last saw it, WITHOUT touching the disk. None if nothing is cached.

    This is what makes opening the library instant. A real scan still walks every folder and
    stats it, which on a network share or a spun-down array is the slow part - and after a
    restart, with the cache loaded back from SQLite, it is the ONLY part. So the interface asks
    for this first, draws it, and then asks for a real scan to catch up underneath it.

    `stale` is True on the result, always: this is a claim about the last time anyone looked,
    and the interface says as much rather than presenting it as the current state of the disk.
    """
    if not library_root:
        return None

    root = str(Path(library_root))
    prefix = root.rstrip(os.sep) + os.sep
    #? copied first: a scan may be running in another thread, and dict.copy() is atomic where
    #? iterating the live dict is not
    before = generation()
    entries = [album for path, (_, album) in _album_cache.copy().items()
               if path == root or path.startswith(prefix)]
    #? which generation these albums are - None when a change was under way as the copy began, or
    #? one began before it ended (a walk reading a folder afresh, a writer forgetting one), so nothing
    #? is kept of an answer that fell between two
    stamp = before if before is not None and generation() == before else None

    if not entries:
        return None

    albums = [dict(album) for album in entries]
    return _assemble(albums, library_root, scanned_at=None, scan_seconds=0.0,
                     cached=len(albums), stale=True, generation=stamp)


def scan_library(library_root: str, force: bool = False) -> dict:
    """
    Walk the library and return every album found, grouped for display.

    Any directory containing audio is an album, which handles both the organizer's
    `Artist/Album (Year) [Edition]` layout and whatever shape an existing library is in
    without needing to know the difference.
    """
    started = time.perf_counter()

    if not library_root:
        return _unreadable("", "LIBRARY_PATH is not set")

    root = Path(library_root)
    if not root.is_dir():
        return _unreadable(
            library_root, f"LIBRARY_PATH does not exist or is not a directory: {library_root}"
        )

    with _scan_lock:
        before = generation()
        albums, reused, moves = _walk(root, force)
        after = generation()
        #? which generation these albums are: the cache as this walk left it - unless something else
        #? moved it meanwhile (a writer forgetting a folder the walk had already passed, or one still
        #? at it as the walk began or ended), when the albums in hand may be of no generation at all,
        #? and say None. `moves` is the walk's own: two for each change it made, one before and one after
        stamp = after if before is not None and after == before + moves else None

    return _assemble(
        albums, library_root,
        scanned_at=time.time(),
        scan_seconds=round(time.perf_counter() - started, 3),
        cached=reused,
        stale=False,
        generation=stamp,
    )


def _walk(root: Path, force: bool) -> tuple[list[dict], int, int]:
    """
    Every album under root, reusing cached folders whose mtime hasn't moved. Hold _scan_lock.

    Returns the albums, how many came from the cache, and how many times THIS walk moved the cache's
    generation - twice per change (_changing: before it and after), as it makes it, so a snapshot
    taken mid-walk never shares a number with one taken later in it.
    """
    moves = 0
    if force:
        #? everything goes, persisted rows included - a forced rescan is the escape hatch for
        #? not trusting the cache, so it must not quietly keep trusting the saved copy of it
        with _changing():
            _removed.update(list(_album_cache))
            _album_cache.clear()
            _dirty.clear()
        moves += 2

    albums = []
    reused = 0
    #? every folder this walk found an album in - the cache keys, as they are
    seen: set[str] = set()

    for current, subdirs, files in os.walk(root):
        subdirs.sort()
        if not any(file_extension(f) in AUDIO_EXTENSIONS for f in files):
            continue

        try:
            mtime = os.stat(current).st_mtime
        except OSError:
            continue

        cached = _album_cache.get(current)
        if cached and cached[0] == mtime:
            albums.append(dict(cached[1]))
            seen.add(current)
            reused += 1
            continue

        album = read_album_dir(Path(current), root)
        if album is None:
            continue
        #? when deadwax last wrote it (forget_cached_album), carried by the album - so it is saved with
        #? the cache, and judged by wherever the album is read from (navidrome_listing.py)
        if current in _written_at:
            album["written_at"] = _written_at[current]

        with _changing():
            _album_cache[current] = (mtime, album)
            _dirty.add(current)
            _removed.discard(current)
        moves += 2
        albums.append(dict(album))
        seen.add(current)

    #? drop cache entries for folders that no longer exist, so a long-running container
    #? doesn't hold a growing map of albums the user deleted months ago - and so a restart
    #? doesn't load them back from the saved copy either. Compared as cache keys, not by
    #? turning each back into a relative path (v0.9.20: that pathlib round trip was half of a
    #? warm scan on a thousand albums).
    for path in [p for p in _album_cache if p not in seen]:
        with _changing():
            _album_cache.pop(path, None)
            _dirty.discard(path)
            _removed.add(path)
        moves += 2

    global _behind
    _behind = False

    return albums, reused, moves


def split_disc_folders(group: list[dict]) -> list[list[dict]]:
    """
    Folders that hold different DISCS of one release, clustered - e.g. `Album (Disc 1)` and
    `Album (Disc 2)`, both tagged with the same release id.

    The same release id alone is not enough: two copies of one release are two folders sharing
    an id too. What makes them parts of one whole is that every folder's discs are tagged and no
    disc turns up in two of them. An untagged folder is never counted - without disc tags nothing
    says which part it is.
    """
    by_release: dict[str, list[dict]] = {}
    for album in group:
        if album.get("release_mbid") and album.get("discs"):
            by_release.setdefault(album["release_mbid"], []).append(album)

    clusters = []
    for members in by_release.values():
        if len(members) < 2:
            continue
        seen: set[int] = set()
        disjoint = True
        for album in members:
            discs = set(album["discs"])
            if discs & seen:
                disjoint = False
                break
            seen |= discs
        if disjoint:
            clusters.append(members)
    return clusters


def _disc_label(discs: list[int]) -> str:
    return f"Disc {discs[0]}" if len(discs) == 1 else f"Discs {', '.join(str(d) for d in discs)}"


def _mark_artist_under_two_names(albums: list[dict]) -> None:
    """
    Flag albums whose ARTIST is also filed under another folder name (v0.9.14).

    An artist who renamed ends up in two folders - `Kanye West/` for the albums filed before
    v0.6.18 or by another tool, `Ye/` for the ones since - and the scan has no way to know which
    name is current: it never talks to MusicBrainz. What it can see is one artist id under two
    folder names, which is the whole of the problem, so every such album carries
    `artist_folders` (all the names) and the metadata queue says so. The artist page, which does
    ask MusicBrainz, is where it is fixed.

    Single-artist albums only: a collaboration's folder is its own (`JAŸ‐Z & Ye/`), and
    comparing it with either artist's would flag every collaboration anyone ever made.
    """
    folders: dict[str, set[str]] = {}
    for album in albums:
        album["artist_folders"] = []
        ids = album.get("albumartist_mbids") or []
        parent = Path(album.get("path") or "").parent.name
        if len(ids) == 1 and parent:
            folders.setdefault(ids[0], set()).add(parent)

    for album in albums:
        ids = album.get("albumartist_mbids") or []
        if len(ids) == 1 and len(folders.get(ids[0], ())) > 1:
            album["artist_folders"] = sorted(folders[ids[0]])


def _mark_multi_edition(albums: list[dict]) -> None:
    """
    Flag albums the user holds more than one version of.

    The headline feature of this view. Grouping is on (artist, album) rather than MBID
    precisely because different editions have *different* MBIDs - that's what makes them
    different editions - so the id that separates them can't also be what gathers them.

    Folders holding different discs of ONE release are not editions (v0.9.13): they are marked
    `split_discs`, given a `disc_label` ("Disc 2") to be shown by, and count once. The metadata
    queue flags them, and applying the release in the editor merges them (retag.plan_retag).
    **`edition` is left alone** - it is what the editor seeds its edition field from, and a
    display label there filed the merge as `Album (Year) [Disc 4]`. Caught in the real editor.
    """
    groups: dict[tuple[str, str], list[dict]] = {}
    for album in albums:
        album["split_discs"] = False
        album["disc_label"] = None
        groups.setdefault((album["artist"].lower(), album["album"].lower()), []).append(album)

    for group in groups.values():
        clusters = split_disc_folders(group)
        for cluster in clusters:
            for album in cluster:
                album["split_discs"] = True
                album["disc_label"] = _disc_label(album["discs"])

        #? a release split over three folders is one edition, not three
        editions = len(group) - sum(len(cluster) - 1 for cluster in clusters)
        for album in group:
            album["edition_count"] = editions
            #? an unlabelled folder sitting beside a labelled one is the standard press, and
            #? saying so beats leaving a blank column next to "Deluxe edition" - but only beside
            #? another EDITION: the other discs of its own release are not one
            if editions > 1 and not album["edition"]:
                album["edition"] = "Standard"


def _summarize_artists(albums: list[dict]) -> list[dict]:
    """Artist-level rollup for the filter column."""
    by_artist: dict[str, dict] = {}

    for album in albums:
        entry = by_artist.setdefault(album["artist"], {
            "artist": album["artist"], "album_count": 0, "track_count": 0, "total_size": 0,
        })
        entry["album_count"] += 1
        entry["track_count"] += album["track_count"]
        entry["total_size"] += album["total_size"]

    return sorted(by_artist.values(), key=lambda a: a["artist"].lower())


def summarize_for_deletion(directory: Path) -> dict:
    """
    Exactly what removing this folder would take with it.

    Read separately from the scan so the confirmation is describing the folder as it is right
    now, not as it was when the library was last scanned - and so it can count the things the
    scan ignores. A folder holding files that aren't audio or artwork is worth saying out
    loud before it goes: it might be a rip log, or it might be the only copy of something.
    """
    audio = 0
    other: list[str] = []
    total = 0

    entries = [entry for entry in sorted(directory.rglob("*")) if entry.is_file()]

    #? A track's own .lrc belongs to the track, the way its cover belongs to the album - deadwax
    #? writes one per track, and listing thirty of them as "might be the only copy of something"
    #? would bury the rip log that line exists to warn about. One with no track beside it is
    #? still listed.
    lyrics = {entry.parent / lyrics_filename(entry.name) for entry in entries
              if file_extension(entry.name) in AUDIO_EXTENSIONS}

    for entry in entries:
        try:
            total += entry.stat().st_size
        except OSError:
            pass

        extension = file_extension(entry.name)
        if extension in AUDIO_EXTENSIONS:
            audio += 1
        elif extension not in IMAGE_EXTENSIONS and entry not in lyrics:
            other.append(entry.name)

    return {
        "audio_files": audio,
        "total_bytes": total,
        #? capped: the point is "there is other stuff in here", not a full manifest
        "other_files": other[:12],
        "other_file_count": len(other),
    }


def delete_album(library_root: str, album_path: str) -> dict:
    """
    Remove an album folder and everything in it. There is no undo.

    This is the only code in deadwax that deletes anything the user did not just download,
    so every guard is deliberate:

      - LIBRARY_PATH must be configured, and the path must be non-empty.
      - It must resolve INSIDE the library. `is_within` resolves both sides, so neither
        "../.." nor a symlink pointing elsewhere gets through.
      - It must not BE the library root. `rmtree` on that would take the whole collection.
      - It must contain audio. That is what makes it an album rather than an artist folder
        or something the user keeps in there, and it means a mistyped path deletes nothing.

    Returns what was removed so the interface can say so rather than just going quiet.
    """
    from src.organizer import is_within

    if not library_root or not album_path:
        return {"deleted": False, "problem": "no album given"}

    root = Path(library_root)
    directory = root / album_path

    if not is_within(directory, root) or directory.resolve() == root.resolve():
        logger.warning(f"refused to delete outside the library: {album_path!r}")
        return {"deleted": False, "problem": "that album is not inside the library"}

    if not directory.is_dir():
        return {"deleted": False, "problem": "that folder is not there any more"}

    summary = summarize_for_deletion(directory)

    #? Audio sitting DIRECTLY in this folder, not anywhere beneath it. That distinction is
    #? the whole guard: an artist folder contains plenty of audio further down, so a
    #? recursive check happily accepts "Tame Impala" and takes the entire discography with
    #? it. It is also how the scanner decides what an album is, so the two agree on what can
    #? be deleted.
    direct_audio = any(
        entry.is_file() and file_extension(entry.name) in AUDIO_EXTENSIONS
        for entry in directory.iterdir()
    )

    if not direct_audio:
        return {"deleted": False, "problem": "that folder holds no audio, so it isn't an album"}

    import shutil

    try:
        shutil.rmtree(directory)
    except OSError as e:
        logger.error(f"could not delete {directory}: {e}")
        return {"deleted": False, "problem": f"could not delete it: {e}"}

    forget_cached_album(str(directory))

    #? tidy the artist folder if that was their last album, but only with rmdir, which
    #? refuses a non-empty directory by construction - anything left is something we didn't
    #? put there and isn't ours to remove
    try:
        parent = directory.parent
        if parent != root and is_within(parent, root):
            parent.rmdir()
            logger.info(f"removed the now-empty {parent.name}")
    except OSError:
        pass

    logger.info(
        f"deleted {album_path} ({summary['audio_files']} track(s), "
        f"{summary['total_bytes'] // (1024 * 1024)} MB)",
        extra={"frontend": True},
    )

    return {"deleted": True, "problem": None, **summary}


# ---------------------------------------------------------------- the track viewer

#? The tags the viewer gives a proper label to, read through mutagen's easy interface so one
#? key means the same thing in FLAC, MP3 and M4A. It decides what gets NAMED, not what gets
#? shown: everything else a file carries still reaches the viewer through `raw` below.
#? `label` and `organization` are both here because Vorbis files use either and ID3 calls it
#? organization - the viewer shows whichever is present.
DETAIL_TAGS = (
    "title", "artist", "albumartist", "album", "tracknumber", "discnumber", "discsubtitle",
    "date", "originaldate", "genre", "composer", "conductor", "lyricist", "isrc", "label",
    "organization", "catalognumber", "barcode", "releasecountry", "media", "bpm", "copyright",
    "language", "comment", "musicbrainz_trackid", "musicbrainz_releasetrackid",
    "musicbrainz_albumid", "musicbrainz_releasegroupid", "musicbrainz_artistid",
    "musicbrainz_albumartistid",
)

#? Raw keys that hold pictures or opaque blobs. Shown as nothing rather than as megabytes of
#? base64 or a Python repr - the cover has its own view, and a PRIV frame means nothing to anyone.
RAW_SKIPPED = ("APIC", "PRIV", "GEOB", "COVR", "METADATA_BLOCK_PICTURE", "MCDI", "RVA2", "PCNT")
RAW_VALUE_LIMIT = 500
RAW_TAG_LIMIT = 200


def _all_values(audio, key: str) -> str:
    """Every value for an easy key, joined - a genre or composer tag is often several."""
    try:
        values = audio.get(key) or []
    except Exception:
        return ""
    return "; ".join(str(v).strip() for v in values if str(v).strip())


def named_tags(audio) -> dict[str, str]:
    """
    Every DETAIL_TAGS value an opened file carries, the way the track viewer shows them.

    One reading, shared by the viewer and the tag editor's planner, so the genre the viewer
    shows is exactly the genre an edit is compared against. A preview measured against a
    different reading of the file than the one on screen would report changes nobody made.
    """
    return {key: value for key in DETAIL_TAGS if (value := _all_values(audio, key))}


def _plain(value) -> str:
    """
    One raw tag value as text, whatever container it came out of.

    ID3 hands back frames, MP4 hands back lists of tuples and bytes subclasses, Vorbis hands
    back lists of strings. The viewer wants a line of text for each, so this flattens rather
    than trying to preserve any of their structure.
    """
    if value is None:
        return ""
    if isinstance(value, str):
        return value.strip()
    if isinstance(value, bool):
        return "yes" if value else "no"
    if isinstance(value, (int, float)):
        return str(value)
    if isinstance(value, (bytes, bytearray)):
        try:
            return bytes(value).decode("utf-8").strip()
        except UnicodeDecodeError:
            return ""
    #? MP4 track and disc numbers: (3, 12) means 3 of 12, (3, 0) means no total
    if isinstance(value, tuple) and value and all(isinstance(v, int) for v in value):
        return "/".join(str(v) for v in value if v)
    if isinstance(value, (list, tuple)):
        return "; ".join(part for part in (_plain(v) for v in value) if part)

    #? an ID3 frame. Text frames carry `.text`, URL frames `.url`, UFID its bytes in `.data`
    for attribute in ("text", "url", "data"):
        inner = getattr(value, attribute, None)
        if inner is not None:
            return _plain(inner if isinstance(inner, (str, bytes)) else list(inner))

    return str(value).strip()


def _raw_tags(path: Path) -> list[list[str]]:
    """Every tag in the file under its container's own name, pictures and blobs excepted."""
    import mutagen

    try:
        audio = mutagen.File(str(path))
        items = list(audio.tags.items()) if audio is not None and audio.tags is not None else []
    except Exception:
        return []

    pairs: list[list[str]] = []
    for key, value in items:
        name = str(key)
        if name.upper().startswith(RAW_SKIPPED):
            continue

        text = _plain(value)
        if text:
            pairs.append([name, text[:RAW_VALUE_LIMIT]])

        if len(pairs) >= RAW_TAG_LIMIT:
            break

    return pairs


def _info_number(info, name: str) -> int | None:
    value = getattr(info, name, None)
    return int(value) if isinstance(value, (int, float)) and value > 0 else None


def read_track_details(path: Path) -> dict | None:
    """
    Everything one file says about itself: named tags, audio properties, and every raw tag.

    For the track viewer, and deliberately NOT part of the scan. The scan's payload is the
    whole library in one response, and carrying thirty tags per track for thousands of tracks
    would make every visit to the tab pay for detail it only ever shows one album at a time.
    """
    try:
        audio = easy_file(path)
    except Exception as e:
        logger.debug(f"could not read {path.name}: {e}")
        return None

    if audio is None:
        return None

    info = getattr(audio, "info", None)

    try:
        size = path.stat().st_size
    except OSError:
        size = 0

    length = float(getattr(info, "length", 0) or 0)

    #? FLAC reports no bitrate of its own on older mutagen, and the figure every player shows
    #? for lossless is simply the file's size over its length anyway
    bitrate = _info_number(info, "bitrate")
    if not bitrate and length and size:
        bitrate = int(size * 8 / length)

    tags = named_tags(audio)

    return {
        "filename": path.name,
        "format": file_extension(path.name),
        "size": size,
        "length": round(length, 1),
        "bitrate": bitrate,
        "sample_rate": _info_number(info, "sample_rate"),
        #? absent for lossy formats, which have no fixed bit depth - None, never a made-up 16
        "bits_per_sample": _info_number(info, "bits_per_sample"),
        "channels": _info_number(info, "channels"),
        "codec": (getattr(info, "codec", None) or type(audio).__name__.removeprefix("Easy")),
        "position": _track_number(tags.get("tracknumber", "")),
        "disc": _track_number(tags.get("discnumber", "")),
        "tags": tags,
        "raw": _raw_tags(path),
        #? what is embedded, without the bytes - /library/tracks/picture serves those. A player
        #? shows a song's OWN picture over the album's, which is how songs came to show covers
        #? that don't match their album - see find_disc_art for the other way
        "pictures": describe_pictures(path),
    }


def read_album_details(directory: Path) -> list[dict]:
    """read_track_details() for every audio file in one folder, in running order."""
    try:
        entries = sorted(p for p in directory.iterdir() if p.is_file())
    except OSError as e:
        logger.warning(f"could not list {directory}: {e}")
        return []

    files = [
        details for entry in entries
        if file_extension(entry.name) in AUDIO_EXTENSIONS
        and (details := read_track_details(entry)) is not None
    ]
    files.sort(key=track_order)
    return files


#? Per-track fields that nearly always repeat across an album's tracks. Sent once per album as
#? `track_defaults` and left off every track that agrees - see compact_for_wire.
TRACK_DEFAULT_FIELDS = ("artist", "album", "albumartist", "date", "originaldate", "release_mbid", "format")

#? Per-track fields the interface never reads (the album carries its own), dropped on the wire.
#? (`audio_key`, 3.0.8: the album carries what its songs' checks came to, as `audio_check`.)
TRACK_SERVER_ONLY_FIELDS = ("release_group_mbid", "albumartist_mbids", "disc_title", "audio_key")

#? Album fields only the server reads - when the folder changed and when deadwax wrote it, for "Not in
#? Navidrome" (2.0.0-player.46) - dropped on the wire too.
ALBUM_SERVER_ONLY_FIELDS = ("changed_at", "written_at")


def compact_for_wire(albums: list[dict]) -> list[dict]:
    """
    The albums as the interface is sent them - the same data, without saying things twice.

    Measured on 1,060 albums: 4.3 MB, more than half of it per-track fields repeating the
    album's own values eleven times over (artist, album, date, release id...) - on every visit
    to the tab, twice (the snapshot, then the scan). Each album now carries the commonest value
    of each of TRACK_DEFAULT_FIELDS once, as `track_defaults`, and a track carries only the ones
    where it DIFFERS - which is exactly the mis-tagged file the track viewer exists to show.
    `has_title_tag` is sent only when false. ui/src/api/library.ts puts every track back together
    on arrival, so nothing past the fetch sees the difference.

    New dicts throughout: the scan's albums are copies of the CACHED dicts, but their track lists
    are the cache's own, and trimming those in place would strip the cache.
    """
    wire = []
    for album in albums:
        tracks = album.get("tracks") or []
        defaults = {field: _commonest([t.get(field) or "" for t in tracks]) for field in TRACK_DEFAULT_FIELDS}
        compact = []
        for track in tracks:
            entry = {k: v for k, v in track.items()
                     if k not in TRACK_SERVER_ONLY_FIELDS and k not in TRACK_DEFAULT_FIELDS and k != "has_title_tag"}
            for field in TRACK_DEFAULT_FIELDS:
                if (track.get(field) or "") != defaults[field]:
                    entry[field] = track.get(field) or ""
            if not track.get("has_title_tag", True):
                entry["has_title_tag"] = False
            compact.append(entry)
        kept = {k: v for k, v in album.items() if k not in ALBUM_SERVER_ONLY_FIELDS}
        wire.append({**kept, "tracks": compact, "track_defaults": defaults})
    return wire


def albums_without_tracks(albums: list[dict]) -> list[dict]:
    """
    The albums as compact_for_wire() sends them less each one's `tracks` and `track_defaults`:
    every album-level field, the same values in the same order, and nothing of a track's.

    The scan's `?tracks=false` (2.1.28), for the iPhone app's album editor, whose every field of an
    album is album-level - the tracks are most of the body even compacted, and it asks twice a visit.
    New dicts, as compact_for_wire's, so the cache's albums are never trimmed.
    """
    return [{k: v for k, v in album.items() if k not in ALBUM_SERVER_ONLY_FIELDS and k != "tracks"}
            for album in albums]
