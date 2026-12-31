"""
A small file written into the library WHOLE or not at all (3.0.28): a cover, an artist picture, CD art,
a .lrc.

Until 3.0.28 those five writes (retag.py's two covers, artist_art.py, disc_art.py, lyrics.py) wrote
straight onto the name they were for. A disk that filled part-way, or deadwax stopped mid-write, left a
file cut short under the real name - and it was two faults at once:

  - a cover being replaced under the SAME name was destroyed by the write that failed, where the rule is
    that a failed write removes nothing;
  - the cut-short file was there, so the next Save or Get with Replace off took it as "already there" and
    never mended it.

write_whole() writes under a temporary name in the same folder and renames it over the real one, which
a filesystem does in one step: a reader (Navidrome's scan, deadwax's own) sees the old file or the new
one, never part of one.

The temporary name is `.deadwax-<16 hex>.part`:
  - a dot first, and `.part` last, so nothing that looks for `cover.*`, `artist.*`, `disc*.*` or a song's
    .lrc - Navidrome's globs, deadwax's own readers by stem - can take it for the picture;
  - NOT made from the real name: a song's .lrc is as long as its song's name, and adding to a name already
    near a filesystem's 255 bytes would refuse a write that worked before.

What is accepted: deadwax stopped dead between the write and the rename leaves one such file in the
folder. Nothing reads it; it is named so whoever finds it knows whose it is. Nothing here looks for old
ones (an artist folder holding one is not removed by a re-file's rmdir until it is deleted by hand).
"""

import os
import secrets
import stat
from pathlib import Path

PART_PREFIX = ".deadwax-"
PART_SUFFIX = ".part"


def write_whole(target: Path, data: bytes) -> None:
    """
    `data` as the file at `target`, whole: written beside it under a temporary name, then renamed over it.
    Raises OSError as a plain write would, and names `target` in it, never the temporary file - the words
    reach whoever pressed Save. When it raises, `target` is as it was and the temporary file is gone.

    A link at `target` is replaced, never written through; every caller has refused one before this.
    """
    temporary = target.with_name(f"{PART_PREFIX}{secrets.token_hex(8)}{PART_SUFFIX}")
    try:
        temporary.write_bytes(data)
        _keep_mode(temporary, target)
        os.replace(temporary, target)
    except BaseException as e:
        try:
            temporary.unlink(missing_ok=True)
        except OSError:
            pass
        if isinstance(e, OSError) and e.errno is not None:
            raise OSError(e.errno, e.strerror, str(target)) from e
        raise


def _keep_mode(temporary: Path, target: Path) -> None:
    """
    A file being replaced keeps its permissions, as it did when it was written in place: a new file gets
    the process's umask, and a cover that was group-writable would quietly stop being. Best effort - a
    filesystem that refuses the chmod still gets the picture.
    """
    try:
        os.chmod(temporary, stat.S_IMODE(os.lstat(target).st_mode))
    except OSError:
        pass
