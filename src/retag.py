"""
Applying a MusicBrainz release to an album that is already in the library.

This is the write half of the metadata manager: you pick which release an album on disk
actually is, and this rewrites its tags and re-files it under the right edition. It is the
answer to the thing that made Lidarr unusable here - not just choosing an edition at
download time, but being able to correct that choice afterwards.

It is deliberately built the same way as the organizer, for the same reason:

  plan_retag()     - works out every change. Reads, never writes. Fully testable.
  execute_retag()  - carries out exactly what the plan says, and nothing else.

That split is what makes the preview trustworthy. The interface shows the plan, and applying
runs *that* plan rather than recomputing what to do - so what you agreed to is what happens.
The desired tags come from organizer.tag_values(), shared with the download path, so a
preview cannot drift away from the write it is previewing.

Everything here is guarded on staying inside LIBRARY_PATH. This is the second piece of code
in deadwax that writes to the user's filesystem, and unlike the organizer it operates on
files the user already had rather than ones we just downloaded - so the cost of getting it
wrong is somebody's actual music collection.
"""

import os
import shutil
import stat
from pathlib import Path

from src.editions import resolve_edition_label
from src.logger import logger
from src.config import COVER_ART_SIZES
from src.library import COVER_BASENAMES, IMAGE_EXTENSIONS, find_cover_file
from src.matching import AUDIO_EXTENSIONS, file_extension, match_tracks_to_files
from src.tagkeys import easy_file
from src.whole_file import write_whole
from src.api.coverart_endpoint import DEFAULT_SIZE, extension_for
from src.organizer import (LINK_REFUSED, build_album_dirname, country_in_folder, filed_artist, is_within,
                           read_album_mbid, sanitize_filename, tag_values, write_tags)

#? Why an old cover that is a link was left where it is - the writes' LINK_REFUSED, said of a removal
LINK_NOT_REMOVED = "is a link to somewhere else, which deadwax won't remove"


def read_current_tags(path: Path) -> dict:
    """The tags a file carries now, limited to the keys a retag would touch."""
    try:
        audio = easy_file(path)
    except Exception:
        return {}

    if audio is None:
        return {}
    return current_tags_of(audio)


def current_tags_of(audio) -> dict:
    """
    read_current_tags, of a file already opened with easy_file - for a caller that must also know
    whether it opened at all (src/artist_refile.py refuses an album with a file that won't), so
    each file is read once.
    """
    current = {}
    for key in ("album", "albumartist", "artist", "date", "originaldate", "title", "tracknumber",
                "discnumber", "discsubtitle", "musicbrainz_albumid", "musicbrainz_releasegroupid",
                "musicbrainz_albumartistid", "musicbrainz_artistid",
                "releasecountry", "media", "catalognumber"):
        try:
            values = audio.get(key) or []
        except Exception:
            continue
        if values:
            #? read back the same shape tag_values writes - one value is a string, several are a
            #? list - or a file carrying two artist ids would differ from itself on every preview
            current[key] = str(values[0]) if len(values) == 1 else [str(v) for v in values]

    return current


def plan_art(entries: list[Path], release: dict, want_art: bool, cover_size: str | None = None) -> dict:
    """
    Whether this retag would put a cover in the folder, and if not, why not.

    Decided here rather than in the fetcher so the preview can say what will happen without
    a network call - downloading an image just to describe it would make previewing slow and
    would hit the Archive every time someone clicked a release.

    Never replaces existing art unless asked. Somebody's hand-picked sleeve is not ours to
    overwrite because MusicBrainz has one too; the same instinct as execute_plan refusing to
    clobber a file it didn't put there.

    Asked, a replace REMOVES the cover file it replaces (cover removal, 27 Nov - James: "Delete the
    old file") - see plan_cover_removal for the fields that say which, and remove_replaced_cover for
    the write. `cover_size` is COVER_ART_SIZE, passed in so this stays pure: it says which name the
    new cover will most likely take.

    Those fields say what a replace of this folder's cover WOULD do whether or not one is asked for -
    with the cover off, with no release id, and when a merge drops the cover - so the editor can word
    its switch before it's ticked, and Compare covers' button (the cover alone, plan_cover_art over the
    same entries) has its preview here: the two agree. Only `action` says whether this Apply fetches,
    writes or removes anything, and execute_retag reads nothing else.
    """
    existing = find_cover_file(entries)
    removal = plan_cover_removal(entries, existing, cover_size)
    existing_name = existing.name if existing else None

    if not want_art:
        return {"action": "", "reason": "", "existing": existing_name, **removal}

    if not (release.get("release_mbid") or "").strip():
        return {"action": "", "reason": "this release has no MusicBrainz id to look art up by",
                "existing": existing_name, **removal}

    if existing is not None:
        return {"action": "replace", "reason": "", "existing": existing_name, **removal}

    return {"action": "download", "reason": "", "existing": None, **removal}


def _no_removal() -> dict:
    """A plan's cover fields when there is no folder to look at (a plan that failed, a cover alone that can't run)."""
    return {"removes": None, "removes_refused": None, "removes_identity": None,
            "also_covers": [], "still_shown_first": None}

#? The sizes the Cover Art Archive answers as its own thumbnails, which it always serves as JPEGs (the comment on
#? coverart_endpoint's FULL_SIZE_FALLBACK) - so a cover asked at one is written as cover.jpg. `full` is the original
#? upload, which can be a PNG, a GIF or a WebP (MIME_EXTENSIONS), so its name isn't known until it's fetched.
THUMBNAIL_SIZES = ("250", "500", "1200")


def plan_cover_removal(entries: list[Path], existing: Path | None, cover_size: str | None = None,
                       written_name: str | None = None) -> dict:
    """
    What replacing this folder's cover would delete, and what would still be there (cover removal, 27 Nov).

    `entries` are the folder's files as the plan read them, `existing` the cover find_cover_file picks among them
    (None for a download). Writes nothing. Both plans lay these on their cover, for the preview and the write:

    - `removes`: the existing cover's name when the write will delete it, else None. Only a file named as a cover -
      its stem one of COVER_BASENAMES, in any case - and only a regular file in a folder with music directly in it.
      Named even when it's a `cover.jpg` the write may simply overwrite: the name written follows the image's type,
      known once it's fetched, so the write itself sees whether it landed on that very file.
    - `removes_refused`: why the existing cover won't be deleted - "link" (a link to somewhere else: never removed,
      never followed), "not_a_cover_name" (a folder's only image under another name - cdart.png, scan001.jpg -
      which find_cover_file shows only for want of a cover: the new `cover.*` comes before it, so it's kept) or
      "not_an_album" (no audio directly in the folder, as delete_album requires - an artist's folder, a Scans
      folder). None otherwise.
    - `removes_identity`: [st_dev, st_ino, st_size, st_mtime_ns] of the file `removes` names, from lstat now; the
      write removes it only if that is unchanged, so it is the very file this plan named.
    - `also_covers`: the folder's other images named `cover.*` in any case (sorted), which the write leaves alone -
      not `removes`, and not one that IS `cover.jpg` (on a case-insensitive disk `COVER.JPG` is), which a JPEG
      write overwrites. A refused, linked `existing` named `cover.*` is among them.
    - `still_shown_first`: those of them that will still be shown before the new cover, when its name is known -
      at 250, 500 or 1200 it is `cover.jpg` (listed under the old name when it overwrites `Cover.jpg` on a
      case-insensitive disk), and they are the ones that sort before it. None at `full`, or when the size wasn't
      given: not known until the image is. The check after the write is the final word either way.

    `written_name` (2.1.81) is the name the new cover takes when the caller already knows it - a picture of your
    own, whose bytes say what it is before anything is planned (plan_cover_upload): `cover.jpg` or `cover.png`.
    With it, `also_covers` leaves out the file that IS that name (the one the write overwrites) rather than
    `cover.jpg`'s, and `still_shown_first` is always a list. Without it the name is `cover.jpg`'s, as before.
    """
    target = written_name or "cover.jpg"
    removes = refused = identity = None

    if existing is not None:
        try:
            info = existing.lstat()
        except OSError:
            info = None

        if info is not None and stat.S_ISLNK(info.st_mode):
            refused = "link"
        elif existing.stem.casefold() not in COVER_BASENAMES:
            refused = "not_a_cover_name"
        elif not _holds_audio(entries):
            refused = "not_an_album"
        elif info is not None and stat.S_ISREG(info.st_mode):
            removes, identity = existing.name, _identity_of(info)

    also_covers = sorted(
        p.name for p in entries
        if p.stem.casefold() == "cover" and file_extension(p.name) in IMAGE_EXTENSIONS and p.name != removes
        and ((existing is not None and p == existing and refused == "link") or not _same_file(p, p.parent / target))
    )

    still_shown_first = None
    size = None if cover_size is None else str(cover_size or DEFAULT_SIZE)
    if written_name is not None or (size is not None and (size in THUMBNAIL_SIZES or size not in COVER_ART_SIZES)):
        #? (an unknown size is asked as DEFAULT_SIZE, a thumbnail - fetch_front_why)
        if existing is not None and _same_file(existing, existing.parent / target):
            listed_as = existing.name
        else:
            #? (2.1.81) or another file that IS that name on a disk that folds case - a `COVER.jpg` beside the
            #? `COVER.GIF` shown: the write lands on it and it keeps the name it has, which is where it then sorts
            listed_as = next((p.name for p in entries
                              if p.name.casefold() == target.casefold() and _same_file(p, p.parent / target)), target)
        still_shown_first = [name for name in also_covers if name < listed_as]

    return {"removes": removes, "removes_refused": refused, "removes_identity": identity,
            "also_covers": also_covers, "still_shown_first": still_shown_first}


def _holds_audio(entries) -> bool:
    return any(file_extension(p.name) in AUDIO_EXTENSIONS for p in entries)


def _identity_of(info: os.stat_result) -> list[int]:
    return [info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns]


def plan_cover_art(
    album_path: str,
    library_root: str,
    replace: bool = False,
    release_mbid: str | None = None,
    cover_size: str | None = None,
) -> dict:
    """
    Whether a cover could be saved into this album, and which release to ask for. Writes nothing.

    Separate from plan_retag because the two answer different questions. That one asks "what
    would applying this release change", and the answer is tags, a folder name and maybe a
    cover - all or nothing. This asks only "can I put a cover in here", which is the far more
    common thing to want: an album whose tags are already right and whose only gap is the
    sleeve. Wanting the picture is not a reason to rewrite twelve files and rename a folder.

    The release id comes from the album's OWN tags. That is what makes this safe to run without
    choosing anything: it fetches art for the release the album already says it is, so there is
    no judgement being made and nothing to get wrong.
    """
    directory = Path(library_root) / album_path
    entries, existing, problem = _cover_folder(album_path, library_root, replace)
    existing_name = existing.name if existing else None

    if problem:
        return {"release_mbid": None, "existing": existing_name, "action": "", **_no_removal(), "problem": problem}

    #? Normally read from the files: the point of the plain "get art" path is that it needs no
    #? decision from anyone, so it fetches art for the release the album already says it is.
    #?
    #? An explicit id overrides that, and only the editor sends one - it is showing you that
    #? release's cover beside the current one at the time, so the choice has already been made
    #? deliberately and visibly. Fetching art for a release the album is NOT is a reasonable
    #? thing to want (the tags are wrong, or you're about to apply that release anyway); doing
    #? it silently would not be.
    release_mbid = (release_mbid or "").strip() or read_album_mbid(directory)

    if not release_mbid:
        return {"release_mbid": None, "existing": existing_name, "action": "", **_no_removal(),
                "problem": "this album isn't tagged with a MusicBrainz release, so there's "
                           "nothing to look a cover up by - match it to a release first"}

    return {
        "release_mbid": release_mbid,
        "existing": existing_name,
        "action": "replace" if existing is not None else "download",
        #? what save_cover_art deletes once the new one is written, and what stays - plan_cover_removal's fields,
        #? which a retag's plan lays on its cover too
        **plan_cover_removal(entries, existing, cover_size),
        "problem": None,
    }


#? What a cover alone says of a folder it won't write into: outside LIBRARY_PATH, not a folder, or the library itself
NOT_IN_THE_LIBRARY = "that album is not inside the library"


def _is_the_library(directory: Path, root: Path) -> bool:
    """Whether `directory` is LIBRARY_PATH itself - `.`, `A/..`, a link inside the library that leads back to it.
    One that can't be resolved counts as it: a cover is never written where that can't be told."""
    try:
        return directory.resolve() == root.resolve()
    except (OSError, RuntimeError):
        return True


def _cover_folder(album_path: str, library_root: str, replace: bool) -> tuple[list[Path], Path | None, str | None]:
    """
    The folder a cover alone would be saved into, as both of its plans read it (plan_cover_art, plan_cover_upload):
    its files, the cover find_cover_file picks among them, and why no cover can be saved there - or None.

    The refusals, in order: a folder that isn't one inside the library, or is the library itself (2.1.81 - an
    album is a folder in it, and until then /art/fetch could be sent `.` and write a cover.jpg into LIBRARY_PATH);
    one that can't be read; and a cover already there with no `replace` asked (its `existing` is still answered,
    so the caller can name it). Writes nothing.
    """
    root = Path(library_root)
    directory = root / album_path

    if not album_path or not is_within(directory, root) or not directory.is_dir() or _is_the_library(directory, root):
        return [], None, NOT_IN_THE_LIBRARY

    try:
        entries = sorted(p for p in directory.iterdir() if p.is_file())
    except OSError as e:
        return [], None, f"could not read the album folder: {e}"

    existing = find_cover_file(entries)
    if existing is not None and not replace:
        return entries, existing, f"this album already has {existing.name}"

    return entries, existing, None


#? A picture of your own (2.1.81): what it may be, told by its first bytes and by nothing a request says about it -
#? and so the name it is saved under, through extension_for: cover.jpg or cover.png.
UPLOAD_SIGNATURES = (
    (bytes([0xFF, 0xD8, 0xFF]), "image/jpeg"),
    (bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]), "image/png"),
)
UPLOAD_MIMES = tuple(mime for _, mime in UPLOAD_SIGNATURES)
NOT_A_PICTURE = "that isn't a JPEG or a PNG, the two kinds of picture deadwax takes"


def uploaded_picture_type(data: bytes) -> str | None:
    """
    "image/jpeg" or "image/png" for a picture of your own, by its first bytes - a JPEG's FF D8 FF, a PNG's
    eight-byte signature - or None for anything else. Pure.

    Never by the Content-Type or a file name sent with it: those are whatever the sender typed, and the type decides
    the name of a file written into the library. It says what the bytes begin as, not that the picture is whole or
    sound: deadwax has no imaging library, and saves it byte for byte.
    """
    for signature, mime in UPLOAD_SIGNATURES:
        if data[:len(signature)] == signature:
            return mime
    return None


def picture_type(data: bytes) -> str | None:
    """
    (3.0.1) What a playlist's picture may be, by its first bytes as uploaded_picture_type tells an album's cover -
    the same JPEG and PNG, and the two more Navidrome decodes: a GIF's "GIF87a" or "GIF89a", a WebP's "RIFF", four
    bytes of length, "WEBP". None for anything else. Pure, and says no more than what the bytes begin as.
    """
    if data[:6] in (b"GIF87a", b"GIF89a"):
        return "image/gif"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp"
    return uploaded_picture_type(data)


def plan_cover_upload(album_path: str, library_root: str, replace: bool = False, mime: str | None = None) -> dict:
    """
    Whether a picture of your own could be saved as this album's cover, and what that would do. Writes nothing.

    The cover alone's second source (2.1.81): plan_cover_art fetches the cover of the release the album says it
    is, and this takes one the person chose themselves - so there is no release to read and nothing to look up.
    `mime` is uploaded_picture_type's answer for the picture's bytes, which is what names the file
    (`name`: cover.jpg or cover.png) before anything is written. save_cover_art is handed this plan, as it is
    plan_cover_art's.

    The guards are plan_cover_art's (_cover_folder: a folder inside LIBRARY_PATH and not the library itself,
    readable, and `replace` asked when a cover is there, in the same words), and two of its own:

    - a picture that is a JPEG or a PNG (NOT_A_PICTURE otherwise);
    - `name` not a link to somewhere else (LINK_REFUSED). save_cover_art refuses to write through one, and here
      the name is known at the plan, so the plan says it rather than the write finding it.

    plan_cover_removal's fields are laid on it with the name known, so `still_shown_first` is always a list here.
    """
    refused = {"name": None, "existing": None, "action": "", **_no_removal()}
    directory = Path(library_root) / album_path

    entries, existing, problem = _cover_folder(album_path, library_root, replace)
    existing_name = existing.name if existing else None
    if problem:
        return {**refused, "existing": existing_name, "problem": problem}

    if mime not in UPLOAD_MIMES:
        return {**refused, "existing": existing_name, "problem": NOT_A_PICTURE}

    name = f"cover.{extension_for(mime)}"
    if (directory / name).is_symlink():
        return {**refused, "existing": existing_name, "problem": f"{name} {LINK_REFUSED}"}

    return {
        "name": name,
        "existing": existing_name,
        "action": "replace" if existing is not None else "download",
        **plan_cover_removal(entries, existing, written_name=name),
        "problem": None,
    }


def save_cover_art(album_path: str, library_root: str, art: tuple[bytes, str], plan: dict | None = None) -> dict:
    """
    Write a cover into an album folder, and touch nothing else.

    The whole point of this function is what it does NOT do: no tags, no rename, no companion
    files. It is the third writer to the user's filesystem and by far the narrowest, which is
    why it takes the bytes already downloaded rather than fetching them - the same split
    execute_retag uses, so this module stays testable without a network.

    Containment is re-checked here rather than trusted from the plan, for the reason the retag
    endpoint recomputes its plan: a path that arrived over the wire is not evidence.

    `plan` is plan_cover_art's own (or plan_cover_upload's, for a picture of your own - 2.1.81), made by the
    caller from the folder (cover removal, 27 Nov): its
    `removes` is the cover a replace deletes once this one is written - see remove_replaced_cover.
    Without one nothing is removed. `problem` is a save that failed, and wrote nothing; `problems` what
    a save that worked has to say about the old cover.
    """
    root = Path(library_root)
    directory = root / album_path

    #? (2.1.81) and never the library itself, as the plans refuse it (_cover_folder)
    if not album_path or not is_within(directory, root) or not directory.is_dir() or _is_the_library(directory, root):
        return {"written": None, "removed": None, "problem": NOT_IN_THE_LIBRARY, "problems": []}

    name = f"cover.{extension_for(art[1])}"
    #? (2.0.0-player.65) a cover.jpg that is a symlink would be written wherever it points
    if (directory / name).is_symlink():
        return {"written": None, "removed": None, "problem": f"{name} {LINK_REFUSED}", "problems": []}

    try:
        write_whole(directory / name, art[0])
    except OSError as e:
        logger.error(f"could not write cover art into {directory}: {e}")
        #? and nothing removed: the old cover goes only once the new one is on disk
        return {"written": None, "removed": None, "problem": f"could not save the cover: {e}", "problems": []}

    logger.info(f"saved {name} into {directory.name}", extra={"frontend": True})
    removed, problems = remove_replaced_cover(directory, directory / name, plan, library_root)
    return {"written": name, "removed": removed, "problem": None, "problems": problems}


#? Why a cover was left in a folder with no music directly in it: an artist's folder, a Scans folder
NOT_AN_ALBUM = "the folder holds no music of its own, so it isn't taken for an album"


def remove_replaced_cover(directory: Path, written: Path, plan: dict | None, library_root: str | Path | None,
                          dry_run: bool = False) -> tuple[str | None, list[str]]:
    """
    After a cover is written into `directory` as `written`: delete the cover file the plan said it
    replaces, then check the new one is the cover now shown. (The name removed or None, problems.)

    `plan` is the plan's cover (plan_cover_removal's fields, beside `existing`). Both writers call it
    once their write has worked, and only then - a write that failed has returned before it, so the old
    cover stays. Every guard is checked again here, at the write, rather than trusted from the plan, as
    delete_album's are (there is no undo):

    - a bare name of a file directly in the album's folder: never a path, a subfolder's file or the
      folder itself;
    - the album's folder inside LIBRARY_PATH, and not the library itself;
    - audio directly in that folder, as delete_album requires (NOT_AN_ALBUM);
    - a regular file with an image extension, read with lstat: a link is refused and said
      (LINK_NOT_REMOVED), never followed;
    - still there: one already gone is said, and is no error;
    - never the file just written - the same name, or the same file under another name (a hard link,
      or `Cover.jpg` on a case-insensitive disk, where it IS `cover.jpg`): that one was overwritten;
    - the very file the plan saw: its `removes_identity` (device, inode, size, mtime) unchanged;
    - with the new cover there to see;
    - and synced to disk, the file and then its folder (_sync_to_disk), before the old one is unlinked.

    What the plan refused (`removes_refused` "link" or "not_an_album") is said here too, in the same
    words; "not_a_cover_name" needs no words - the new cover is shown before that image, and it stays.

    Only the one file named is ever removed. Another cover that still outranks the new one in
    find_cover_file (a `cover.jpeg` beside a new `cover.jpg`) is reported, never removed as well. A
    failed removal is a problem in words, never a crash and never a reason to undo the tags. A dry run
    makes every check but the unlink, and looks at the folder as the write would leave it.
    """
    plan = plan or {}
    said = f"{written.name} would be saved" if dry_run else f"saved {written.name}"

    try:
        entries = [p for p in directory.iterdir() if p.is_file()]
    except OSError:
        entries = None

    removed, problem = None, None
    removes, refused, existing = plan.get("removes"), plan.get("removes_refused"), plan.get("existing")
    if removes:
        removed, problem = _remove_one(directory, written, removes, plan.get("removes_identity"), entries,
                                       library_root, said, dry_run)
    elif refused == "link" and existing:
        problem = f"{said}, but the old {existing} {LINK_NOT_REMOVED}"
    elif refused == "not_an_album" and existing:
        problem = f"{said}, but the old {existing} was left where it is - {NOT_AN_ALBUM}"
    problems = [problem] if problem else []

    shown = _shown_instead(entries, written, removed, dry_run)
    if shown:
        problems.append(f"{said}, but {shown} is still shown first - another cover in the album's folder, "
                        f"left as it was")

    #? in the event log too: the cover alone's answer is drawn as one line, which may not show these
    if not dry_run:
        for line in problems:
            logger.warning(f"{directory.name}: {line}", extra={"frontend": True})

    return removed, problems


def _remove_one(directory: Path, written: Path, name: str, identity, entries: list[Path] | None,
                library_root: str | Path | None, said: str, dry_run: bool) -> tuple[str | None, str | None]:
    """remove_replaced_cover's one removal, behind every guard it lists. (The name removed or None, a problem.)"""
    left = f"{said}, but the old {name} was left where it is"
    old = directory / name

    if Path(name).name != name or name in (".", "..") or old.parent != directory:
        return None, f"{left} - it isn't a file in the album's own folder"

    try:
        inside = (library_root is not None and str(library_root) != "" and is_within(directory, Path(library_root))
                  and directory.resolve() != Path(library_root).resolve())
    except OSError:
        inside = False
    if not inside:
        return None, f"{left} - the album isn't inside the library"

    if entries is None:
        return None, f"{left} - the album's folder couldn't be read"
    if not _holds_audio(entries):
        return None, f"{left} - {NOT_AN_ALBUM}"

    try:
        info = old.lstat()
    except FileNotFoundError:
        return None, f"{said} - the old {name} was already gone, so there was nothing to remove"
    except OSError as e:
        return None, f"{left}: {e.strerror or e}"

    if stat.S_ISLNK(info.st_mode):
        return None, f"{said}, but the old {name} {LINK_NOT_REMOVED}"
    if not stat.S_ISREG(info.st_mode) or file_extension(name) not in IMAGE_EXTENSIONS:
        return None, f"{left} - it isn't an image file"

    #? overwritten in place, so it IS the new cover now - asked before the identity, which the write just changed
    if old == written or _same_file(old, written):
        return None, None

    if identity is None or list(identity) != _identity_of(info):
        return None, f"{left} - it changed while the new cover was being fetched"

    if dry_run:
        return name, None

    try:
        there = stat.S_ISREG(written.lstat().st_mode)
    except OSError:
        there = False
    if not there:
        return None, f"{left} - the new cover couldn't be found after saving it"

    #? the new cover on disk before the old one goes: without it a power cut in the seconds after could leave an empty
    #? cover.jpg and no old cover (the review of the cover removal, on speed)
    unsynced = _sync_to_disk(written, directory)
    if unsynced:
        logger.error(f"could not sync the new cover {written.name} in {directory} to disk: {unsynced}")
        return None, f"{left} - the new cover couldn't be made safe on disk first: {unsynced}"

    try:
        old.unlink()
    except OSError as e:
        logger.error(f"could not remove the old cover {name} from {directory}: {e}")
        return None, f"{said}, but the old {name} couldn't be removed: {e.strerror or e}"

    logger.info(f"removed the old cover {name} from {directory.name} - {written.name} replaces it",
                extra={"frontend": True})
    return name, None


def _sync_to_disk(written: Path, directory: Path) -> str | None:
    """
    fsync the new cover, then its folder, so both its bytes and its entry are on disk before the old cover is
    unlinked. (Why it couldn't, or None.) The file's sync is required - without it nothing is removed. The folder's
    is as well as the filesystem allows: not every one can sync a folder, and refusing there would keep old covers
    for good on such a disk.
    """
    try:
        fd = os.open(written, os.O_RDONLY)
    except OSError as e:
        return e.strerror or str(e)
    try:
        os.fsync(fd)
    except OSError as e:
        return e.strerror or str(e)
    finally:
        os.close(fd)

    try:
        fd = os.open(directory, os.O_RDONLY)
    except OSError:
        return None
    try:
        os.fsync(fd)
    except OSError:
        pass
    finally:
        os.close(fd)
    return None


def _shown_instead(entries: list[Path] | None, written: Path, removed: str | None, dry_run: bool) -> str | None:
    """
    The cover find_cover_file shows instead of the one just written, if it isn't that one - over the folder's
    listing taken after the write and before the removal, so without the file removed.
    """
    if entries is None:
        return None

    entries = [p for p in entries if p.name != removed]
    if dry_run:
        #? nothing was written or removed: the folder as the write would leave it
        entries = [p for p in entries if p.name != written.name] + [written]

    shown = find_cover_file(sorted(entries))
    if shown is None or shown == written or _same_file(shown, written):
        return None
    return shown.name


def _same_file(a: Path, b: Path) -> bool:
    try:
        return os.path.samefile(a, b)
    except OSError:
        return False


def plan_retag(album_path: str, release: dict, library_root: str, want_art: bool = False,
               cover_size: str | None = None) -> dict:
    """
    Everything applying `release` to the album at `album_path` would change. Touches nothing.

    `album_path` is relative to LIBRARY_PATH, as the scanner reports it.

    Track matching reuses matching.match_tracks_to_files - the same greedy title matcher the
    download path uses to decide which file is which track. Reusing it means a retag maps
    files to a tracklist exactly the way the original download did, rather than inventing a
    second answer that could disagree.
    """
    root = Path(library_root)
    source = root / album_path

    problems: list[str] = []

    if not album_path or not is_within(source, root) or not source.is_dir():
        return _empty_plan(album_path, "that album is not inside the library")

    try:
        entries = sorted(p for p in source.iterdir() if p.is_file())
    except OSError as e:
        return _empty_plan(album_path, f"could not read the album folder: {e}")

    audio_files = [p for p in entries if file_extension(p.name) in AUDIO_EXTENSIONS]

    if not audio_files:
        return _empty_plan(album_path, "no audio files in that folder")

    #? match_tracks_to_files keys on "filename", the same shape the slskd path passes it
    mapping = match_tracks_to_files(
        release.get("tracks") or [],
        [{"filename": p.name} for p in audio_files],
    )
    track_by_filename = {
        entry["file"]["filename"]: entry["track"] for entry in mapping.values()
    }

    changes = []
    #? the disc each file says it is on now - which disc a folder holds when the tracklist
    #? couldn't match its files by name (a merge needs to know, see _plan_merge)
    tagged_discs: set[int] = set()
    for path in audio_files:
        track = track_by_filename.get(path.name)
        #? read first: whether a stray disc number needs correcting depends on what is there
        current = read_current_tags(path)
        if (disc := _disc_number(current.get("discnumber"))):
            tagged_discs.add(disc)
        desired = tag_values(release, track, current)

        differing = {
            key: {"from": current.get(key, ""), "to": value}
            for key, value in desired.items()
            if current.get(key, "") != value
        }

        changes.append({
            "filename": path.name,
            #? surfaced so the interface can show which files the tracklist didn't reach.
            #? An unmatched file keeps its title and number rather than being given a
            #? made-up one - a wrong track number is worse than none, same as the organizer.
            "matched": track is not None,
            "track_title": (track or {}).get("title", ""),
            "track_position": (track or {}).get("position"),
            "track_disc": (track or {}).get("disc"),
            "track_disc_position": (track or {}).get("disc_position"),
            #? the matched track WHOLE, which execute_retag writes: the tags above were computed
            #? from all of it. Rebuilt from the fields above alone, the write lost the track's own
            #? artist and ids, and a compilation previewed as Portishead and Björk was written as
            #? "Various Artists" on both (fixed v1.0.10)
            "track": track,
            "changes": differing,
        })

    unmatched = [c["filename"] for c in changes if not c["matched"]]
    if unmatched:
        #? (2.0.8, UX batch 5) "1 file", "2 files" - never "file(s)" - and a sentence; the editor draws every
        #? problem as one (MetadataEditor's asSentence)
        problems.append(
            f"{len(unmatched)} {'file' if len(unmatched) == 1 else 'files'} didn't match the tracklist and "
            f"will keep {'its' if len(unmatched) == 1 else 'their'} existing title and track number"
        )

    expected = len(release.get("tracks") or [])
    if expected and expected != len(audio_files):
        problems.append(
            f"this release has {expected} {'track' if expected == 1 else 'tracks'} but the folder has "
            f"{len(audio_files)} - check it's the right edition"
        )

    target, move_problem, existing = _resolve_target(root, source, release)
    merge = None
    if existing is not None:
        #? the folder this release belongs in is already there - which, for one disc of a set
        #? split across folders, is where the other discs are (v0.9.13)
        merge = _plan_merge(existing, entries, audio_files, release, changes, tagged_discs)
        if merge["ok"]:
            target, move_problem = existing, ""
            #? the count check above assumed this folder should hold the whole release
            problems[:] = [p for p in problems if not p.startswith("this release has")]
        else:
            move_problem = merge["problem"]
    if move_problem:
        problems.append(move_problem)

    art = plan_art(entries, release, want_art, cover_size)
    if merge and merge["ok"] and merge["detail"]["has_cover"] and art["action"]:
        #? the cover is dropped, so nothing is fetched or removed - and the removal fields stay, saying (as with the
        #? cover off) what replacing this folder's cover would do: the cover alone still can (cover removal, 27 Nov)
        art = {**art, "action": "", "reason": ""}
    if art["reason"]:
        problems.append(art["reason"])

    return {
        "album_path": album_path,
        "source": str(source),
        "target": str(target) if target else None,
        #? carried so execute_retag can tell whether the folder a move emptied is inside the
        #? library and is not the library itself - the same guards delete_album uses
        "library_root": str(root),
        "target_path": str(target.relative_to(root)) if target else None,
        "moves": bool(target and target != source),
        #? moving INTO an existing folder of the same release rather than renaming this one to
        #? it - the discs of a set stored one folder per disc (v0.9.13). See _plan_merge.
        "merge": bool(merge and merge["ok"]),
        "merge_detail": merge["detail"] if merge and merge["ok"] else None,
        "edition_label": resolve_edition_label(release, with_country=country_in_folder()),
        "files": changes,
        "changed_file_count": sum(1 for c in changes if c["changes"]),
        "file_count": len(audio_files),
        "matched_tracks": len(mapping),
        "expected_tracks": expected,
        "art": art,
        "problems": problems,
        #? a plan with nothing to do is still a valid plan; the interface says so rather
        #? than offering an apply button that would be a no-op
        "empty": (
            not any(c["changes"] for c in changes)
            and not (target and target != source)
            and not art["action"]
        ),
    }


def _empty_plan(album_path: str, problem: str) -> dict:
    return {
        "album_path": album_path, "source": None, "target": None, "target_path": None,
        "library_root": None,
        "moves": False, "merge": False, "merge_detail": None,
        "edition_label": "", "files": [], "changed_file_count": 0,
        "file_count": 0, "matched_tracks": 0, "expected_tracks": 0,
        "art": {"action": "", "reason": "", "existing": None, **_no_removal()},
        "problems": [problem], "empty": True,
    }


def _resolve_target(root: Path, source: Path, release: dict) -> tuple[Path | None, str, Path | None]:
    """
    Where the album should live once it carries this release, why it might not move, and - when
    the reason is that the folder already exists - that folder, for _plan_merge to look at.

    Uses the organizer's own build_album_dirname, so an album corrected by hand ends up named
    exactly as one downloaded fresh would have been - the folder layout stays one convention
    rather than two.
    """
    artist = sanitize_filename(filed_artist(release), "Unknown Artist")
    target = root / artist / build_album_dirname(release)

    if target == source:
        return source, "", None

    if not is_within(target, root):
        return None, "the new name would fall outside the library", None

    if target.exists():
        #? never merge two albums together, even if they look like the same release - except
        #? for the one case _plan_merge can prove is safe. The user can rename by hand if
        #? that's really what they want.
        return None, f"'{target.name}' already exists, so the folder will be left where it is", target

    return target, "", None


def _disc_number(value) -> int | None:
    text = str(value[0] if isinstance(value, list) else value or "").split("/")[0].strip()
    return int(text) if text.isdigit() else None


def _plan_merge(existing: Path, entries: list[Path], audio_files: list[Path], release: dict,
                changes: list[dict], tagged_discs: set[int] | None = None) -> dict:
    """
    Whether this folder can be merged INTO `existing` - {ok, problem, detail}.

    Albums stored one folder per disc (`Album (Disc 1)`, `Album (Disc 2)`) are one release in
    two places, and applying it to the second used to be refused because the first had already
    taken the folder name. Merging is what they want - one folder per release is the library's
    convention - and it is only allowed when all three of these hold, because moving files into
    an album that isn't this one would be far worse than leaving them where they are:

    - every audio file already there is tagged with THIS release's id - it IS this release;
    - the discs this folder holds (as matched to the tracklist) and the discs already there
      don't overlap - it is another part of it, not a second copy;
    - no audio file here has the same name as one there. Nothing is ever overwritten; a
      same-named cover or .lrc is left behind instead, and said so.
    """
    release_id = (release.get("release_mbid") or "").strip()
    refused = f"'{existing.name}' already exists, so the folder will be left where it is"

    if not release_id or len({t.get("disc") for t in release.get("tracks") or [] if t.get("disc")}) < 2:
        return {"ok": False, "problem": refused, "detail": None}

    try:
        there = sorted(p for p in existing.iterdir() if p.is_file())
    except OSError as e:
        return {"ok": False, "problem": f"could not read '{existing.name}': {e}", "detail": None}

    there_audio = [p for p in there if file_extension(p.name) in AUDIO_EXTENSIONS]
    there_tags = [read_current_tags(p) for p in there_audio]
    if not there_audio or any(t.get("musicbrainz_albumid") != release_id for t in there_tags):
        return {"ok": False, "problem": f"{refused} - it holds a different album or edition", "detail": None}

    discs_there = {d for d in (_disc_number(t.get("discnumber")) for t in there_tags) if d}
    #? the tracklist's word where it matched the files, the files' own disc tags where it didn't
    discs_here = ({c["track_disc"] for c in changes if c.get("matched") and c.get("track_disc")}
                  or set(tagged_discs or ()))
    if not discs_here or not discs_there:
        return {"ok": False, "problem": f"{refused} - which disc each folder holds can't be told",
                "detail": None}
    if discs_here & discs_there:
        return {"ok": False, "problem": f"{refused} - it already holds the same disc", "detail": None}

    names_there = {p.name for p in there}
    clashes = [p.name for p in audio_files if p.name in names_there]
    if clashes:
        return {"ok": False,
                "problem": f"{refused} - {len(clashes)} file {'name here is' if len(clashes) == 1 else 'names here are'} already taken there "
                           f"({', '.join(clashes[:3])})",
                "detail": None}

    kept_back = [p.name for p in entries if p not in audio_files and p.name in names_there]
    return {"ok": True, "problem": "", "detail": {
        "into": existing.name,
        #? the album it joins already has its picture - fetching one here would only be left
        #? behind by the merge (a cover.jpg of that name is already there)
        "has_cover": bool(find_cover_file(there)),
        "discs_here": sorted(discs_here),
        "discs_there": sorted(discs_there),
        #? a cover, .lrc or log that would collide - the one already there is kept
        "kept_back": kept_back,
    }}


def _tidy_emptied_artist(artist_dir: Path, library_root: str | None) -> None:
    """
    Remove the artist folder a move just emptied - their last album left it behind.

    Re-filing an album under the artist's current name (v0.6.18) is what makes this common:
    the last album moves from `Kanye West/` to `Ye/` and the old folder stays for ever,
    empty. Asked for in v0.6.20 alongside the download folders.

    `rmdir`, never `rmtree`: it refuses a non-empty folder by construction, so another album,
    a stray cover or anything else the user keeps there means the folder stays and nothing is
    weighed up. Inside the library and never the library itself, as delete_album requires.
    """
    if not library_root:
        return

    root = Path(library_root)

    try:
        if artist_dir.resolve() == root.resolve() or not is_within(artist_dir, root):
            return

        artist_dir.rmdir()
        logger.info(f"removed the now-empty {artist_dir.name}", extra={"frontend": True})

    except OSError:
        #? not empty, or not ours to remove. Either way it stays, and that is not a problem
        #? worth reporting - the album itself moved.
        pass


#? The tags Navidrome builds an album's and a track's id from, with its default persistent ids:
#? `musicbrainz_albumid|albumartistid,album,...` and `musicbrainz_trackid|albumid,discnumber,
#? tracknumber,title` (deadwax never writes the release-track id, so its tracks use the second).
PLAYER_ID_TAGS = frozenset({"musicbrainz_albumid", "title", "tracknumber", "discnumber"})

#? With no release id, Navidrome's album id falls back to `albumartistid,album,albumversion,
#? releasedate` - so for an apply naming no release, those tags are ids too (v1.0.2).
NO_MBID_ID_TAGS = frozenset({"album", "albumartist", "musicbrainz_albumartistid", "date"})


def changes_player_ids(plan: dict, release: dict | None = None) -> bool:
    """
    Whether applying this plan changes a tag a player keys its ids on AND moves the folder.

    Navidrome follows an album across a rename (same tags, new path) and across a retag (new
    tags, same path), carrying every user's plays, ratings, favourites and playlist entries. Both
    at once, in one scan, it can't pair up: the old ids go missing with everything on them. So
    only this case needs the tags written, a pause for Navidrome to see them, and then the rename.
    """
    if not (plan.get("moves") and plan.get("target")):
        return False
    watched = PLAYER_ID_TAGS if (release or {}).get("release_mbid") else PLAYER_ID_TAGS | NO_MBID_ID_TAGS
    return any(watched & set(entry.get("changes") or {}) for entry in plan.get("files") or [])


def execute_retag(
    plan: dict,
    release: dict,
    mode: str = "dry_run",
    art: tuple[bytes, str] | None = None,
    move: bool = True,
) -> dict:
    """
    Carry out a plan. `dry_run` reports what it would do and touches nothing.

    Tags are written before the folder moves, so a failure part-way leaves the album where
    the plan said it was rather than half-moved somewhere the interface isn't looking.
    `move=False` stops there, for a caller that renames separately with move_retagged() once a
    player has had time to see the new tags (see changes_player_ids).

    `art` is passed in already downloaded rather than fetched here, deliberately: this module
    writes to the user's filesystem and nothing else, and giving it a network dependency
    would make it untestable without one. The caller does the fetching.
    """
    results = {
        "mode": mode,
        "dry_run": mode != "apply",
        "tagged": 0,
        "failed": 0,
        "moved_to": None,
        "art_written": None,
        #? (cover removal, 27 Nov) the old cover file the new one replaced and deleted - plan["art"]["removes"],
        #? once its write worked and every guard held again; None when nothing was removed
        "art_removed": None,
        "problems": list(plan.get("problems") or []),
    }

    if plan.get("source") is None:
        return results

    source = Path(plan["source"])

    for entry in plan["files"]:
        if not entry["changes"]:
            continue

        path = source / entry["filename"]

        if results["dry_run"]:
            results["tagged"] += 1
            continue

        try:
            #? the very track the plan's tags were computed from, so the write is the preview
            write_tags(path, release, entry.get("track") if entry["matched"] else None)
            results["tagged"] += 1

        except Exception as e:
            logger.error(f"could not retag {entry['filename']}: {e}")
            results["failed"] += 1

    #? Before any move, so the write and the folder rename can't disagree about where the
    #? album is. The cover goes in as a plain file rather than being embedded in every
    #? track: it is what find_cover_file() prefers, what the organizer already copies across
    #? as a companion, and what every other music tool expects to find.
    art_plan = plan.get("art") or {}
    art_action = art_plan.get("action")

    if art_action and (art is not None or results["dry_run"]):
        name = f"cover.{extension_for(art[1])}" if art else "cover.jpg"

        if (source / name).is_symlink():
            #? (2.0.0-player.65) never written through: it would land wherever the link points - and a dry run says
            #? so too, since it runs the identical plan and only declines to act
            said = ("tags would be written but the cover art wouldn't be saved" if results["dry_run"]
                    else "tags were written but the cover art wasn't saved")
            results["problems"].append(f"{said}: {name} {LINK_REFUSED}")

        elif results["dry_run"]:
            results["art_written"] = name
            results["art_removed"], problems = remove_replaced_cover(
                source, source / name, art_plan, plan.get("library_root"), dry_run=True)
            results["problems"].extend(problems)

        else:
            try:
                #? same-named art is overwritten; a cover under another name is the plan's `removes`, deleted
                #? below once this has worked (cover removal, 27 Nov)
                write_whole(source / name, art[0])
            except OSError as e:
                logger.error(f"could not write cover art into {source}: {e}")
                results["problems"].append(f"tags were written but the cover art could not be saved: {e}")
            else:
                results["art_written"] = name
                logger.info(f"wrote {name} into {source.name}", extra={"frontend": True})
                #? only here, with the new cover on disk: a write that failed has removed nothing
                results["art_removed"], problems = remove_replaced_cover(
                    source, source / name, art_plan, plan.get("library_root"))
                results["problems"].extend(problems)

    elif art_action and art is None and not results["dry_run"]:
        results["problems"].append("no cover art was available for that release")

    if move:
        move_retagged(plan, results)

    return results


def move_retagged(plan: dict, results: dict) -> dict:
    """The second half of an apply: rename or merge the folder the plan names. Updates `results`."""
    source = Path(plan["source"]) if plan.get("source") else None

    if source is not None and plan.get("moves") and plan.get("target"):
        target = Path(plan["target"])

        if results["dry_run"]:
            results["moved_to"] = str(target)

        elif results["failed"]:
            #? moving after a partial failure would scatter one album across two folders
            results["problems"].append("left the folder in place because some files failed")

        elif plan.get("merge"):
            _merge_into(source, target, plan, results)

        elif target.exists():
            #? It wasn't there when the plan was made - another apply or a download filed it during
            #? the pause before the rename (v1.0.2). shutil.move would put this album INSIDE it.
            results["problems"].append(
                f"tags were written, but {target.name} appeared while waiting to rename, so the "
                f"folder was left in place - open it in the editor again to merge or rename it"
            )

        else:
            try:
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.move(str(source), str(target))
                results["moved_to"] = str(target)
                logger.info(
                    f"re-filed {source.name} as {target.name}",
                    extra={"frontend": True},
                )
                _tidy_emptied_artist(source.parent, plan.get("library_root"))
            except Exception as e:
                logger.error(f"could not move {source} to {target}: {e}")
                results["problems"].append(f"tags were written but the folder could not be renamed: {e}")

    return results


#? Why a folder was left where it was when Navidrome never got round to scanning its new tags.
RENAME_HELD = (
    "tags were written, but Navidrome hasn't finished a scan since, so the folder was left in "
    "place - renaming it now would have Navidrome see new tags and a new name at once and drop "
    "every user's plays and favourites on it. Apply it again once Navidrome has scanned: deadwax "
    "checks with Navidrome first, and renames it then"
)

#? ...and when Navidrome couldn't be reached at all. A Navidrome that isn't answering may be
#? restarting, and the scan it starts with would see a rename made now together with the tags.
RENAME_UNREACHABLE = (
    "tags were written, but Navidrome couldn't be reached, so the folder was left in place - "
    "renaming it now would have Navidrome's next scan see new tags and a new name at once and drop "
    "every user's plays and favourites on it. Apply it again once Navidrome is back and has "
    "scanned: deadwax checks with Navidrome first, and renames it then"
)


def hold_back_rename(results: dict, unreachable: bool = False) -> dict:
    """
    The second half of an apply, declined: the folder stays where it is and `results` say why.

    For when the route asked Navidrome and no scan finished within the cap, or Navidrome couldn't
    be reached (v1.0.3). Renaming anyway would be the one-step apply the two steps exist to avoid;
    leaving it costs a second click once Navidrome has caught up. That apply writes no id tags -
    they match already - but the route remembers the hold and asks Navidrome again before it
    renames, rather than taking the matching tags as a sign Navidrome has seen them.
    """
    results["problems"].append(RENAME_UNREACHABLE if unreachable else RENAME_HELD)
    results["rename_held"] = True
    return results


def _merge_into(source: Path, target: Path, plan: dict, results: dict) -> None:
    """
    Move this folder's files into the existing folder of the same release, then remove this one.

    File by file, never overwriting - _plan_merge proved no audio collides, and anything else
    that would (a second cover.jpg, say) stays behind, keeping this folder too, and is reported.
    The folder is removed with rmdir, so it goes only once nothing is left in it.
    """
    left: list[str] = []
    try:
        for path in sorted(p for p in source.iterdir() if p.is_file()):
            destination = target / path.name
            if destination.exists():
                left.append(path.name)
                continue
            shutil.move(str(path), str(destination))
    except OSError as e:
        logger.error(f"could not merge {source} into {target}: {e}")
        results["problems"].append(f"tags were written but merging into {target.name} stopped part-way: {e}")
        return

    results["moved_to"] = str(target)
    results["merged"] = True
    logger.info(f"merged {source.name} into {target.name}", extra={"frontend": True})

    if left:
        results["problems"].append(
            f"kept {', '.join(left)} in {source.name} - {target.name} already has a file of that name")
        return

    try:
        source.rmdir()
        _tidy_emptied_artist(source.parent, plan.get("library_root"))
    except OSError:
        results["problems"].append(f"merged, but {source.name} still holds something, so it stays")
