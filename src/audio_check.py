"""
Whether a FLAC looks like what it says it is - "fake" FLACs (3.0.8, notes/audio-check.md).

James (2026-12-14): "I want to add in detection and handling for "fake" FLACs." Three things are looked
for, and only in FLAC (an MP3 is what it says it is):

  - a LOSSY copy saved as FLAC. A lossy encoder cuts everything above a set frequency, and what is left
    above it is the bare floor; a CD rip tails off gradually or runs to 22 kHz. So: a CLIFF - the sound
    falling CLIFF_FALL_DB within CLIFF_WITHIN_BANDS bands, and staying down. Only in a file of a CD's rate
    or more (LOSSY_FROM_RATE): a slower file's own filter is a cliff in the same place.
  - a PADDED 24-bit file: its lowest 8 bits never used. Exact, for the samples read.
  - an UPSAMPLED hi-res file: a cliff at a CD's (or a 48 kHz file's) limit, in a file of 88.2 kHz or more.

It is a likelihood with its evidence, never proof, and it never says a file is genuine: only "nothing
found". What it can't catch at all - the best lossy files (MP3 V0, AAC 256) keep everything - and what it
calls only borderline (MP3 256-320, Opus: plenty of real masters stop at 20-21 kHz too) is in the notes.

TWO HALVES, as src/loudness.py has them:

  THE MEASURING (measure_file(), the one function here that reads a file): STRETCHES stretches of
  STRETCH_FRAMES samples spread through the song, each reached by a SEEK - never the whole file - their
  power spectra (a Kaiser window, FFT samples, half overlapped, the channels' powers averaged) averaged into
  bands of BAND_HZ, in dBFS; and every sample read OR'd together, for the bits really used. A stop event
  is looked at between stretches. numpy and soundfile are imported inside it, never at the top: a deadwax
  without them starts as ever and checks nothing.

  THE JUDGING (judge(), find_cliff(), album_verdict()) is PURE, and plain Python: it reads only what was
  measured. What is KEPT (store.py's `audio_check`) is the measurement - the banded spectrum, the bits
  used, the rate and depth - never the verdict, so the verdict is worked out again from the kept row each
  time it is loaded, and A THRESHOLD CAN CHANGE WITHOUT ONE FILE BEING READ AGAIN. SHAPE below is bumped
  only when the MEASUREMENT changes.

EVERY THRESHOLD HERE IS A FIRST GUESS, made on one synthetic song (the design's prototype) and on files
made in the tests - none of it calibrated on real music yet. The first run over a real library is what
calibrates them.

Reads files only. Nothing here writes to, moves or deletes anything in the library.
"""

import hashlib
import statistics
import struct
from dataclasses import dataclass

from src import loudness

#? What a kept measurement holds, as a number (store.py's `audio_check.shape`): a row of another shape is
#? measured again. BUMP IT whenever the measuring changes - the FFT, the bands, the stretches, the fields.
#? NOT for a threshold: the verdict is judged from the kept measurement every time (judge()).
SHAPE = 1

# ---------------------------------------------------------------- the measuring's constants

#? The FFT's length in samples, at every rate: 10.8 Hz a bin at 44.1 kHz, 46.9 Hz at 192 kHz.
FFT = 4096
#? The window each FFT is taken through: a Kaiser window of this beta, whose side lobes sit about 136 dB
#? down. A Hann window's leak past a cliff falls slowly enough to read as more cliff where the floor is a
#? 24-bit file's (measured: a CD upsampled to 24/96 read as stopping at 23.0 kHz, not 22.0).
WINDOW_BETA = 14.0
#? The width of a kept band. A lossy encoder's cut is a few hundred Hz wide; 250 Hz places it to a
#? quarter of a kHz and keeps a CD song's spectrum in 88 numbers.
BAND_HZ = 250
#? How many stretches of a song are read, and how long each is: about 1.5 s at 44.1 kHz, 60 s of a song
#? in all - the prototype's figures (15 files in 1.5 s on a Mac). A first guess.
STRETCHES = 40
STRETCH_FRAMES = 1 << 16
#? The part of a song at each end no stretch starts in: fades and silence say nothing.
EDGE = 0.05
#? The least a band is kept as, in dBFS: digital silence.
FLOOR_DB = -200.0
#? The depths libsndfile 1.2.2 opens a FLAC at (it can't open a 20- or 32-bit FLAC at all - src/loudness.py).
CHECKED_DEPTHS = {"PCM_S8": 8, "PCM_16": 16, "PCM_24": 24}
#? A length libsndfile gives for a FLAC that doesn't say how long it is (SF_COUNT_MAX): past this, the
#? song's head is read straight through instead of sought in.
UNKNOWN_FRAMES = 1 << 40

# ---------------------------------------------------------------- the judging's constants (ALL first guesses)

#? Where a cliff is looked for: no lossy file worth the name cuts under 10 kHz, and a cliff above 25 kHz
#? changes no verdict.
CLIFF_FROM_HZ = 10000
CLIFF_UP_TO_HZ = 25000
#? A cliff: the level falls CLIFF_FALL_DB within CLIFF_WITHIN_BANDS bands (750 Hz)...
CLIFF_WITHIN_BANDS = 3
CLIFF_FALL_DB = 18.0
#? ...and what is above stays down: its median at least CLIFF_OVER_DB under the median of the
#? CLIFF_BELOW_BANDS bands (2 kHz) below the cliff - or it is only a quiet top, or one loud tone.
CLIFF_OVER_DB = 18.0
CLIFF_BELOW_BANDS = 8
#? ...and what is below it is SOUND: its median at least this, in dBFS. Under it is rounding, not music - a pure
#? tone in 16 bits leaves its rounding error in lines as high as -120 dBFS a band, lumpy enough to read as a
#? cliff (measured: a 15 kHz sine read as cutting off at 20.2 kHz), and a 16-bit file's own floor is about -125.
CLIFF_LEAST_DB = -110.0
#? A cliff at or under this is LOSSY: MP3 to about 192 kbps and V2, AAC to about 192 (the prototype: 128
#? kbps 17.0 kHz, V5 17.0, AAC 128 18.2, 192 kbps and V2 19.0).
LOSSY_UP_TO_HZ = 19600
#? ...in a file of at least this rate. Below a CD's rate a file's own limit is where a lossy cut would be: a
#? genuine 32 kHz file's anti-alias filter reads as a cliff at 14 to 15 kHz, exactly an MP3's (the review's
#? maths.py). So a slower file is never called lossy or borderline - padded still applies.
LOSSY_FROM_RATE = 44100
#? Above it and up to this is only BORDERLINE (MP3 256 19.8 kHz, 320 20.5, Opus 20.8 - and plenty of real
#? masters): it never flags an album. Above it a cliff is a resampler's or a mastering filter's.
BORDERLINE_UP_TO_HZ = 21000
#? A cliff within this of the file's own limit says nothing: every file ends there.
NEAR_NYQUIST_HZ = 1200
#? UPSAMPLED: a file of at least this rate with a cliff between these - a CD's limit (22.05 kHz) or a 48 kHz
#? file's (24 kHz), with nothing above. A 192 kHz file made from a 96 kHz one is not looked for.
UPSAMPLED_RATE = 88200
UPSAMPLED_FROM_HZ = 21000
UPSAMPLED_TO_HZ = 24500
#? ...and under this its source was a CD's rate, above it 48 kHz (the album's words).
CD_LIMIT_HZ = 22600
#? PADDED: a file of this depth using no more than this many bits.
PADDED_DEPTH = 24
PADDED_BITS = 16

#? What a lossy cliff is like, for the album's words: up to this many Hz, "An MP3 of <words> stops there".
#? LAME's own low-pass at each bit rate, roughly, and the prototype's figures - a first guess like the rest.
LOSSY_LIKE = (
    (15250, "96 kbps or less"),
    (17250, "about 128 kbps"),
    (18250, "about 160 kbps"),
    (LOSSY_UP_TO_HZ, "about 192 kbps"),
)

# ---------------------------------------------------------------- the words

#? A song's verdict. NOTHING is "nothing found", never "genuine". UNREADABLE is a FLAC of a depth libsndfile
#? can't open (20- or 32-bit): kept, so it isn't tried on every run.
LOSSY, BORDERLINE, PADDED, UPSAMPLED, NOTHING, UNREADABLE = "lossy", "borderline", "padded", "upsampled", "nothing", "unreadable"
#? The findings that flag, in the order an album's issues are raised in - and the first a song has is its
#? verdict. (A song can have two: a padded file can be upsampled too.)
FLAGGING = (LOSSY, PADDED, UPSAMPLED)
#? ...and the queue's issue code for each (src/metadata_health.py ISSUE_TYPES).
ISSUE_OF = {LOSSY: "looks_lossy", PADDED: "padded_24bit", UPSAMPLED: "looks_upsampled"}


class CannotCheck(Exception):
    """This file can't be checked here: libsndfile can't read it (a 20- or 32-bit FLAC, a damaged file), or
    it isn't FLAC inside. What is done about it is the caller's (src/audio_check_kept.py check_file): a
    depth libsndfile can't open is the audio's own, and is kept as `unreadable`; anything else is this
    FILE's, and nothing is kept of it."""


class Stopped(Exception):
    """The stop event was set: nobody needs the measurement any more."""


# ---------------------------------------------------------------- the key

def file_key(streaminfo: bytes | None, size: int, modified_ns: int) -> str | None:
    """
    What a FLAC's measurement is kept under: its AUDIO - the very key its loudness is kept under
    (loudness.audio_key: `s:` and the SHA-256 of its STREAMINFO, which holds the decoded audio's MD5), so a
    retag, a rename or a re-file never measures it again.

    An encoder that skipped the MD5 left it all zeros, and loudness keys such a file by Navidrome's version
    of it, which nothing here knows. So it is kept under `f:` and the SHA-256 of its STREAMINFO (its rate,
    depth and length), its size in bytes and when it was last modified - no path, so a rename or a re-file
    still keeps it, but A RETAG MEASURES IT AGAIN (its size or its time moves). None with no STREAMINFO.
    """
    if streaminfo is None or len(streaminfo) != 34:
        return None
    key = loudness.audio_key(streaminfo, None)
    if key is not None:
        return key
    stamp = struct.pack("<QQ", size & 0xFFFFFFFFFFFFFFFF, modified_ns & 0xFFFFFFFFFFFFFFFF)
    return "f:" + hashlib.sha256(streaminfo + stamp).hexdigest()


def depth_of(streaminfo: bytes | None) -> int | None:
    """The bits a sample a FLAC's STREAMINFO says its audio has - None with no STREAMINFO."""
    if streaminfo is None or len(streaminfo) != 34:
        return None
    return (((streaminfo[12] & 0x01) << 4) | (streaminfo[13] >> 4)) + 1


def tagged_streaminfo(audio) -> bytes | None:
    """
    A FLAC's STREAMINFO from the mutagen object the scan has already opened it as - the same 34 bytes
    src/levels.py's streaminfo_of() reads from the file (mutagen parses the block and writes it back field
    for field; tests/test_audio_check.py holds the two together) - so the scan carries each song's key
    without opening a file twice. None for anything that isn't a native FLAC.
    """
    try:
        from mutagen.flac import FLAC
    except Exception:
        return None
    if not isinstance(audio, FLAC):
        return None
    try:
        raw = audio.info.write()
    except Exception:
        return None
    return raw if len(raw) == 34 else None


# ---------------------------------------------------------------- a measurement

@dataclass(frozen=True)
class Measured:
    """What deadwax keeps of a song it checked: enough to judge it again under other thresholds."""

    rate: int
    #? the depth the file says it is, and the bits its samples really use (the depth less the low bits
    #? that are zero in every sample read) - 0 when every sample read was zero
    bits: int
    bits_used: int
    channels: int
    #? each band's mean power in hundredths of a dBFS (0 = a full-scale sine), from 0 Hz, BAND_HZ wide,
    #? floored at FLOOR_DB - empty for a song too short for one FFT
    bands: tuple[int, ...]
    #? how many spectra were averaged (0: too short), and the largest |sample| read, 1.0 = full scale
    spectra: int
    peak: float
    #? the song's length, or what was read of one that doesn't say
    seconds: float
    band_hz: int = BAND_HZ


_BAND = struct.Struct("<h")


def pack_bands(bands) -> bytes:
    """A spectrum as the database keeps it: one little-endian int16 a band."""
    return struct.pack(f"<{len(bands)}h", *bands)


def unpack_bands(blob: bytes) -> tuple[int, ...]:
    """A spectrum as the database kept it. Raises ValueError for anything that isn't one."""
    if len(blob) % _BAND.size:
        raise ValueError("a spectrum is whole int16 bands")
    return struct.unpack(f"<{len(blob) // _BAND.size}h", blob)


def row_of(key: str, measured: Measured) -> dict:
    """A measurement as store.py's audio_check_put() takes it."""
    return {"audio_key": key, "shape": SHAPE, "state": "measured", "rate": measured.rate, "bits": measured.bits,
            "bits_used": measured.bits_used, "channels": measured.channels, "band_hz": measured.band_hz,
            "bands": pack_bands(measured.bands), "spectra": measured.spectra, "peak": measured.peak,
            "seconds": measured.seconds, "why": None}


def unreadable_row(key: str, why: str) -> dict:
    """A file that can't be checked, as store.py's audio_check_put() takes it."""
    return {"audio_key": key, "shape": SHAPE, "state": UNREADABLE, "rate": 0, "bits": 0, "bits_used": 0,
            "channels": 0, "band_hz": BAND_HZ, "bands": b"", "spectra": 0, "peak": 0.0, "seconds": 0.0, "why": why}


def measured_of(row: dict) -> Measured | None:
    """The measurement a kept row holds - None for an `unreadable` row, or one that can't be read back."""
    if row.get("state") != "measured":
        return None
    try:
        return Measured(rate=int(row["rate"]), bits=int(row["bits"]), bits_used=int(row["bits_used"]),
                        channels=int(row["channels"]), bands=unpack_bands(bytes(row["bands"])),
                        spectra=int(row["spectra"]), peak=float(row["peak"]), seconds=float(row["seconds"]),
                        band_hz=int(row["band_hz"]))
    except (KeyError, TypeError, ValueError, struct.error):
        return None


# ---------------------------------------------------------------- the judging: one song

@dataclass(frozen=True)
class Cliff:
    """Where a song's sound stops: the upper edge, in Hz, of the highest band still CLIFF_FALL_DB above the
    band CLIFF_WITHIN_BANDS higher - the top of the fall, so "nothing above" it is as near true as a band
    is wide; how far the level falls from it; and how far what is above sits under what is below."""

    hz: int
    fall_db: float
    over_db: float


def find_cliff(bands, band_hz: int = BAND_HZ) -> Cliff | None:
    """
    The highest cliff between CLIFF_FROM_HZ and CLIFF_UP_TO_HZ in a banded spectrum (hundredths of a dB), or
    None: a band whose level is CLIFF_FALL_DB above the band CLIFF_WITHIN_BANDS higher, with everything above
    that staying down - its median CLIFF_OVER_DB under the median of the CLIFF_BELOW_BANDS bands below, which
    is itself at least CLIFF_LEAST_DB. A slope has no such band (it never falls that far that fast); a quiet
    top or a single loud tone fails the second test (the bands below it are no higher than those above); and
    the rounding a pure tone leaves behind fails the third.
    """
    count = len(bands)
    if band_hz <= 0:
        return None
    lowest = CLIFF_FROM_HZ // band_hz
    #? two bands at least above the fall, to call what is above it anything
    highest = min(count - CLIFF_WITHIN_BANDS - 2, CLIFF_UP_TO_HZ // band_hz - 1)
    for at in range(highest, lowest - 1, -1):
        fall = (bands[at] - bands[at + CLIFF_WITHIN_BANDS]) / 100
        if fall < CLIFF_FALL_DB:
            continue
        below = statistics.median(bands[max(0, at - CLIFF_BELOW_BANDS):at + 1]) / 100
        above = statistics.median(bands[at + CLIFF_WITHIN_BANDS:]) / 100
        if below - above < CLIFF_OVER_DB or below < CLIFF_LEAST_DB:
            continue
        return Cliff(hz=(at + 1) * band_hz, fall_db=round(fall, 1), over_db=round(below - above, 1))
    return None


@dataclass(frozen=True)
class Verdict:
    """What a checked song looks like, and what says so."""

    #? LOSSY, BORDERLINE, PADDED, UPSAMPLED, NOTHING or UNREADABLE - the first of `findings`, when there are any
    kind: str
    #? every finding that flags, in FLAGGING's order (a padded file can be upsampled too)
    findings: tuple[str, ...] = ()
    #? a cliff in the borderline stretch, whatever else was found
    borderline: bool = False
    #? where the sound stops, when that is what a finding or the borderline rests on
    cliff_hz: int | None = None
    fall_db: float | None = None
    over_db: float | None = None
    rate: int = 0
    bits: int = 0
    bits_used: int = 0
    #? UNREADABLE's reason
    why: str | None = None

    @property
    def judged(self) -> bool:
        return self.kind != UNREADABLE

    @property
    def words(self) -> str:
        """The verdict in a sentence, with its evidence."""
        if self.kind == UNREADABLE:
            return f"Couldn't be read: {self.why}." if self.why else "Couldn't be read."
        said = []
        if LOSSY in self.findings:
            said.append(f"Nothing above {khz(self.cliff_hz)} kHz.")
        if PADDED in self.findings:
            said.append(f"Uses only {self.bits_used} of its {self.bits} bits.")
        if UPSAMPLED in self.findings:
            said.append(f"{rate_khz(self.rate)} kHz with nothing above {khz(self.cliff_hz)} kHz.")
        if self.borderline:
            said.append(f"Cuts off at {khz(self.cliff_hz)} kHz, as the best lossy files do - and plenty of real masters.")
        return " ".join(said) or "Nothing found."

    def as_json(self) -> dict:
        """The verdict as the routes answer it."""
        return {"verdict": self.kind, "findings": list(self.findings), "borderline": self.borderline,
                "khz": round(self.cliff_hz / 1000, 2) if self.cliff_hz else None,
                "fall_db": self.fall_db, "over_db": self.over_db,
                "rate": self.rate or None, "bits": self.bits or None, "bits_used": self.bits_used if self.bits else None,
                "words": self.words, "why": self.why}


def khz(hz) -> str:
    """16000 -> "16.0"."""
    return f"{(hz or 0) / 1000:.1f}"


def rate_khz(rate: int) -> str:
    """96000 -> "96", 88200 -> "88.2"."""
    return f"{rate / 1000:g}"


def unreadable(why: str | None) -> Verdict:
    return Verdict(kind=UNREADABLE, why=why)


def judge(measured: Measured) -> Verdict:
    """
    One song's verdict from what was measured of it. Pure.

      - LOSSY: a cliff at or under LOSSY_UP_TO_HZ, in a file of LOSSY_FROM_RATE or more.
      - UPSAMPLED: a cliff between UPSAMPLED_FROM_HZ and UPSAMPLED_TO_HZ in a file of UPSAMPLED_RATE or more.
      - borderline: a cliff above LOSSY_UP_TO_HZ and up to BORDERLINE_UP_TO_HZ. Never a finding.
      - PADDED: a PADDED_DEPTH-bit file using PADDED_BITS bits or fewer - and at least one (silence is nothing).
      - a cliff within NEAR_NYQUIST_HZ of the file's own limit, or anywhere else, says nothing - and so
        does any cliff in a file slower than LOSSY_FROM_RATE, whose own filter it may be.
    """
    found = []
    borderline = False
    cliff = find_cliff(measured.bands, measured.band_hz) if measured.spectra else None
    if cliff is not None:
        if measured.rate < LOSSY_FROM_RATE or cliff.hz > measured.rate / 2 - NEAR_NYQUIST_HZ:
            cliff = None
        elif cliff.hz <= LOSSY_UP_TO_HZ:
            found.append(LOSSY)
        elif measured.rate >= UPSAMPLED_RATE and UPSAMPLED_FROM_HZ <= cliff.hz <= UPSAMPLED_TO_HZ:
            found.append(UPSAMPLED)
        elif cliff.hz <= BORDERLINE_UP_TO_HZ:
            borderline = True
        else:
            cliff = None
    if measured.bits == PADDED_DEPTH and 0 < measured.bits_used <= PADDED_BITS:
        found.append(PADDED)
    findings = tuple(kind for kind in FLAGGING if kind in found)
    kind = findings[0] if findings else BORDERLINE if borderline else NOTHING
    return Verdict(kind=kind, findings=findings, borderline=borderline,
                   cliff_hz=cliff.hz if cliff else None, fall_db=cliff.fall_db if cliff else None,
                   over_db=cliff.over_db if cliff else None, rate=measured.rate, bits=measured.bits,
                   bits_used=measured.bits_used)


def verdict_of(row: dict) -> Verdict | None:
    """The verdict of a kept row of THIS shape - None for a row of another (it is measured again) or one
    that can't be read back."""
    if row.get("shape") != SHAPE:
        return None
    if row.get("state") == UNREADABLE:
        return unreadable(row.get("why"))
    measured = measured_of(row)
    return judge(measured) if measured is not None else None


# ---------------------------------------------------------------- the judging: an album

@dataclass(frozen=True)
class AlbumVerdict:
    """An album's songs' verdicts, counted - and whether that flags it."""

    #? its FLAC songs; those with a kept verdict (judged or unreadable); those with none yet
    flacs: int
    checked: int
    unchecked: int
    #? those that could be judged, and those that couldn't be read
    judged: int
    unreadable: int
    #? judged songs with each finding, with any of them (`suspect`), and with a borderline cliff and no finding
    lossy: int
    padded: int
    upsampled: int
    suspect: int
    borderline: int
    flagged: bool
    #? the queue's issue codes this raises, in FLAGGING's order, and each one's evidence in a sentence
    issues: tuple[str, ...]
    evidence: dict

    def summary(self) -> dict:
        """The album's verdict as the scan and the run's route carry it."""
        return {"flacs": self.flacs, "checked": self.checked, "unchecked": self.unchecked, "judged": self.judged,
                "unreadable": self.unreadable, "lossy": self.lossy, "padded": self.padded,
                "upsampled": self.upsampled, "suspect": self.suspect, "borderline": self.borderline,
                "flagged": self.flagged, "issues": list(self.issues), "evidence": dict(self.evidence)}


def album_verdict(verdicts) -> AlbumVerdict:
    """
    An album's verdict from its FLAC songs' - one entry a song, None for a song not checked yet. Pure.

    THE RULE (the spec's): an album is FLAGGED when at least half of its JUDGED songs are lossy, padded or
    upsampled. One odd song among genuine ones flags nothing, borderline never counts, and a song not yet
    checked or one that couldn't be read is not a judged song.

    WHICH ISSUES a flagged album raises (a reading of the rule, since there are three issues and one rule):
    each finding that is itself on at least half of the judged songs; and when the album is flagged by the
    three together with none reaching half alone, the commonest of them (the earlier in FLAGGING on a tie).
    """
    flacs = len(verdicts)
    known = [verdict for verdict in verdicts if verdict is not None]
    judged = [verdict for verdict in known if verdict.judged]
    counts = {kind: 0 for kind in FLAGGING}
    suspect = borderline = 0
    for verdict in judged:
        if verdict.findings:
            suspect += 1
            for kind in verdict.findings:
                counts[kind] += 1
        elif verdict.borderline:
            borderline += 1
    flagged = bool(judged) and suspect * 2 >= len(judged)
    raised: list[str] = []
    if flagged:
        raised = [kind for kind in FLAGGING if counts[kind] * 2 >= len(judged)]
        if not raised:
            raised = [max(FLAGGING, key=lambda kind: counts[kind])]
    all_checked = len(judged) == flacs
    evidence = {ISSUE_OF[kind]: _evidence(kind, [v for v in judged if kind in v.findings], len(judged), all_checked)
                for kind in raised}
    return AlbumVerdict(flacs=flacs, checked=len(known), unchecked=flacs - len(known), judged=len(judged),
                        unreadable=len(known) - len(judged), lossy=counts[LOSSY], padded=counts[PADDED],
                        upsampled=counts[UPSAMPLED], suspect=suspect, borderline=borderline, flagged=flagged,
                        issues=tuple(ISSUE_OF[kind] for kind in raised), evidence=evidence)


def album_of_tracks(tracks, verdicts) -> AlbumVerdict | None:
    """An album's verdict from its scan tracks (each FLAC carries `audio_key` - src/library.py) and the kept
    verdicts by key - None for an album with no FLAC song."""
    keys = [track.get("audio_key") for track in tracks if track.get("audio_key")]
    if not keys:
        return None
    return album_verdict([verdicts.get(key) for key in keys])


def library_summary(albums) -> dict:
    """
    What Library care's run is drawn from, counted over a scan's albums as attach_issues() left them
    (each with its `audio_check`): how many album folders hold a FLAC not yet checked, and how many songs
    that is; and how the checked ones stand.

    `unchecked_albums` MAY NEVER REACH 0. A song is unchecked for as long as nothing is kept under the key
    the scan has for it: a file that failed (cut short, damaged) keeps nothing by design; a FLAC with no MD5
    retagged outside deadwax keeps its old key in the scan's cache until a Rescan; a link out of the library
    is keyed by the scan and never read. So a run walks a fixed list of albums once - it must never loop
    until this is zero.
    """
    totals = {"flac_albums": 0, "unchecked_albums": 0, "unchecked_songs": 0, "flagged_albums": 0,
              "borderline_albums": 0, "unreadable_songs": 0}
    for album in albums:
        check = album.get("audio_check")
        if not check:
            continue
        totals["flac_albums"] += 1
        totals["unchecked_songs"] += check["unchecked"]
        totals["unreadable_songs"] += check["unreadable"]
        totals["unchecked_albums"] += 1 if check["unchecked"] else 0
        totals["flagged_albums"] += 1 if check["flagged"] else 0
        totals["borderline_albums"] += 1 if check["borderline"] and not check["flagged"] else 0
    return totals


def _who(count: int, judged: int, all_checked: bool) -> tuple[str, bool]:
    """Which songs, as a sentence's subject, and whether it is plural: "Every song", "9 of 12 songs" - and
    "of the 12 songs checked" while the album has songs not judged, so it never speaks for those."""
    if all_checked:
        if count == judged:
            return ("Its one song", False) if judged == 1 else ("Every song", False)
        return f"{count} of {judged} songs", count != 1
    if count == judged:
        return ("The one song checked", False) if judged == 1 else (f"All {judged} songs checked", True)
    return f"{count} of the {judged} songs checked", count != 1


def _evidence(kind: str, songs: list[Verdict], judged: int, all_checked: bool) -> str:
    """An issue's evidence on one album, in the spec's words: which songs, what was measured, what it means."""
    who, plural = _who(len(songs), judged, all_checked)
    if kind == PADDED:
        used = statistics.mode(song.bits_used for song in songs)
        article = "an" if used in (8, 11) else "a"
        what = f"{used}-bit files" if plural else f"{article} {used}-bit file"
        return (f"{who} {'use' if plural else 'uses'} only {used} of {'their' if plural else 'its'} "
                f"{PADDED_DEPTH} bits: {what} padded out.")
    stops = statistics.median_low(song.cliff_hz for song in songs if song.cliff_hz)
    rate = statistics.mode(song.rate for song in songs)
    if kind == UPSAMPLED:
        source = "CD-rate" if stops <= CD_LIMIT_HZ else "48 kHz"
        what = f"{source} files" if plural else f"a {source} file"
        return (f"{who} {'are' if plural else 'is'} {rate_khz(rate)} kHz with nothing above {khz(stops)} kHz: "
                f"{what} stretched.")
    like = next(words for limit, words in LOSSY_LIKE if stops <= limit)
    real = "CD rip" if rate <= 48000 else "hi-res recording"
    return (f"{who} {'have' if plural else 'has'} nothing above {khz(stops)} kHz. An MP3 of {like} stops "
            f"there; a {real} doesn't.")


# ---------------------------------------------------------------- measuring a file

def _libsndfile_says(error: Exception) -> str:
    """
    libsndfile's own words for an error, WITHOUT the file's path: soundfile's message begins "Error opening
    '/music/…/x.flac': ", and the reason is kept in the database and answered to the page - a server's paths
    are no part of either. '' when it has no words of its own (never the message whole).
    """
    said = getattr(error, "error_string", None)
    return said.strip().rstrip(".") if isinstance(said, str) else ""


def _cannot(what: str, error: Exception) -> CannotCheck:
    said = _libsndfile_says(error)
    return CannotCheck(f"{what} ({said})" if said else what)


def stretches(frames: int) -> list[tuple[int, int]]:
    """
    Which stretches of a song of `frames` samples are read, as (first sample, how many): up to STRETCHES of
    STRETCH_FRAMES, evenly spread, none starting in the first or last EDGE of the song - or the whole of a
    song too short for two. Pure.
    """
    if frames <= 0:
        return []
    if frames <= 2 * STRETCH_FRAMES:
        return [(0, frames)]
    first = int(frames * EDGE)
    last = frames - int(frames * EDGE) - STRETCH_FRAMES
    count = min(STRETCHES, (last - first) // STRETCH_FRAMES + 1)
    if count <= 1:
        return [((first + last) // 2, STRETCH_FRAMES)]
    return [(first + (last - first) * n // (count - 1), STRETCH_FRAMES) for n in range(count)]


def measure_file(path, stop=None) -> Measured:
    """
    The FLAC song at `path` measured: its stretches (stretches()) read by seeking, never the whole file -
    a song that doesn't say how long it is has its first STRETCHES stretches read straight through instead.
    `stop` (a threading.Event) is looked at before each stretch, and raises Stopped.

    Raises CannotCheck for a file libsndfile can't read (a 20- or 32-bit FLAC, a damaged one), one it doesn't
    read as FLAC, one it can't seek in, or one that holds less than it says; and OSError for a file that
    can't be opened at all just now, which says nothing about the file. Any number of channels libsndfile
    reads is checked (their powers averaged, every one's bits counted). Runs in a worker thread: numpy's
    FFT and libsndfile let go of the GIL.
    """
    import numpy as np
    import soundfile as sf

    #? a file that can't be opened at all (gone, unreadable, the disk away) is an OSError, not a verdict
    with open(path, "rb") as handle:
        handle.read(4)
    try:
        source = sf.SoundFile(str(path))
    except RuntimeError as e:
        raise _cannot("libsndfile can't read it", e) from e
    with source:
        rate, channels, kind, frames = source.samplerate, source.channels, source.format, source.frames
        bits = CHECKED_DEPTHS.get(source.subtype)
        if kind != "FLAC":
            raise CannotCheck(f"libsndfile reads it as {kind}, not FLAC")
        if bits is None or rate <= 0 or channels < 1:
            raise CannotCheck(f"libsndfile reads it as {source.subtype} at {rate} Hz, which isn't checked")
        known = 0 < frames < UNKNOWN_FRAMES
        plan = stretches(frames) if known else [(None, STRETCH_FRAMES)] * STRETCHES
        window = np.kaiser(FFT, WINDOW_BETA)
        total = np.zeros(FFT // 2 + 1)
        spectra = used = peak = read = 0
        for start, count in plan:
            if stop is not None and stop.is_set():
                raise Stopped()
            try:
                if start is not None and source.tell() != start and source.seek(start) != start:
                    raise CannotCheck("libsndfile couldn't seek in it")
                block = source.read(count, dtype="int32", always_2d=True)
            except RuntimeError as e:
                if not known and read:
                    #? a song of no stated length ends with an error from libsndfile, not an empty read
                    break
                raise _cannot("libsndfile couldn't decode all of it", e) from e
            if known and len(block) < count:
                #? no stretch runs past the song's end (stretches()), so a short read is a file cut short
                raise CannotCheck("it holds less sound than it says it does")
            if not len(block):
                break
            read += len(block)
            #? the file's samples sit at the top of each int32: every bit any sample has set
            used |= int(np.bitwise_or.reduce(block, axis=None)) & 0xFFFFFFFF
            peak = max(peak, int(np.abs(block.astype(np.int64)).max()))
            if len(block) < FFT:
                continue
            samples = block.astype(np.float64) / 2147483648.0
            #? (windows, channels, FFT): every FFT samples, half overlapped
            windows = np.lib.stride_tricks.sliding_window_view(samples, FFT, axis=0)[::FFT // 2]
            power = np.abs(np.fft.rfft(windows * window, axis=-1)) ** 2
            total += power.sum(axis=(0, 1))
            spectra += windows.shape[0]
        bands: tuple[int, ...] = ()
        if spectra:
            #? a full-scale sine reads 0 dB in its bin
            mean = total / (spectra * channels) / (window.sum() / 2) ** 2
            count = int((rate / 2) // BAND_HZ)
            edges = np.ceil(np.arange(count + 1) * BAND_HZ * FFT / rate).astype(np.int64)
            edges = np.minimum(edges, len(mean))
            #? each band's own bins summed, never the difference of two running totals: a 24-bit file's
            #? floor sits 150 dB and more under the sound below it, and a double carries 16 digits - what is
            #? some 150 dB under a running total is rounded out of it, so the floor came out as nothing at
            #? all (-200 kept where the bins give about -171, the review's maths.py). This is kept for good,
            #? so it is exact before any row exists.
            sums = np.array([mean[first:last].sum() for first, last in zip(edges[:-1], edges[1:])])
            width = np.maximum(edges[1:] - edges[:-1], 1)
            level = sums / width
            decibels = 10 * np.log10(np.maximum(level, 10 ** (FLOOR_DB / 10)))
            bands = tuple(int(value) for value in np.clip(np.rint(decibels * 100), -32768, 32767))
        value = used >> (32 - bits)
        trailing = (value & -value).bit_length() - 1 if value else bits
    return Measured(rate=rate, bits=bits, bits_used=bits - trailing, channels=channels, bands=bands, spectra=spectra,
                    peak=peak / 2147483648.0, seconds=(frames if known else read) / rate)
