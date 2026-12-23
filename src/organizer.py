"""
Turning a finished slskd download into a tagged, filed album.

This is the only part of deadwax that writes to the user's filesystem, so it is built in
two halves that are deliberately kept apart:

  plan_organization()  - pure. Works out what *would* happen. No disk writes, fully testable.
  execute_plan()       - does it, and only what the plan says.

Filing always MOVES (2.1.13, James: "I would like it to only move the files, I don't think we
need anything else"). Until then ORGANIZE_MODE chose off, dry_run (the default), copy or move;
it is no longer read, and filing happens whenever SLSKD_DOWNLOAD_PATH and LIBRARY_PATH are both
set. The split stays all the same: the plan is what the tests check without touching a disk, and
what the poller hands the store index before anything is written. A move never overwrites, and
its clean-up never deletes past audio (cleanup_source_dirs).
"""

import asyncio
import fnmatch
import inspect
import os
import re
import shutil
import stat
import time
from collections import Counter
from pathlib import Path

from src.editions import edition_discriminator, resolve_edition_label
from src.flac_check import check_file
from src.naming import DEFAULT_ALBUM_FOLDER, render_album_folder, validate_template
from src.logger import logger
from src.tagkeys import easy_file
from src.matching import (AUDIO_EXTENSIONS, file_disc, file_extension, match_tracks_to_files, normalize,
                          split_remote_path)


INVALID_FILENAME_CHARS = re.compile(r'[<>:"/\\|?*\x00-\x1f]')

#? Non-audio files worth carrying into the library alongside the tracks. Cover art especially -
#? leaving it behind in slskd's folder loses it, since only audio is ever enqueued explicitly.
COMPANION_EXTENSIONS = {
    "jpg", "jpeg", "png", "gif", "webp", "bmp", "cue", "log", "nfo", "txt", "m3u", "m3u8", "sfv"
}

#? (2.1.13, review) What clearing slskd's folder after a filing may delete with it - everything else keeps the
#? folder. Since filing always moves, the clean-up runs after every one, and "never past audio" judged by
#? matching's AUDIO_EXTENSIONS let a DSD or Musepack file (dsf, dff, mpc, tta, mka, m4b...) go with the folder.
#? So the test is turned round: a folder is cleared only when all that is left in it is known - the
#? companions (moved already, or a second cover a name clash left), scans and booklets, checksums and rip
#? reports, and the junk an OS leaves. Anything else - music in any format, a video, a name unknown - is
#? somebody's, and the folder stays. A list of its own, not matching's: what a search takes for audio is
#? unchanged.
DISPOSABLE_EXTENSIONS = COMPANION_EXTENSIONS | {
    "tif", "tiff", "jfif", "heic", "avif", "pdf",
    "md5", "sha1", "sha256", "sha512", "crc", "ffp", "st5", "accurip", "url", "sfk", "pk",
}
DISPOSABLE_NAMES = {"thumbs.db", "ehthumbs.db", "desktop.ini", ".ds_store"}


def disposable(name: str) -> bool:
    """Whether a file left in slskd's folder after a filing may be deleted with the folder (DISPOSABLE_EXTENSIONS)."""
    lowered = name.lower()
    #? `._name` is macOS's AppleDouble record of another file's attributes, never content of its own
    return (lowered in DISPOSABLE_NAMES or lowered.startswith("._")
            or file_extension(name) in DISPOSABLE_EXTENSIONS)


def sanitize_filename(name: str, fallback: str = "unknown") -> str:
    """Make a string safe as a single path component on any of the usual filesystems."""
    cleaned = INVALID_FILENAME_CHARS.sub("_", name or "").strip(" .")
    cleaned = re.sub(r"\s+", " ", cleaned)
    #? 255 is the common per-component limit; leave room for a numeric suffix
    return (cleaned[:200] or fallback)


def filed_artist(release: dict) -> str:
    """
    The artist folder an album is filed under: who it is BY, in their current name.

    Not the credit. A release is credited to whatever the artist was calling themselves that
    year - Ye's records say "Kanye West" until 2024 and "Ye" after - and filing by the credit
    gives one artist a folder per name. `album_artist` is the current name, sent by the browser
    from MusicBrainz's own `artist-credit[].artist.name`; a job queued before it existed has
    only `artist`, and files exactly where it always would have.

    The folder and the albumartist tag both come from here and must: the metadata queue's
    misfiled check compares one against the other, so moving only the folder would flag every
    album by everyone who has ever renamed.
    """
    return release.get("album_artist") or release.get("artist") or ""


def country_in_folder() -> bool:
    """
    Whether a release's country may name its folder - COUNTRY_IN_FOLDER, off unless set to "on".

    Read here, at the one place folder names are made, so the organizer, the metadata editor's
    preview and its write all agree. An unrecognised value is off: the default, and the one that
    writes less into somebody's folder names.
    """
    from src.config import Config
    return (Config.COUNTRY_IN_FOLDER or "off").strip().lower() == "on"


def album_folder_template() -> str:
    """
    ALBUM_FOLDER_TEMPLATE (v0.9.17), or the long-standing convention when it's unset or can't be
    used - read here, beside country_in_folder, at the one place folder names are made. An
    invalid template never names a folder: the settings tab refuses one on save, and one set in
    the environment is reported there and ignored here.
    """
    from src.config import Config

    template = (Config.ALBUM_FOLDER_TEMPLATE or "").strip()
    return template if template and validate_template(template) is None else DEFAULT_ALBUM_FOLDER


def build_album_dirname(release: dict, discriminator: str = "") -> str:
    """
    `Album (Year)`, plus ` [Edition]` when this release is a distinguishable edition - or
    whatever ALBUM_FOLDER_TEMPLATE says, which defaults to exactly that (src/naming.py).

    The suffix is omitted entirely for ordinary albums - most releases have exactly one
    edition and do not need decorating. It appears only when there is something real to say,
    which is what keeps the library readable while still letting the deluxe and the standard
    press of the same record coexist.

    `discriminator` is the escape hatch for two genuinely different releases that still
    produce the same name; plan_organization() supplies it only after seeing an actual
    collision on disk.
    """
    album = sanitize_filename(release.get("album"), "Unknown Album")

    #? The ALBUM's year, not this pressing's. A 2011 remaster of a 1975 record belongs in
    #? "Wish You Were Here (1975) [2011 remaster]" - the year identifies the album and the
    #? edition identifies the pressing, so putting the reissue year in front files the same
    #? record under two different decades depending on which copy you happened to get.
    #? MusicBrainz keeps this on the release GROUP as first-release-date. ({release_year} is
    #? there for a template that wants the pressing's year anyway.)
    year = (release.get("original_year") or release.get("year") or "").strip()

    def clean(value) -> str:
        text = str(value or "").strip()
        return sanitize_filename(text, "") if text else ""

    values = {
        "album": album,
        "year": clean(year),
        "release_year": clean((release.get("year") or "")[:4]),
        "edition": clean(resolve_edition_label(release, with_country=country_in_folder())),
        "artist": clean(filed_artist(release)),
        "format": clean(release.get("media_format")),
        "country": clean(release.get("country")),
        "catalog": clean(release.get("catalog_number")),
    }
    return sanitize_filename(render_album_folder(album_folder_template(), values, discriminator), album)


def build_target_path(
    library_root: str,
    release: dict,
    track: dict | None,
    extension: str,
    discriminator: str = "",
) -> Path:
    """
    {library}/{artist}/{album} ({year}) [{edition}]/{NN} - {title}.{ext}

    Tracks that couldn't be matched to the tracklist keep their original filename rather than
    being given a made-up number - a wrong track number is worse than none.
    """
    artist = sanitize_filename(filed_artist(release), "Unknown Artist")

    if track and track.get("position") and track.get("title"):
        filename = f"{int(track['position']):02d} - {sanitize_filename(track['title'])}.{extension}"
    else:
        filename = sanitize_filename(track.get("filename") if track else None, "untitled") + f".{extension}"

    return Path(library_root) / artist / build_album_dirname(release, discriminator) / filename


def _name_matcher(basename: str):
    """
    The test a file's name is put to, as rglob(basename) put it until 2.1.13 - `?` and `*` still match any
    character - except that a `[` is itself: as a glob a bracket opens a set, so `Song [Live].flac` matched
    `Song L.flac` and never itself, and every name with brackets in it was "not found on disk".
    """
    if "*" not in basename and "?" not in basename and "[" not in basename:
        return lambda name: name == basename
    pattern = basename.replace("[", "[[]")
    return lambda name: fnmatch.fnmatchcase(name, pattern)


def folders_under(root: Path, library: Path | None):
    """
    (folder, file names) for `root` and every folder beneath it, top-down in the order rglob went, never
    following a link to a folder (rglob didn't) and never entering the library: LIBRARY_PATH's own folder,
    known by its identity, so a bind mount of it under slskd's folder is passed by too (2.1.13, review).
    """
    library_id = _identity(library) if library is not None else None
    pending = [root]
    while pending:
        folder = pending.pop()
        try:
            with os.scandir(folder) as listing:
                entries = list(listing)
        except OSError:
            continue
        names, subfolders = [], []
        for entry in entries:
            try:
                if entry.is_dir(follow_symlinks=False):
                    if library_id is not None:
                        status = entry.stat(follow_symlinks=False)
                        if (status.st_dev, status.st_ino) == library_id:
                            continue
                    subfolders.append(Path(entry.path))
                elif entry.is_file():
                    names.append(entry.name)
            except OSError:
                continue
        yield folder, names
        pending.extend(reversed(subfolders))


#? (damaged downloads, review) slskd's name for a finished file whose name is taken: its FileService.MoveFile, with
#? the default Destination.Exists = rename, moves it to `{stem}_{DateTime.UtcNow.Ticks}{ext}` - eighteen digits
#? today. Six or more are taken for it, so a "Track_2" or a "Live_1999" is never read as one.
SLSKD_RENAMED = re.compile(r"^(.+)_\d{6,}(\.[^.]*)?$")


def find_local_file(download_root: str, remote_filename: str, remote_directory: str = "",
                    library_root: str = "", skip: frozenset | set = frozenset(),
                    size: int | None = None) -> Path | None:
    """
    Locate what slskd actually wrote to disk for a given remote file.

    slskd's on-disk layout isn't something we control or can rely on staying put (it has
    changed between versions, and sanitizes remote directory names), so rather than
    reconstructing the path we search for the basename under the download root and prefer the
    hit whose folders match the remote ones. Slower, but it survives slskd reorganizing its own
    downloads directory.

    The folders are the FILE's own, not the job's: slskd names a download's folder after the
    folder the file sat in on the peer's share (its `{source_directory}` pattern, the default)
    or after the whole remote path. For a set shared one folder per disc (v1.0.1) the job's
    directory is the album folder while each file sits in its "CD 1" or "CD 2", and both discs
    can hold an `01 - Wish You Were Here.flac`. The hit agreeing on the most folders, counted up
    from the file, wins; that is one folder under the default pattern and more under the full one.

    (2.1.13, review) NEVER a file in the library. Filing moves what this finds, and with LIBRARY_PATH under
    SLSKD_DOWNLOAD_PATH a search by name found the library's own copy - an `Artist/Album (1998)/` agreeing with
    the peer's folders better than slskd's `/downloads/Album (1998)/` did - which was moved, retagged as the new
    release, and its album folder removed. The library's folder is never entered (folders_under) and a hit that
    leads into it anyway (a link) is passed over (in_library).

    (Damaged downloads, 27 Nov) Nor a file a refused download left behind: `skip` holds their identities
    (file_identity - where, how big, when written; the store's refused_files, every job's), and a hit with one is
    passed over. A refused album stays in slskd's folder, as a cancelled one does, and the next source's files are
    usually named as its were - so slskd, finding the name taken, wrote the new one beside it as
    `01 - Krakow_<ticks>.flac` (SLSKD_RENAMED), which is found as `01 - Krakow.flac` is. Of the hits left, the one
    agreeing on the most folders wins, then one of the `size` the peer reported, then the newest written.
    """
    root = Path(download_root)
    if not root.is_dir():
        return None

    own_directory, basename = split_remote_path(remote_filename)
    if not basename:
        return None

    library = Path(library_root) if library_root else None
    wanted = _name_matcher(basename)

    def found(name: str) -> bool:
        if wanted(name):
            return True
        renamed = SLSKD_RENAMED.match(name)
        return bool(renamed) and wanted(renamed.group(1) + (renamed.group(2) or ""))

    matches = [
        folder / name
        for folder, names in folders_under(root, library)
        for name in names
        if found(name)
    ]
    if library is not None:
        matches = [path for path in matches if not in_library(path, library)]
    if skip:
        matches = [path for path in matches if file_identity(path) not in skip]

    if len(matches) < 2:
        return matches[0] if matches else None

    remote_folders = [f for f in (own_directory or remote_directory).replace("\\", "/").split("/") if f]

    def agreement(path: Path) -> int:
        count = 0
        for local, remote in zip(reversed(path.parent.relative_to(root).parts), reversed(remote_folders)):
            if local != remote:
                break
            count += 1
        return count

    def written(path: Path) -> tuple[bool, int]:
        try:
            status = path.stat()
        except OSError:
            return False, 0
        return size is not None and status.st_size == size, status.st_mtime_ns

    #? max() keeps the first of equals, which is what this always returned with nothing to go on
    return max(matches, key=lambda path: (agreement(path), *written(path)))


def file_identity(path: Path | str) -> tuple[str, int, int] | None:
    """
    (Damaged downloads) A file in slskd's folder as a refusal records it - (path, size, modified in ns) - or None
    when it can't be read. The same file found again matches; a file written there since under the same name
    (slskd putting another source's download in its place) does not.
    """
    try:
        status = os.stat(path)
    except (OSError, ValueError):
        return None
    return str(path), status.st_size, status.st_mtime_ns


#? (2.0.0-player.65, the 2.0.0 release review) what a writer of a picture or a .lrc says of a name in the album's
#? folder that is a symlink: writing to it would write wherever it points, outside the folder - the library too
LINK_REFUSED = "is a link to somewhere else, which deadwax won't write through"


def is_within(child: Path, parent: Path) -> bool:
    """
    True only if `child` really sits underneath `parent`.

    Guards the one genuinely destructive operation in here - removing a source directory.
    Resolving both sides first means a symlink or a ".." in a configured path can't be used
    to walk the delete outside slskd's download folder.
    """
    try:
        child.resolve().relative_to(parent.resolve())
        return True
    except (ValueError, OSError):
        return False


def _identity(path: Path | str | None) -> tuple[int, int] | None:
    """A folder's (device, inode): the same for every path that reaches it - a bind mount or a link included."""
    if not path:
        return None
    try:
        status = os.stat(path)
    except (OSError, ValueError):
        return None
    return status.st_dev, status.st_ino


def in_library(path: Path, library: Path) -> bool:
    """
    Whether `path` is in the library (2.1.13, review): beneath LIBRARY_PATH once links are resolved, or beneath a
    folder that IS LIBRARY_PATH's by identity - the library seen through a second mount of it.
    """
    if is_within(path, library):
        return True
    library_id = _identity(library)
    if library_id is None:
        return False
    try:
        parents = Path(os.path.abspath(path)).parents
    except (OSError, ValueError):
        return False
    return any(_identity(parent) == library_id for parent in parents)


def folders_overlap(download_root: str | None, library_root: str | None) -> str | None:
    """
    How SLSKD_DOWNLOAD_PATH and LIBRARY_PATH overlap - one folder, or one inside the other, links resolved and a
    second mount of the same folder known by its identity - in words for whoever runs deadwax; None when they
    are apart, or either is unset or missing (2.1.13, review). Filing moves files out of slskd's folder and
    clears what it leaves, so with the two overlapping it would be moving and clearing the library itself:
    plan_organization refuses the whole filing, and Server settings says so - one test for both.
    """
    if not download_root or not library_root:
        return None
    downloads, library = Path(download_root), Path(library_root)
    downloads_id, library_id = _identity(downloads), _identity(library)
    if downloads_id is None or library_id is None:
        return None
    try:
        downloads_real, library_real = downloads.resolve(), library.resolve()
    except (OSError, RuntimeError):
        return None
    if downloads_id == library_id or downloads_real == library_real:
        return "SLSKD_DOWNLOAD_PATH and LIBRARY_PATH are the same folder"
    if library_real.is_relative_to(downloads_real) or any(
            _identity(parent) == downloads_id for parent in library_real.parents):
        return "LIBRARY_PATH is inside SLSKD_DOWNLOAD_PATH"
    if downloads_real.is_relative_to(library_real) or any(
            _identity(parent) == library_id for parent in downloads_real.parents):
        return "SLSKD_DOWNLOAD_PATH is inside LIBRARY_PATH"
    return None


def find_companion_files(source_dir: Path, placed: set[str]) -> list[Path]:
    """Art and sidecar files sitting next to the tracks, which are worth keeping."""
    if not source_dir.is_dir():
        return []

    return [
        entry for entry in sorted(source_dir.iterdir())
        if entry.is_file()
        and entry.name not in placed
        and file_extension(entry.name) in COMPANION_EXTENSIONS
    ]


def folder_release_ids(directory: Path) -> list[str]:
    """
    Each readable audio file's MusicBrainz release id in this folder ("" for a file with none), in the
    library scan's running order (library.read_track and track_order - the scan's own reader), so a
    question about the folder is answered from the very values the scan keys it on. Every file is read
    (2.1.39): the first one alone was the old answer, and a hidden or bonus track with no tags sorted first
    made a folder of one pressing read as untagged. A folder that can't be listed raises OSError - the
    caller decides what that means, never a guess here.
    """
    from src.library import read_track, track_order  # library imports this module at its top

    tracks = [track for track in (read_track(entry) for entry in sorted(directory.iterdir())
                                  if entry.is_file() and file_extension(entry.name) in AUDIO_EXTENSIONS)
              if track]
    tracks.sort(key=track_order)
    return [(track.get("release_mbid") or "").strip() for track in tracks]


def read_album_mbid(directory: Path) -> str | None:
    """
    The MusicBrainz release id already filed in this folder, if any.

    Identity rather than appearance: two releases are the same edition when they share a
    release MBID, whatever their folders happen to be called. The folder's id is its commonest,
    exactly as the library scan keys it (library._commonest over folder_release_ids) - 2.1.39; it
    was the first readable file's until then, so a folder whose first file was untagged read as
    untagged whatever the others said, and a download of another pressing was filed into it.

    Returns None for a folder no file of which carries an MBID tag (one deadwax didn't organize),
    which the caller must treat as "unknown", NOT as "different" - guessing wrong there would fork
    someone's existing library into duplicate folders.
    """
    from src.library import _commonest  # library imports this module at its top

    if not directory.is_dir():
        return None
    return _commonest(folder_release_ids(directory)) or None


def holds_album_id(directory: Path) -> bool:
    """
    Whether ANY audio file in this folder carries a MusicBrainz release id (2.1.38, review) - what a manual
    search's download asks before sharing a folder. Stricter than read_album_mbid's commonest: an unknown
    pressing's tracks in a folder holding any id could be counted as that pressing. Every file is read
    (folder_release_ids); a folder that can't be listed counts as holding one, so it is never shared on a
    guess.
    """
    try:
        return directory.is_dir() and any(folder_release_ids(directory))
    except OSError:
        return True


def _track_key(disc, number) -> tuple[int, int] | None:
    """A track's place as (disc, number), disc 1 when untagged. None when the number is unknown."""
    track = _disc_number(number)  # same parsing: '3', '03' and '3/12' are all 3
    if track is None:
        return None
    return (_disc_number(disc) or 1, track)


#? "NN - Title.ext", the name deadwax gives a matched track - the fallback when a file's tags
#? can't be read
_NUMBERED_NAME = re.compile(r"^(\d{1,3}) - ")


def _read_track(path: Path) -> tuple[tuple[int, int] | None, str]:
    """
    Where a file sits in its album and what it's called: ((disc, track) or None, folded title).
    From its own tags, with deadwax's "NN - Title.ext" name as the fallback for either.
    """
    key, title, _ = _read_track_and_release(path)
    return key, title


def _read_track_and_release(path: Path) -> tuple[tuple[int, int] | None, str, str]:
    """_read_track's place and title, and (2.1.39) the file's own MusicBrainz release id ("" for none), from the
    same open - what says whether its number can be trusted for a release (find_duplicate)."""
    import mutagen

    key, title, release = None, "", ""
    try:
        audio = mutagen.File(str(path), easy=True)
    except Exception:
        audio = None
    if audio is not None:
        try:
            key = _track_key((audio.get("discnumber") or [None])[0], (audio.get("tracknumber") or [None])[0])
            title = str((audio.get("title") or [""])[0])
            release = str((audio.get("musicbrainz_albumid") or [""])[0]).strip()
        except Exception:
            pass
    named = _NUMBERED_NAME.match(path.name)
    if key is None and named:
        key = (1, int(named.group(1)))
    #? only deadwax's own naming says what a track is called - "01.flac" or "Track 04.mp3" name
    #? nothing, and two of them would otherwise "match" on a meaningless stem
    if not title and named:
        title = Path(path.name[named.end():]).stem
    return key, normalize(title), release


def existing_tracks(directory: Path) -> list[dict]:
    """Every audio file already in this folder: its place, folded title, filename and (2.1.39) its own release id."""
    if not directory.is_dir():
        return []
    found = []
    for entry in sorted(directory.iterdir()):
        if entry.is_file() and file_extension(entry.name) in AUDIO_EXTENSIONS:
            key, title, release = _read_track_and_release(entry)
            found.append({"key": key, "title": title, "name": entry.name, "release": release})
    return found


def planned_key(release: dict, track: dict | None) -> tuple[int, int] | None:
    """
    The (disc, track) a track of this release is filed as - numbered exactly as tag_values
    numbers it: per disc on a multi-disc release, running otherwise. None without a position.
    Also what the store index's held check compares a folder against (store_index.held_copy).
    """
    if not track or not track.get("position"):
        return None
    if _is_multi_disc(release) and track.get("disc") and track.get("disc_position"):
        return (int(track["disc"]), int(track["disc_position"]))
    return (1, int(track["position"]))


def _planned_track(release: dict, track: dict | None, source: Path) -> tuple[tuple[int, int] | None, str]:
    """
    Where an incoming file will sit and what it's called. A matched track says so itself
    (planned_key). An unmatched file - every file of a grab made without a tracklist - is asked
    its own tags.
    """
    key = planned_key(release, track)
    if key is not None:
        return key, normalize(track.get("title") or "")
    return _read_track(source)


def find_duplicate(existing: list[dict], key, title: str, release_mbid: str) -> dict | None:
    """
    The file already in the folder that this incoming track would duplicate (its existing_tracks
    entry), or None.

    Judged file by file (2.1.39). A file tagged with this very release is numbered as the release
    is, so (disc, track) says which song it is - a retitled track is still that track. Any other
    file - untagged, another pressing's, or every file for a job naming no release - says nothing
    by its number (a 10-track and an 11-track CD disagree from the bonus track on), so only the
    same title counts, on the same disc when both are known. An unknown title is never a duplicate.
    Until 2.1.39 the whole folder was judged by its first file's id: an old untagged rip that one
    deadwax download had filled in was numbered as the release, and a bonus track's number could
    claim one of the rip's songs.
    """
    release_mbid = (release_mbid or "").strip()
    numbered = bool(release_mbid) and key is not None

    def by_number(entry: dict) -> bool:
        return numbered and entry.get("release") == release_mbid

    for entry in existing:
        if by_number(entry) and entry["key"] == key:
            return entry
    if not title:
        return None
    for entry in existing:
        if by_number(entry):
            continue
        if entry["title"] == title and (key is None or entry["key"] is None or entry["key"][0] == key[0]):
            return entry
    return None


def resolve_album_dir(library_root: str, release: dict, quiet: bool = False, manual: bool = False,
                      job_id=None) -> tuple[Path, str]:
    """
    Where this release's folder should be, avoiding a different release's folder.

    The ordinary case resolves on the first try. The interesting case is two releases whose
    names collide anyway - the same album, year and disambiguation, differing only by
    pressing - where we escalate to the catalogue number or the release id rather than
    letting one silently overwrite (or, as before, be silently skipped against) the other.

    Crucially this does NOT treat an untagged folder as a collision. A library that predates
    deadwax has no MBIDs, and forking every one of those albums into a second folder would
    be far worse than sharing one.

    `quiet` asks without saying so in the event log - Find wants to know where a download
    WOULD be filed (store_index.filing_folder), and nothing is being filed.

    `manual` (2.1.38) is a manual search's download, named by its own tags (own_tags_release): it
    shares a folder of its name only when that folder holds NO release id - an untagged one, the
    settled rule. A folder holding one is a known pressing, and an unknown pressing's tracks in it
    would be counted as that pressing (the scan keys a folder on its commonest id), so it is filed
    beside it as `[unmatched]`, then `[unmatched-<job id>]`.
    """
    artist = sanitize_filename(filed_artist(release), "Unknown Artist")
    artist_dir = Path(library_root) / artist
    wanted_mbid = (release.get("release_mbid") or "").strip()

    if manual:
        return _resolve_unmatched_dir(artist_dir, release, quiet, job_id)

    for discriminator in ("", edition_discriminator(release)):
        candidate = artist_dir / build_album_dirname(release, discriminator)

        if not candidate.exists():
            return candidate, discriminator

        existing = read_album_mbid(candidate)

        #? free to share the folder: either it is demonstrably the same release, or it is
        #? untagged and we have no business assuming otherwise
        if existing is None or not wanted_mbid or existing == wanted_mbid:
            return candidate, discriminator

        if not discriminator and not quiet:
            logger.info(
                f"'{candidate.name}' already holds a different release, "
                f"filing this edition separately",
                extra={"frontend": True, "src": "slskd"},
            )

    #? both attempts are taken by other releases, which needs the release id to break
    fallback = artist_dir / build_album_dirname(release, wanted_mbid[:8] or "alt")
    return fallback, wanted_mbid[:8] or "alt"


#? (2.1.38) the discriminator a manual search's download is filed under beside a known pressing's folder of
#? its name - through the template's own discriminator, so edition_from_dirname reads it back and the folder
#? still matches its tags; applying a release later renames the folder by that release, which drops it
UNMATCHED = "unmatched"


def _resolve_unmatched_dir(artist_dir: Path, release: dict, quiet: bool, job_id) -> tuple[Path, str]:
    """resolve_album_dir for a manual search's download: never into a folder holding a release id."""
    tag = f"{UNMATCHED}-{job_id if job_id is not None else 'alt'}"
    tried = ["", UNMATCHED, tag]
    for discriminator in tried + [f"{tag}-{n}" for n in range(2, 100)]:
        candidate = artist_dir / build_album_dirname(release, discriminator)
        if not candidate.exists() or not holds_album_id(candidate):
            return candidate, discriminator
        if not discriminator and not quiet:
            logger.info(
                f"'{candidate.name}' holds a pressing matched to MusicBrainz, filing this manual search's "
                f"download beside it, unmatched",
                extra={"frontend": True, "src": "slskd"},
            )
    return artist_dir / build_album_dirname(release, f"{tag}-x"), f"{tag}-x"


def can_move_out_of(folder: Path) -> bool:
    """
    Whether deadwax may take a file out of this folder: writable and searchable to it (2.1.13). A move
    removes the file from slskd's folder, which needs exactly that - and os.access asks the kernel, which
    answers no for a read-only mount (a `:ro` volume, EROFS) as well as for the folder's permissions, as
    root too. Nothing is written to find out.
    """
    return os.access(folder, os.W_OK | os.X_OK)


def mounted_read_only(folder: Path | str) -> bool:
    """Whether the filesystem `folder` is on is mounted read-only - a `:ro` volume. statvfs's flag; nothing written."""
    try:
        return bool(os.statvfs(folder).f_flag & getattr(os, "ST_RDONLY", 1))
    except (OSError, AttributeError, ValueError):
        return False


def why_cannot_move_out_of(folder: Path | str) -> str:
    """
    Why can_move_out_of says no of a folder, and what to change, for whoever runs deadwax (2.1.13, review). Two
    causes: a read-only mount (`:ro`), or - the likelier, with no `:ro` anywhere - a folder slskd made as its own
    user that deadwax's PUID/PGID can't write, which no change to the mount mends.
    """
    if mounted_read_only(folder):
        return f"{folder} is on a read-only mount - remove :ro from the /downloads volume"
    uid = os.geteuid() if hasattr(os, "geteuid") else None
    try:
        status = os.stat(folder)
    except OSError as e:
        return f"{folder} can't be written by deadwax ({e})"
    mode = stat.filemode(status.st_mode)
    if uid is not None and status.st_uid == uid:
        return f"{folder} is deadwax's own but not writable ({mode}) - give its owner write access"
    runs_as = f"uid {uid}, gid {os.getegid()}" if uid is not None else "another user"
    return (f"{folder} is owned by uid {status.st_uid}, gid {status.st_gid} ({mode}) and deadwax runs as "
            f"{runs_as} - run slskd and deadwax as the same PUID/PGID, or give deadwax write access to "
            f"slskd's downloads")


#? (2.1.38) the ids a manual search's download loses: the SHARER's release and release group, which would
#? claim a pressing nobody chose (the v1.0.1 rule, extended to the group). The artist ids stay - they say
#? who, not which pressing - and Apply release rewrites them anyway.
MANUAL_DROPPED = ("musicbrainz_albumid", "musicbrainz_releasegroupid")


def own_tags_release(release: dict, tags: list[dict]) -> dict:
    """
    What a manual search's download is filed as (2.1.38): the commonest of the files' own tags, by the
    library scan's own rule (library._commonest, in the scan's running order), so the folder is named from
    exactly what the scan will read back and Needs a look never calls it misfiled. The typed words are used
    only where no file has a value. Pure: `tags` are library.read_track dicts, {} for an unreadable file.

    No edition fields and no ids - nothing names a pressing - and `manual`, so it is still known for one.
    """
    from src.library import _commonest, track_order  # library imports this module at its top

    ordered = sorted(tags, key=lambda t: track_order({"disc": t.get("disc"), "position": t.get("position"),
                                                      "filename": t.get("filename") or ""}))

    def commonest(key: str) -> str:
        return _commonest([(t.get(key) or "").strip() for t in ordered])

    album_artist = (commonest("albumartist") or commonest("artist")
                    or (release.get("album_artist") or release.get("artist") or "").strip())
    return {
        "artist": album_artist,
        "album_artist": album_artist,
        "album": commonest("album") or (release.get("album") or "").strip(),
        "year": commonest("date")[:4],
        "original_year": commonest("originaldate")[:4],
        "manual": True,
    }


def own_tags_fill(tags: dict, naming: dict) -> dict:
    """
    The tags a manual search's file lacks (2.1.38), from what the album is filed as: the album when it has
    none, and the artist and albumartist only when it has NEITHER - a compilation's per-track artists with no
    albumartist get no albumartist. Nothing a file carries is overwritten. Pure.
    """
    fill = {}
    if not (tags.get("album") or "").strip() and naming.get("album"):
        fill["album"] = naming["album"]
    if not ((tags.get("artist") or "").strip() or (tags.get("albumartist") or "").strip()) \
            and naming.get("album_artist"):
        fill["artist"] = naming["album_artist"]
        fill["albumartist"] = naming["album_artist"]
    return fill


def _manual_names(located: list[tuple[dict, Path | None]]) -> tuple[dict[str, str], dict[str, dict]]:
    """
    For a manual search's download (2.1.38): each found file's name in the library - its sharer's, with a
    `<disc>-` prefix only when the job's audio spans more than one disc, the disc from the file's own disc
    tag, else its folder's marker (matching.file_disc), so a CD1/CD2 set never collides on "01.flac" and no
    number is made up - and its own tags (library.read_track, {} when unreadable). Keyed by remote name.
    """
    from src.library import read_track  # library imports this module at its top

    tags: dict[str, dict] = {}
    by_tag: dict[str, int | None] = {}
    by_folder: dict[str, int | None] = {}
    for file_entry, source in located:
        if source is None:
            continue
        remote = file_entry.get("filename", "")
        try:
            read = read_track(source) or {}
        except Exception:
            read = {}
        tags[remote] = read
        #? a disc is a number from 1 (review): a "-1" or "0" tag says nothing, and must not name a "-1-b.flac"
        by_tag[remote] = _positive(read.get("disc"))
        by_folder[remote] = _positive(file_disc(remote))

    #? (review) the folders' markers when they tell discs apart and the tags don't - a CD1/CD2 set whose files
    #? are all tagged disc 1 collided on "01.flac" and half of it wasn't filed; otherwise the file's own tag
    if len({d for d in by_tag.values() if d}) <= 1 < len({d for d in by_folder.values() if d}):
        discs = by_folder
    else:
        discs = {remote: by_tag[remote] or by_folder[remote] for remote in tags}
    several = len({disc for disc in discs.values() if disc}) > 1

    extension = {remote: file_extension(split_remote_path(remote)[1]) or "bin" for remote in tags}

    def filed_as(remote: str, name: str) -> str:
        """the name it will have in the library - which the scan orders by last (track_order)"""
        return sanitize_filename(name, "untitled") + f".{extension[remote]}"

    names = {}
    for remote in tags:
        stem = Path(split_remote_path(remote)[1]).stem
        names[remote] = f"{discs[remote]}-{stem}" if several and discs[remote] else stem

    #? (review) never two sources to one name: names that still meet (folder by folder, not discs - "Side A"
    #? and "Side B" each with an "01.flac") are told apart by their own folder's name, and anything still the
    #? same is numbered. Compared as the disk would, case folded.
    meeting = Counter(filed_as(remote, names[remote]).casefold() for remote in tags)
    for remote in tags:
        folder = split_remote_path(split_remote_path(remote)[0])[1]
        if meeting[filed_as(remote, names[remote]).casefold()] > 1 and folder:
            names[remote] = f"{folder}-{names[remote]}"
    taken: set[str] = set()
    for remote in tags:
        name, number = names[remote], 1
        while filed_as(remote, name).casefold() in taken:
            number += 1
            name = f"{names[remote]} ({number})"
        taken.add(filed_as(remote, name).casefold())
        names[remote] = name
        tags[remote] = {**tags[remote], "filename": filed_as(remote, name)}
    return names, tags


def _positive(value) -> int | None:
    """A disc number that is one - an int from 1 - or None."""
    return value if isinstance(value, int) and value > 0 else None


def plan_organization(job: dict, download_root: str, library_root: str, check_audio: bool = True,
                      refused: frozenset | set = frozenset(), into: str | Path | None = None) -> dict:
    """
    Work out every file operation this job implies. Touches nothing.

    The file->track mapping is recomputed here from the stored release and file list rather
    than having been persisted at match time: match_tracks_to_files is pure and needs only
    filenames, so recomputing keeps one source of truth instead of storing derived data that
    could drift from the code that produced it.

    (Damaged downloads, 27 Nov) Every FLAC the download brought is checked whole (src/flac_check.py) - reading
    it, never changing it - and any found damaged is listed in `damaged`, which refuses the whole filing
    (organize_job, execute_plan): one damaged song refuses the album from that source. `check_audio` False
    leaves the check out, for a plan made only to see whether a refusal still holds (poller.refile_refused).
    Files a refused download left behind are never found: `refused` holds their identities (file_identity), the
    store's refused_files - every job's, so a fresh Get of the album can't take them either.

    `into` (F4, replace_copy.plan_replace) plans against THAT album folder in place of the one the release
    would be filed into (resolve_album_dir, which is not asked): what is already there is that folder's songs,
    and every target is in it, under the name a filing gives the file. A replace files nowhere - each new song
    takes an old song's place where the album IS - so where the template would put the release today (the
    album renamed by hand, an edition in its folder's name, an artist folder spelled another way) is beside
    the point. None, as every filing passes it, and nothing here is other than it was.
    """
    release = job.get("release") or {}
    tracks = release.get("tracks") or []
    files = job.get("files") or []

    #? (2.1.13, review) slskd's folder and the library overlapping - one folder, or one inside the other - and a
    #? move out of the one is a move out of the other: the whole filing is refused, nothing searched or written
    #? (organize_job, execute_plan). The test Server settings makes too, so the two never disagree.
    overlap = folders_overlap(download_root, library_root)
    if overlap:
        return {
            "job_id": job.get("id"), "album_dir": None, "operations": [], "companion_count": 0,
            "source_dirs": [], "read_only_dirs": [], "overlap": overlap,
            "problems": [], "matched_tracks": 0, "total_tracks": len(tracks), "same_release": False,
        }

    mapping = match_tracks_to_files(tracks, files) if tracks else {}
    track_by_filename = {
        entry["file"]["filename"]: entry["track"] for entry in mapping.values()
    }

    #? every file found first, once: a manual search's download is named by what they carry - and never one a
    #? refused download left in slskd's folder (damaged downloads: the store's refused_files, any job's)
    skip = frozenset(refused)
    located = [(file_entry, find_local_file(download_root, file_entry.get("filename", ""),
                                            job.get("directory", ""), library_root, skip,
                                            _positive(file_entry.get("size"))))
               for file_entry in files]
    #? (damaged downloads, review) the size the peer reported for each file found - still_arriving's
    reported = {str(source): _positive(file_entry.get("size")) for file_entry, source in located if source is not None}

    #? (2.1.38) A MANUAL search's download (the app's Search Soulseek) has no release behind it, only the
    #? typed artist and album. It is filed by its OWN tags: the folder from the commonest of them, by the
    #? scan's rule (own_tags_release), the files keeping their sharer's names (a disc prefix when the set
    #? spans discs), and only what a file lacks filled in (own_tags_fill) - so the filed album reads back as
    #? what its tags say, never as the typed words over a compilation's artists or a sharer's capitals.
    manual = bool(release.get("manual"))
    own_names: dict[str, str] = {}
    own_tags: dict[str, dict] = {}
    if manual:
        own_names, own_tags = _manual_names(located)
        release = own_tags_release(release, list(own_tags.values()))

    #? decided once for the whole job, so every track lands in the same folder even if the
    #? escalation kicked in - resolving per file could split an album across two directories
    if into is not None:
        #? (F4) the album's own folder, whatever a filing would name it: no name to settle, so no discriminator
        album_target, discriminator = Path(into), ""
    else:
        album_target, discriminator = resolve_album_dir(library_root, release, manual=manual, job_id=job.get("id"))

    #? What's already in that folder, by disc and track. resolve_album_dir shares a folder that
    #? holds this same release (or an untagged one), and filing a second copy into it used to put
    #? a FLAC and an MP3 of every track side by side - one album, each track twice, for everyone
    #? who plays the library (v1.0.1). A track already present is skipped; a missing one still
    #? files, so a download can fill the gaps a partial one left.
    already_here = existing_tracks(album_target)
    wanted_mbid = (release.get("release_mbid") or "").strip()
    #? the folder is this release as the scan reads it (its commonest id) - and below, every track
    #? found already there must be found in a file of this release, or it isn't "the same release"
    same_release = bool(already_here and wanted_mbid and read_album_mbid(album_target) == wanted_mbid)

    operations = []
    problems = []
    used_targets: set[Path] = set()

    for file_entry, source in located:
        remote_filename = file_entry.get("filename", "")

        if source is None:
            problems.append(f"not found on disk: {remote_filename}")
            continue

        #? (2.1.13, review) never a file already in the library, however it was reached: find_local_file passes
        #? them over, and this is the plan's own word on it - the whole filing is refused, as for an overlap
        if library_root and in_library(source, Path(library_root)):
            overlap = f"{source} is in LIBRARY_PATH"
            break

        _, basename = split_remote_path(remote_filename)
        track = track_by_filename.get(remote_filename)
        extension = file_extension(basename) or "bin"

        target = build_target_path(
            library_root,
            release,
            track or {"filename": own_names.get(remote_filename) or Path(basename).stem},
            extension,
            discriminator,
        )
        if into is not None:
            #? (F4) the file's name as a filing gives it, in the folder planned against
            target = album_target / target.name

        #? two source files resolving to one target would silently destroy one of them
        if target in used_targets:
            problems.append(f"two files map to the same destination: {target.name}")
            continue

        used_targets.add(target)
        operation = {
            "source": str(source),
            "target": str(target),
            "track": track,
            "exists": target.exists(),
        }
        if manual:
            #? (2.1.38) only what this file lacks - written by write_own_tags, never write_tags
            operation["fill"] = own_tags_fill(own_tags.get(remote_filename) or {}, release)
        if already_here:
            key, title = _planned_track(release, track, source)
            duplicate = find_duplicate(already_here, key, title, wanted_mbid)
            if duplicate:
                operation["duplicate_of"] = duplicate["name"]
                #? (2.1.39) a twin in an untagged rip's or another pressing's file: that copy is not
                #? provably this release, so nobody is given it on a guess (grant_for's FLAGGED)
                if duplicate.get("release") != wanted_mbid:
                    same_release = False
        operations.append(operation)

    if overlap:
        return {
            "job_id": job.get("id"), "album_dir": None, "operations": [], "companion_count": 0,
            "source_dirs": [], "read_only_dirs": [], "overlap": overlap,
            "problems": problems, "matched_tracks": len(mapping), "total_tracks": len(tracks),
            "same_release": False, "damaged": [], "arriving": [], "songs": 0,
        }

    album_dir = Path(operations[0]["target"]).parent if operations else None

    #? Carry cover art and sidecars across too. They're never enqueued (only audio is), so if
    #? slskd happened to fetch them they'd otherwise be stranded - and leaving anything behind
    #? means the source folder can never be tidied up either.
    source_dirs = {Path(op["source"]).parent for op in operations}
    placed_names = {Path(op["source"]).name for op in operations}
    companions = []

    #? A log, cue or scan beside a copy that isn't being filed describes THAT copy, not the one
    #? already in the folder - so when the folder already had any of these tracks, the sidecars
    #? stay in slskd's folder with the duplicates. Carrying them across also made an all-duplicate
    #? job count as "organized", as if the album had arrived (v1.0.2).
    if any(op.get("duplicate_of") for op in operations):
        album_dir_for_companions = None
    else:
        album_dir_for_companions = album_dir

    if album_dir_for_companions is not None:
        for source_dir in sorted(source_dirs):
            for companion in find_companion_files(source_dir, placed_names):
                if skip and file_identity(companion) in skip:
                    continue
                target = album_dir / sanitize_filename(companion.name, companion.name)
                #? (damaged downloads, review) a sidecar slskd renamed beside a refused copy's - `cover_<ticks>.jpg`
                #? (SLSKD_RENAMED) - is filed under the name it came with, where that is free: Navidrome looks for
                #? a cover.*, and the ticks are slskd's, not the album's
                renamed = SLSKD_RENAMED.match(companion.name)
                if renamed:
                    plain = album_dir / sanitize_filename(renamed.group(1) + (renamed.group(2) or ""), companion.name)
                    if plain not in used_targets:
                        target = plain
                if target in used_targets:
                    continue
                used_targets.add(target)
                companions.append({
                    "source": str(companion),
                    "target": str(target),
                    "track": None,
                    "companion": True,
                    "exists": target.exists(),
                })

    #? (2.1.13) Filing always moves, and a move out of a folder deadwax can't write to goes wrong in the
    #? worst way: shutil.move copies the file into the library, then fails to remove the original, so
    #? every file "fails" and leaves an untagged copy behind. Before 2.1.13 a `:ro` /downloads was fine
    #? with copy. So every folder a file would actually be moved out of - not a duplicate's, which
    #? stays, nor one whose target is already there, which is skipped - is asked first, and the whole
    #? filing is refused (organize_job, execute_plan) before anything is written when any can't be left.
    moving_from = {Path(op["source"]).parent for op in operations + companions
                   if not op.get("duplicate_of") and not op.get("exists")}
    read_only_dirs = sorted(str(folder) for folder in moving_from if not can_move_out_of(folder))

    #? (damaged downloads) every song the download brought, checked whole - a duplicate's and one already at its
    #? target too, since the album comes from one source or none. Not while the filing is refused for its
    #? folders: refile_refused plans it again once they're put right, and the check is made then.
    #? (review) and never refused for a FLAC slskd may still be moving in (still_arriving): then nothing is judged yet,
    #? and the poller plans it again at its next poll
    damaged, arriving = check_audio_files(operations, reported) if check_audio and not read_only_dirs else ([], [])

    plan = {
        "job_id": job.get("id"),
        "album_dir": str(album_dir) if album_dir else None,
        "operations": operations + companions,
        "companion_count": len(companions),
        "source_dirs": sorted(str(d) for d in source_dirs),
        #? (2.1.13) the folders a file would be moved out of that deadwax can't write to - any at all, and
        #? nothing is filed
        "read_only_dirs": read_only_dirs,
        #? (2.1.13, review) how slskd's folder and the library overlap (folders_overlap), or a source found in the
        #? library - set, and nothing is filed
        "overlap": None,
        "problems": problems,
        "matched_tracks": len(mapping),
        "total_tracks": len(tracks),
        #? (2.0.0-player.51) whether the folder already held this very release before anything was
        #? written - what decides if a download that filed nothing new is given to those who asked
        #? (src/library_ledger.py grant_for). Reading it changes nothing filed. Since 2.1.39: the
        #? folder's commonest id is this release AND every track already there is in a file of it.
        "same_release": same_release,
        #? (damaged downloads) the songs found damaged (check_audio_files) - any at all, and nothing is filed - and
        #? how many songs the download brought, for "3 of 11 songs"
        "damaged": damaged,
        #? (damaged downloads, review) FLAC songs that read as damaged while slskd may still be moving them into its
        #? folder (still_arriving) - any at all, and nothing is judged or filed yet
        "arriving": arriving,
        "songs": len(operations),
    }
    if manual:
        #? (2.1.38) filed by its own tags, as `naming` - which the poller labels the review row with
        plan["manual"] = True
        plan["naming"] = release
    return plan


#? (damaged downloads, review) JUDGEMENT, not measured: how long since its last write a song whose size on disk isn't the
#? size the peer reported is taken to be still arriving. slskd marks a transfer "Completed, Succeeded" BEFORE it moves
#? the file out of its incomplete folder (DownloadService: SynchronizedUpdate, then Files.MoveFile), and between two
#? mounts that move is a copy, the file growing in place - written all the while. Past this it isn't being written:
#? checked as it is, so a size that never matches holds a download up this long and no longer.
ARRIVING_SECONDS = 120


def still_arriving(source: Path, reported: int | None, now: float | None = None) -> bool:
    """
    (Damaged downloads, review) Whether slskd may still be moving `source` into its folder: on disk at another size
    than the `reported` one, and written in the last ARRIVING_SECONDS. A sharer's damaged file has the size it
    reported, so a real refusal never waits here. Reads its size and time only.
    """
    if not reported:
        return False
    try:
        status = source.stat()
    except OSError:
        return False
    now = time.time() if now is None else now
    return status.st_size != reported and now - status.st_mtime < ARRIVING_SECONDS


def check_audio_files(operations: list[dict], reported: dict[str, int | None] | None = None,
                      now: float | None = None) -> tuple[list[dict], list[str]]:
    """
    (Damaged downloads) Each FLAC among `operations` (a plan's songs - its sources in slskd's folder) checked whole by
    src/flac_check.py: (those found damaged as [{file, source, kind, why, extra}] - `file` the name it came with -,
    the names of those still arriving). A song found damaged that slskd may still be moving in (review:
    still_arriving, by the sizes the peer `reported`, by source path) is not judged - part-copied, it reads as cut
    short and would refuse a good copy - and while any is, none is (damaged is empty): the poller plans it all again
    at its next poll. Reads the files, writes nothing. Any other format, and a FLAC the check can't judge, passes as
    before.
    """
    damaged, arriving = [], []
    for operation in operations:
        source = Path(operation["source"])
        if operation.get("companion") or source.suffix.lower() != ".flac":
            continue
        verdict = check_file(source)
        if not verdict.damaged:
            continue
        if still_arriving(source, (reported or {}).get(str(source)), now):
            arriving.append(source.name)
        else:
            damaged.append({"file": source.name, "source": str(source), "kind": verdict.kind,
                            "why": verdict.why, "extra": verdict.extra})
    return ([], arriving) if arriving else (damaged, [])


def _is_multi_disc(release: dict) -> bool:
    """True when the release's tracklist spans more than one disc."""
    return len({t.get("disc") for t in release.get("tracks") or [] if t.get("disc")}) > 1


def _disc_number(value) -> int | None:
    """A disc tag as a number - '2', '02' and '2/3' all mean disc 2. None when absent or unreadable."""
    head = str(value or "").split("/")[0].strip()
    try:
        return int(head)
    except ValueError:
        return None


def _mbids(value) -> str | list[str] | None:
    """
    One id as a string, several as a list.

    Vorbis comments and ID3 both hold several values under one key, and a credit to two artists
    is exactly that - two values. Keeping a single id a plain string matters for the retag
    preview, which compares what a file carries against what it would carry: a bare string on
    one side and a one-item list on the other would report a change nobody made, forever.
    """
    if not value:
        return None

    ids = [str(v) for v in (value if isinstance(value, list) else [value]) if v]
    if not ids:
        return None

    return ids[0] if len(ids) == 1 else ids


def tag_values(release: dict, track: dict | None, current: dict | None = None) -> dict:
    """
    The tags a file should carry for this release and track.

    Split out from write_tags() so the retag preview can show what applying a release WOULD
    change without duplicating the rules. Two copies of this would drift, and a preview that
    disagrees with the write it is previewing is worse than no preview - the same reason the
    organizer's plan and its execute share one plan rather than a parallel one.

    `current` is what the file carries now, as far as the caller has read it. Only one rule
    depends on it - a stray disc number, below - and both callers pass the same reading of the
    same file, so the preview and the write still cannot disagree.
    """
    values = {
        "album": release.get("album"),
        #? Who the album is BY, in their current name - the same string that names its folder,
        #? which is what lets one artist be one artist in every player that groups on this tag.
        #? See filed_artist().
        "albumartist": filed_artist(release) or None,
        #? AS CREDITED - what the sleeve says. Overridden below by the TRACK's own credit where
        #? it has one, which on an ordinary album is every track.
        "artist": release.get("artist"),
        #? Who this is, in MusicBrainz's terms, which is the one part of a credit that survives
        #? somebody renaming a band. deadwax already wrote the release and release-group ids
        #? and not these, so nothing it filed could say who the artist WAS - which is also why
        #? the artist page has to fall back to searching by name.
        "musicbrainz_albumartistid": _mbids(release.get("artist_mbids")),
        "musicbrainz_artistid": _mbids(release.get("artist_mbids")),
        "date": release.get("year"),
        #? Picard's convention, and the reason the folder can say 1975 while the file still
        #? records that this particular copy is the 2011 press. Not every container accepts
        #? it (easy MP4 doesn't) and the loop below skips whatever is rejected.
        "originaldate": release.get("original_year"),
        #? the edition's identity, and the only one of these every container supports. The
        #? library scanner groups on it: two folders sharing an MBID are the same edition
        #? however they happen to be named, and that is what survives someone renaming a
        #? folder by hand.
        "musicbrainz_albumid": release.get("release_mbid"),
        #? these feed resolve_edition_label() if the edition ever has to be recomputed from
        #? disk. Not universally supported - the loop below skips whatever a container
        #? rejects, which is why the MBID above carries the identity on its own.
        "musicbrainz_releasegroupid": release.get("release_group_mbid"),
        "releasecountry": release.get("country"),
        "media": release.get("media_format"),
        "catalognumber": release.get("catalog_number"),
    }

    if track:
        values["title"] = track.get("title")

        #? A track credited to somebody else keeps its own artist - a split release, a
        #? compilation, a guest spot. Until now every track was given the RELEASE's artist,
        #? so applying a release to a compilation rewrote eighteen different artists into
        #? one. albumartist stays the release's credit, which is what the two tags are for.
        if track.get("artist"):
            values["artist"] = track["artist"]
        if track.get("artist_mbids"):
            values["musicbrainz_artistid"] = _mbids(track["artist_mbids"])

        #? A multi-disc release is numbered PER DISC, the way MusicBrainz and every player number
        #? it: disc 2 opens with track 1 of disc 2, not track 11 of one running sequence.
        #? `position` stays the running number regardless - the matcher keys on it and files are
        #? named after it, which is what keeps a two-disc set in order inside one folder.
        #?
        #? A single-disc release writes no disc tag at all. Writing "1" everywhere would give
        #? every album in the library a discnumber change, so re-opening the editor on an album
        #? that is already right could never again say "nothing to change".
        multi_disc = _is_multi_disc(release)

        if multi_disc and track.get("disc") and track.get("disc_position"):
            values["tracknumber"] = str(track["disc_position"])
            values["discnumber"] = str(track["disc"])
        elif track.get("position"):
            values["tracknumber"] = str(track["position"])

        #? A single-disc release IS disc 1, and usually nothing needs writing to say so: a file
        #? with no disc tag already reads as disc 1 everywhere, and writing "1" into every album
        #? would give each of them a diff forever (above). But a file that claims to be on some
        #? OTHER disc is wrong, and applying the release is exactly the moment to put it right -
        #? without this, re-applying the correct release could never undo a wrong one. That is
        #? how Jackpot Juicer's opening track was found: alone on "disc 2" of a one-disc album,
        #? with nothing re-applying the album could do about it.
        if not multi_disc and _disc_number((current or {}).get("discnumber")) not in (None, 1):
            values["discnumber"] = "1"

        #? The disc's own title - MusicBrainz's medium title, Picard's DISCSUBTITLE, which
        #? Navidrome shows too: "Live at Wembley 1974" on a box set's fourth disc (v1.1.0).
        #? Written whenever MusicBrainz has one, one disc or several, unlike the disc NUMBER: the
        #? rule above exists because "1" would land on every album, and a title lands only where
        #? somebody gave the disc one. An untitled disc writes nothing, so a title a file already
        #? carries stays - the rule below, for every tag here.
        if track.get("disc_title"):
            values["discsubtitle"] = track["disc_title"]

    #? empty values are dropped rather than written as blanks - clearing a tag the user
    #? already has because MusicBrainz didn't supply one would be destructive. A list is left
    #? as a list: several artist ids are several values, not one string with commas in it.
    return {
        key: (value if isinstance(value, list) else str(value))
        for key, value in values.items() if value
    }


def write_tags(path: Path, release: dict, track: dict | None, drop_stale_release_id: bool = False) -> None:
    """
    Tag the file from the MusicBrainz release it came from.

    Writes the MusicBrainz IDs too, so the resulting library stays legible to Picard/beets
    later instead of being a deadwax-only artifact. Tagging failures are logged and
    tolerated: a filed-but-untagged file is a far better outcome than a half-organized album.
    """
    try:
        audio = easy_file(path)
    except Exception as e:
        logger.warning(f"could not read tags on {path.name}: {e}")
        return

    if audio is None:
        logger.warning(f"unsupported audio format for tagging: {path.name}")
        return

    #? the one thing tag_values needs to know about the file as it stands - see the disc rule
    try:
        current_disc = str((audio.get("discnumber") or [""])[0])
    except Exception:
        current_disc = ""

    for key, value in tag_values(release, track, {"discnumber": current_disc}).items():
        if not value:
            continue

        try:
            audio[key] = value if isinstance(value, list) else str(value)
        except Exception:
            #? not every container supports every key (easy mp4 is picky); skip rather than abort
            continue

    #? A DOWNLOAD that names no release (a group-level grab when MusicBrainz couldn't list the
    #? pressings) must not keep the release id the SHARER's tagger wrote (v1.0.1): tag_values skips
    #? an empty value, so it would survive and claim a pressing nobody chose - and the scan and the
    #? "already held" checks trust that tag. Filing only: the metadata editor shares write_tags,
    #? and a retag naming no release must leave the file's own id alone, as its preview says.
    if drop_stale_release_id and not release.get("release_mbid"):
        try:
            if "musicbrainz_albumid" in audio:
                del audio["musicbrainz_albumid"]
        except Exception:
            pass

    try:
        audio.save()
    except Exception as e:
        logger.warning(f"could not write tags to {path.name}: {e}")


def write_own_tags(path: Path, fill: dict, drop: tuple[str, ...] = MANUAL_DROPPED) -> None:
    """
    A manual search's file, tagged (2.1.38): only `fill` set - the tags it lacked (own_tags_fill) - and the
    `drop` ids removed. Every other tag stays as the sharer's tagger left it. Failures are logged and
    tolerated, as in write_tags: a filed-but-untagged file beats a half-organized album.
    """
    try:
        audio = easy_file(path)
    except Exception as e:
        logger.warning(f"could not read tags on {path.name}: {e}")
        return

    if audio is None:
        logger.warning(f"unsupported audio format for tagging: {path.name}")
        return

    for key, value in fill.items():
        if not value:
            continue
        try:
            audio[key] = value
        except Exception:
            continue

    for key in drop:
        try:
            if key in audio:
                del audio[key]
        except Exception:
            pass

    try:
        audio.save()
    except Exception as e:
        logger.warning(f"could not write tags to {path.name}: {e}")
        return

    #? Easy MP4 has no name for the release group, which Picard writes as a freeform atom - the one the
    #? scan reads raw (library._mp4_release_group) - so it is taken out of the atoms themselves
    if "musicbrainz_releasegroupid" in drop and file_extension(path.name) in {"m4a", "mp4", "alac", "aac"}:
        try:
            from mutagen.mp4 import MP4
            from src.library import MP4_RELEASE_GROUP_ATOM
            mp4 = MP4(str(path))
            if mp4.tags is not None and MP4_RELEASE_GROUP_ATOM in mp4.tags:
                del mp4.tags[MP4_RELEASE_GROUP_ATOM]
                mp4.save()
        except Exception as e:
            logger.warning(f"could not remove the release group from {path.name}: {e}")


def execute_plan(plan: dict, release: dict) -> dict:
    """
    Carry out a plan: MOVE each file to its target, then tag it. The only way filing goes since
    2.1.13 - there is no mode (off, dry run and copy are gone).
    """
    #? `tracks_organized` is how many of `organized` were audio rather than a cover or sidecar: a
    #? folder that ends up holding only a cover.jpg is not an album to the scan, so the poller
    #? enrols a filed album for review only when a track reached it (v1.1.2)
    results = {"organized": 0, "tracks_organized": 0, "skipped": 0, "duplicates": 0, "failed": 0}

    #? (2.1.13, review) slskd's folder and the library overlap: nothing is moved (plan_organization's overlap)
    if plan.get("overlap"):
        results["overlap"] = plan["overlap"]
        return results
    #? (2.1.13) a folder a file would be moved out of is read-only to deadwax: nothing is moved, so
    #? nothing is copied in half-way and left untagged (plan_organization's read_only_dirs)
    if plan.get("read_only_dirs"):
        results["read_only"] = list(plan["read_only_dirs"])
        return results
    #? (damaged downloads) a song of the download is damaged: nothing of it is moved (plan_organization's damaged)
    if plan.get("damaged"):
        results["damaged"] = list(plan["damaged"])
        return results
    #? (review) a FLAC of it is still being moved into slskd's folder: nothing of it is moved yet
    if plan.get("arriving"):
        results["arriving"] = list(plan["arriving"])
        return results

    for operation in plan["operations"]:
        source = Path(operation["source"])
        target = Path(operation["target"])

        #? the album already has this track, perhaps in another format - a second copy beside it
        #? would show every track twice. It stays in slskd's folder, and counts as skipped so the
        #? move's clean-up keeps that folder rather than deleting unfiled music.
        if operation.get("duplicate_of"):
            logger.info(
                f"already in the store as {operation['duplicate_of']}, not filing {source.name} beside it"
            )
            results["skipped"] += 1
            results["duplicates"] += 1
            continue

        #? never clobber. An existing destination is far more likely to be a real album the
        #? user already has than something safe to overwrite.
        if target.exists():
            logger.warning(f"already exists, leaving it alone: {target}")
            results["skipped"] += 1
            continue

        try:
            target.parent.mkdir(parents=True, exist_ok=True)

            shutil.move(str(source), str(target))

            if not operation.get("companion"):
                if plan.get("manual"):
                    #? (2.1.38) filed by its own tags: only what it lacked, and the sharer's ids out
                    write_own_tags(target, operation.get("fill") or {})
                else:
                    write_tags(target, release, operation.get("track"), drop_stale_release_id=True)
                results["tracks_organized"] += 1

            results["organized"] += 1

        except Exception as e:
            logger.error(f"failed to place {source.name}: {e}")
            results["failed"] += 1

    return results


def cleanup_source_dirs(plan: dict, download_root: str, results: dict, library_root: str = "") -> list[str]:
    """
    Remove the slskd folders a completed move emptied of music.

    Every guard here is deliberate, because this is the only code in deadwax that deletes
    anything:

      - after a move only - every filing, since 2.1.13. (Until then a copy left the original
        alone and never came here, and a dry run wrote nothing.)
      - nothing failed or was skipped, so we never delete beside a half-finished job.
      - the directory must resolve to somewhere inside the download root, so a stray path or
        symlink can't walk the delete out into the wider filesystem.
      - never the download root itself.
      - (2.1.13, review) never the library: not a folder in it, not one holding it, not one with
        a second mount of it beneath. A review reproduced the library's own album folder being
        removed here, after filing had taken its tracks with LIBRARY_PATH under SLSKD_DOWNLOAD_PATH.
      - NOTHING LEFT BENEATH IT BUT WHAT IS KNOWN TO GO (`disposable`). That is the guard that replaced
        `rmdir` (v0.6.20, asked for: "I'd like the album folder to be deleted when the songs are").
        rmdir refuses a non-empty folder by construction, which kept every share that came with a
        Thumbs.db, a .md5 or a Scans/ folder - the tracks gone, the folder left for ever. Deleting
        whatever is left is what was wanted; deleting music is not, and music left here is somebody
        else's: a second job still downloading into the same peer folder, or files of it that
        nobody asked for. Until 2.1.13 "music" was matching's AUDIO_EXTENSIONS, which has no dsf,
        dff, mpc, tta, mka or m4b; now a folder stays when anything is left in it that isn't
        art, a scan, a sidecar, a checksum or OS junk - and is reported exactly as before.

    Note the sidecars worth having are already in the library by now - art, cue, log, nfo, txt,
    m3u and sfv are moved with the tracks (COMPANION_EXTENSIONS). What a delete here takes is
    the remainder, and it is named in the log so it is not taken silently.
    """
    if results.get("failed") or results.get("skipped"):
        return []

    root = Path(download_root)
    library = Path(library_root) if library_root else None
    library_id = _identity(library)
    removed = []

    for raw in plan.get("source_dirs", []):
        directory = Path(raw)

        if not directory.is_dir():
            continue

        if directory.resolve() == root.resolve() or not is_within(directory, root):
            logger.warning(f"refusing to remove {directory}, it is not inside {download_root}")
            continue

        if library is not None and (in_library(directory, library) or is_within(library, directory)):
            logger.warning(f"refusing to remove {directory}, the library is in it or it is in the library",
                           extra={"frontend": True, "src": "slskd"})
            continue

        kept: list[str] = []
        holds_library = False
        for folder, subfolders, names in os.walk(directory):
            if library_id is not None and any(_identity(Path(folder) / name) == library_id for name in subfolders):
                holds_library = True
                break
            kept.extend(name for name in names if not disposable(name))

        if holds_library:
            logger.warning(f"refusing to remove {directory}, the library is mounted inside it",
                           extra={"frontend": True, "src": "slskd"})
            continue

        if kept:
            logger.warning(
                f"left {directory.name} in place, it still holds {len(kept)} file(s) nothing filed: "
                f"{', '.join(sorted(kept)[:6])}",
                extra={"frontend": True, "src": "slskd"},
            )
            continue

        leftovers = sorted(entry.name for entry in directory.iterdir())

        try:
            shutil.rmtree(directory)
            removed.append(str(directory))

            if leftovers:
                #? said out loud: these were deleted, not carried into the library
                logger.info(
                    f"removed {directory.name} and the {len(leftovers)} leftover file(s) in "
                    f"it: {', '.join(leftovers[:6])}",
                    extra={"frontend": True, "src": "slskd"},
                )
            else:
                logger.info(f"removed empty download folder {directory.name}")

        except OSError as e:
            logger.warning(
                f"left {directory.name} in place, it could not be removed: {e}",
                extra={"frontend": True, "src": "slskd"},
            )

    return removed


#? a folder touched more recently than this is left alone - see remove_empty_incomplete_dirs
EMPTY_DIR_MIN_AGE_SECONDS = 600


def remove_empty_incomplete_dirs(incomplete_root: str, now: float | None = None,
                                 min_age: float = EMPTY_DIR_MIN_AGE_SECONDS) -> list[str]:
    """
    Remove EMPTY folders from slskd's incomplete folder. Returns the ones removed.

    James: "there seem to be a lot of empty folders in /downloads/incomplete, but I'm not sure
    why they weren't deleted". Read in slskd's source: a download is written to
    `<incomplete>/<username>/<remote path>/<file>`, with every level created for it, and when it
    finishes FileService.MoveFile(deleteSourceDirectoryIfEmptyAfterMove: true) deletes the ONE
    folder the file sat in, if empty. Every level above it - the username, each folder of the
    peer's share path - is left behind, empty, for every download ever completed. deadwax's own
    cancel cleanup only ever tidied above a partial it had removed.

    Nothing here can delete a file: rmdir refuses a folder with anything in it, and the walk
    never follows a link. Two more guards:

    - never the root itself, which is slskd's configured folder;
    - never a folder modified in the last `min_age` seconds. slskd creates a download's folders
      and then opens its file inside them, and an rmdir landing between the two would fail that
      download. A new download's folder is new by definition, so it is always too young here.
      The ages are read BEFORE anything is removed: removing a child moves its parent's mtime,
      and judging the parent by that would stop the sweep one level up every time.
    """
    root = Path(incomplete_root) if incomplete_root else None
    if root is None or not root.is_dir():
        return []

    now = time.time() if now is None else now
    ages: dict[str, float] = {}
    for current, dirs, _files in os.walk(root, followlinks=False):
        for name in dirs:
            path = os.path.join(current, name)
            try:
                if not os.path.islink(path):
                    ages[path] = os.stat(path).st_mtime
            except OSError:
                continue

    removed: list[str] = []
    #? deepest first, so a parent is only looked at once its children have had their turn
    for path in sorted(ages, key=lambda p: p.count(os.sep), reverse=True):
        if now - ages[path] < min_age:
            continue
        try:
            os.rmdir(path)
            removed.append(path)
        except OSError:
            continue  # not empty, or not ours to remove - either way, left exactly as it was

    return removed


def remove_incomplete_downloads(
    incomplete_root: str,
    files: list[dict],
    remote_directory: str = "",
) -> dict:
    """
    Delete the partial files a cancelled download left in slskd's incomplete folder.

    **slskd keeps these on purpose.** It stores a partial download at
    `<incomplete>/<username>/<remote path>/<file>` and, when `retry.partial` is `Resume`, starts
    the next attempt at the partial file's length instead of from zero. So a leftover is a
    feature for a download that failed, and only junk for one you deliberately cancelled - which
    is why this runs on cancel and nowhere else, and why it does nothing at all unless
    SLSKD_INCOMPLETE_PATH has been pointed at that folder.

    Matching is by basename under the root rather than by rebuilding slskd's path, for the same
    reason find_local_file() does it: slskd sanitizes the remote path into the name on disk
    (`C:` becomes `C_`) and that mapping is its business, not ours.

    But it is STRICTER than find_local_file, deliberately. That one picks a best guess because
    guessing wrong means organizing the wrong file; here guessing wrong means DELETING someone
    else's download. A basename that appears more than once, or whose parent folder isn't the
    one this job was downloading from, is left alone - `01 - Intro.flac` is not a rare name.

    Every guard mirrors delete_album(), which is the other place in deadwax that removes data
    the user did not just ask for.
    """
    results: dict = {"removed": [], "skipped": [], "problem": None}

    if not incomplete_root:
        results["problem"] = "SLSKD_INCOMPLETE_PATH is not set"
        return results

    root = Path(incomplete_root)

    if not root.is_dir():
        results["problem"] = f"the incomplete folder isn't there: {incomplete_root}"
        return results

    for entry in files:
        remote_filename = entry.get("filename", "")
        own_directory, basename = split_remote_path(remote_filename)

        if not basename:
            continue

        #? the last component of the FILE's own remote folder, which is the directory name slskd
        #? nests the partial under - its disc folder, for a set shared one folder per disc (see
        #? find_local_file). The job's directory is only the fallback for a bare filename.
        folder = own_directory or remote_directory.replace("\\", "/")
        wanted_dir = folder.rstrip("/").rpartition("/")[2]

        matches = [p for p in root.rglob(basename) if p.is_file()]

        #? the strictness described above: only a file sitting in the folder this job was
        #? downloading from is unambiguously ours to remove
        if wanted_dir:
            matches = [p for p in matches if p.parent.name == wanted_dir]

        if not matches:
            continue

        if len(matches) > 1:
            results["skipped"].append(f"{basename} (several partial files share that name)")
            continue

        partial = matches[0]

        #? resolves both sides, so neither a symlink nor a ".." in the configured path can walk
        #? the delete out of the incomplete folder
        if not is_within(partial, root) or partial.resolve() == root.resolve():
            logger.warning(f"refused to remove {partial}, it is not inside {incomplete_root}")
            results["skipped"].append(f"{basename} (outside the incomplete folder)")
            continue

        try:
            partial.unlink()
            results["removed"].append(str(partial))
        except OSError as e:
            logger.warning(f"could not remove the partial file {partial}: {e}")
            results["skipped"].append(f"{basename} ({e})")

    #? Tidy the folders the partials sat in, innermost first. rmdir refuses a non-empty
    #? directory by construction, so anything still holding a file is left exactly as it was -
    #? the same reasoning as cleanup_source_dirs.
    for directory in sorted({Path(p).parent for p in results["removed"]},
                            key=lambda d: len(d.parts), reverse=True):
        while directory != root and is_within(directory, root):
            try:
                directory.rmdir()
            except OSError:
                break
            directory = directory.parent

    return results


#? (damaged downloads) the damaged songs the event log names one by one before "and N more"
DAMAGED_NAMED = 5


async def organize_job(job: dict, download_root: str, library_root: str, on_plan=None,
                       refused: frozenset | set = frozenset()) -> dict:
    """
    Plan then execute - a move - with the logging the UI's event log surfaces. `on_plan(plan)`,
    when given, is told the plan before anything is written - the poller marks the album folder as
    being filed, so a scan landing mid-move doesn't take it for an album moved there by hand.
    """
    label = f"{job.get('artist')} - {job.get('album')}"
    #? in a worker thread, the audio check with it (damaged downloads): an album's FLACs are read whole
    plan = await asyncio.to_thread(plan_organization, job, download_root, library_root, True, refused)

    for problem in plan["problems"]:
        logger.warning(f"{label}: {problem}", extra={"frontend": True, "src": "slskd"})

    #? (2.1.13, review) refused whole, before anything is searched, marked, moved or cleaned up: the poller says
    #? why on the row, and files it by itself once the folders are apart (refile_refused)
    if plan.get("overlap"):
        logger.error(
            f"not filing {label}: {plan['overlap']}, so filing would move music out of the library and clear "
            f"its folders. Set SLSKD_DOWNLOAD_PATH and LIBRARY_PATH to two separate folders, neither inside "
            f"the other.",
            extra={"frontend": True, "src": "slskd"},
        )
        return {"organized": 0, "tracks_organized": 0, "skipped": 0, "duplicates": 0, "failed": 0,
                "overlap": plan["overlap"], "plan": plan}

    if not plan["operations"]:
        logger.error(f"nothing to organize for {label}", extra={"frontend": True, "src": "slskd"})
        return {"organized": 0, "tracks_organized": 0, "skipped": 0, "failed": 0, "plan": plan}

    #? (2.1.13) refused before anything is marked, moved or cleaned up: the poller says why on the row
    if plan.get("read_only_dirs"):
        #? (review) each folder's own cause - a `:ro` mount, or slskd's user owning it - since the fixes differ
        logger.error(
            f"not filing {label}: deadwax can't move files out of slskd's download folder, so nothing was "
            f"moved. {'; '.join(why_cannot_move_out_of(folder) for folder in plan['read_only_dirs'])}. It is "
            f"filed by itself once that is fixed.",
            extra={"frontend": True, "src": "slskd"},
        )
        return {"organized": 0, "tracks_organized": 0, "skipped": 0, "duplicates": 0, "failed": 0,
                "read_only": list(plan["read_only_dirs"]), "plan": plan}

    #? (damaged downloads, review) not yet: slskd is still moving a song into its folder (still_arriving). Nothing is
    #? judged, marked, moved or cleaned up, and the poller plans it again at its next poll
    if plan.get("arriving"):
        logger.info(f"{label}: {len(plan['arriving'])} song(s) still being moved into slskd's folder "
                    f"({', '.join(plan['arriving'][:DAMAGED_NAMED])}) - checked and filed once they are whole",
                    extra={"src": "slskd"})
        return {"organized": 0, "tracks_organized": 0, "skipped": 0, "duplicates": 0, "failed": 0,
                "arriving": list(plan["arriving"]), "plan": plan}

    #? (damaged downloads) refused whole, before anything is marked, moved or cleaned up: the poller says which
    #? songs and why, and moves the download to its next source (poller._refuse_damaged)
    if plan.get("damaged"):
        named = ", ".join(f"{d['file']} ({d['why']})" for d in plan["damaged"][:DAMAGED_NAMED])
        more = len(plan["damaged"]) - DAMAGED_NAMED
        logger.warning(
            f"not filing {label} from {job.get('username')}: {len(plan['damaged'])} of {plan.get('songs')} song(s) "
            f"damaged - {named}{f' and {more} more' if more > 0 else ''}. Nothing was moved.",
            extra={"frontend": True, "src": "slskd"},
        )
        return {"organized": 0, "tracks_organized": 0, "skipped": 0, "duplicates": 0, "failed": 0,
                "damaged": list(plan["damaged"]), "plan": plan}

    if on_plan is not None:
        #? (damaged downloads) the poller's is a coroutine: it records that the filing itself starts now
        told = on_plan(plan)
        if inspect.isawaitable(told):
            await told
    results = await asyncio.to_thread(execute_plan, plan, job.get("release") or {})

    results["removed_dirs"] = await asyncio.to_thread(
        cleanup_source_dirs, plan, download_root, results, library_root
    )

    companions = plan.get("companion_count") or 0
    extra = f" (+{companions} cover/sidecar file(s))" if companions else ""
    logger.info(
        f"organized {results['organized']} file(s){extra} for {label} into {plan['album_dir']}",
        extra={"frontend": True, "src": "slskd"},
    )

    results["plan"] = plan
    return results
