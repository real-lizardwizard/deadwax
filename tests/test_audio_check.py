"""
The audio check - "fake" FLACs (3.0.8, notes/audio-check.md): src/audio_check.py's measuring and judging,
src/audio_check_kept.py's keeping, the check at filing, the queue's three issues, and Library care's route.

Every file is made in the test: soundfile writes the FLACs, and what stands in for a lossy copy is noise
low-passed in numpy (a wall, with nothing above it but 16 bits' rounding) - so CI needs no encoder. A padded
file is 16-bit samples written into 24; an upsampled one is a CD-rate signal's spectrum given a longer
transform (band-limited interpolation: a wall at 22.05 kHz, nothing above). What these files are NOT is
music, or a real encoder's output: the thresholds they pass are first guesses (notes/audio-check.md).

The pure half - the cliff, a song's verdict, the album rule and its words - needs no audio library and
always runs. The rest needs numpy and soundfile, and skips without them as the other audio tests do (never
in CI - tests/test_resample.py's last test).
"""

import asyncio
import shutil
import sqlite3
import sys
import threading
from pathlib import Path
from types import SimpleNamespace

import pytest
from fastapi.testclient import TestClient
from mutagen.flac import FLAC

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from src import audio_check, audio_check_kept, levels, library, loudness, poller  # noqa: E402
from src.api.app import start  # noqa: E402
from src.audio_check import (BORDERLINE, LOSSY, NOTHING, PADDED, UNREADABLE, UPSAMPLED, Measured, Verdict,  # noqa: E402
                             album_verdict, find_cliff, judge)
from src.config import Config  # noqa: E402
from src.metadata_health import BLOCKING, ISSUE_TYPES, WRONG, attach_issues, inspect_album  # noqa: E402
from src.routes import download as download_route  # noqa: E402
from src.routes import library as route  # noqa: E402
from src.store import JobStore  # noqa: E402

CHECK = "/deadwax/library/audio_check"
ALBUMS = "/deadwax/library/albums"
SUMMARY = "/deadwax/library/queue/summary"

CD = 44100
#? long enough for four stretches (audio_check.stretches), short enough to make in a moment
SECONDS = 8


def libs():
    return pytest.importorskip("numpy"), pytest.importorskip("soundfile")


def run(awaitable):
    return asyncio.run(awaitable)


# ---------------------------------------------------------------- the pure half: spectra by hand

def bands(rate: int = CD, cut: int | None = None, level: float = -60.0, floor: float = -125.0,
          slope: float = 0.0, tone: int | None = None) -> tuple[int, ...]:
    """A banded spectrum as measure_file() keeps one (hundredths of a dB, 250 Hz a band): `level` falling
    `slope` dB a band, down to `floor` - and at `floor` from `cut` Hz up; `tone` Hz a single band up at -20."""
    count = int((rate / 2) // audio_check.BAND_HZ)
    out = []
    for index in range(count):
        low = index * audio_check.BAND_HZ
        value = floor if cut is not None and low >= cut else max(floor, level - slope * index)
        if tone is not None and low <= tone < low + audio_check.BAND_HZ:
            value = -20.0
        out.append(round(value * 100))
    return tuple(out)


def measured(rate: int = CD, bits: int = 16, bits_used: int | None = None, **shape) -> Measured:
    return Measured(rate=rate, bits=bits, bits_used=bits if bits_used is None else bits_used, channels=2,
                    bands=bands(rate, **shape), spectra=100, peak=0.5, seconds=200.0)


def test_a_wall_is_a_cliff_and_says_where():
    cliff = find_cliff(bands(cut=16000))
    assert cliff is not None and cliff.hz == 16000
    assert cliff.fall_db == 65.0 and cliff.over_db == 65.0


def test_a_slope_is_not_a_cliff_however_far_it_falls():
    """The genuine-but-dull file: 1 dB a band is 65 dB down by 16 kHz, and never 18 dB within 750 Hz."""
    assert find_cliff(bands(slope=1.0)) is None
    assert find_cliff(bands(slope=5.0)) is None, "5 dB a band is 15 dB in 750 Hz: steep, and still a slope"
    assert judge(measured(slope=1.0)).kind == NOTHING


def test_a_fall_just_short_of_the_threshold_is_not_a_cliff():
    short = audio_check.CLIFF_FALL_DB - 0.5
    assert find_cliff(bands(cut=16000, level=-60.0, floor=-60.0 - short)) is None
    assert find_cliff(bands(cut=16000, level=-60.0, floor=-60.0 - audio_check.CLIFF_FALL_DB)) is not None


def test_one_loud_tone_is_not_a_cliff():
    """A pure tone high up falls away as steeply as any wall - but what is below it is no higher than what is
    above, which is the second test."""
    assert find_cliff(bands(level=-125.0, tone=15000)) is None
    assert find_cliff(bands(level=-125.0, tone=1000)) is None
    assert judge(measured(level=-125.0, tone=15000)).kind == NOTHING


def test_digital_silence_is_nothing_found():
    silent = Measured(rate=CD, bits=24, bits_used=0, channels=2, bands=bands(level=-200.0, floor=-200.0),
                      spectra=100, peak=0.0, seconds=10.0)
    verdict = judge(silent)
    assert verdict.kind == NOTHING and verdict.findings == (), "no bits used is silence, not padding"
    assert verdict.words == "Nothing found."


def test_a_cliff_is_looked_for_only_between_its_bounds():
    assert find_cliff(bands(cut=9000)) is None, "under CLIFF_FROM_HZ: not a lossy file's cut"
    assert find_cliff(bands(rate=96000, cut=30000)) is None, "above CLIFF_UP_TO_HZ: changes no verdict"
    assert find_cliff(bands(rate=96000, cut=16000)).hz == 16000


@pytest.mark.parametrize("rate, cut, kind", [
    (CD, 16000, LOSSY),
    (CD, 19500, LOSSY),
    (CD, 19750, BORDERLINE),
    (CD, 20750, BORDERLINE),
    (CD, 21000, NOTHING),      # within NEAR_NYQUIST_HZ of a CD's own limit
    (48000, 21000, BORDERLINE),
    (48000, 22000, NOTHING),   # a 48 kHz file from a CD master: neither lossy nor hi-res
    (96000, 16000, LOSSY),
    (96000, 20500, BORDERLINE),
    (96000, 22000, UPSAMPLED),
    (96000, 24000, UPSAMPLED),
    (192000, 22000, UPSAMPLED),
    (96000, 24750, NOTHING),
    (32000, 15000, NOTHING),   # within NEAR_NYQUIST_HZ of a 32 kHz file's limit
    (32000, 14000, NOTHING),   # under LOSSY_FROM_RATE: its own filter, as far as anyone can tell
    (32000, 12000, NOTHING),
    (22050, 10000, NOTHING),
])
def test_where_the_cliff_is_decides_the_verdict(rate, cut, kind):
    verdict = judge(measured(rate=rate, cut=cut))
    assert verdict.kind == kind, verdict
    assert verdict.borderline == (kind == BORDERLINE)
    assert verdict.findings == ((kind,) if kind in (LOSSY, UPSAMPLED) else ())
    assert verdict.cliff_hz == (cut if kind != NOTHING else None)


def test_a_file_slower_than_a_cd_is_never_called_lossy_or_borderline():
    """A genuine 32 kHz file's own anti-alias filter is a cliff at 14 to 15 kHz - exactly where an MP3's is."""
    assert audio_check.LOSSY_FROM_RATE == CD
    for rate in (32000, 22050, 24000, 44056):
        for cut in range(10000, int(rate / 2), 250):
            verdict = judge(measured(rate=rate, cut=cut))
            assert (verdict.kind, verdict.findings, verdict.borderline, verdict.cliff_hz) == (NOTHING, (), False, None), (rate, cut)
    #? the cliff is there to be found: it is the rate that says nothing may be made of it
    assert find_cliff(bands(32000, cut=14000)).hz == 14000
    #? at a CD's rate and above, the same cut is judged
    assert judge(measured(rate=CD, cut=14000)).kind == LOSSY and judge(measured(rate=48000, cut=14000)).kind == LOSSY
    #? and padded still applies, whatever the rate
    padded = judge(measured(rate=32000, bits=24, bits_used=16, cut=14000))
    assert (padded.kind, padded.findings, padded.cliff_hz) == (PADDED, (PADDED,), None)
    assert judge(measured(rate=22050, bits=24, bits_used=16)).kind == PADDED


def test_padded_is_a_24_bit_file_using_16_bits_or_fewer():
    assert judge(measured(bits=24, bits_used=16)).kind == PADDED
    assert judge(measured(bits=24, bits_used=14)).kind == PADDED
    assert judge(measured(bits=24, bits_used=17)).kind == NOTHING
    assert judge(measured(bits=24, bits_used=20)).kind == NOTHING, "a real 20-bit master in 24"
    assert judge(measured(bits=16, bits_used=8)).kind == NOTHING, "only a 24-bit file is 24-bit in name only"


def test_a_song_can_have_two_findings_and_its_verdict_is_the_first():
    fake_hires = judge(measured(rate=96000, bits=24, bits_used=16, cut=22000))
    assert fake_hires.findings == (PADDED, UPSAMPLED) and fake_hires.kind == PADDED
    lossy_padded = judge(measured(bits=24, bits_used=16, cut=16000))
    assert lossy_padded.findings == (LOSSY, PADDED) and lossy_padded.kind == LOSSY
    assert lossy_padded.words == "Nothing above 16.0 kHz. Uses only 16 of its 24 bits."


def test_a_verdict_says_itself_in_words_and_as_json():
    assert judge(measured(cut=16000)).words == "Nothing above 16.0 kHz."
    assert judge(measured(rate=96000, bits=24, cut=22000)).words == "96 kHz with nothing above 22.0 kHz."
    assert judge(measured(cut=20250)).words.startswith("Cuts off at 20.2 kHz")
    assert audio_check.unreadable("libsndfile can't read it").words == "Couldn't be read: libsndfile can't read it."
    answer = judge(measured(cut=16000)).as_json()
    assert answer == {"verdict": "lossy", "findings": ["lossy"], "borderline": False, "khz": 16.0, "fall_db": 65.0,
                      "over_db": 65.0, "rate": 44100, "bits": 16, "bits_used": 16, "words": "Nothing above 16.0 kHz.",
                      "why": None}


def test_a_song_too_short_for_a_spectrum_is_nothing_found():
    assert judge(Measured(rate=CD, bits=16, bits_used=16, channels=2, bands=(), spectra=0, peak=0.5, seconds=0.01)).kind == NOTHING


# ---------------------------------------------------------------- the pure half: the album rule

def song(kind: str = NOTHING, hz: int | None = None, rate: int = CD, bits: int = 16, used: int | None = None) -> Verdict:
    if kind == UNREADABLE:
        return audio_check.unreadable("libsndfile can't read it")
    findings = (kind,) if kind in audio_check.FLAGGING else ()
    return Verdict(kind=kind, findings=findings, borderline=kind == BORDERLINE, cliff_hz=hz, rate=rate, bits=bits,
                   bits_used=bits if used is None else used)


def lossy(hz: int = 16000) -> Verdict:
    return song(LOSSY, hz)


def test_an_album_is_flagged_at_half_its_judged_songs_and_not_under():
    half = album_verdict([lossy()] * 6 + [song()] * 6)
    assert half.flagged and half.issues == ("looks_lossy",) and (half.lossy, half.suspect, half.judged) == (6, 6, 12)
    under = album_verdict([lossy()] * 5 + [song()] * 7)
    assert not under.flagged and under.issues == () and under.evidence == {}
    assert under.lossy == 5, "the odd songs are still counted, for the run's summary"
    one = album_verdict([lossy()] + [song()] * 11)
    assert not one.flagged


def test_borderline_never_flags():
    album = album_verdict([song(BORDERLINE, 20250)] * 12)
    assert not album.flagged and album.issues == () and album.borderline == 12 and album.suspect == 0
    assert not album_verdict([lossy()] * 5 + [song(BORDERLINE, 20250)] * 7).flagged, "borderline adds nothing to the half"


def test_songs_not_checked_and_songs_that_cant_be_read_are_not_judged():
    album = album_verdict([lossy(), lossy()] + [None] * 10)
    assert (album.flacs, album.checked, album.unchecked, album.judged) == (12, 2, 10, 2)
    assert album.flagged, "2 of the 2 judged"
    assert album.evidence["looks_lossy"].startswith("All 2 songs checked have nothing above 16.0 kHz.")
    unread = album_verdict([lossy()] + [song(UNREADABLE)] * 3)
    assert (unread.judged, unread.unreadable, unread.flagged) == (1, 3, True)
    assert unread.evidence["looks_lossy"].startswith("The one song checked has nothing above")
    nothing = album_verdict([None] * 4 + [song(UNREADABLE)])
    assert not nothing.flagged and nothing.judged == 0, "no judged song: nothing to be half of"
    assert not album_verdict([]).flagged


def test_which_issues_a_flagged_album_raises():
    """Each finding on half the judged songs or more; and when only the three together reach half, the
    commonest (the earlier in FLAGGING on a tie)."""
    padded = song(PADDED, bits=24, used=16)
    mixed = album_verdict([lossy()] * 4 + [padded] * 3 + [song()] * 5)
    assert mixed.flagged and mixed.issues == ("looks_lossy",), "7 of 12 between them; lossy the commoner"
    tied = album_verdict([lossy()] * 3 + [padded] * 3 + [song()] * 6)
    assert tied.flagged and tied.issues == ("looks_lossy",)
    both = Verdict(kind=PADDED, findings=(PADDED, UPSAMPLED), cliff_hz=22000, rate=96000, bits=24, bits_used=16)
    fake_hires = album_verdict([both] * 10)
    assert fake_hires.issues == ("padded_24bit", "looks_upsampled")
    assert (fake_hires.padded, fake_hires.upsampled, fake_hires.suspect) == (10, 10, 10), "a song is suspect once"
    assert not album_verdict([both] * 4 + [song(bits=24, rate=96000)] * 6).flagged


def test_the_evidence_is_said_in_the_specs_words():
    said = album_verdict([lossy()] * 9 + [song()] * 3).evidence["looks_lossy"]
    assert said == "9 of 12 songs have nothing above 16.0 kHz. An MP3 of about 128 kbps stops there; a CD rip doesn't."
    padded = album_verdict([song(PADDED, bits=24, used=16)] * 12).evidence["padded_24bit"]
    assert padded == "Every song uses only 16 of its 24 bits: a 16-bit file padded out."
    stretched = album_verdict([song(UPSAMPLED, 22000, rate=96000, bits=24)] * 12).evidence["looks_upsampled"]
    assert stretched == "Every song is 96 kHz with nothing above 22.0 kHz: a CD-rate file stretched."


def test_the_evidence_agrees_with_its_number_and_names_what_the_cut_is_like():
    one = album_verdict([lossy(19000)] + [song()]).evidence["looks_lossy"]
    assert one == "1 of 2 songs has nothing above 19.0 kHz. An MP3 of about 192 kbps stops there; a CD rip doesn't."
    single = album_verdict([lossy(15000)]).evidence["looks_lossy"]
    assert single == "Its one song has nothing above 15.0 kHz. An MP3 of 96 kbps or less stops there; a CD rip doesn't."
    hires = album_verdict([song(LOSSY, 17500, rate=96000, bits=24)] * 3).evidence["looks_lossy"]
    assert hires == ("Every song has nothing above 17.5 kHz. An MP3 of about 160 kbps stops there; a hi-res "
                     "recording doesn't.")
    some = album_verdict([song(PADDED, bits=24, used=16)] * 2 + [song(bits=24)]).evidence["padded_24bit"]
    assert some == "2 of 3 songs use only 16 of their 24 bits: 16-bit files padded out."
    from_48 = album_verdict([song(UPSAMPLED, 24000, rate=192000, bits=24)] * 2).evidence["looks_upsampled"]
    assert from_48 == "Every song is 192 kHz with nothing above 24.0 kHz: a 48 kHz file stretched."
    #? the lossy songs' cuts differ: the one in the middle is the one said
    spread = album_verdict([lossy(16000), lossy(17000), lossy(19000)]).evidence["looks_lossy"]
    assert "nothing above 17.0 kHz" in spread


def test_every_lossy_cliff_has_words_for_what_it_is_like():
    for hz in range(audio_check.CLIFF_FROM_HZ, audio_check.LOSSY_UP_TO_HZ + 1, audio_check.BAND_HZ):
        assert "An MP3 of " in album_verdict([lossy(hz)]).evidence["looks_lossy"], hz


def test_the_albums_summary_is_what_the_scan_and_the_route_carry():
    summary = album_verdict([lossy()] * 2 + [song(BORDERLINE, 20250), None]).summary()
    assert summary == {"flacs": 4, "checked": 3, "unchecked": 1, "judged": 3, "unreadable": 0, "lossy": 2, "padded": 0,
                       "upsampled": 0, "suspect": 2, "borderline": 1, "flagged": True, "issues": ["looks_lossy"],
                       "evidence": {"looks_lossy": "2 of the 3 songs checked have nothing above 16.0 kHz. An MP3 of "
                                                   "about 128 kbps stops there; a CD rip doesn't."}}


# ---------------------------------------------------------------- the queue's three issues (pure)

def scan_album(keys, path="Portishead/Dummy (1994)") -> dict:
    """An album as the scan reports it, as far as attach_issues reads it: clean but for its songs' checks."""
    tracks = [{"filename": f"{n:02d}.flac", "title": f"t{n}", "position": n, "has_title_tag": True,
               "artist": "Portishead", "albumartist": "Portishead", "audio_key": key} for n, key in enumerate(keys, 1)]
    return {"key": "rel", "artist": "Portishead", "album": "Dummy", "year": "1994", "original_year": "1994",
            "edition": "", "release_mbid": "rel", "art": "file", "path": path, "track_count": len(tracks),
            "untitled_tracks": 0, "mixed_tags": False, "tracks": tracks}


def test_the_three_issues_are_described_and_wrong_not_blocking():
    for code, label in (("looks_lossy", "Looks Like a Lossy Copy"), ("padded_24bit", "24-Bit in Name Only"),
                        ("looks_upsampled", "Looks Upsampled")):
        assert ISSUE_TYPES[code]["label"] == label
        assert ISSUE_TYPES[code]["severity"] == WRONG < BLOCKING, "the album may be perfectly identified"
        assert ISSUE_TYPES[code]["hint"].endswith(".")
    assert set(audio_check.ISSUE_OF.values()) <= set(ISSUE_TYPES)


def test_the_queue_raises_them_from_verdicts_handed_in_never_off_the_album():
    album = scan_album(["s:a", "s:b", "s:c", "s:d"])
    assert inspect_album(album) == []
    assert inspect_album(album, audio=("looks_lossy",)) == ["looks_lossy"]
    assert inspect_album(album, audio=("made_up",)) == [], "a code the queue can't describe is never raised"

    checks = {"s:a": lossy(), "s:b": lossy(), "s:c": song()}
    summary = attach_issues([album], checks=checks)
    assert album["issues"] == ["looks_lossy"] and album["needs_attention"] and album["severity"] == WRONG
    assert album["audio_check"]["flagged"] and album["audio_check"]["unchecked"] == 1
    assert album["audio_check"]["evidence"]["looks_lossy"].startswith("2 of the 3 songs checked have")
    assert summary["by_issue"] == {"looks_lossy": 1} and summary["total"] == 1

    unchecked = scan_album(["s:x", "s:y"])
    attach_issues([unchecked], checks=checks)
    assert unchecked["issues"] == [] and unchecked["audio_check"]["unchecked"] == 2, "not checked yet raises nothing"

    no_flac = scan_album(["", ""])
    attach_issues([no_flac], checks=checks)
    assert no_flac["audio_check"] is None, "an album with no FLAC song has nothing to say"


def test_ignoring_is_the_queues_own_per_issue():
    album = scan_album(["s:a"])
    reviews = {album["path"]: {"ignored_issues": ["looks_lossy"]}}
    summary = attach_issues([album], reviews, checks={"s:a": lossy()})
    assert album["issues"] == ["looks_lossy"] and album["ignored_issues"] == ["looks_lossy"]
    assert not album["needs_attention"] and summary["total"] == 0
    assert album["audio_check"]["flagged"], "ignored in the queue, still said of the album"


def test_the_librarys_summary_counts_what_the_run_is_drawn_from():
    albums = [scan_album(["s:a", "s:b"], "A/One"), scan_album(["s:x", "s:y"], "A/Two"), scan_album([""], "A/Three"),
              scan_album(["s:m", "s:u"], "A/Four")]
    attach_issues(albums, checks={"s:a": lossy(), "s:b": lossy(), "s:m": song(BORDERLINE, 20250), "s:u": song(UNREADABLE)})
    assert audio_check.library_summary(albums) == {"flac_albums": 3, "unchecked_albums": 1, "unchecked_songs": 2,
                                                   "flagged_albums": 1, "borderline_albums": 1, "unreadable_songs": 1}


# ---------------------------------------------------------------- the key

STREAMINFO_ONLY = (b"fLaC" + b"\x80\x00\x00\x22"
                   + b"\x10\x00\x10\x00\x00\x00\x00\x00\x00\x00\x0a\xc4\x42\xf0\x00\x00\x00\x00" + b"\x00" * 16)


def test_the_key_is_the_loudness_key_and_a_file_with_no_md5_gets_one_of_its_own():
    with_md5 = STREAMINFO_ONLY[8:26] + b"\x01" * 16
    assert audio_check.file_key(with_md5, 10, 20) == loudness.audio_key(with_md5, None)
    assert audio_check.file_key(with_md5, 10, 20) == audio_check.file_key(with_md5, 99, 99), "the audio, not the file"
    zeros = STREAMINFO_ONLY[8:42]
    assert loudness.audio_key(zeros, None) is None
    key = audio_check.file_key(zeros, 10, 20)
    assert key.startswith("f:") and key == audio_check.file_key(zeros, 10, 20)
    assert key != audio_check.file_key(zeros, 11, 20) and key != audio_check.file_key(zeros, 10, 21), "a retag moves it"
    assert audio_check.file_key(None, 1, 1) is None and audio_check.file_key(b"short", 1, 1) is None


def test_a_file_with_no_md5_is_keyed_the_same_by_the_scan_and_a_check(tmp_path):
    folder = tmp_path / "Artist" / "Album"
    folder.mkdir(parents=True)
    path = folder / "01.flac"
    path.write_bytes(STREAMINFO_ONLY)
    scanned = library.read_album_dir(folder, tmp_path)["tracks"][0]["audio_key"]
    assert scanned.startswith("f:") and scanned == audio_check_kept.identify(path)[0]
    moved = folder / "renamed.flac"
    path.rename(moved)
    assert audio_check_kept.identify(moved)[0] == scanned, "no path in it: a rename keeps it"
    tagged = FLAC(str(moved))
    tagged["title"] = "A longer title than the padding holds " * 40
    tagged.save()
    assert audio_check_kept.identify(moved)[0] != scanned, "said plainly: a retag measures such a file again"


def test_a_file_that_isnt_a_flac_has_no_key(tmp_path):
    (tmp_path / "x.flac").write_bytes(b"not a flac at all")
    assert audio_check_kept.identify(tmp_path / "x.flac")[0] is None
    assert audio_check_kept.identify(tmp_path / "gone.flac")[0] is None


# ---------------------------------------------------------------- the stretches

def test_stretches_are_spread_through_the_song_and_never_past_its_end():
    assert audio_check.stretches(0) == []
    assert audio_check.stretches(5000) == [(0, 5000)], "a short song is read whole"
    assert audio_check.stretches(2 * audio_check.STRETCH_FRAMES) == [(0, 2 * audio_check.STRETCH_FRAMES)]
    for frames in (2 * audio_check.STRETCH_FRAMES + 1, CD * 8, CD * 60, CD * 240, 192000 * 600):
        plan = audio_check.stretches(frames)
        assert 1 <= len(plan) <= audio_check.STRETCHES
        starts = [start for start, _ in plan]
        assert starts == sorted(set(starts)), frames
        assert all(count == audio_check.STRETCH_FRAMES for _, count in plan)
        assert starts[0] >= int(frames * audio_check.EDGE) and starts[-1] + audio_check.STRETCH_FRAMES <= frames
        assert all(b - a >= audio_check.STRETCH_FRAMES for a, b in zip(starts, starts[1:])), "none overlaps the next"
    whole = audio_check.stretches(CD * 240)
    assert len(whole) == audio_check.STRETCHES
    assert whole[-1][0] + audio_check.STRETCH_FRAMES == CD * 240 - int(CD * 240 * audio_check.EDGE), "the last ends at the edge"


# ---------------------------------------------------------------- the files (numpy and soundfile from here)

def noise(np, rate: int, seconds: float, seed: int = 1, level: float = 0.25):
    """Stereo noise with content right up to the rate's limit, falling 3 dB an octave as music roughly does."""
    count = int(rate * seconds)
    spectrum = np.fft.rfft(np.random.default_rng(seed).standard_normal((count, 2)), axis=0)
    freqs = np.fft.rfftfreq(count, 1 / rate)
    freqs[0] = freqs[1]
    pink = np.fft.irfft(spectrum / np.sqrt(freqs)[:, None], n=count, axis=0)
    return level * pink / np.abs(pink).max()


def shaped(np, samples, rate: int, gain):
    """`samples` with each frequency's level multiplied by gain(frequencies)."""
    count = len(samples)
    freqs = np.fft.rfftfreq(count, 1 / rate)
    return np.fft.irfft(np.fft.rfft(samples, axis=0) * gain(freqs)[:, None], n=count, axis=0)


def low_passed(np, samples, rate: int, cut: float):
    """What stands in for a lossy copy: everything above `cut` Hz gone."""
    return shaped(np, samples, rate, lambda freqs: (freqs <= cut).astype(float))


def stretched(np, samples, rate: int, to: int):
    """`samples` at `rate` as the same sound at `to`: its spectrum in a longer transform, nothing added."""
    count = len(samples)
    longer = count * to // rate
    assert longer * rate == count * to, "whole numbers of samples at both rates"
    spectrum = np.fft.rfft(samples, axis=0)
    wide = np.zeros((longer // 2 + 1, samples.shape[1]), dtype=complex)
    wide[:len(spectrum)] = spectrum
    return np.fft.irfft(wide, n=longer, axis=0) * (longer / count)


def write(sf, path: Path, samples, rate: int, subtype: str = "PCM_16") -> Path:
    path.parent.mkdir(parents=True, exist_ok=True)
    sf.write(str(path), samples, rate, format="FLAC", subtype=subtype)
    return path


@pytest.fixture(scope="module")
def files(tmp_path_factory):
    """One of each kind of file, made once."""
    np, sf = libs()
    root = tmp_path_factory.mktemp("audio-check")
    full = noise(np, CD, SECONDS)
    as_16 = np.round(full * 32767).astype(np.int32)
    hi = noise(np, 96000, 4, seed=2)
    time = np.arange(CD * SECONDS) / CD
    made = {
        "real": write(sf, root / "real.flac", full, CD),
        #? each cut 100 Hz under a band's edge: a wall this sheer (no encoder's is) leaks the width of the
        #? window's main lobe, about 50 Hz, and on the edge itself would read as stopping a band higher
        "lossy": write(sf, root / "lossy.flac", low_passed(np, full, CD, 15900), CD),
        "lossy-19": write(sf, root / "lossy-19.flac", low_passed(np, full, CD, 18900), CD),
        "borderline": write(sf, root / "borderline.flac", low_passed(np, full, CD, 20150), CD),
        "near-limit": write(sf, root / "near-limit.flac", low_passed(np, full, CD, 21400), CD),
        #? a real, dull recording: it rolls off from 3 kHz into the floor, 18 dB an octave - a slope, no wall
        "dull": write(sf, root / "dull.flac", 0.3 * shaped(np, full, CD, lambda f: 1 / (1 + (f / 3000) ** 3)) / 0.25, CD),
        "tone": write(sf, root / "tone.flac", np.column_stack([0.5 * np.sin(2 * np.pi * 1000 * time)] * 2), CD),
        "high-tone": write(sf, root / "high-tone.flac", np.column_stack([0.5 * np.sin(2 * np.pi * 15000 * time)] * 2), CD),
        "silence": write(sf, root / "silence.flac", np.zeros((CD * 4, 2)), CD, "PCM_24"),
        "short": write(sf, root / "short.flac", full[:1000], CD),
        "real-24": write(sf, root / "real-24.flac", full, CD, "PCM_24"),
        #? 16-bit samples at the top of 24: the low 8 bits never set
        "padded": write(sf, root / "padded.flac", as_16 << 16, CD, "PCM_24"),
        "real-hires": write(sf, root / "real-hires.flac", hi, 96000, "PCM_24"),
        #? a CD-rate signal as a resampler leaves it - rolled off just under its limit - at 96 kHz
        "upsampled": write(sf, root / "upsampled.flac",
                           stretched(np, low_passed(np, full[:CD * 4], CD, 21900), CD, 96000), 96000, "PCM_24"),
        "lossy-hires": write(sf, root / "lossy-hires.flac", low_passed(np, hi, 96000, 15900), 96000, "PCM_24"),
        "mono": write(sf, root / "mono.flac", low_passed(np, full, CD, 15900)[:, :1], CD),
    }
    return made


def verdict_of(path) -> Verdict:
    return judge(audio_check.measure_file(path))


def test_a_real_file_has_nothing_found(files):
    for name in ("real", "real-24", "real-hires"):
        verdict = verdict_of(files[name])
        assert verdict.kind == NOTHING and verdict.findings == () and not verdict.borderline, name
        assert verdict.words == "Nothing found.", "never 'genuine'"


def test_a_low_passed_file_looks_lossy_and_says_where_it_stops(files):
    verdict = verdict_of(files["lossy"])
    assert verdict.kind == LOSSY and verdict.findings == (LOSSY,)
    assert verdict.cliff_hz == 16000 and verdict.words == "Nothing above 16.0 kHz."
    assert verdict.fall_db >= audio_check.CLIFF_FALL_DB and verdict.over_db >= audio_check.CLIFF_OVER_DB
    assert verdict_of(files["lossy-19"]).cliff_hz == 19000
    hires = verdict_of(files["lossy-hires"])
    assert hires.kind == LOSSY and hires.cliff_hz == 16000, "a lossy file's cut, at any rate"
    assert verdict_of(files["mono"]).kind == LOSSY


def test_a_cut_at_20_khz_is_only_borderline_and_one_at_the_files_limit_is_nothing(files):
    borderline = verdict_of(files["borderline"])
    assert borderline.kind == BORDERLINE and borderline.findings == () and borderline.cliff_hz == 20250
    assert verdict_of(files["near-limit"]).kind == NOTHING


def test_a_genuine_but_dull_file_is_not_flagged(files):
    """A slope into the floor, not a wall."""
    measured_dull = audio_check.measure_file(files["dull"])
    assert find_cliff(measured_dull.bands) is None
    assert judge(measured_dull).kind == NOTHING
    #? and it IS dull: its top is at the floor, 40 dB and more under its middle
    assert measured_dull.bands[80] < measured_dull.bands[12] - 4000


def test_pure_tones_and_digital_silence_are_nothing_found(files):
    assert verdict_of(files["tone"]).kind == NOTHING
    assert verdict_of(files["high-tone"]).kind == NOTHING
    silence = audio_check.measure_file(files["silence"])
    assert silence.bits_used == 0 and silence.peak == 0.0 and set(silence.bands) == {round(audio_check.FLOOR_DB * 100)}
    assert judge(silence).kind == NOTHING, "24-bit silence uses no bits, and isn't padded"


def test_a_very_short_file_is_measured_and_nothing_is_found(files):
    short = audio_check.measure_file(files["short"])
    assert short.spectra == 0 and short.bands == () and short.bits_used == 16
    assert round(short.seconds * CD) == 1000
    assert judge(short).kind == NOTHING


def test_a_padded_file_is_24_bit_in_name_only(files):
    padded = audio_check.measure_file(files["padded"])
    assert (padded.bits, padded.bits_used) == (24, 16)
    verdict = judge(padded)
    assert verdict.kind == PADDED and verdict.findings == (PADDED,) and verdict.words == "Uses only 16 of its 24 bits."
    real = audio_check.measure_file(files["real-24"])
    assert (real.bits, real.bits_used) == (24, 24)


def test_an_upsampled_file_is_hi_res_with_nothing_above_a_cds_limit(files):
    verdict = verdict_of(files["upsampled"])
    assert verdict.kind == UPSAMPLED and verdict.findings == (UPSAMPLED,), "its 24 bits are all used: not padded"
    assert verdict.cliff_hz == 22000 and verdict.words == "96 kHz with nothing above 22.0 kHz."
    assert verdict_of(files["real-hires"]).kind == NOTHING


def test_a_real_32_khz_file_with_its_own_filter_is_nothing_found(tmp_path):
    np, sf = libs()
    #? as a 32 kHz recording is: everything up to its anti-alias filter, 1.6 kHz under its limit
    own = write(sf, tmp_path / "real-32.flac", low_passed(np, noise(np, 32000, SECONDS), 32000, 14400), 32000)
    measured_own = audio_check.measure_file(own)
    assert find_cliff(measured_own.bands, measured_own.band_hz).hz == 14500, "the wall an MP3 of 96 kbps has too"
    assert judge(measured_own).kind == NOTHING and judge(measured_own).cliff_hz is None
    slow = write(sf, tmp_path / "real-22.flac", noise(np, 22050, SECONDS), 22050)
    assert verdict_of(slow).kind == NOTHING


def test_a_24_bit_files_floor_is_kept_far_below_a_loud_sound(tmp_path):
    """What is kept is kept for good, so it is the file's: a loud 24-bit file's floor is some 150 dB under its
    sound, which a band taken as the difference of two running totals rounds away to nothing (-200)."""
    np, sf = libs()
    loud = low_passed(np, noise(np, CD, SECONDS, level=0.9), CD, 8000)
    kept = audio_check.measure_file(write(sf, tmp_path / "loud-24.flac", loud, CD, "PCM_24"))
    sound = [value / 100 for value in kept.bands[4:28]]
    floor = [value / 100 for value in kept.bands[40:]]
    assert min(sound) > -75
    assert all(-185 < value < -160 for value in floor), ("a 24-bit file's rounding, not nothing", min(floor), max(floor))
    assert max(floor) - min(floor) < 3, "and flat, as rounding is"
    assert audio_check.FLOOR_DB < min(floor) - 15
    #? and it survives being kept
    assert audio_check.measured_of(audio_check.row_of("s:k", kept)).bands == kept.bands


def test_what_is_measured_is_what_the_file_says_it_is(files):
    real = audio_check.measure_file(files["real"])
    assert (real.rate, real.bits, real.bits_used, real.channels) == (CD, 16, 16, 2)
    assert len(real.bands) == 88 and real.band_hz == 250 and real.seconds == SECONDS
    assert real.spectra == 4 * 31, "four stretches, 31 half-overlapped spectra each"
    assert 0.2 < real.peak <= 0.25
    hires = audio_check.measure_file(files["real-hires"])
    assert (hires.rate, hires.bits, len(hires.bands)) == (96000, 24, 192)
    assert audio_check.measure_file(files["mono"]).channels == 1


def test_a_measurement_survives_being_kept_and_is_judged_the_same(files):
    measured_lossy = audio_check.measure_file(files["lossy"])
    row = audio_check.row_of("s:key", measured_lossy)
    assert row["shape"] == audio_check.SHAPE and len(row["bands"]) == 2 * 88
    assert audio_check.measured_of(row) == measured_lossy
    assert audio_check.verdict_of(row) == judge(measured_lossy)
    assert audio_check.verdict_of({**row, "shape": audio_check.SHAPE + 1}) is None, "another shape is measured again"
    assert audio_check.verdict_of({**row, "bands": b"odd"}) is None
    unread = audio_check.unreadable_row("s:key", "libsndfile can't read it")
    assert audio_check.verdict_of(unread) == audio_check.unreadable("libsndfile can't read it")


def test_a_threshold_can_change_without_the_file_being_read_again(files, monkeypatch):
    """What is kept is the measurement: the row judged under another threshold is another verdict."""
    row = audio_check.row_of("s:key", audio_check.measure_file(files["borderline"]))
    assert audio_check.verdict_of(row).kind == BORDERLINE
    monkeypatch.setattr(audio_check, "LOSSY_UP_TO_HZ", 20500)
    monkeypatch.setattr(audio_check, "LOSSY_LIKE", audio_check.LOSSY_LIKE + ((20500, "about 256 kbps"),))
    assert audio_check.verdict_of(row).kind == LOSSY


def test_only_the_stretches_are_read_and_they_are_where_stretches_says(tmp_path, monkeypatch):
    """Seeking, pinned: a song that is a low-passed file exactly in its stretches and full-band noise
    everywhere else reads as lossy only if every stretch was read from where it was meant to be - and no more
    of the file than the stretches is ever read."""
    np, sf = libs()
    seconds = 70
    full = noise(np, CD, seconds, seed=5)
    cut = low_passed(np, full, CD, 15900)
    plan = audio_check.stretches(len(full))
    assert len(plan) == audio_check.STRETCHES
    patched = full.copy()
    for first, count in plan:
        patched[first:first + count] = cut[first:first + count]
    path = write(sf, tmp_path / "patched.flac", patched, CD)
    assert not FLAC(str(path)).seektable, "soundfile writes no seek table: this is seeking without one"

    read = []
    real_read = sf.SoundFile.read

    def counting(self, frames=-1, *args, **kwargs):
        block = real_read(self, frames, *args, **kwargs)
        read.append(len(block))
        return block

    monkeypatch.setattr(sf.SoundFile, "read", counting)
    measured_patched = audio_check.measure_file(path)
    assert sum(read) == audio_check.STRETCHES * audio_check.STRETCH_FRAMES < len(full) * 0.9
    assert judge(measured_patched).cliff_hz == 16000
    monkeypatch.undo()
    #? and the same song read a stretch out of place has the full-band noise in it: no wall
    shifted = full.copy()
    for first, count in plan:
        shifted[first + 3000:first + 3000 + count] = cut[first + 3000:first + 3000 + count]
    assert verdict_of(write(sf, tmp_path / "shifted.flac", shifted, CD)).kind == NOTHING


def test_a_song_that_doesnt_say_how_long_it_is_has_its_head_read(files, tmp_path):
    data = bytearray(files["lossy"].read_bytes())
    assert data[:4] == b"fLaC"
    #? STREAMINFO's total samples: the low 4 bits of its byte 13 and the four after
    data[8 + 13] &= 0xF0
    data[8 + 14:8 + 18] = b"\x00" * 4
    path = tmp_path / "unknown-length.flac"
    path.write_bytes(bytes(data))
    measured_head = audio_check.measure_file(path)
    #? what was read of it: libsndfile ends such a song with an error, the last part-stretch unread
    assert measured_head.spectra > 0 and SECONDS - 1.5 < measured_head.seconds <= SECONDS
    assert judge(measured_head).kind == LOSSY


def test_a_stop_is_looked_at_between_stretches(files):
    stop = threading.Event()
    stop.set()
    with pytest.raises(audio_check.Stopped):
        audio_check.measure_file(files["real"], stop)


def damaged_copy(files, path: Path) -> Path:
    """A file cut short, as a download that stopped is: its tags and STREAMINFO whole (the scan makes a track
    of it, with the key of the whole file), and the last 40% of its sound not there."""
    whole = files["real"].read_bytes()
    path.write_bytes(whole[:len(whole) * 6 // 10])
    return path


def apple_double(path: Path) -> Path:
    """The `._` companion macOS leaves beside a file on a share: named .flac, and no audio at all."""
    path.write_bytes(bytes([0, 5, 22, 7, 0, 2, 0, 0]) + b"Mac OS X        " + bytes(200))
    return path


def twenty_bit_copy(files, path: Path) -> Path:
    """A FLAC whose STREAMINFO says 20 bits a sample: a depth libsndfile won't open (its frames are still the
    16-bit ones, which it never gets as far as reading)."""
    data = bytearray(files["real"].read_bytes())
    data[8 + 12] = (data[8 + 12] & 0xFE) | (19 >> 4)
    data[8 + 13] = (data[8 + 13] & 0x0F) | ((19 & 0xF) << 4)
    path.write_bytes(bytes(data))
    assert audio_check.depth_of(bytes(data[8:42])) == 20
    return path


def test_a_file_libsndfile_cant_read_cant_be_checked_and_a_missing_one_is_an_oserror(files, tmp_path):
    libs()
    garbage = tmp_path / "garbage.flac"
    garbage.write_bytes(b"fLaC" + b"\x00" * 4000)
    with pytest.raises(audio_check.CannotCheck):
        audio_check.measure_file(garbage)
    with pytest.raises(audio_check.CannotCheck):
        audio_check.measure_file(damaged_copy(files, tmp_path / "damaged.flac"))
    with pytest.raises(audio_check.CannotCheck):
        audio_check.measure_file(twenty_bit_copy(files, tmp_path / "twenty.flac"))
    assert audio_check.depth_of(files["real"].read_bytes()[8:42]) == 16
    assert audio_check.depth_of(files["real-24"].read_bytes()[8:42]) == 24
    assert audio_check.depth_of(None) is None
    wav = tmp_path / "really-a-wav.flac"
    np, sf = libs()
    sf.write(str(wav), np.zeros((1000, 2)), CD, format="WAV", subtype="PCM_16")
    with pytest.raises(audio_check.CannotCheck, match="not FLAC"):
        audio_check.measure_file(wav)
    with pytest.raises(OSError):
        audio_check.measure_file(tmp_path / "gone.flac")


def test_the_reason_a_file_cant_be_read_never_holds_its_path(store, files, tmp_path):
    """soundfile's message is "Error opening '/music/…/x.flac': …": the reason is kept and answered, and a
    server's paths are no part of either."""
    folder = tmp_path / "A Folder Named In No Reason"
    folder.mkdir()
    cases = {"garbage.flac": None, "twenty.flac": None, "damaged.flac": None}
    (folder / "garbage.flac").write_bytes(b"fLaC" + b"\x00" * 4000)
    twenty_bit_copy(files, folder / "twenty.flac")
    damaged_copy(files, folder / "damaged.flac")
    for name in cases:
        with pytest.raises(audio_check.CannotCheck) as refused:
            audio_check.measure_file(folder / name)
        why = str(refused.value)
        assert why.startswith("libsndfile ") and "(" in why, "libsndfile's own words are still there"
        assert str(tmp_path) not in why and folder.name not in why and name not in why and "/" not in why, why
    #? ...in what is answered of a file nothing is kept of
    with pytest.raises(audio_check_kept.NotChecked) as refused:
        run(audio_check_kept.check_file(store, folder / "damaged.flac"))
    assert folder.name not in refused.value.why and "/" not in refused.value.why
    #? ...and in what is kept of one that is
    verdict, _ = run(audio_check_kept.check_file(store, folder / "twenty.flac"))
    with sqlite3.connect(store.path) as connection:
        [(kept_why,)] = connection.execute("SELECT why FROM audio_check").fetchall()
    assert kept_why == verdict.why and "/" not in kept_why and folder.name not in verdict.words
    #? an error with no words of libsndfile's own is never said whole
    assert str(audio_check._cannot("libsndfile can't read it", RuntimeError(f"Error opening '{folder}/x.flac'"))) == "libsndfile can't read it"


# ---------------------------------------------------------------- the scan carries each song's key

def tag(path: Path, **tags) -> Path:
    audio = FLAC(str(path))
    for key, value in tags.items():
        audio[key] = str(value)
    audio.save()
    return path


def album_of(files, root: Path, folder: str, names, **tags) -> Path:
    """An album folder under `root` holding copies of the made files, tagged as one album."""
    artist, name = folder.split("/")
    directory = root / artist / name
    directory.mkdir(parents=True, exist_ok=True)
    for number, made in enumerate(names, 1):
        target = directory / f"{number:02d} - {made}.flac"
        shutil.copy(files[made], target)
        tag(target, artist=artist, albumartist=artist, album=name, title=f"Track {number}", tracknumber=number, **tags)
    return directory


def test_the_scans_key_is_exactly_the_key_a_songs_loudness_is_kept_under(files, tmp_path):
    """The pin: what read_album_dir() gives each FLAC track - from the STREAMINFO mutagen has already parsed,
    no second open - is byte for byte what levels.streaminfo_of() and loudness.audio_key() give the same file,
    which is also what a check reads (audio_check_kept.identify)."""
    folder = album_of(files, tmp_path, "Portishead/Dummy", ["real", "lossy", "padded", "upsampled", "silence", "short", "mono"])
    album = library.read_album_dir(folder, tmp_path)
    assert len(album["tracks"]) == 7
    seen = set()
    for track in album["tracks"]:
        path = folder / track["filename"]
        raw = levels.streaminfo_of(path)
        assert raw is not None and len(raw) == 34
        assert audio_check.tagged_streaminfo(FLAC(str(path))) == raw
        assert track["audio_key"] == loudness.audio_key(raw, None) == audio_check_kept.identify(path)[0]
        assert track["audio_key"].startswith("s:")
        seen.add(track["audio_key"])
    assert len(seen) == 7


def test_the_key_survives_a_retag_and_a_rename_and_an_id3_tag_in_front(files, tmp_path):
    folder = album_of(files, tmp_path, "Portishead/Dummy", ["lossy"])
    path = next(folder.iterdir())
    key = library.read_album_dir(folder, tmp_path)["tracks"][0]["audio_key"]
    tag(path, title="Another title entirely " * 30, comment="x" * 5000)
    moved = path.with_name("99 - renamed.flac")
    path.rename(moved)
    assert library.read_album_dir(folder, tmp_path)["tracks"][0]["audio_key"] == key == audio_check_kept.identify(moved)[0]
    #? an ID3v2 tag in front of the stream, longer than src/levels.py reads: mutagen's reading is the fallback,
    #? so the scan and a check still agree
    body = moved.read_bytes()
    size = 100_000
    header = b"ID3\x04\x00\x00" + bytes([(size >> 21) & 0x7F, (size >> 14) & 0x7F, (size >> 7) & 0x7F, size & 0x7F])
    moved.write_bytes(header + b"\x00" * size + body)
    assert levels.streaminfo_of(moved) is None
    assert audio_check_kept.identify(moved)[0] == key
    assert library.read_album_dir(folder, tmp_path)["tracks"][0]["audio_key"] == key


def test_only_flac_tracks_carry_a_key_and_it_never_goes_on_the_wire(files, tmp_path):
    folder = album_of(files, tmp_path, "Portishead/Dummy", ["real"])
    shutil.copy(files["real"], folder / "02 - really a flac.mp3")
    album = library.read_album_dir(folder, tmp_path)
    keys = {track["filename"]: track["audio_key"] for track in album["tracks"]}
    assert keys["01 - real.flac"].startswith("s:")
    assert keys.get("02 - really a flac.mp3", "") == "", "FLAC by its name AND its contents - what a check lists"
    assert library.SCAN_FORMAT >= 10
    wire = library.compact_for_wire([album])[0]
    assert all("audio_key" not in track for track in wire["tracks"])
    assert "audio_key" in library.TRACK_SERVER_ONLY_FIELDS


# ---------------------------------------------------------------- kept, and read back

@pytest.fixture(autouse=True)
def fresh():
    """Nothing in memory of another test's store, scan or kept answers."""
    def clear():
        audio_check_kept.forget()
        library.clear_scan_cache()
        route._cache_loaded_for = None
        route._kept_summary = None
        route._kept_answers.clear()
    clear()
    yield
    clear()


@pytest.fixture
def store(tmp_path):
    kept = JobStore(str(tmp_path / "state" / "deadwax.db"))
    kept.init()
    return kept


def spied(monkeypatch) -> list:
    """Every file measure_file is asked to measure."""
    seen = []
    real = audio_check.measure_file

    def spy(path, *args, **kwargs):
        seen.append(Path(path).name)
        return real(path, *args, **kwargs)

    monkeypatch.setattr(audio_check_kept.audio_check, "measure_file", spy)
    return seen


def rows(store: JobStore) -> list[tuple]:
    with sqlite3.connect(store.path) as connection:
        return connection.execute("SELECT audio_key, shape, state FROM audio_check ORDER BY audio_key").fetchall()


def test_the_store_keeps_a_measurement_by_its_key(store, files):
    row = audio_check.row_of("s:one", audio_check.measure_file(files["lossy"]))
    assert run(store.audio_check_put(row))
    assert run(store.audio_check_put(audio_check.unreadable_row("s:two", "no")))
    kept = {found["audio_key"]: found for found in run(store.audio_check_all(audio_check.SHAPE))}
    assert set(kept) == {"s:one", "s:two"}
    assert audio_check.verdict_of(kept["s:one"]).kind == LOSSY and kept["s:one"]["checked_at"]
    assert audio_check.verdict_of(kept["s:two"]).kind == UNREADABLE
    assert run(store.audio_check_all(audio_check.SHAPE + 1)) == []
    #? replaced under its key, never doubled
    assert run(store.audio_check_put({**row, "bits_used": 12}))
    [again] = [found for found in run(store.audio_check_all(audio_check.SHAPE)) if found["audio_key"] == "s:one"]
    assert again["bits_used"] == 12 and len(rows(store)) == 2
    assert not hasattr(store, "audio_check_get"), "nothing reads rows by key: they are read once, whole"


def test_a_store_that_isnt_there_keeps_nothing_and_says_so():
    gone = JobStore("/nonexistent-folder-for-deadwax-tests/deadwax.db")
    assert not gone.available
    assert run(gone.audio_check_all(audio_check.SHAPE)) is None
    assert not run(gone.audio_check_put(audio_check.unreadable_row("s:one", "no")))


def test_a_song_checked_already_is_not_measured_again_wherever_its_file_is(store, files, tmp_path, monkeypatch):
    seen = spied(monkeypatch)
    verdict, fresh_one = run(audio_check_kept.check_file(store, files["lossy"]))
    assert verdict.kind == LOSSY and fresh_one and seen == ["lossy.flac"]
    #? the same audio, tagged again and under another name: its key is the same, so nothing is read
    copy = tmp_path / "elsewhere" / "renamed.flac"
    copy.parent.mkdir()
    shutil.copy(files["lossy"], copy)
    tag(copy, title="Retagged")
    again, fresh_two = run(audio_check_kept.check_file(store, copy))
    assert again == verdict and not fresh_two and seen == ["lossy.flac"]
    #? and after a restart: read from the database, judged again, still not measured
    audio_check_kept.forget()
    restarted, fresh_three = run(audio_check_kept.check_file(store, copy))
    assert restarted == verdict and not fresh_three and seen == ["lossy.flac"]
    #? unless asked to
    forced, fresh_four = run(audio_check_kept.check_file(store, copy, again=True))
    assert forced == verdict and fresh_four and seen == ["lossy.flac", "renamed.flac"]
    assert len(rows(store)) == 1


def test_a_row_of_another_shape_is_measured_again_and_replaced(store, files, monkeypatch):
    key = audio_check_kept.identify(files["lossy"])[0]
    old = audio_check.row_of(key, Measured(rate=CD, bits=16, bits_used=16, channels=2, bands=bands(), spectra=9,
                                           peak=0.5, seconds=1.0))
    assert run(store.audio_check_put({**old, "shape": audio_check.SHAPE - 1}))
    assert rows(store) == [(key, audio_check.SHAPE - 1, "measured")]
    assert run(audio_check_kept.verdicts(store)) == {}, "a row of another shape is no verdict"
    seen = spied(monkeypatch)
    verdict, fresh_one = run(audio_check_kept.check_file(store, files["lossy"]))
    assert verdict.kind == LOSSY and fresh_one and seen == ["lossy.flac"]
    assert rows(store) == [(key, audio_check.SHAPE, "measured")]


def test_a_depth_libsndfile_cant_open_is_kept_as_unreadable_and_tried_once(store, files, tmp_path, monkeypatch):
    twenty = twenty_bit_copy(files, tmp_path / "twenty.flac")
    key = audio_check_kept.identify(twenty)[0]
    assert key is not None and key != audio_check_kept.identify(files["real"])[0]
    seen = spied(monkeypatch)
    verdict, fresh_one = run(audio_check_kept.check_file(store, twenty))
    assert verdict.kind == UNREADABLE and fresh_one
    assert verdict.words == "Couldn't be read: it is a 20-bit FLAC, which deadwax can't read."
    again, fresh_two = run(audio_check_kept.check_file(store, twenty))
    assert again == verdict and not fresh_two and seen == ["twenty.flac"]
    assert rows(store) == [(key, audio_check.SHAPE, "unreadable")]


def test_a_damaged_file_keeps_nothing_so_a_good_copy_of_the_same_audio_is_still_checked(store, files, tmp_path, monkeypatch):
    """The key is the AUDIO's: a file cut short has the key of the whole file it was cut from, and must not
    leave "couldn't be read" behind for it."""
    damaged = damaged_copy(files, tmp_path / "damaged.flac")
    assert audio_check_kept.identify(damaged)[0] == audio_check_kept.identify(files["real"])[0]
    seen = spied(monkeypatch)
    for _ in range(2):
        with pytest.raises(audio_check_kept.NotChecked) as refused:
            run(audio_check_kept.check_file(store, damaged))
        assert refused.value.why
    assert seen == ["damaged.flac"] * 2, "tried again each time: nothing was kept"
    assert rows(store) == []
    verdict, fresh_one = run(audio_check_kept.check_file(store, files["real"]))
    assert verdict.kind == NOTHING and fresh_one


def test_a_file_that_couldnt_be_opened_just_now_keeps_nothing(store, files, tmp_path, monkeypatch):
    def away(path, *args, **kwargs):
        raise PermissionError("the disk is away")

    monkeypatch.setattr(audio_check_kept.audio_check, "measure_file", away)
    with pytest.raises(audio_check_kept.NotChecked) as refused:
        run(audio_check_kept.check_file(store, files["real"]))
    assert refused.value.why == audio_check_kept.READ_FAILED
    assert rows(store) == [] and run(audio_check_kept.verdicts(store)) == {}
    with pytest.raises(audio_check_kept.NotChecked) as refused:
        run(audio_check_kept.check_file(store, tmp_path / "gone.flac"))
    assert refused.value.why == audio_check_kept.READ_FAILED
    (tmp_path / "text.flac").write_bytes(b"words")
    with pytest.raises(audio_check_kept.NotChecked) as refused:
        run(audio_check_kept.check_file(store, tmp_path / "text.flac"))
    assert refused.value.why == audio_check_kept.NOT_FLAC


def test_the_verdicts_in_hand_are_never_changed_only_replaced(store, files):
    before = run(audio_check_kept.verdicts(store))
    first = audio_check_kept.stamp()
    run(audio_check_kept.check_file(store, files["lossy"]))
    after = run(audio_check_kept.verdicts(store))
    assert before == {} and len(after) == 1 and before is not after, "a reader in a thread holds one that never moves"
    assert audio_check_kept.stamp() != first
    assert run(audio_check_kept.verdicts(store)) is after and audio_check_kept.stamp() == audio_check_kept.stamp()


def test_with_no_store_what_this_process_checked_is_still_known(files, monkeypatch):
    seen = spied(monkeypatch)
    verdict, fresh_one = run(audio_check_kept.check_file(None, files["padded"]))
    again, fresh_two = run(audio_check_kept.check_file(None, files["padded"]))
    assert verdict.kind == PADDED == again.kind and fresh_one and not fresh_two and len(seen) == 1


# ---------------------------------------------------------------- at filing

def test_filed_songs_are_checked_once_and_kept(store, files, monkeypatch):
    seen = spied(monkeypatch)
    paths = [files["lossy"], files["real"], files["padded"]]
    assert run(audio_check_kept.check_filed(store, paths)) == 3
    assert run(audio_check_kept.check_filed(store, paths)) == 0
    assert len(seen) == 3 and len(rows(store)) == 3
    kinds = sorted(verdict.kind for verdict in run(audio_check_kept.verdicts(store)).values())
    assert kinds == [LOSSY, NOTHING, PADDED]


def test_a_filed_album_that_looks_lossy_is_said_in_the_event_log(store, files, tmp_path, caplog):
    folder = album_of(files, tmp_path, "Portishead/Dummy (1994)", ["lossy", "lossy-19", "real"])
    with caplog.at_level("INFO"):
        assert run(audio_check_kept.check_filed(store, sorted(folder.iterdir()))) == 3
    said = [record for record in caplog.records if "Needs a look" in record.getMessage()]
    assert len(said) == 1 and getattr(said[0], "frontend", False)
    assert said[0].getMessage() == ("Portishead - Dummy (1994): 2 of 3 songs have nothing above 16.0 kHz. An MP3 of about "
                                    "128 kbps stops there; a CD rip doesn't. Needs a look will list it.")
    #? and a download with nothing found says nothing there
    caplog.clear()
    clean = album_of(files, tmp_path, "Portishead/Third (2008)", ["real", "real-24"])
    with caplog.at_level("INFO"):
        assert run(audio_check_kept.check_filed(store, sorted(clean.iterdir()))) == 1, "the first is checked already"
    assert not [record for record in caplog.records if getattr(record, "frontend", False)]


def test_the_check_at_filing_never_raises(store, files, tmp_path, monkeypatch):
    (tmp_path / "words.flac").write_bytes(b"not a flac")
    damaged = damaged_copy(files, tmp_path / "damaged.flac")
    twenty = twenty_bit_copy(files, tmp_path / "twenty.flac")
    paths = [tmp_path / "gone.flac", tmp_path / "words.flac", damaged, twenty, files["lossy"], tmp_path]
    assert run(audio_check_kept.check_filed(store, paths)) == 2, "the 20-bit one kept as unreadable, the lossy one checked"
    assert sorted(state for _, _, state in rows(store)) == ["measured", "unreadable"]
    assert run(audio_check_kept.check_filed(None, paths)) == 0, "no store: nothing to keep it in"

    def broken(path, *args, **kwargs):
        raise RuntimeError("anything at all")

    monkeypatch.setattr(audio_check_kept.audio_check, "measure_file", broken)
    assert run(audio_check_kept.check_filed(store, [files["real"]])) == 0

    async def no_rows(shape):
        raise sqlite3.OperationalError("database is locked")

    audio_check_kept.forget()
    monkeypatch.setattr(store, "audio_check_all", no_rows)
    assert run(audio_check_kept.check_filed(store, [files["real"]])) == 0

    monkeypatch.setattr(audio_check_kept, "missing_libraries", lambda: "numpy, soundfile")
    assert run(audio_check_kept.check_filed(store, [files["real"]])) == 0, "nothing to check with: nothing tried"


def test_the_poller_checks_what_it_filed_after_the_loudness_and_holds_nothing_up(store, files, tmp_path, monkeypatch):
    folder = album_of(files, tmp_path, "Portishead/Dummy", ["lossy", "real"])
    (folder / "cover.jpg").write_bytes(b"jpeg")
    operations = [{"target": str(path)} for path in sorted(folder.iterdir())]
    operations.append({"target": str(folder / "companion.flac"), "companion": True})
    order = []
    real_measure, real_check = poller.measure_filed, poller.check_filed

    async def measuring(*args):
        order.append("loudness began")
        await asyncio.sleep(0.05)
        order.append("loudness ended")
        return await real_measure(*args)

    async def checking(kept, paths):
        order.append(f"check began with {len(paths)}")
        return await real_check(kept, paths)

    monkeypatch.setattr(poller, "measure_filed", measuring)
    monkeypatch.setattr(poller, "check_filed", checking)

    async def filed():
        results = {"plan": {"operations": operations}}
        measure = poller._measure_later(results, store)
        check = poller._check_later(results, store, measure)
        assert not check.done(), "a task: the poller carries on at once"
        assert check in poller._measure_tasks, "kept alive until it ends"
        return await check

    assert run(filed()) == 2
    assert order == ["loudness began", "loudness ended", "check began with 2"], "only the FLAC songs, after the loudness"
    assert len(rows(store)) == 2

    async def nothing_filed():
        return poller._check_later({"plan": {"operations": [{"target": str(folder / "cover.jpg")}]}}, store)

    assert run(nothing_filed()) is None


def test_the_pollers_check_never_raises_even_when_the_loudness_did(store, files, monkeypatch):
    async def exploding(*args):
        raise RuntimeError("the check itself broke")

    async def failing():
        raise RuntimeError("the loudness task broke")

    async def filed(check):
        monkeypatch.setattr(poller, "check_filed", check)
        after = asyncio.ensure_future(failing())
        task = poller._check_later({"plan": {"operations": [{"target": str(files["lossy"])}]}}, store, after)
        answer = await task
        after.exception()
        return answer

    assert run(filed(exploding)) == 0
    assert run(filed(audio_check_kept.check_filed)) == 1, "a loudness task that failed doesn't stop the check"


# ---------------------------------------------------------------- the route, and the scan's answer

@pytest.fixture
def root(tmp_path, monkeypatch):
    music = tmp_path / "music"
    music.mkdir()
    monkeypatch.setattr(Config, "LIBRARY_PATH", str(music))
    return music


def client(store) -> TestClient:
    app = start()
    app.state.store = store
    return TestClient(app)


LOSSY_ALBUM = "Portishead/Dummy (1994)"
REAL_ALBUM = "Portishead/Third (2008)"


def by_path(payload: dict) -> dict:
    return {album["path"]: album for album in payload["albums"]}


def test_the_run_checks_one_album_a_call_and_answers_every_song(root, store, files, monkeypatch):
    album_of(files, root, LOSSY_ALBUM, ["lossy", "lossy-19", "real", "borderline"])
    app = client(store)
    seen = spied(monkeypatch)
    response = app.post(CHECK, json={"album_path": LOSSY_ALBUM})
    assert response.status_code == 200
    answer = response.json()
    assert answer["album_path"] == LOSSY_ALBUM and answer["shape"] == audio_check.SHAPE and answer["measured"] == 4
    assert [(s["file"], s["state"], s["verdict"], s["fresh"]) for s in answer["songs"]] == [
        ("01 - lossy.flac", "checked", "lossy", True), ("02 - lossy-19.flac", "checked", "lossy", True),
        ("03 - real.flac", "checked", "nothing", True), ("04 - borderline.flac", "checked", "borderline", True)]
    assert answer["songs"][0]["khz"] == 16.0 and answer["songs"][0]["words"] == "Nothing above 16.0 kHz."
    assert set(answer["songs"][0]) == {"file", "state", "fresh", "verdict", "findings", "borderline", "khz", "fall_db",
                                       "over_db", "rate", "bits", "bits_used", "words", "why"}
    assert answer["album"] == {"flacs": 4, "checked": 4, "unchecked": 0, "judged": 4, "unreadable": 0, "lossy": 2,
                               "padded": 0, "upsampled": 0, "suspect": 2, "borderline": 1, "flagged": True,
                               "issues": ["looks_lossy"],
                               "evidence": {"looks_lossy": "2 of 4 songs have nothing above 16.0 kHz. An MP3 of about "
                                                           "128 kbps stops there; a CD rip doesn't."}}
    #? a second run reads only what is new: nothing
    second = app.post(CHECK, json={"album_path": LOSSY_ALBUM}).json()
    assert second["measured"] == 0 and all(not s["fresh"] for s in second["songs"]) and second["album"] == answer["album"]
    assert len(seen) == 4
    #? `again` is a field the model declares (pydantic drops what it doesn't): every song read again
    third = app.post(CHECK, json={"album_path": LOSSY_ALBUM, "again": True}).json()
    assert third["measured"] == 4 and len(seen) == 8 and third["album"] == answer["album"]


def test_the_run_says_what_it_couldnt_read_and_keeps_only_what_is_a_verdict(root, store, files):
    folder = album_of(files, root, REAL_ALBUM, ["lossy"])
    tag(twenty_bit_copy(files, folder / "02 - twenty.flac"), tracknumber=2)
    tag(damaged_copy(files, folder / "03 - damaged.flac"), tracknumber=3)
    (folder / "notes.txt").write_text("not music")
    (folder / "sub.flac").mkdir()
    app = client(store)
    answer = app.post(CHECK, json={"album_path": REAL_ALBUM}).json()
    assert [(s["file"], s["state"], s["verdict"], s["fresh"]) for s in answer["songs"]] == [
        ("01 - lossy.flac", "checked", "lossy", True), ("02 - twenty.flac", "unreadable", "unreadable", True),
        ("03 - damaged.flac", "failed", None, False)]
    assert answer["songs"][1]["words"] == "Couldn't be read: it is a 20-bit FLAC, which deadwax can't read."
    damaged = answer["songs"][2]
    assert damaged["why"].startswith("libsndfile couldn't decode all of it") and "/" not in damaged["why"]
    assert damaged["words"] == f"Couldn't be checked: {damaged['why']}."
    assert set(damaged) == set(answer["songs"][0]), "the same fields, whatever came of the song"
    album = answer["album"]
    assert (album["flacs"], album["judged"], album["unreadable"], album["unchecked"]) == (3, 1, 1, 1)
    assert album["flagged"], "the one song judged is lossy: neither the unread nor the failed is a judged song"
    assert album["evidence"]["looks_lossy"].startswith("The one song checked has nothing above 16.0 kHz.")
    assert sorted(state for _, _, state in rows(store)) == ["measured", "unreadable"]
    #? the next run tries only what nothing was kept of
    second = app.post(CHECK, json={"album_path": REAL_ALBUM}).json()
    assert [(s["state"], s["fresh"]) for s in second["songs"]] == [("checked", False), ("unreadable", False),
                                                                   ("failed", False)]
    #? which is why this album's count of songs not checked never reaches nothing: the scan says the same
    assert by_path(app.get(ALBUMS).json())[REAL_ALBUM]["audio_check"] == second["album"]


def test_the_runs_songs_are_the_scans_so_its_summary_of_an_album_is_the_scans(root, store, files, tmp_path):
    """A folder holds more named .flac than it has songs: the run lists what the scan makes a track of."""
    folder = album_of(files, root, LOSSY_ALBUM, ["lossy", "real", "lossy-19"])
    apple_double(folder / "._01 - lossy.flac")
    apple_double(folder / "._02 - real.flac")
    (folder / "words.flac").write_bytes(b"not a flac")
    for name in ("._01 - lossy.flac", "words.flac"):
        assert library.read_track(folder / name) is None, "no track of the scan's"
    app = client(store)
    app.get(ALBUMS)
    before = by_path(app.get(ALBUMS).json())[LOSSY_ALBUM]["audio_check"]
    assert (before["flacs"], before["unchecked"]) == (3, 3)
    assert app.post(CHECK, json={"album_path": LOSSY_ALBUM, "kept_only": True}).json()["album"] == before
    answer = app.post(CHECK, json={"album_path": LOSSY_ALBUM}).json()
    assert [(s["file"], s["state"]) for s in answer["songs"]] == [
        ("01 - lossy.flac", "checked"), ("02 - real.flac", "checked"), ("03 - lossy-19.flac", "checked")]
    assert answer["measured"] == 3 and len(rows(store)) == 3
    after = by_path(app.get(ALBUMS).json())[LOSSY_ALBUM]["audio_check"]
    assert after == answer["album"] and (after["flacs"], after["unchecked"], after["flagged"]) == (3, 0, True)
    #? in the album's own order, which is the scan's: by track number, not by name
    tag(folder / "01 - lossy.flac", tracknumber=9)
    library.forget_cached_album(str(folder))
    again = app.post(CHECK, json={"album_path": LOSSY_ALBUM}).json()
    assert [s["file"] for s in again["songs"]] == ["02 - real.flac", "03 - lossy-19.flac", "01 - lossy.flac"]
    assert again["measured"] == 0, "a retag measures nothing again"


def test_a_client_that_goes_away_stops_the_measuring(root, store, files, monkeypatch):
    """uvicorn cancels no handler when its client goes: the route looks, and stops the work. What was measured
    stays kept; the song being read when the stop lands is not kept; the songs after it are never opened."""
    album_of(files, root, LOSSY_ALBUM, ["lossy", "real", "real-24"])
    real_measure = audio_check.measure_file
    opened, stopped = [], []

    def measure(path, stop=None):
        opened.append(Path(path).name)
        if len(opened) == 2:
            #? the song being read when the client goes, as a long song's stretches would be: it goes on
            #? until it is told to stop - or, told nothing for three seconds, to its end
            if stop.wait(3):
                stopped.append(Path(path).name)
                raise audio_check.Stopped()
        return real_measure(path, stop)

    async def is_disconnected():
        return len(opened) >= 2

    monkeypatch.setattr(audio_check_kept.audio_check, "measure_file", measure)
    monkeypatch.setattr(download_route, "DISCONNECT_CHECK_SECONDS", 0.01)
    request = SimpleNamespace(app=SimpleNamespace(state=SimpleNamespace(store=store)), is_disconnected=is_disconnected)

    async def ask():
        response = await route.check_audio(request, route.AudioCheckRequest(album_path=LOSSY_ALBUM))
        #? the measuring thread, given a moment to be told
        for _ in range(300):
            if stopped:
                break
            await asyncio.sleep(0.01)
        return response

    response = run(ask())
    assert getattr(response, "status_code", None) == 204, "nobody to answer"
    assert opened == ["01 - lossy.flac", "02 - real.flac"], "the third is never opened"
    assert stopped == ["02 - real.flac"], "the one being read was told to stop"
    assert len(rows(store)) == 1, "the first stays kept; the one being read is not kept"
    assert list(run(audio_check_kept.verdicts(store)).values())[0].kind == LOSSY
    #? and a client that stays is answered as ever
    opened.clear()
    stayed = SimpleNamespace(app=request.app, is_disconnected=lambda: asyncio.sleep(0, False))
    monkeypatch.setattr(audio_check_kept.audio_check, "measure_file", real_measure)
    answer = run(route.check_audio(stayed, route.AudioCheckRequest(album_path=LOSSY_ALBUM)))
    assert answer["measured"] == 2 and [s["state"] for s in answer["songs"]] == ["checked"] * 3


def test_kept_only_measures_nothing_and_answers_what_is_kept(root, store, files, monkeypatch):
    album_of(files, root, LOSSY_ALBUM, ["lossy", "real"])
    app = client(store)
    seen = spied(monkeypatch)
    before = app.post(CHECK, json={"album_path": LOSSY_ALBUM, "kept_only": True}).json()
    assert before["measured"] == 0 and seen == [] and rows(store) == []
    assert [(s["state"], s["verdict"], s["words"]) for s in before["songs"]] == [("unchecked", None, "Not checked yet.")] * 2
    assert (before["album"]["flacs"], before["album"]["unchecked"], before["album"]["flagged"]) == (2, 2, False)
    checked = app.post(CHECK, json={"album_path": LOSSY_ALBUM}).json()
    after = app.post(CHECK, json={"album_path": LOSSY_ALBUM, "kept_only": True}).json()
    assert after["album"] == checked["album"] and [s["verdict"] for s in after["songs"]] == ["lossy", "nothing"]
    assert len(seen) == 2
    #? and a server that can check nothing can still say what was kept
    monkeypatch.setattr(audio_check_kept, "missing_libraries", lambda: "numpy, soundfile")
    assert app.post(CHECK, json={"album_path": LOSSY_ALBUM, "kept_only": True}).json()["album"] == checked["album"]
    assert app.post(CHECK, json={"album_path": LOSSY_ALBUM}).status_code == 503


def test_the_run_reads_no_file_that_leads_out_of_the_library(root, store, files, tmp_path, monkeypatch):
    folder = album_of(files, root, REAL_ALBUM, ["real"])
    outside = tag(shutil.copy(files["lossy"], tmp_path / "outside.flac"), tracknumber=2)
    (folder / "02 - linked.flac").symlink_to(outside)
    app = client(store)
    seen = spied(monkeypatch)
    answer = app.post(CHECK, json={"album_path": REAL_ALBUM}).json()
    #? listed, as the scan lists it (it reads every file's tags), and its sound never read from here
    assert [(s["file"], s["state"], s["why"]) for s in answer["songs"]] == [
        ("01 - real.flac", "checked", None), ("02 - linked.flac", "failed", audio_check_kept.OUTSIDE)]
    assert seen == ["01 - real.flac"] and len(rows(store)) == 1
    assert (answer["album"]["flacs"], answer["album"]["unchecked"]) == (2, 1)
    app.get(ALBUMS)
    assert by_path(app.get(ALBUMS).json())[REAL_ALBUM]["audio_check"] == answer["album"], "the scan counts it unchecked for good"
    #? the same audio checked where it may be read: the scan knows the link by that key, and so does the run
    inside = album_of(files, root, LOSSY_ALBUM, ["lossy"])
    assert audio_check_kept.identify(inside / "01 - lossy.flac")[0] == audio_check_kept.identify(outside)[0]
    app.post(CHECK, json={"album_path": LOSSY_ALBUM})
    known = app.post(CHECK, json={"album_path": REAL_ALBUM}).json()
    assert [(s["file"], s["state"], s["verdict"], s["fresh"]) for s in known["songs"]] == [
        ("01 - real.flac", "checked", "nothing", False), ("02 - linked.flac", "checked", "lossy", False)]
    assert seen == ["01 - real.flac", "01 - lossy.flac"], "still never read"
    assert by_path(app.get(ALBUMS).json())[REAL_ALBUM]["audio_check"] == known["album"]


def test_the_routes_refusals(root, store, files, tmp_path, monkeypatch):
    album_of(files, root, REAL_ALBUM, ["real"])
    outside = tmp_path / "elsewhere" / "Album"
    outside.mkdir(parents=True)
    shutil.copy(files["real"], outside / "01.flac")
    (root / "link").symlink_to(outside)
    app = client(store)
    for path in ("../elsewhere/Album", str(outside), "link", "Portishead/No such album", f"{REAL_ALBUM}/01 - real.flac"):
        response = app.post(CHECK, json={"album_path": path})
        assert response.status_code == 400 and response.json()["detail"] == "that album is not inside the library", path
    assert app.post(CHECK, json={"album_path": ""}).status_code == 400
    assert app.post(CHECK, json={}).status_code == 422
    assert rows(store) == [], "nothing was read on the way to any refusal"

    monkeypatch.setattr(audio_check_kept, "missing_libraries", lambda: "numpy, soundfile")
    without = app.post(CHECK, json={"album_path": REAL_ALBUM})
    assert without.status_code == 503 and "numpy, soundfile" in without.json()["detail"]
    monkeypatch.undo()

    monkeypatch.setattr(Config, "LIBRARY_PATH", "")
    assert app.post(CHECK, json={"album_path": REAL_ALBUM}).status_code == 400


def test_the_run_writes_nothing_into_the_library(root, store, files):
    folder = album_of(files, root, LOSSY_ALBUM, ["lossy", "padded"])

    def state():
        return sorted((path.name, path.stat().st_size, path.stat().st_mtime_ns, path.read_bytes()) for path in folder.iterdir())

    before = state()
    folder_before = folder.stat().st_mtime_ns
    assert client(store).post(CHECK, json={"album_path": LOSSY_ALBUM, "again": True}).json()["measured"] == 2
    assert state() == before and folder.stat().st_mtime_ns == folder_before


def test_the_scan_carries_each_albums_verdict_and_what_the_run_is_drawn_from(root, store, files):
    album_of(files, root, LOSSY_ALBUM, ["lossy", "lossy-19", "real"])
    album_of(files, root, REAL_ALBUM, ["real", "real-24"])
    app = client(store)
    #? (the very first scan enrols the albums for review, which is another answer: the second is the settled one)
    app.get(ALBUMS)
    first = app.get(ALBUMS)
    before = first.json()
    assert before["audio_check"] == {"available": True, "missing": None, "shape": audio_check.SHAPE, "flac_albums": 2,
                                     "unchecked_albums": 2, "unchecked_songs": 5, "flagged_albums": 0,
                                     "borderline_albums": 0, "unreadable_songs": 0}
    albums = by_path(before)
    assert albums[LOSSY_ALBUM]["audio_check"]["unchecked"] == 3 and not albums[LOSSY_ALBUM]["audio_check"]["flagged"]
    assert "looks_lossy" not in albums[LOSSY_ALBUM]["issues"], "not checked yet raises nothing"
    assert all("audio_key" not in track for album in before["albums"] for track in album["tracks"])
    assert app.get(ALBUMS, headers={"If-None-Match": first.headers["etag"]}).status_code == 304

    assert app.post(CHECK, json={"album_path": LOSSY_ALBUM}).json()["album"]["flagged"]
    #? the kept answer is another answer now: the same ETag is no longer a 304
    second = app.get(ALBUMS, headers={"If-None-Match": first.headers["etag"]})
    assert second.status_code == 200
    after = second.json()
    assert after["audio_check"]["unchecked_albums"] == 1 and after["audio_check"]["flagged_albums"] == 1
    flagged = by_path(after)[LOSSY_ALBUM]
    assert "looks_lossy" in flagged["issues"] and flagged["needs_attention"]
    assert flagged["audio_check"]["evidence"]["looks_lossy"].startswith("2 of 3 songs have nothing above 16.0 kHz.")
    assert after["issue_types"]["looks_lossy"]["label"] == "Looks Like a Lossy Copy"
    assert after["queue"]["by_issue"]["looks_lossy"] == 1
    assert "looks_lossy" not in by_path(after)[REAL_ALBUM]["issues"]
    #? the saved scan says the same, and without its tracks too
    assert "looks_lossy" in by_path(app.get(ALBUMS, params={"snapshot": "true"}).json())[LOSSY_ALBUM]["issues"]
    trackless = by_path(app.get(ALBUMS, params={"tracks": "false"}).json())[LOSSY_ALBUM]
    assert trackless["audio_check"] == flagged["audio_check"] and "tracks" not in trackless


def test_the_needs_a_look_count_moves_with_a_check_and_an_ignore(root, store, files):
    folder = album_of(files, root, LOSSY_ALBUM, ["lossy", "padded"], date="1994", originaldate="1994",
                      musicbrainz_albumid="11111111-1111-4111-8111-111111111111")
    #? named as its tags say, with a cover: nothing else wrong with it
    for path in list(folder.iterdir()):
        tag(path, album="Dummy")
    (folder / "cover.jpg").write_bytes(b"\xff\xd8\xff\xe0" + b"\x00" * 16)
    app = client(store)
    assert by_path(app.get(ALBUMS).json())[LOSSY_ALBUM]["issues"] == []
    assert app.get(SUMMARY).json()["needs_attention"] == 0
    assert app.get(SUMMARY).json()["needs_attention"] == 0, "the kept count"

    #? as a filing's check lands it: kept, with no scan and no writer saying so
    assert run(audio_check_kept.check_filed(store, sorted(folder.glob("*.flac")))) == 2
    assert app.get(SUMMARY).json()["needs_attention"] == 1, "the kept count is kept by the checks too"
    album = by_path(app.get(ALBUMS, params={"snapshot": "true"}).json())[LOSSY_ALBUM]
    assert album["issues"] == ["looks_lossy", "padded_24bit"], "one song of two is half: each finding raises its issue"

    assert app.post("/deadwax/library/queue/ignore", json={"album_path": LOSSY_ALBUM, "issues": ["looks_lossy"]}).status_code == 200
    assert app.get(SUMMARY).json()["needs_attention"] == 1, "ignored per issue: the padding still stands"
    app.post("/deadwax/library/queue/ignore", json={"album_path": LOSSY_ALBUM, "issues": ["looks_lossy", "padded_24bit"]})
    assert app.get(SUMMARY).json()["needs_attention"] == 0


def test_a_server_without_the_libraries_says_so_in_the_scan(root, store, files, monkeypatch):
    album_of(files, root, REAL_ALBUM, ["real"])
    monkeypatch.setattr(audio_check_kept, "missing_libraries", lambda: "numpy, soundfile")
    answer = client(store).get(ALBUMS).json()["audio_check"]
    assert answer["available"] is False and answer["missing"] == "numpy, soundfile" and answer["unchecked_albums"] == 1
