"""
What an album's files are (3.0.6; a kind's bit rate whatever its depth since 3.0.7): per album, the kinds of file
its songs are, how big they are together and how many songs were counted - what the Mac app's Albums list shows as Format, Quality and Size, for the albums it
lists. Navidrome's album list (getAlbumList2, which /album_index is read from) says nothing of files; its songs do,
and routes/navidrome.py already reads every song of a scope for the Library's Shuffle. This is the summing up of
that list, with no I/O: the route (`/album_files`, in routes/navidrome.py) hands it the songs.

A KIND is the songs of an album that are the same sort of file:

  - with a bit depth (a positive whole number - FLAC, ALAC, WAV...): the songs of one suffix, bit depth and
    sampling rate together.
  - with none (MP3, Opus, Vorbis - Navidrome sends 0, or nothing; and any file of a server that sends no bit
    depth at all): the songs of one suffix and sampling rate together.

Either way a kind carries its songs' bit rate as ONE number, the mean of the songs that say one, rounded (a half
rounds up). The bit rate never splits a kind: every song of a VBR album has its own, and twelve kinds of one song
each would say nothing. (3.0.7) A kind with a bit depth carries it too - 3.0.6 left it out, as saying nothing the
depth and the rate don't. But a bit depth doesn't make a file lossless: a tag reader says 16 bits of an AAC in an
MP4 as it does of an ALAC, and of a WMA, and the bit rate is all that tells those apart (the Mac app calls an MP4
ALAC over 400 kbps, as its Album info does).

The kinds of an album come most songs first; between kinds of as many songs, by suffix (A to Z), then the higher
bit depth first, then the higher sampling rate first - never by the order the songs came in, so the same songs
answer the same whatever order Navidrome lists them in. At most KINDS_MAX are kept.

Values are taken only as what they should be: a suffix is a string (lower-cased; anything else is ""), a number is
a whole number that is not a boolean (Python's True is an int), positive for a bit depth, a sampling rate and a bit
rate, zero or more for a size. Anything else is left out rather than guessed at, and a song with no album id (a
string, not empty) is not counted at all.
"""

#? The most kinds kept for one album, most songs first - the rest are dropped (the album's `songs` still counts
#? theirs, so the kinds' songs adding up to less says some were). An album is one kind, or two when a pressing
#? was pieced together; a column of a list has room to name a couple. Eight only bounds what a folder of oddments
#? can make the answer carry.
KINDS_MAX = 8


def _positive(value) -> int | None:
    """`value` when it is a whole number above zero (never a boolean), else None."""
    return value if isinstance(value, int) and not isinstance(value, bool) and value > 0 else None


def _size(value) -> int | None:
    """`value` when it is a whole number of bytes, zero or more (never a boolean), else None."""
    return value if isinstance(value, int) and not isinstance(value, bool) and value >= 0 else None


def _kind(suffix: str, depth: int | None, rate: int | None, songs: int, bit_rates: int, said: int) -> dict:
    """A kind as it is answered: `bit_rates` the bit rates of its songs added up, `said` how many said one."""
    kind: dict = {"suffix": suffix}
    if depth is not None:
        kind["bitDepth"] = depth
    if rate is not None:
        kind["samplingRate"] = rate
    if said:
        #? the mean, a half rounded up - in whole numbers, so it is the same on every machine
        kind["bitRate"] = (2 * bit_rates + said) // (2 * said)
    kind["songs"] = songs
    return kind


def album_files(songs: list) -> dict[str, dict]:
    """
    Each album's files summed up, by album id (the ids in order, A to Z): `kinds` (see above - each
    {suffix, bitDepth?, samplingRate?, bitRate?, songs}, most songs first, KINDS_MAX at most), `size` (the bytes of
    the songs that say a size, added up - left out when none says one) and `songs` (how many of the album's songs
    were counted, those of a dropped kind among them). `songs` in: Navidrome's songs as the Shuffle keeps them
    (routes/navidrome.py SHUFFLE_FIELDS) - `albumId`, `suffix`, `bitDepth`, `samplingRate`, `bitRate`, `size`, each
    read only as the module's docstring says; anything that isn't a song of an album is skipped.
    """
    #? album id -> [its songs counted, the bytes added up (None until a song says a size),
    #?              (suffix, bit depth, sampling rate) -> [its songs, their bit rates added up, how many said one]]
    albums: dict[str, list] = {}
    for song in songs:
        if not isinstance(song, dict):
            continue
        album_id = song.get("albumId")
        if not isinstance(album_id, str) or not album_id:
            continue
        held = albums.get(album_id)
        if held is None:
            held = albums[album_id] = [0, None, {}]
        held[0] += 1
        size = _size(song.get("size"))
        if size is not None:
            held[1] = size if held[1] is None else held[1] + size
        suffix = song.get("suffix")
        key = (suffix.lower() if isinstance(suffix, str) else "", _positive(song.get("bitDepth")),
               _positive(song.get("samplingRate")))
        kind = held[2].get(key)
        if kind is None:
            kind = held[2][key] = [0, 0, 0]
        kind[0] += 1
        bit_rate = _positive(song.get("bitRate"))
        if bit_rate is not None:
            kind[1] += bit_rate
            kind[2] += 1

    answer: dict[str, dict] = {}
    for album_id in sorted(albums):
        counted, size, kinds = albums[album_id]
        #? most songs first; then the suffix, the higher bit depth, the higher sampling rate - a key is one kind,
        #? so no two sort alike
        ordered = sorted(kinds.items(), key=lambda item: (-item[1][0], item[0][0], -(item[0][1] or 0), -(item[0][2] or 0)))
        entry: dict = {"kinds": [_kind(*key, *held) for key, held in ordered[:KINDS_MAX]]}
        if size is not None:
            entry["size"] = size
        entry["songs"] = counted
        answer[album_id] = entry
    return answer
